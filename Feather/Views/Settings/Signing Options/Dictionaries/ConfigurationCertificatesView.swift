//
//  ConfigurationCertificatesView.swift
//  Feather
//

import SwiftUI
import NimbleViews

// MARK: - View
/// Which certificate signs which app, by app identifier.
struct ConfigurationCertificatesView: View {
	@StateObject private var _optionsManager = OptionsManager.shared
	@State private var _certificates: [CertificatePair] = []
	@State private var _isAddingPresenting = false
	@State private var _newIdentifier = ""
	
	private var _trimmedIdentifier: String {
		_newIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
	}
	
	// MARK: Body
	var body: some View {
		NBList(.localized("Certificates"), type: .list) {
			ForEach(_optionsManager.options.certificates.sorted { $0.key < $1.key }, id: \.key) { identifier, uuid in
				Section(identifier) {
					Picker(selection: Binding(
						get: { uuid },
						set: { _optionsManager.options.certificates[identifier] = $0 }
					)) {
						if !_certificates.contains(where: { $0.uuid == uuid }) {
							Text(verbatim: "삭제된 인증서 (기본 인증서 사용)").tag(uuid)
						}
						ForEach(_certificates, id: \.objectID) { cert in
							Text(verbatim: _name(of: cert)).tag(cert.uuid ?? "")
						}
					} label: {
						Text(verbatim: "인증서")
					}
					.swipeActions(edge: .trailing) {
						Button(role: .destructive) {
							_optionsManager.options.certificates[identifier] = nil
						} label: {
							Label(.localized("Delete"), systemImage: "trash")
						}
					}
				}
			}
		}
		.overlay {
			if _optionsManager.options.certificates.isEmpty {
				Text(verbatim: "번들 ID마다 서명할 인증서를 정해 둘 수 있습니다.\n서명 화면에서 켜거나 + 버튼으로 추가하세요.")
					.font(.footnote)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.padding()
			}
		}
		.toolbar {
			NBToolbarButton(
				systemImage: "plus",
				style: .icon,
				placement: .topBarTrailing,
				isDisabled: _certificates.isEmpty
			) {
				_newIdentifier = ""
				_isAddingPresenting = true
			}
		}
		.alert(Text(verbatim: "번들 ID"), isPresented: $_isAddingPresenting) {
			TextField(text: $_newIdentifier) { Text(verbatim: "com.example.app") }
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
			Button(.localized("Cancel"), role: .cancel) {}
			Button(.localized("Save")) {
				guard !_trimmedIdentifier.isEmpty, let uuid = _certificates.first?.uuid else { return }
				_optionsManager.options.certificates[_trimmedIdentifier] = uuid
			}
		} message: {
			Text(verbatim: "추가한 뒤 목록에서 인증서를 고르세요.")
		}
		.onAppear {
			_certificates = Storage.shared.getAllCertificates()
		}
	}
	
	private func _name(of cert: CertificatePair) -> String {
		cert.nickname ?? Storage.shared.getProvisionFileDecoded(for: cert)?.Name ?? .localized("Unknown")
	}
}
