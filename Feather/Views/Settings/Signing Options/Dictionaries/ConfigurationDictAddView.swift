//
//  ConfigurationDictAddView.swift
//  Feather
//
//  Created by samara on 20.04.2025.
//

import SwiftUI
import NimbleViews

// MARK: - View
struct ConfigurationDictAddView: View {
	@Environment(\.dismiss) var dismiss
	
	@State private var _newKey = ""
	@State private var _newValue = ""
	@State private var _showOverrideAlert = false
	
	var saveButtonDisabled: Bool {
		_trim(_newKey).isEmpty || _trim(_newValue).isEmpty
	}
	
	@Binding var dataDict: [String: String]
	
	// pasted values often end in a space, which would never match
	private func _trim(_ value: String) -> String {
		value.trimmingCharacters(in: .whitespacesAndNewlines)
	}
	
	// MARK: Body
	var body: some View {
		NBList(.localized("New")) {
			Section {
				TextField(text: $_newKey) { Text(verbatim: "원래 값") }
				TextField(text: $_newValue) { Text(verbatim: "바꿀 값") }
			}
			.textInputAutocapitalization(.never)
			.autocorrectionDisabled()
		}
		.toolbar {
			NBToolbarButton(
				.localized("Save"),
				style: .text,
				placement: .confirmationAction,
				isDisabled: saveButtonDisabled
			) {
				dataDict[_trim(_newKey)] = _trim(_newValue)
				OptionsManager.shared.saveOptions()
				dismiss()
			}
		}
	}
}
