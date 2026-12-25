//
//  GitLabTokenView.swift
//  Feather
//

import SwiftUI
import NimbleViews
import NukeUI

// MARK: - View
/// Laid out like `GitHubSettingsView`.
struct GitLabTokenView: View {
	@State private var _savedToken: String? = GitLabToken.value
	@State private var _input = ""
	@State private var _user: GitLabClient.User?
	@State private var _info: GitLabClient.TokenInfo?
	@State private var _rateLimit: GitLabClient.RateLimit?
	@State private var _isWorking = false
	@State private var _error: String?

	private static let _createURL = URL(string: "https://gitlab.com/-/user_settings/personal_access_tokens?name=Feather&scopes=read_api")!

	// MARK: Body
	var body: some View {
		Form {
			if let token = _savedToken {
				_accountSection(token)
				_tokenSection
			} else {
				_tokenEntrySection
			}

			_rateLimitSection

			NBSection(.localized("Create a Token")) {
				Link(destination: Self._createURL) {
					Label { Text(verbatim: "개인 액세스 토큰 만들기") } icon: { Image(systemName: "key.horizontal") }
				}
			} footer: {
				Text(verbatim: "gitlab.com의 비공개 프로젝트에 있는 저장소 목록과 릴리즈 파일을 받을 때 쓰입니다. read_api 권한이면 충분하고, 공개 프로젝트에는 토큰이 필요 없습니다.")
			}
		}
		.navigationTitle(Text(verbatim: "GitLab"))
		.navigationBarTitleDisplayMode(.inline)
		.task { await _refresh() }
		.refreshable { await _refresh() }
	}

	private var _tokenEntrySection: some View {
		NBSection(.localized("Personal Access Token")) {
			SecureField("glpat-…", text: $_input)
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
				.textContentType(.password)
				.onSubmit { Task { await _save() } }

			Button {
				if let text = UIPasteboard.general.string {
					_input = text.trimmingCharacters(in: .whitespacesAndNewlines)
				}
			} label: {
				Label(.localized("Paste from Clipboard"), systemImage: "doc.on.clipboard")
			}

			Button {
				Task { await _save() }
			} label: {
				HStack {
					Text(.localized("Save"))
					if _isWorking {
						Spacer()
						ProgressView()
					}
				}
			}
			.disabled(_input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || _isWorking)
		} footer: {
			if let _error {
				Text(verbatim: _error).foregroundStyle(.red)
			} else {
				Text(verbatim: "토큰은 이 기기의 앱 저장 공간에만 보관되며, gitlab.com이 아닌 곳으로는 보내지 않습니다.")
			}
		}
	}

	private func _accountSection(_ token: String) -> some View {
		NBSection(.localized("Account")) {
			HStack(spacing: 12) {
				LazyImage(url: _user?.avatar_url) { state in
					if let image = state.image {
						image.resizable().aspectRatio(contentMode: .fill)
					} else {
						Image(systemName: "person.fill")
							.foregroundStyle(.secondary)
					}
				}
				.frame(width: 40, height: 40)
				.background(Color(.quaternarySystemFill))
				.clipShape(Circle())

				VStack(alignment: .leading, spacing: 2) {
					Text(verbatim: _user?.username ?? (_error == nil ? .localized("Checking…") : "확인하지 못함"))
						.font(.headline)
					Text(verbatim: GitHubToken.masked(token))
						.font(.caption.monospaced())
						.foregroundStyle(.secondary)
				}
			}

			Button(.localized("Remove Token"), systemImage: "trash", role: .destructive) {
				GitLabToken.delete()
				_savedToken = nil
				_user = nil
				_info = nil
				_rateLimit = nil
				_error = nil
			}
		} footer: {
			if let _error {
				Text(verbatim: _error).foregroundStyle(.red)
			}
		}
	}

	@ViewBuilder
	private var _tokenSection: some View {
		if let _info {
			NBSection("토큰 정보") {
				if let name = _info.name {
					LabeledContent(.localized("Name"), value: name)
				}
				if let scopes = _info.scopes, !scopes.isEmpty {
					LabeledContent("권한", value: scopes.joined(separator: ", "))
				}
				LabeledContent("만료일", value: _info.expires_at ?? "없음")
			}
		}
	}

	@ViewBuilder
	private var _rateLimitSection: some View {
		if let limit = _rateLimit {
			NBSection(.localized("Rate Limit")) {
				VStack(alignment: .leading, spacing: 8) {
					HStack {
						Text(.localized("Remaining"))
						Spacer()
						Text(verbatim: "\(limit.remaining.formatted()) / \(limit.limit.formatted())")
							.monospacedDigit()
							.foregroundStyle(.secondary)
					}
					ProgressView(value: Double(min(limit.remaining, limit.limit)), total: Double(max(limit.limit, 1)))
						.tint(limit.remaining < limit.limit / 10 ? .orange : .accentColor)
				}
				LabeledContent(.localized("Resets At")) {
					Text(limit.reset, format: .dateTime.hour().minute())
				}
			}
		}
	}

	private func _save() async {
		let token = _input.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !token.isEmpty, !_isWorking else { return }

		_isWorking = true
		_error = nil
		defer { _isWorking = false }

		do {
			let account = try await GitLabClient.user(token: token)
			guard GitLabToken.save(token) else {
				_error = "토큰을 저장하지 못했습니다."
				return
			}
			_savedToken = token
			_user = account.user
			_rateLimit = account.rateLimit
			_input = ""
			UINotificationFeedbackGenerator().notificationOccurred(.success)
			_info = try? await GitLabClient.tokenInfo(token: token)
		} catch {
			UINotificationFeedbackGenerator().notificationOccurred(.error)
			_error = error.localizedDescription
		}
	}

	private func _refresh() async {
		guard let token = _savedToken else { return }
		_error = nil
		do {
			let account = try await GitLabClient.user(token: token)
			// removed or replaced while this was loading
			guard _savedToken == token else { return }
			_user = account.user
			_rateLimit = account.rateLimit
			_info = try? await GitLabClient.tokenInfo(token: token)
		} catch is CancellationError {
		} catch let error as URLError where error.code == .cancelled {
		} catch {
			_error = error.localizedDescription
		}
	}
}
