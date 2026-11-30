import AppKit
import SwiftUI

@MainActor
struct MarkdownEditor: NSViewRepresentable {
    @Binding var text: String
    let fontSize: CGFloat
    let onPaste: (@MainActor (Int) -> Void)?
    let onFileHover: @MainActor (Bool) -> Void
    let onFileDrop: @MainActor (URL?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true

        let textView = MarkdownTextView()
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.textColor = .textColor
        textView.insertionPointColor = .textColor
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.setAccessibilityLabel("Markdown input text editor")
        textView.registerForDraggedTypes(textView.registeredDraggedTypes + [.fileURL])
        scrollView.documentView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? MarkdownTextView else { return }
        context.coordinator.text = $text
        textView.onPaste = onPaste
        textView.onFileHover = onFileHover
        textView.onFileDrop = onFileDrop

        if textView.string != text {
            textView.string = text
        }
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        if textView.font != font {
            textView.font = font
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
        }
    }
}

@MainActor
final class MarkdownTextView: NSTextView {
    var onPaste: (@MainActor (Int) -> Void)?
    var onFileHover: (@MainActor (Bool) -> Void)?
    var onFileDrop: (@MainActor (URL?) -> Void)?

    private var isPasting = false
    private var didEditDuringPaste = false

    override func paste(_ sender: Any?) {
        performPaste(observing: .general) { super.paste(sender) }
    }

    override func pasteAsPlainText(_ sender: Any?) {
        performPaste(observing: .general) { super.pasteAsPlainText(sender) }
    }

    override func pasteAsRichText(_ sender: Any?) {
        performPaste(observing: .general) { super.pasteAsRichText(sender) }
    }

    func performPaste(observing pasteboard: @autoclosure () -> NSPasteboard, action: () -> Void) {
        guard let onPaste, !isPasting else {
            action()
            return
        }
        let changeCount = pasteboard().changeCount
        isPasting = true
        didEditDuringPaste = false
        action()
        isPasting = false

        if didEditDuringPaste {
            onPaste(changeCount)
        }
    }

    override func didChangeText() {
        if isPasting {
            didEditDuringPaste = true
        }
        super.didChangeText()
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard isFileDrag(sender) else { return super.draggingEntered(sender) }
        onFileHover?(true)
        return .copy
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        isFileDrag(sender) ? .copy : super.draggingUpdated(sender)
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        onFileHover?(false)
        super.draggingExited(sender)
    }

    override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        isFileDrag(sender) || super.prepareForDragOperation(sender)
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard isFileDrag(sender) else { return super.performDragOperation(sender) }
        onFileHover?(false)
        let url = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        )?.first as? URL
        onFileDrop?(url)
        return true
    }

    private func isFileDrag(_ sender: any NSDraggingInfo) -> Bool {
        sender.draggingPasteboard.availableType(from: [.fileURL]) != nil
    }
}
