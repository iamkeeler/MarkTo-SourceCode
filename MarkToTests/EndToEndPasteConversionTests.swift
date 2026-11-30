import XCTest
import AppKit
import Combine
import SwiftUI
@testable import MarkTo

@MainActor
final class EndToEndPasteConversionTests: XCTestCase {

    private let sampleMarkdown = """
    # Project Plan

    ## Overview
    This is an **important** document detailing the *MarkTo* release.
    We need to ensure ~~obsolete~~ features are removed and `newFeature()` is implemented.

    ### Action Items
    - [x] Review code quality
    - [ ] Add comprehensive tests
      - Nested item with **bold** text
      - Nested item with `code` span

    1. First step
    2. Second step

    > **Note:** Always verify formatting in Rich Text editors.

    ### Architecture Table
    | Component | Status | Priority | Link |
    | :--- | :--- | :--- | :--- |
    | **Converter** | *Complete* | `P0` | [Docs](https://attach.design) |
    | **UI Settings** | *Verified* | `P1` | [Settings](https://attach.design/settings) |

    ```swift
    struct MarkToRelease {
        let version = "1.0.3"
        let isReady = true
    }
    ```

    Visit [Attach Design](https://attach.design) for more details.
    """

    func testEditorConversionWritesRichAndPlainTextToPasteboard() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        XCTAssertTrue(pasteboard.setString("Previous clipboard contents", forType: .string))

        var pasteboardRequests = 0
        let viewModel = MainViewModel(formattingSnapshot: { .defaults }) {
            pasteboardRequests += 1
            return pasteboard
        }

        XCTAssertTrue(viewModel.markdownText.isEmpty)
        viewModel.markdownText = sampleMarkdown
        XCTAssertEqual(pasteboardRequests, 0)
        XCTAssertEqual(pasteboard.string(forType: .string), "Previous clipboard contents")

        let completed = XCTestExpectation(description: "Editor reported the conversion result")
        let observation = viewModel.$status.compactMap { $0 }.prefix(1).sink { _ in
            completed.fulfill()
        }
        defer { observation.cancel() }

        viewModel.convertToRTF()
        let result = await XCTWaiter.fulfillment(of: [completed], timeout: 5)
        XCTAssertEqual(result, .completed)
        XCTAssertEqual(viewModel.status?.kind, .success)
        XCTAssertFalse(viewModel.isConverting)
        XCTAssertEqual(viewModel.markdownText, sampleMarkdown)
        XCTAssertEqual(pasteboardRequests, 1)

        let items = try XCTUnwrap(pasteboard.pasteboardItems)
        XCTAssertEqual(items.count, 1)
        let item = try XCTUnwrap(items.first)
        let rtfData = try XCTUnwrap(item.data(forType: .rtf))
        let pastedAttributedString = try NSAttributedString(
            data: rtfData,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        )
        let pastedString = pastedAttributedString.string
        XCTAssertEqual(item.string(forType: .string), pastedString)

        // Verify the content a rich-text app receives.
        XCTAssertTrue(pastedString.contains("Project Plan"), "Header 1 text present")
        XCTAssertTrue(pastedString.contains("Overview"), "Header 2 text present")
        XCTAssertTrue(pastedString.contains("Action Items"), "Header 3 text present")
        XCTAssertTrue(pastedString.contains("important"), "Bold word present")
        XCTAssertTrue(pastedString.contains("MarkTo"), "Italic word present")
        XCTAssertTrue(pastedString.contains("newFeature()"), "Inline code present")
        XCTAssertTrue(pastedString.contains("Review code quality"), "List items present")
        XCTAssertTrue(pastedString.contains("Component"), "Table headers present")
        XCTAssertTrue(pastedString.contains("Converter"), "Table rows present")
        XCTAssertTrue(pastedString.contains("struct MarkToRelease"), "Code block content present")

        // Verify that RTF preserves formatting across the pasteboard round trip.
        var hasBoldTrait = false
        var hasItalicTrait = false
        var hasLinkAttribute = false
        var hasCustomFontSize = false

        let fullRange = NSRange(location: 0, length: pastedAttributedString.length)
        pastedAttributedString.enumerateAttributes(in: fullRange, options: []) { attrs, _, _ in
            if let font = attrs[.font] as? NSFont {
                if font.fontDescriptor.symbolicTraits.contains(.bold) {
                    hasBoldTrait = true
                }
                if font.fontDescriptor.symbolicTraits.contains(.italic) {
                    hasItalicTrait = true
                }
                if font.pointSize >= 18 {
                    hasCustomFontSize = true
                }
            }
            if attrs[.link] != nil {
                hasLinkAttribute = true
            }
        }

        XCTAssertTrue(hasBoldTrait, "Pasted RTF must contain bold styling traits")
        XCTAssertTrue(hasItalicTrait, "Pasted RTF must contain italic styling traits")
        XCTAssertTrue(hasCustomFontSize, "Pasted RTF must contain larger font sizes for headings")
        XCTAssertTrue(hasLinkAttribute, "Pasted RTF must contain clickable hyperlinks")
    }

    func testEmptyEditorFillsItsViewport() throws {
        let frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        let host = NSHostingView(rootView: MarkdownEditor(
            text: .constant(""), fontSize: 14, onPaste: nil, onFileHover: { _ in }, onFileDrop: { _ in }
        ))
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        func findEditor(in view: NSView) -> MarkdownTextView? {
            if let editor = view as? MarkdownTextView { return editor }
            return view.subviews.lazy.compactMap { findEditor(in: $0) }.first
        }
        let editor = try XCTUnwrap(findEditor(in: host))
        let scrollView = try XCTUnwrap(editor.enclosingScrollView)
        XCTAssertGreaterThan(scrollView.contentSize.height, 0)
        XCTAssertGreaterThanOrEqual(editor.frame.height, scrollView.contentSize.height)
        XCTAssertGreaterThanOrEqual(editor.frame.width, scrollView.contentSize.width)
    }

    func testNativePasteConvertsTheResultingDraft() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        XCTAssertTrue(pasteboard.setString("**new text**", forType: .string))
        let viewModel = MainViewModel(formattingSnapshot: { .defaults }) { pasteboard }
        viewModel.markdownText = "Introduction\n\nreplace me"

        let textView = MarkdownTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 200))
        textView.isRichText = false
        textView.string = viewModel.markdownText
        textView.setSelectedRange((textView.string as NSString).range(of: "replace me"))
        let coordinator = MarkdownEditor.Coordinator(text: Binding(
            get: { viewModel.markdownText },
            set: { viewModel.markdownText = $0 }
        ))
        textView.delegate = coordinator
        defer { textView.delegate = nil }

        textView.onPaste = viewModel.convertPastedMarkdown
        let converted = XCTestExpectation(description: "Automatic clipboard conversion finished")
        let observation = viewModel.$status.compactMap { $0 }.prefix(1).sink { _ in converted.fulfill() }
        defer { observation.cancel() }

        textView.performPaste(observing: pasteboard) {
            XCTAssertTrue(textView.readSelection(from: pasteboard))
        }

        let result = await XCTWaiter.fulfillment(of: [converted], timeout: 5)
        XCTAssertEqual(result, .completed)
        XCTAssertEqual(viewModel.status?.kind, .success)
        XCTAssertEqual(viewModel.markdownText, "Introduction\n\n**new text**")
        let rtf = try XCTUnwrap(pasteboard.data(forType: .rtf))
        let decoded = try NSAttributedString(
            data: rtf, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil
        )
        XCTAssertEqual(pasteboard.string(forType: .string), decoded.string)
        XCTAssertTrue(decoded.string.contains("Introduction"))
        XCTAssertTrue(decoded.string.contains("new text"))
        XCTAssertFalse(decoded.string.contains("replace me"))

    }

    func testConversionOnPastePreservesANewerClipboardItem() async {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        XCTAssertTrue(pasteboard.setString("# Paste this", forType: .string))
        let viewModel = MainViewModel(formattingSnapshot: { .defaults }) { pasteboard }
        viewModel.markdownText = "# Paste this"

        let completed = XCTestExpectation(description: "Automatic clipboard conversion finished")
        let observation = viewModel.$status.compactMap { $0 }.prefix(1).sink { _ in completed.fulfill() }
        defer { observation.cancel() }

        viewModel.convertPastedMarkdown(clipboardChangeCount: pasteboard.changeCount)
        pasteboard.clearContents()
        XCTAssertTrue(pasteboard.setString("Copied elsewhere during conversion", forType: .string))

        let result = await XCTWaiter.fulfillment(of: [completed], timeout: 5)
        XCTAssertEqual(result, .completed)
        XCTAssertEqual(viewModel.status?.kind, .information)
        XCTAssertEqual(pasteboard.string(forType: .string), "Copied elsewhere during conversion")
        XCTAssertNil(pasteboard.data(forType: .rtf))
    }

    func testMarkdownFileConversionCreatesSiblingRTFWithoutOverwritingExistingExport() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MarkToFileConversion-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let sourceURL = directory.appendingPathComponent("Release Notes.md")
        let existingOutputURL = directory.appendingPathComponent("Release Notes.rtf")
        try "# Release Notes\n\n**Ready** for launch.".write(to: sourceURL, atomically: true, encoding: .utf8)
        try Data("existing export".utf8).write(to: existingOutputURL)

        let result = MarkdownFileConverter().convertFile(at: sourceURL)

        guard case .success(let conversion) = result else {
            XCTFail("Markdown file conversion should succeed")
            return
        }

        XCTAssertEqual(conversion.outputURL.lastPathComponent, "Release Notes 2.rtf")
        XCTAssertEqual(conversion.sourceURL, sourceURL)
        XCTAssertEqual(try Data(contentsOf: existingOutputURL), Data("existing export".utf8))

        let exportedDocument = try NSAttributedString(
            url: conversion.outputURL,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        )
        XCTAssertTrue(exportedDocument.string.contains("Release Notes"))
        XCTAssertTrue(exportedDocument.string.contains("Ready"))
    }

    func testMarkdownFileExportPromptsForWritableDestination() async throws {
        try await withReadOnlyMarkdownFile { sourceURL, destination in
            let coordinator = MarkdownFileExportCoordinator { document, existingDestination in
                XCTAssertEqual(document.sourceURL, sourceURL)
                XCTAssertNil(existingDestination)
                XCTAssertEqual(document.suggestedDestination.lastPathComponent, "Read Only.rtf")
                return destination
            }
            let completed = XCTestExpectation(description: "Exported to the chosen destination")

            coordinator.exportFiles(at: [sourceURL]) { status in
                XCTAssertEqual(status, EditorStatus(message: "Created Export.rtf", kind: .success))
                completed.fulfill()
                return true
            }

            let result = await XCTWaiter.fulfillment(of: [completed], timeout: 5)
            XCTAssertEqual(result, .completed)
            XCTAssertFalse(FileManager.default.fileExists(atPath: sourceURL.deletingPathExtension().appendingPathExtension("rtf").path))
            let exportedDocument = try NSAttributedString(
                url: destination,
                options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil
            )
            XCTAssertTrue(exportedDocument.string.contains("Read Only"))
        }
    }

    func testMarkdownFileExportCanCancelDestinationSelection() async throws {
        try await withReadOnlyMarkdownFile { sourceURL, destination in
            let coordinator = MarkdownFileExportCoordinator { document, existingDestination in
                XCTAssertEqual(document.sourceURL, sourceURL)
                XCTAssertNil(existingDestination)
                return nil
            }
            let completed = XCTestExpectation(description: "Canceled export was reported")

            coordinator.exportFiles(at: [sourceURL]) { status in
                XCTAssertEqual(status, EditorStatus(message: "Export canceled", kind: .information))
                completed.fulfill()
                return true
            }

            let result = await XCTWaiter.fulfillment(of: [completed], timeout: 5)
            XCTAssertEqual(result, .completed)
            XCTAssertFalse(FileManager.default.fileExists(atPath: sourceURL.deletingPathExtension().appendingPathExtension("rtf").path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
        }
    }

    func testUnreadableFileDropReportsFailure() async {
        let coordinator = MarkdownFileExportCoordinator()
        let completed = XCTestExpectation(description: "Unreadable drop was reported")

        coordinator.reportUnreadableDrop { status in
            XCTAssertEqual(status, EditorStatus(message: "Could not read the dropped file", kind: .failure))
            completed.fulfill()
            return true
        }

        let result = await XCTWaiter.fulfillment(of: [completed], timeout: 5)
        XCTAssertEqual(result, .completed)
    }

    func testMarkdownFileExportRetriesAnExistingChosenDestination() async throws {
        try await withReadOnlyMarkdownFile { sourceURL, destination in
            let originalContents = Data("existing export".utf8)
            try originalContents.write(to: destination)
            let alternateDestination = destination.deletingLastPathComponent().appendingPathComponent("Export 2.rtf")
            let coordinator = MarkdownFileExportCoordinator { _, existingDestination in
                if let existingDestination {
                    XCTAssertEqual(existingDestination, destination)
                    return alternateDestination
                }
                return destination
            }
            let completed = XCTestExpectation(description: "Exported after choosing a different name")

            coordinator.exportFiles(at: [sourceURL]) { status in
                XCTAssertEqual(status, EditorStatus(message: "Created Export 2.rtf", kind: .success))
                completed.fulfill()
                return true
            }

            let result = await XCTWaiter.fulfillment(of: [completed], timeout: 5)
            XCTAssertEqual(result, .completed)
            XCTAssertEqual(try Data(contentsOf: destination), originalContents)
            XCTAssertTrue(FileManager.default.fileExists(atPath: alternateDestination.path))
        }
    }

    private func withReadOnlyMarkdownFile(
        _ work: (URL, URL) async throws -> Void
    ) async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("MarkToFileExport-\(UUID().uuidString)", isDirectory: true)
        let readOnlyDirectory = directory.appendingPathComponent("Source", isDirectory: true)
        try FileManager.default.createDirectory(at: readOnlyDirectory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: readOnlyDirectory.path)
            try? FileManager.default.removeItem(at: directory)
        }

        let sourceURL = readOnlyDirectory.appendingPathComponent("Read Only.markdown")
        let destination = directory.appendingPathComponent("Export.rtf")
        try "# Read Only".write(to: sourceURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: readOnlyDirectory.path)
        try await work(sourceURL, destination)
    }

    func testMarkdownFileConversionRejectsUnsupportedFiles() {
        let result = MarkdownFileConverter().convertFile(at: URL(fileURLWithPath: "/tmp/NotMarkdown.txt"))

        guard case .failure(.unsupportedFile) = result else {
            XCTFail("Only registered Markdown file extensions should be converted")
            return
        }
    }
}
