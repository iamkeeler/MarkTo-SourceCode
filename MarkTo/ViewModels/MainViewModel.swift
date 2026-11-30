import Foundation
import AppKit
import Combine

private struct ConversionOutcome: @unchecked Sendable {
    let result: Result<NSAttributedString, MarkdownConversionError>
    let processingTime: TimeInterval
}

struct EditorStatus: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case success
        case information
        case failure
    }

    let message: String
    let kind: Kind
}

@MainActor
final class MainViewModel: ObservableObject {
    @Published var markdownText: String = "" {
        didSet {
            if markdownText != oldValue {
                clearStatus()
            }
        }
    }
    @Published var isConverting: Bool = false
    @Published private(set) var status: EditorStatus?

    private let formattingSnapshot: @MainActor () -> FormattingSnapshot
    private let pasteboard: @MainActor () -> NSPasteboard
    private var conversionTask: Task<Void, Never>?
    private var statusClearTask: Task<Void, Never>?

    init(
        formattingSnapshot: @escaping @MainActor () -> FormattingSnapshot = { FormattingPreferences.shared.snapshot() },
        pasteboard: @escaping @MainActor () -> NSPasteboard = { .general }
    ) {
        self.formattingSnapshot = formattingSnapshot
        self.pasteboard = pasteboard
    }

    // MARK: - Public Methods

    func convertToRTF() {
        convertToRTF(expectedClipboardChangeCount: nil)
    }

    func convertPastedMarkdown(clipboardChangeCount: Int) {
        convertToRTF(expectedClipboardChangeCount: clipboardChangeCount)
    }

    private func convertToRTF(expectedClipboardChangeCount: Int?) {
        guard !markdownText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            if expectedClipboardChangeCount == nil {
                showStatus(EditorStatus(message: "Please enter some markdown text", kind: .failure))
            }
            return
        }

        isConverting = true
        clearStatus()

        let textToConvert = markdownText
        let converter = MarkdownConverter(formatting: formattingSnapshot())

        conversionTask?.cancel()
        conversionTask = Task { [weak self] in
            guard !Task.isCancelled else { return }
            let outcome = await Task.detached(priority: .userInitiated) {
                let startTime = CFAbsoluteTimeGetCurrent()
                let result = converter.convertToRTF(textToConvert)
                return ConversionOutcome(
                    result: result,
                    processingTime: CFAbsoluteTimeGetCurrent() - startTime
                )
            }.value

            guard !Task.isCancelled else { return }
            self?.isConverting = false
            self?.handleConversionResult(
                outcome.result,
                processingTime: outcome.processingTime,
                expectedClipboardChangeCount: expectedClipboardChangeCount
            )
        }
    }

    func clearText() {
        markdownText = ""
        clearStatus()
    }

    // MARK: - Private Methods

    private func handleConversionResult(
        _ result: Result<NSAttributedString, MarkdownConversionError>,
        processingTime: TimeInterval,
        expectedClipboardChangeCount: Int?
    ) {
        switch result {
        case .success(let attributedString):
            copyToClipboard(attributedString, processingTime: processingTime,
                            expectedChangeCount: expectedClipboardChangeCount)
        case .failure(let error):
            showStatus(EditorStatus(message: "Error: \(error.localizedDescription)", kind: .failure))
        }
    }

    private func copyToClipboard(
        _ attributedString: NSAttributedString,
        processingTime: TimeInterval,
        expectedChangeCount: Int?
    ) {
        let failure = EditorStatus(message: "Could not write RTF to the clipboard", kind: .failure)
        guard let rtfData = try? attributedString.serializedRTF() else {
            showStatus(failure)
            return
        }

        let pasteboard = pasteboard()
        if let expectedChangeCount, pasteboard.changeCount != expectedChangeCount {
            showStatus(EditorStatus(message: "Clipboard changed. Use Convert to RTF to copy this draft.", kind: .information))
            return
        }

        pasteboard.clearContents()
        let wroteRTF = pasteboard.setData(rtfData, forType: .rtf)
        let wrotePlainText = pasteboard.setString(attributedString.string, forType: .string)
        guard wroteRTF && wrotePlainText else {
            showStatus(failure)
            return
        }
        let timeText = String(format: "%.0f", processingTime * 1000)
        showStatus(EditorStatus(message: "RTF copied to clipboard! (\(timeText)ms)", kind: .success))
    }

    func showStatus(_ status: EditorStatus) {
        self.status = status

        statusClearTask?.cancel()
        statusClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.clearStatus()
        }
    }

    private func clearStatus() {
        if status != nil {
            status = nil
        }
        statusClearTask?.cancel()
        statusClearTask = nil
    }

    deinit {
        conversionTask?.cancel()
        statusClearTask?.cancel()
    }
}
