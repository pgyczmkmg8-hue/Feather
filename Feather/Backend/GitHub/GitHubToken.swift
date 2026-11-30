//
//  GitHubToken.swift
//  Feather
//

import Foundation
import Security

/// Personal access token for GitHub.
/// Kept in the app container rather than the keychain, since keychain items stop being readable after an update signed by another certificate.
enum GitHubToken {
	private static let _service = "Feather.github"
	private static let _account = "token"

	private static var _keychainQuery: [String: Any] {
		[
			kSecClass as String: kSecClassGenericPassword,
			kSecAttrService as String: _service,
			kSecAttrAccount as String: _account,
		]
	}

	private static var _fileURL: URL? {
		guard let support = try? FileManager.default.url(
			for: .applicationSupportDirectory,
			in: .userDomainMask,
			appropriateFor: nil,
			create: true
		) else {
			return nil
		}
		let directory = support.appendingPathComponent("Feather", isDirectory: true)
		try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		return directory.appendingPathComponent("github-token")
	}

	static var current: String? {
		if let url = _fileURL, let data = try? Data(contentsOf: url),
		   let token = String(data: data, encoding: .utf8), !token.isEmpty {
			return token
		}
		return _migrateKeychainToken()
	}

	static var isSet: Bool { current != nil }

	@discardableResult
	static func save(_ token: String) -> Bool {
		let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else {
			clear()
			return true
		}

		guard let url = _fileURL else { return false }
		do {
			try Data(trimmed.utf8).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
			SecItemDelete(_keychainQuery as CFDictionary)
			return true
		} catch {
			return false
		}
	}

	static func clear() {
		if let url = _fileURL {
			try? FileManager.default.removeItem(at: url)
		}
		SecItemDelete(_keychainQuery as CFDictionary)
	}

	static func masked(_ token: String) -> String {
		guard token.count > 12 else { return String(repeating: "•", count: token.count) }
		return "\(token.prefix(8))••••\(token.suffix(4))"
	}

	/// Tokens saved in the keychain (upstream builds, or our earlier ones) move to the file once.
	private static func _migrateKeychainToken() -> String? {
		var query = _keychainQuery
		query[kSecReturnData as String] = true
		query[kSecMatchLimit as String] = kSecMatchLimitOne

		var result: AnyObject?
		guard
			SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
			let data = result as? Data,
			let token = String(data: data, encoding: .utf8),
			!token.isEmpty
		else {
			return nil
		}
		save(token)
		return token
	}
}
