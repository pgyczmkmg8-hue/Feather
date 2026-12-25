//
//  enum.swift
//  Feather
//
//  Created by samara on 3.05.2025.
//

import Foundation
import Combine
import UIKit.UIImpactFeedbackGenerator
import BackgroundTasks
import NimbleExtensions

class Download: Identifiable, @unchecked Sendable {
	@Published var progress: Double = 0.0
	@Published var bytesDownloaded: Int64 = 0
	@Published var totalBytes: Int64 = 0
	@Published var unpackageProgress: Double = 0.0
	
	var overallProgress: Double {
		onlyArchiving
		? unpackageProgress
		: (0.3 * unpackageProgress) + (0.7 * progress)
	}
	
	var task: URLSessionDownloadTask?
	var resumeData: Data?
	
	let id: String
	let url: URL
	let fileName: String
	let onlyArchiving: Bool
	var sourceProvenance: SourceAppProvenance?
	var githubOrigin: GitHubAppOrigin?
	
	init(
		id: String,
		url: URL,
		onlyArchiving: Bool = false,
		sourceProvenance: SourceAppProvenance? = nil,
		githubOrigin: GitHubAppOrigin? = nil
	) {
		self.id = id
		self.url = url
		self.onlyArchiving = onlyArchiving
		self.sourceProvenance = sourceProvenance
		self.githubOrigin = githubOrigin
		self.fileName = url.lastPathComponent
	}
}

class DownloadManager: NSObject, ObservableObject {
	static let shared = DownloadManager()
	
	@Published var downloads: [Download] = []
	
	private var _session: URLSession!
	
	#if !targetEnvironment(macCatalyst)
	private func _updateBackgroundAudioState() {
		if !downloads.isEmpty {
			BackgroundAudioManager.shared.start("download")
		} else  {
			BackgroundAudioManager.shared.stop("download")
		}
	}
	#endif
	
	override init() {
		super.init()
		let configuration = URLSessionConfiguration.default
		// callbacks read `downloads` and `Download.task`, which only the main thread changes
		_session = URLSession(configuration: configuration, delegate: self, delegateQueue: .main)
	}
	
	func startDownload(
		from url: URL,
		id: String = UUID().uuidString,
		sourceProvenance: SourceAppProvenance? = nil,
		githubOrigin: GitHubAppOrigin? = nil
	) -> Download {
		let requestHasSourceProvenance = sourceProvenance != nil
		if let existingDownload = downloads.first(where: {
			$0.url == url && ($0.sourceProvenance != nil) == requestHasSourceProvenance
		}) {
			// still running or being unpacked unless its task ended in an error, and a second task would leave the first one orphaned
			if existingDownload.task?.error != nil {
				resumeDownload(existingDownload)
			}
			return existingDownload
		}
		
		let download = Download(id: id, url: url, sourceProvenance: sourceProvenance, githubOrigin: githubOrigin)
		downloads.append(download)
		_startTask(for: download)
		
		LiveTask.start(
			id,
			title: url.lastPathComponent,
			subtitle: .localized("Downloading"),
			goal: .localized("Download Complete"),
			stages: [.localized("Downloading"), .localized("Extracting")]
		)
		#if !targetEnvironment(macCatalyst)
		_updateBackgroundAudioState()
		#endif
		
		return download
	}
	
	func startArchive(
		from url: URL,
		id: String = UUID().uuidString
	) -> Download {
		let download = Download(id: id, url: url, onlyArchiving: true)
		downloads.append(download)
		
		#if !targetEnvironment(macCatalyst)
		_updateBackgroundAudioState()
		#endif
		
		return download
	}
	
	func resumeDownload(_ download: Download) {
		if let resumeData = download.resumeData {
			let task = _session.downloadTask(withResumeData: resumeData)
			download.task = task
			task.resume()
			
			#if !targetEnvironment(macCatalyst)
			_updateBackgroundAudioState()
			#endif
		} else if GitHubURL.releaseAsset(in: download.url) != nil {
			_startTask(for: download)
		} else if let request = download.task?.originalRequest {
			// the whole request, so token headers survive a restart
			let task = _session.downloadTask(with: request)
			download.task = task
			task.resume()
			
			#if !targetEnvironment(macCatalyst)
			_updateBackgroundAudioState()
			#endif
		}
	}

	private func _startTask(for download: Download) {
		guard GitHubToken.isSet, GitHubURL.releaseAsset(in: download.url) != nil else {
			let task = _session.downloadTask(with: _authorizedRequest(for: download.url))
			download.task = task
			task.resume()
			return
		}

		Task { @MainActor in
			let url = await GitHubClient.shared.downloadURL(forReleaseLink: download.url)
			guard self.downloads.contains(where: { $0 === download }) else { return }

			let task = self._session.downloadTask(with: url)
			download.task = task
			task.resume()
			#if !targetEnvironment(macCatalyst)
			self._updateBackgroundAudioState()
			#endif
		}
	}
	
	func cancelDownload(_ download: Download) {
		download.task?.cancel()
		
		// outside the lookup below: a download already off the list can still own a running task
		LiveTask.stop(download.id)
		
		if let index = downloads.firstIndex(where: { $0.id == download.id }) {
			downloads.remove(at: index)
			
			#if !targetEnvironment(macCatalyst)
			_updateBackgroundAudioState()
			#endif
		}
	}
	
	func getDownload(by id: String) -> Download? {
		return downloads.first(where: { $0.id == id })
	}
	
	func getDownloadIndex(by id: String) -> Int? {
		return downloads.firstIndex(where: { $0.id == id })
	}
	
	func getDownloadTask(by task: URLSessionDownloadTask) -> Download? {
		return downloads.first(where: { $0.task == task })
	}
}

extension DownloadManager: URLSessionDownloadDelegate {
	
	/// `temporaryDirectory` is deleted once the import ends.
	func handlePachageFile(url: URL, dl: Download, temporaryDirectory: URL? = nil) throws {
		FR.handlePackageFile(url, download: dl) { err in
			if let temporaryDirectory {
				try? FileManager.default.removeItem(at: temporaryDirectory)
			}
			
			if let err {
				self._fail(dl, with: err)
				return
			}
			
			DispatchQueue.main.async {
				if let index = DownloadManager.shared.getDownloadIndex(by: dl.id) {
					DownloadManager.shared.downloads.remove(at: index)
					
					LiveTask.update(dl.id, progress: 1.0)
					#if !targetEnvironment(macCatalyst)
					self._updateBackgroundAudioState()
					#endif
				}
			}
		}
	}
	
	func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
		guard let download = getDownloadTask(by: downloadTask) else { return }
		
		let tempDirectory = FileManager.default.temporaryDirectory
		// one folder per download, since different apps are often served under the same file name
		let customTempDir = tempDirectory
			.appendingPathComponent("FeatherDownloads", isDirectory: true)
			.appendingPathComponent(UUID().uuidString, isDirectory: true)
		
		do {
			if
				let response = downloadTask.response as? HTTPURLResponse,
				!(200..<300).contains(response.statusCode)
			{
				if _retryWithoutToken(download, after: downloadTask, status: response.statusCode) { return }
				
				throw URLError(.badServerResponse, userInfo: [
					NSLocalizedDescriptionKey: "HTTP \(response.statusCode) \(HTTPURLResponse.localizedString(forStatusCode: response.statusCode))"
				])
			}
			
			try FileManager.default.createDirectoryIfNeeded(at: customTempDir)
			
			// Use the server-suggested filename if available, otherwise fallback
			let suggestedFileName = downloadTask.response?.suggestedFilename ?? download.fileName
			let destinationURL = customTempDir.appendingPathComponent(suggestedFileName)
			
			try FileManager.default.removeFileIfNeeded(at: destinationURL)
			try FileManager.default.moveItem(at: location, to: destinationURL)
			
			try handlePachageFile(url: destinationURL, dl: download, temporaryDirectory: customTempDir)
		} catch {
			_fail(download, with: error)
		}
	}
	
	func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
		guard let download = getDownloadTask(by: downloadTask) else { return }
		
		DispatchQueue.main.async {
			download.progress = totalBytesExpectedToWrite > 0
			? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
			: 0
			download.bytesDownloaded = totalBytesWritten
			download.totalBytes = totalBytesExpectedToWrite
			
			LiveTask.update(download.id, progress: download.progress, subtitle: .localized("Downloading"), stage: 0)
		}
	}
	
	func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
		guard
			let error,
			(error as? URLError)?.code != .cancelled,
			let downloadTask = task as? URLSessionDownloadTask,
			let download = getDownloadTask(by: downloadTask)
		else {
			return
		}
		
		_fail(download, with: error)
	}
	
	private func _fail(_ download: Download, with error: Error) {
		DispatchQueue.main.async {
			// already gone means the user cancelled it
			guard self.getDownload(by: download.id) != nil else { return }
			self.cancelDownload(download)
			guard !(error is CancellationError) else { return }
			
			UINotificationFeedbackGenerator().notificationOccurred(.error)
			guard let presenter = UIApplication.topViewController() else { return }
			UIAlertController.showAlertWithOk(
				presenter,
				title: .localized("Download Failed"),
				message: "\(download.sourceProvenance?.sourceAppName ?? download.fileName)\n\n\(error.localizedDescription)"
			)
		}
	}
}

// MARK: - Private repositories
extension DownloadManager {
	/// GitLab project files and private raw.githubusercontent.com files need a token, anything else is requested as is.
	/// GitHub release links are resolved by `GitHubClient` instead.
	fileprivate func _authorizedRequest(for url: URL) -> URLRequest {
		if let request = GitLabAuth.request(for: url) {
			return request
		}
		if
			url.host?.lowercased() == "raw.githubusercontent.com",
			let token = GitHubToken.current,
			let request = GitHubURL.contentsRequest(for: url, token: token)
		{
			return request
		}
		return URLRequest(url: url)
	}

	/// An expired token is refused even for public files, so those get one more try without it.
	fileprivate func _retryWithoutToken(_ download: Download, after task: URLSessionTask, status: Int) -> Bool {
		guard
			[401, 403, 404].contains(status),
			let request = task.originalRequest,
			request.value(forHTTPHeaderField: "PRIVATE-TOKEN") != nil || request.value(forHTTPHeaderField: "Authorization") != nil
		else {
			return false
		}
		
		let retry = _session.downloadTask(with: download.url)
		download.task = retry
		retry.resume()
		return true
	}

	/// Downloads get handed off to signed storage URLs, which must not receive our credentials.
	func urlSession(
		_ session: URLSession,
		task: URLSessionTask,
		willPerformHTTPRedirection response: HTTPURLResponse,
		newRequest request: URLRequest,
		completionHandler: @escaping (URLRequest?) -> Void
	) {
		var request = request
		if request.url?.host != task.originalRequest?.url?.host {
			request.setValue(nil, forHTTPHeaderField: "Authorization")
			request.setValue(nil, forHTTPHeaderField: "PRIVATE-TOKEN")
		}
		completionHandler(request)
	}
}
