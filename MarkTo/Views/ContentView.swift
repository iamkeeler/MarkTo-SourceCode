import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct ContentView: View {
    @StateObject private var viewModel: MainViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var windowProbe = NSView()
    @AppStorage("fontSize") private var fontSize: Double = 14
    @AppStorage("showCharacterCount") private var showCharacterCount: Bool = true
    @AppStorage(AppPreferences.Keys.convertOnPaste) private var convertOnPaste = false
    var isMenuBar: Bool
    private let onOpenSettings: () -> Void
    var popoverArrowOffset: CGFloat

    @State private var isHoveringSettings = false
    @State private var isFileDropTargeted = false

    init(
        viewModel: MainViewModel? = nil,
        isMenuBar: Bool = false,
        onOpenSettings: @escaping () -> Void,
        popoverArrowOffset: CGFloat = 0
    ) {
        _viewModel = StateObject(wrappedValue: viewModel ?? MainViewModel())
        self.isMenuBar = isMenuBar
        self.onOpenSettings = onOpenSettings
        self.popoverArrowOffset = popoverArrowOffset
    }

    var body: some View {
        VStack(spacing: 20) {
            editorSection
            convertButton

            if let status = viewModel.status {
                statusBanner(status)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, isMenuBar ? 32 : 24)
        .padding(.bottom, viewModel.status == nil ? 24 : 32)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: viewModel.status)
        .navigationTitle("MarkTo")
        .background { containerBackground }
        .background {
            EditorWindowProbe(view: windowProbe)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .mask { containerMask }
        .onDrop(of: [UTType.fileURL], isTargeted: $isFileDropTargeted, perform: handleFileDrop(providers:))
        .overlay { fileDropOverlay }
    }

    private var editorSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Label("Markdown", systemImage: "text.alignleft")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.secondary)

                Spacer()

                if showCharacterCount {
                    Text("\(viewModel.markdownText.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.quaternary, in: Capsule())
                        .accessibilityLabel("\(viewModel.markdownText.count) characters")
                }

                settingsButton
            }

            markdownEditor

            Text("Drop a Markdown file here to export it as RTF")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }

    private var markdownEditor: some View {
        let pasteHandler: (@MainActor (Int) -> Void)? = convertOnPaste ? viewModel.convertPastedMarkdown : nil
        return MarkdownEditor(
            text: $viewModel.markdownText,
            fontSize: CGFloat(fontSize),
            onPaste: pasteHandler,
            onFileHover: { isFileDropTargeted = $0 },
            onFileDrop: { Self.exportDroppedFile($0, showInline: inlineExportStatus()) }
        )
        .frame(minHeight: 160)
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(.quaternary, lineWidth: 0.5)
        }
    }

    private var settingsButton: some View {
        Button(action: onOpenSettings) {
            Image(systemName: "gearshape")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 26)
                .background {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isHoveringSettings ? Color.primary.opacity(0.08) : .clear)
                }
        }
        .buttonStyle(.plain)
        .onHover { isHoveringSettings = $0 }
        .help("Settings (⌘,)")
        .accessibilityLabel("Settings")
        .accessibilityIdentifier("openSettingsButton")
    }

    private var convertButton: some View {
        Button {
            viewModel.convertToRTF()
        } label: {
            HStack(spacing: 8) {
                if viewModel.isConverting {
                    ProgressView()
                        .scaleEffect(0.8)
                        .progressViewStyle(.circular)
                        .tint(.white)
                } else {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 16, weight: .medium))
                }

                Text(viewModel.isConverting ? "Converting..." : "Convert to RTF")
                    .font(.system(size: 15, weight: .medium))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background {
                RoundedRectangle(cornerRadius: 14)
                    .fill(convertButtonColor)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(.white.opacity(0.2), lineWidth: 0.5)
            }
        }
        .disabled(viewModel.markdownText.isEmpty || viewModel.isConverting)
        .buttonStyle(.plain)
        .scaleEffect(viewModel.isConverting && !reduceMotion ? 0.98 : 1)
        .animation(
            reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8),
            value: viewModel.isConverting
        )
        .accessibilityLabel(
            viewModel.isConverting
                ? "Converting markdown to RTF"
                : "Convert markdown to RTF and copy to clipboard"
        )
        .keyboardShortcut("r", modifiers: .command)
    }

    private var convertButtonColor: Color {
        viewModel.markdownText.isEmpty ? Color.secondary.opacity(0.35) : .accentColor
    }

    private func statusBanner(_ status: EditorStatus) -> some View {
        let appearance: (symbol: String, color: Color) = switch status.kind {
        case .success: ("checkmark.circle.fill", .green)
        case .information: ("info.circle.fill", .secondary)
        case .failure: ("exclamationmark.triangle.fill", .orange)
        }

        return HStack(spacing: 8) {
            Image(systemName: appearance.symbol)
                .foregroundStyle(appearance.color)
                .font(.system(size: 16, weight: .medium))

            Text(status.message)
                .font(.subheadline)
                .foregroundStyle(.primary)

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(appearance.color.opacity(0.3), lineWidth: 1)
        }
        .transition(reduceMotion ? .identity : .asymmetric(
            insertion: .scale(scale: 0.8).combined(with: .opacity),
            removal: .scale(scale: 0.9).combined(with: .opacity)
        ))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Status: \(status.message)")
    }

    @ViewBuilder
    private var fileDropOverlay: some View {
        if isFileDropTargeted {
            RoundedRectangle(cornerRadius: isMenuBar ? 16 : 20)
                .fill(.tint.opacity(0.14))
                .overlay {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.badge.arrow.up")
                            .font(.system(size: 28, weight: .medium))
                        Text("Convert Markdown File")
                            .font(.headline)
                    }
                    .foregroundStyle(.tint)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: isMenuBar ? 16 : 20)
                        .strokeBorder(.tint, style: StrokeStyle(lineWidth: 2, dash: [6]))
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func handleFileDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: {
            $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
        }) else {
            return false
        }

        let showInline = inlineExportStatus()
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, error in
            let url: URL?
            if error != nil {
                url = nil
            } else if let itemURL = item as? URL {
                url = itemURL
            } else if let data = item as? Data {
                url = URL(dataRepresentation: data, relativeTo: nil)
            } else {
                url = nil
            }

            Task { @MainActor in
                Self.exportDroppedFile(url, showInline: showInline)
            }
        }
        return true
    }

    private func inlineExportStatus() -> MarkdownFileExportCoordinator.InlineStatus {
        let window = windowProbe.window
        return { [weak viewModel, weak windowProbe, weak window] status in
            guard let viewModel, let window, windowProbe?.window === window,
                  window.isVisible, !window.isMiniaturized else { return false }
            viewModel.showStatus(status)
            return true
        }
    }

    private static func exportDroppedFile(_ url: URL?, showInline: @escaping MarkdownFileExportCoordinator.InlineStatus) {
        let coordinator = MarkdownFileExportCoordinator.shared
        if let url {
            coordinator.exportFiles(at: [url], showInline: showInline)
        } else {
            coordinator.reportUnreadableDrop(showInline: showInline)
        }
    }

    @ViewBuilder
    private var containerBackground: some View {
        if isMenuBar {
            PopoverShape(arrowOffset: popoverArrowOffset)
                .fill(.ultraThinMaterial)
                .overlay {
                    PopoverShape(arrowOffset: popoverArrowOffset)
                        .stroke(Color.primary.opacity(0.12), lineWidth: 0.5)
                }
                .shadow(color: .black.opacity(0.18), radius: 12, x: 0, y: 6)
        } else {
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
        }
    }

    @ViewBuilder
    private var containerMask: some View {
        if isMenuBar {
            PopoverShape(arrowOffset: popoverArrowOffset)
        } else {
            RoundedRectangle(cornerRadius: 20)
        }
    }
}

private struct EditorWindowProbe: NSViewRepresentable {
    let view: NSView

    func makeNSView(context: Context) -> NSView {
        view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

// MARK: - Popover Anchor Shape
struct PopoverShape: Shape {
    var arrowWidth: CGFloat = 16
    var arrowHeight: CGFloat = 8
    var cornerRadius: CGFloat = 16
    var arrowOffset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var path = Path()

        let bodyTop = rect.minY + arrowHeight
        let arrowCenter = rect.midX + arrowOffset
        let arrowLeft = arrowCenter - arrowWidth / 2
        let arrowRight = arrowCenter + arrowWidth / 2

        // Top edge after top-left corner
        path.move(to: CGPoint(x: rect.minX + cornerRadius, y: bodyTop))

        // Line to left base of arrow
        path.addLine(to: CGPoint(x: arrowLeft, y: bodyTop))

        // Arrow peak (uptick pointing to menu bar icon)
        path.addLine(to: CGPoint(x: arrowCenter, y: rect.minY))

        // Line to right base of arrow
        path.addLine(to: CGPoint(x: arrowRight, y: bodyTop))

        // Line to top-right corner
        path.addLine(to: CGPoint(x: rect.maxX - cornerRadius, y: bodyTop))
        path.addArc(
            center: CGPoint(x: rect.maxX - cornerRadius, y: bodyTop + cornerRadius),
            radius: cornerRadius,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )

        // Right edge
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cornerRadius))
        path.addArc(
            center: CGPoint(x: rect.maxX - cornerRadius, y: rect.maxY - cornerRadius),
            radius: cornerRadius,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )

        // Bottom edge
        path.addLine(to: CGPoint(x: rect.minX + cornerRadius, y: rect.maxY))
        path.addArc(
            center: CGPoint(x: rect.minX + cornerRadius, y: rect.maxY - cornerRadius),
            radius: cornerRadius,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )

        // Left edge
        path.addLine(to: CGPoint(x: rect.minX, y: bodyTop + cornerRadius))
        path.addArc(
            center: CGPoint(x: rect.minX + cornerRadius, y: bodyTop + cornerRadius),
            radius: cornerRadius,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )

        path.closeSubpath()
        return path
    }
}

#Preview {
    NavigationView {
        ContentView(onOpenSettings: {})
    }
}
