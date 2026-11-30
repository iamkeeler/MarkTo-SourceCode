import Foundation
import AppKit
import SwiftUI

private struct ConversionOutcome: @unchecked Sendable {
    let result: Result<NSAttributedString, MarkdownConversionError>
    let processingTime: TimeInterval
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
    @Published var statusMessage: String = ""
    @Published var isSuccess: Bool = false

    private var conversionTask: Task<Void, Never>?
    private var statusClearTask: Task<Void, Never>?

    // MARK: - Public Methods

    func convertToRTF() {
        guard !markdownText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showStatus("Please enter some markdown text", isSuccess: false)
            return
        }

        isConverting = true
        clearStatus()

        let textToConvert = markdownText
        let converter = MarkdownConverter(
            formatting: FormattingPreferences.shared.snapshot()
        )

        conversionTask?.cancel()
        conversionTask = Task { [weak self] in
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
                processingTime: outcome.processingTime
            )
        }
    }

    func clearText() {
        markdownText = ""
        clearStatus()
    }

    // MARK: - Private Methods

    private func handleConversionResult(_ result: Result<NSAttributedString, MarkdownConversionError>, processingTime: TimeInterval) {
        switch result {
        case .success(let attributedString):
            guard copyToClipboard(attributedString) else {
                showStatus("Could not write RTF to the clipboard", isSuccess: false)
                return
            }
            let timeText = String(format: "%.0f", processingTime * 1000)
            showStatus("RTF copied to clipboard! (\(timeText)ms)", isSuccess: true)
        case .failure(let error):
            showStatus("Error: \(error.localizedDescription)", isSuccess: false)
        }
    }

    @discardableResult
    private func copyToClipboard(_ attributedString: NSAttributedString) -> Bool {
        let pasteboard = NSPasteboard.general
        guard let rtfData = try? attributedString.serializedRTF() else {
            return false
        }

        pasteboard.clearContents()
        let wroteRTF = pasteboard.setData(rtfData, forType: .rtf)
        let wrotePlainText = pasteboard.setString(attributedString.string, forType: .string)
        return wroteRTF && wrotePlainText
    }

    func showStatus(_ message: String, isSuccess: Bool) {
        withAnimation(.easeInOut(duration: 0.3)) {
            self.statusMessage = message
            self.isSuccess = isSuccess
        }

        // Clear status after delay
        statusClearTask?.cancel()
        statusClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.clearStatus()
        }
    }

    private func clearStatus() {
        withAnimation(.easeInOut(duration: 0.3)) {
            statusMessage = ""
        }
        statusClearTask?.cancel()
        statusClearTask = nil
    }

    deinit {
        conversionTask?.cancel()
        statusClearTask?.cancel()
    }
}
