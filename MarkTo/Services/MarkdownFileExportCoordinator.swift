import AppKit
import UniformTypeIdentifiers

@MainActor
final class MarkdownFileExportCoordinator {
    static let shared = MarkdownFileExportCoordinator()

    typealias InlineStatus = @MainActor @Sendable (_ message: String, _ isSuccess: Bool) -> Bool
    typealias DestinationPicker = @MainActor (PreparedMarkdownFileExport, URL?) async -> URL?

    private enum Outcome {
        case saved(URL)
        case canceled
        case failed(String)

        init(_ result: Result<MarkdownFileConversionResult, MarkdownFileConversionError>) {
            switch result {
            case .success(let conversion): self = .saved(conversion.outputURL)
            case .failure(let error): self = .failed(error.localizedDescription)
            }
        }

        var isSuccess: Bool {
            if case .saved = self { return true }
            return false
        }

        var isCanceled: Bool {
            if case .canceled = self { return true }
            return false
        }

        var message: String {
            switch self {
            case .saved(let url): return "Created \(url.lastPathComponent)"
            case .canceled: return "Export canceled"
            case .failed(let message): return message
            }
        }

        var detail: String {
            if case .saved(let url) = self { return url.path }
            return message
        }
    }

    private let selectDestination: DestinationPicker
    private var exportTask: Task<Void, Never>?

    init(selectDestination: DestinationPicker? = nil) {
        self.selectDestination = selectDestination ?? Self.askForDestination
    }

    func exportFiles(at urls: [URL], showInline: InlineStatus? = nil) {
        guard !urls.isEmpty else { return }
        enqueue {
            let results = await self.convert(urls)
            self.present(results, showInline: showInline)
        }
    }

    func reportUnreadableDrop(showInline: @escaping InlineStatus) {
        enqueue {
            self.present([(nil, .failed("Could not read the dropped file"))], showInline: showInline)
        }
    }

    func chooseMarkdownFiles() {
        enqueue {
            let panel = NSOpenPanel()
            panel.title = "Convert Markdown Files"
            panel.prompt = "Convert"
            panel.allowedContentTypes = [
                UTType(filenameExtension: "md"),
                UTType(filenameExtension: "markdown")
            ].compactMap { $0 }
            panel.allowsMultipleSelection = true
            panel.canChooseDirectories = false

            NSApp.activate(ignoringOtherApps: true)
            guard await panel.begin() == .OK, !panel.urls.isEmpty else { return }
            let results = await self.convert(panel.urls)
            self.present(results, showInline: nil)
        }
    }

    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        let previous = exportTask
        exportTask = Task {
            await previous?.value
            await work()
        }
    }

    private func convert(_ urls: [URL]) async -> [(source: URL?, outcome: Outcome)] {
        let converter = MarkdownFileConverter(
            formatting: FormattingPreferences.shared.snapshot()
        )

        var results: [(source: URL?, outcome: Outcome)] = []
        for url in urls {
            let preparation = await Task.detached(priority: .userInitiated) {
                converter.prepareFile(at: url)
            }.value

            let outcome: Outcome
            switch preparation {
            case .success(let document):
                outcome = await export(document)
            case .failure(let error):
                outcome = .failed(error.localizedDescription)
            }
            results.append((url, outcome))
        }
        return results
    }

    private func export(_ document: PreparedMarkdownFileExport) async -> Outcome {
        let siblingResult = await Task.detached(priority: .userInitiated) {
            document.writeBesideSource()
        }.value

        guard case .failure(let error) = siblingResult, error.requiresDestination else {
            return Outcome(siblingResult)
        }

        var existingDestination: URL?
        while let destination = await selectDestination(document, existingDestination) {
            let result = await Task.detached(priority: .userInitiated) {
                document.write(to: destination)
            }.value

            guard case .failure(.destinationExists(let url)) = result else {
                return Outcome(result)
            }
            existingDestination = url
        }

        return .canceled
    }

    private static func askForDestination(
        for document: PreparedMarkdownFileExport,
        existingDestination: URL?
    ) async -> URL? {
        let panel = NSSavePanel()
        panel.title = "Save RTF Export"
        if let existingDestination {
            panel.message = "\(existingDestination.lastPathComponent) already exists. Choose a different name."
        } else {
            panel.message = "Choose where to save the RTF for \(document.sourceURL.lastPathComponent)."
        }
        let proposedDestination = existingDestination ?? document.suggestedDestination
        panel.allowedContentTypes = [.rtf]
        panel.directoryURL = proposedDestination.deletingLastPathComponent()
        panel.nameFieldStringValue = proposedDestination.lastPathComponent

        NSApp.activate(ignoringOtherApps: true)
        return await panel.begin() == .OK ? panel.url : nil
    }

    private func present(_ results: [(source: URL?, outcome: Outcome)], showInline: InlineStatus?) {
        if results.count == 1, let outcome = results.first?.outcome,
           showInline?(outcome.message, outcome.isSuccess) == true {
            return
        }

        let alert = NSAlert()
        if results.count == 1, let result = results.first {
            alert.alertStyle = result.outcome.isSuccess || result.outcome.isCanceled ? .informational : .warning
            alert.messageText = result.outcome.message
            alert.informativeText = result.outcome.isSuccess ? result.outcome.detail : result.source?.lastPathComponent ?? ""
        } else {
            var saved = 0
            var canceled = 0
            var failed = 0
            for result in results {
                switch result.outcome {
                case .saved: saved += 1
                case .canceled: canceled += 1
                case .failed: failed += 1
                }
            }
            alert.alertStyle = failed == 0 ? .informational : .warning
            alert.messageText = "Markdown File Export"
            alert.informativeText = "\(saved) saved, \(canceled) canceled, \(failed) failed."

            let scrollView = NSTextView.scrollableTextView()
            scrollView.frame = NSRect(x: 0, y: 0, width: 420, height: 200)
            if let textView = scrollView.documentView as? NSTextView {
                textView.isEditable = false
                textView.setAccessibilityLabel("Export results")
                textView.string = results.map { "\($0.source?.lastPathComponent ?? "")\n\($0.outcome.detail)" }
                    .joined(separator: "\n\n")
            }
            alert.accessoryView = scrollView
        }
        alert.addButton(withTitle: "OK")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
