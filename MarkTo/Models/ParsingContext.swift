import Foundation
import AppKit

// MARK: - Parsing Context
/// Manages state during markdown parsing to handle nested elements and context-aware processing
class ParsingContext {
    // Document-level state
    var isInCodeBlock: Bool = false
    var codeBlockLanguage: String?
    var currentLineIndex: Int = 0
    var totalLines: Int = 0
    
    // List processing state
    var listContext: ListContext = ListContext()
    
    // Font configuration
    let baseFont: NSFont
    let codeFont: NSFont
    let headingFonts: [NSFont] // H1-H6 fonts
    let formatting: FormattingSnapshot
    
    // Performance optimization - pre-compiled regex patterns
    static let headerPattern = try! NSRegularExpression(pattern: #"^#{1,6}\s+"#)
    static let unorderedListPattern = try! NSRegularExpression(pattern: #"^(\s*)([-*+])\s+"#)
    static let orderedListPattern = try! NSRegularExpression(pattern: #"^(\s*)(\d+)\.\s+"#)
    static let taskListPattern = try! NSRegularExpression(pattern: #"^(\s*)([-*+])\s*\[([ xX])\]\s+"#)
    static let horizontalRulePattern = try! NSRegularExpression(pattern: #"^(\s{0,3})([-*_])\s*(\2\s*){2,}$"#)
    static let codeBlockPattern = try! NSRegularExpression(pattern: #"^```"#)
    
    init(
        baseFont: NSFont = NSFont.systemFont(ofSize: 14),
        codeFont: NSFont = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
        formatting: FormattingSnapshot = .defaults
    ) {
        self.formatting = formatting
        self.baseFont = Self.font(for: .body, formatting: formatting, fallback: baseFont)
        self.codeFont = Self.font(for: .code, formatting: formatting, fallback: codeFont)
        self.headingFonts = [
            Self.font(for: .header1, formatting: formatting),
            Self.font(for: .header2, formatting: formatting),
            Self.font(for: .header3, formatting: formatting),
            Self.font(for: .header4, formatting: formatting),
            Self.font(for: .header5, formatting: formatting),
            Self.font(for: .header6, formatting: formatting)
        ]
    }

    func font(for element: MarkdownElement) -> NSFont {
        Self.font(for: element, formatting: formatting)
    }

    func paragraphStyle(for element: MarkdownElement) -> NSMutableParagraphStyle {
        let elementFormatting = formatting.formatting(for: element)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = max(0, elementFormatting.lineSpacing - 1.0) * elementFormatting.fontSize
        return style
    }

    private static func font(
        for element: MarkdownElement,
        formatting: FormattingSnapshot,
        fallback: NSFont? = nil
    ) -> NSFont {
        let elementFormatting = formatting.formatting(for: element)
        let base: NSFont

        if element == .code {
            base = NSFont.monospacedSystemFont(
                ofSize: elementFormatting.fontSize,
                weight: elementFormatting.fontWeight.nsWeight
            )
        } else {
            base = NSFont.systemFont(
                ofSize: elementFormatting.fontSize,
                weight: elementFormatting.fontWeight.nsWeight
            )
        }

        if element == .italic {
            return NSFontManager.shared.convert(base, toHaveTrait: .italicFontMask)
        }

        return base.pointSize > 0 ? base : (fallback ?? base)
    }
    
    func reset() {
        isInCodeBlock = false
        codeBlockLanguage = nil
        currentLineIndex = 0
        listContext.reset()
    }
    
    func setTotalLines(_ count: Int) {
        totalLines = count
    }
    
    func nextLine() {
        currentLineIndex += 1
    }
    
    func isLastLine() -> Bool {
        return currentLineIndex >= totalLines - 1
    }
}

// MARK: - List Context
final class ListContext {
    private var items: [ListInfo] = []

    enum ListType {
        case unordered, ordered, task, definition
    }

    struct ListInfo {
        let type: ListType
        let level: Int
        let markerIndent: Int
        let contentIndent: Int
    }

    @discardableResult
    func startItem(markerIndent: Int, contentIndent: Int, type: ListType) -> Int {
        let level: Int
        if let parent = items.last(where: { $0.contentIndent <= markerIndent }) {
            level = parent.level + 1
        } else if let root = items.first, markerIndent >= root.markerIndent {
            level = root.level
        } else {
            level = (markerIndent + 2) / 4
        }

        while let item = items.last, item.level >= level {
            items.removeLast()
        }
        items.append(ListInfo(type: type, level: level, markerIndent: markerIndent, contentIndent: contentIndent))
        return level
    }

    func continuation(at indentation: Int) -> ListInfo? {
        guard let index = items.lastIndex(where: { $0.contentIndent <= indentation }) else { return nil }
        items.removeSubrange((index + 1)..<items.endIndex)
        return items[index]
    }

    func reset() {
        items.removeAll()
    }
}
