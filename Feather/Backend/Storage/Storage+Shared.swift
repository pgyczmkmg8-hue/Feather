//
//  Storage+Shared.swift
//  Feather
//
//  Created by samara on 17.04.2025.
//

import CoreData
import UIKit

// MARK: - Class extension: Apps (Shared)
extension Storage {
	func getUuidDirectory(for app: AppInfoPresentable) -> URL? {
		guard let uuid = app.uuid else { return nil }
		return app.isSigned
			? FileManager.default.signed(uuid)
			: FileManager.default.unsigned(uuid)
	}
	
	func getAppDirectory(for app: AppInfoPresentable) -> URL? {
		guard let url = getUuidDirectory(for: app) else { return nil }
		return FileManager.default.getPath(in: url, for: "app")
	}
	
	func deleteApp(for app: AppInfoPresentable) {
		let uuid = app.uuid
		Task { @MainActor in
			UpdateManager.shared.removeUpdate(for: uuid)
		}

		do {
			if let url = getUuidDirectory(for: app) {
				try? FileManager.default.removeItem(at: url)
			}
			deleteSourceMetadata(for: app.uuid)
			if let object = app as? NSManagedObject {
				context.delete(object)
			}
			saveContext()
		}
	}
	
	@MainActor private static var _isAskingToReplace = false

	/// Deletes older apps of the same kind sharing a bundle identifier, when "Replace Apps on Update" is enabled.
	@MainActor
	func deleteOutdatedApps(identifier: String?, version: String?, excluding uuid: String, signed: Bool) async {
		let defaults = UserDefaults.standard
		let replaceApps = defaults.object(forKey: "Feather.replaceAppsOnUpdate") as? Bool
		let replaceSameVersion = defaults.object(forKey: "Feather.replaceAppsOnUpdate.sameVersion") as? Bool ?? true
		let replaceSigned = defaults.object(forKey: "Feather.replaceAppsOnUpdate.signed") as? Bool ?? true

		guard
			replaceApps != false,
			!signed || replaceSigned,
			let identifier,
			!identifier.isEmpty
		else {
			return
		}

		var predicates = [NSPredicate(format: "identifier == %@ AND uuid != %@", identifier, uuid)]
		if !replaceSameVersion {
			predicates.append(NSPredicate(format: "NOT (version == %@)", version ?? NSNull()))
		}
		let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
		let apps: [AppInfoPresentable]

		if signed {
			let request: NSFetchRequest<Signed> = Signed.fetchRequest()
			request.predicate = predicate
			apps = (try? context.fetch(request)) ?? []
		} else {
			let request: NSFetchRequest<Imported> = Imported.fetchRequest()
			request.predicate = predicate
			apps = (try? context.fetch(request)) ?? []
		}

		guard !apps.isEmpty else { return }

		if replaceApps == nil {
			guard !Self._isAskingToReplace, let presenter = UIApplication.topViewController() else { return }
			Self._isAskingToReplace = true

			let answer = await _askToReplace(on: presenter)
			Self._isAskingToReplace = false
			// never shown or taken down with its screen, so ask again next time
			guard let answer else { return }
			defaults.set(answer, forKey: "Feather.replaceAppsOnUpdate")
			guard answer else { return }
		}

		apps.forEach(deleteApp(for:))
	}

	/// Nil when the alert went away without an answer, which happens when another screen comes up or closes at the same time.
	@MainActor
	private func _askToReplace(on presenter: UIViewController) async -> Bool? {
		await withCheckedContinuation { continuation in
			var didResume = false
			func resume(_ value: Bool?) {
				guard !didResume else { return }
				didResume = true
				continuation.resume(returning: value)
			}

			let alert = UIAlertController(
				title: .localized("Replace Older Versions?"),
				message: .localized("Older copies of this app will be deleted whenever a newer one is added. You can change this later in Archive & Compression settings."),
				preferredStyle: .alert
			)
			alert.addAction(UIAlertAction(title: .localized("Keep"), style: .cancel) { _ in resume(false) })
			alert.addAction(UIAlertAction(title: .localized("Replace"), style: .destructive) { _ in resume(true) })
			presenter.present(alert, animated: true)

			func watch() {
				DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
					guard !didResume else { return }
					if alert.presentingViewController == nil {
						resume(nil)
					} else {
						watch()
					}
				}
			}
			watch()
		}
	}

	func getCertificate(from app: AppInfoPresentable) -> CertificatePair? {
		if let signed = app as? Signed {
			return signed.certificate
		}
		return nil
	}
}

// MARK: - Helpers
struct AnyApp: Identifiable {
	let base: AppInfoPresentable
	var archive: Bool = false
	var signAndInstall: Bool = false
	var remoteSigning: Bool = false
	/// Read once: a deleted app has no uuid anymore, and an id that changes makes SwiftUI present the screen again.
	let id: String

	init(base: AppInfoPresentable, archive: Bool = false, signAndInstall: Bool = false, remoteSigning: Bool = false) {
		self.base = base
		self.archive = archive
		self.signAndInstall = signAndInstall
		self.remoteSigning = remoteSigning
		self.id = base.uuid ?? UUID().uuidString
	}
}

protocol AppInfoPresentable {
	var name: String? { get }
	var version: String? { get }
	var identifier: String? { get }
	var date: Date? { get }
	var icon: String? { get }
	var uuid: String? { get }
	var source: URL? { get }
	var isSigned: Bool { get }
	
}

extension Signed: AppInfoPresentable {
	var isSigned: Bool { true }
}

extension Imported: AppInfoPresentable {
	var isSigned: Bool { false }
}
