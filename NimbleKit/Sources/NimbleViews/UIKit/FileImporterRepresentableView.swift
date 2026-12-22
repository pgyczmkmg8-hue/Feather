//
//  UIKitFileImporter.swift
//  Feather
//
//  Created by samara on 23.04.2025.
//

import SwiftUI
import UniformTypeIdentifiers

extension View {
	public func filePicker(
		isPresented: Binding<Bool>,
		allowedContentTypes: [UTType],
		allowsMultipleSelection: Bool = false,
		initialDirectory: URL? = nil,
		onDocumentsPicked: @escaping ([URL]) -> Void
	) -> some View {
		#if targetEnvironment(macCatalyst)
		fileImporter(
			isPresented: isPresented,
			allowedContentTypes: allowedContentTypes,
			allowsMultipleSelection: allowsMultipleSelection
		) { result in
			onDocumentsPicked((try? result.get()) ?? [])
		}
		#else
		sheet(isPresented: isPresented) {
			FileImporterRepresentableView(
				allowedContentTypes: allowedContentTypes,
				allowsMultipleSelection: allowsMultipleSelection,
				initialDirectory: initialDirectory,
				onDocumentsPicked: onDocumentsPicked
			)
			.ignoresSafeArea()
		}
		#endif
	}
}

public struct FileImporterRepresentableView: UIViewControllerRepresentable {
	public var allowedContentTypes: [UTType]
	public var allowsMultipleSelection: Bool = false
	public var asCopy: Bool = true
	public var initialDirectory: URL?
	public var onDocumentsPicked: ([URL]) -> Void
	
	public init(
		allowedContentTypes: [UTType],
		allowsMultipleSelection: Bool = false,
		asCopy: Bool = true,
		initialDirectory: URL? = nil,
		onDocumentsPicked: @escaping ([URL]) -> Void
	) {
		self.allowedContentTypes = allowedContentTypes
		self.allowsMultipleSelection = allowsMultipleSelection
		self.asCopy = asCopy
		self.initialDirectory = initialDirectory
		self.onDocumentsPicked = onDocumentsPicked
	}
	
	public func makeCoordinator() -> Coordinator {
		Coordinator(onDocumentsPicked: onDocumentsPicked)
	}
	
	public func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
		let picker = UIDocumentPickerViewController(forOpeningContentTypes: allowedContentTypes, asCopy: asCopy)
		picker.delegate = context.coordinator
		picker.allowsMultipleSelection = allowsMultipleSelection
		picker.directoryURL = initialDirectory
		return picker
	}
	
	public func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
	
	public class Coordinator: NSObject, UIDocumentPickerDelegate {
		var onDocumentsPicked: ([URL]) -> Void
		
		init(onDocumentsPicked: @escaping ([URL]) -> Void) {
			self.onDocumentsPicked = onDocumentsPicked
		}
		
		public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
			onDocumentsPicked(urls)
		}
		
		public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
			onDocumentsPicked([])
		}
	}
}
