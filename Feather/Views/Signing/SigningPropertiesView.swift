//
//  SigningAppPropertiesView.swift
//  Feather
//
//  Created by samara on 17.04.2025.
//

import SwiftUI
import NimbleViews

// MARK: - View
struct SigningPropertiesView: View {
	@Environment(\.dismiss) var dismiss
	
	@State private var text: String = ""
	
	@State private var _isAlwaysApplied = false
	
	/// What to look up when this value should be used every time, and where that rule is kept.
	var ruleKey: String?
	var rules: WritableKeyPath<Options, [String: String]>?
	
	private var _trimmed: String {
		text.trimmingCharacters(in: .whitespacesAndNewlines)
	}
	
	private var _savedRule: String? {
		guard let ruleKey, let rules else { return nil }
		return OptionsManager.shared.options[keyPath: rules][ruleKey]
	}
	
	var saveButtonDisabled: Bool {
		_trimmed.isEmpty || (_trimmed == initialValue && _isAlwaysApplied == (_savedRule != nil))
	}
	
	var title: String
	var initialValue: String 
	@Binding var bindingValue: String?
	
	// MARK: Body
	var body: some View {
		NBList(title) {
			TextField(initialValue, text: $text)
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
			
			if let ruleKey, rules != nil {
				Section {
					Toggle(isOn: $_isAlwaysApplied) {
						Text(verbatim: "이 앱에 항상 적용")
					}
				} footer: {
					Text(verbatim: "켜고 저장하면 다음부터 \(ruleKey) 앱을 서명할 때 이 값으로 자동으로 바뀝니다. 저장한 규칙은 설정 → 서명 옵션에서 볼 수 있습니다.")
				}
			}
		}
		.toolbar {
			NBToolbarButton(
				.localized("Save"),
				style: .text,
				placement: .topBarTrailing,
				isDisabled: saveButtonDisabled
			) {
				if !saveButtonDisabled {
					bindingValue = _trimmed
					if let ruleKey, let rules {
						let rule = _isAlwaysApplied && _trimmed != ruleKey ? _trimmed : nil
						OptionsManager.shared.options[keyPath: rules][ruleKey] = rule
					}
					dismiss()
				}
			}
		}
		.onAppear {
			text = initialValue
			_isAlwaysApplied = _savedRule != nil
		}
	}
}
