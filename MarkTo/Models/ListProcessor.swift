import Foundation
import AppKit

// MARK: - List Processor
/// Handles all list-related markdown processing including nested lists, task lists, and continuations
class ListProcessor {
    private let inlineProcessor: InlineProcessor
    
    // Map to track list identifiers for compatibility with Microsoft Word
    private var listIdentifiers: [Int: String] = [:]
    private var nextListId: Int = 1
    
    init(inlineProcessor: InlineProcessor) {
        self.inlineProcessor = inlineProcessor
    }
    
    // MARK: - Public Methods
    
    /// Process unordered list item
    func createUnorderedListItem<S: StringProtocol>(_ text: S, level: Int, context: ParsingContext) -> NSAttributedString {
        let content = inlineProcessor.processInlineMarkdown(
            String(text),
            baseFont: context.font(for: .listItem),
            codeFont: context.codeFont
        )
        let result = NSMutableAttributedString(attributedString: content)
        
        // Get or create RTF list ID for this level and list type
        let listId = getOrCreateListId(level: level, isOrdered: false)
        
        // Create paragraph style with proper RTF list attributes for MS Word compatibility
        let paragraphStyle = NSMutableParagraphStyle()
        
        // Configure indentation based on level
        let baseIndent: CGFloat = 20.0 * CGFloat(level)
        paragraphStyle.firstLineHeadIndent = baseIndent
        paragraphStyle.headIndent = baseIndent + 20.0
        paragraphStyle.tailIndent = 0
        paragraphStyle.paragraphSpacing = 2.0
        
        // Apply MS Word compatible list formatting
        applyWordCompatibleListFormatting(
            to: result,
            paragraphStyle: paragraphStyle,
            listId: listId,
            level: level,
            isOrdered: false,
            itemNumber: nil
        )
        
        return result
    }
    
    /// Process ordered list item
    func createOrderedListItem<S1: StringProtocol, S2: StringProtocol>(_ text: S1, number: S2, level: Int, context: ParsingContext) -> NSAttributedString {
        let content = inlineProcessor.processInlineMarkdown(
            String(text),
            baseFont: context.font(for: .listItem),
            codeFont: context.codeFont
        )
        let result = NSMutableAttributedString(attributedString: content)
        
        // Get or create RTF list ID for this level and list type
        let listId = getOrCreateListId(level: level, isOrdered: true)
        
        // Get numeric value for proper numbering
        let itemNumber = Int(String(number)) ?? 1
        
        // Create paragraph style with proper RTF list attributes for MS Word compatibility
        let paragraphStyle = NSMutableParagraphStyle()
        
        // Configure indentation based on level
        let baseIndent: CGFloat = 20.0 * CGFloat(level)
        paragraphStyle.firstLineHeadIndent = baseIndent
        paragraphStyle.headIndent = baseIndent + 25.0 // Slightly wider for numbers
        paragraphStyle.tailIndent = 0
        paragraphStyle.paragraphSpacing = 2.0
        
        // Apply MS Word compatible list formatting
        applyWordCompatibleListFormatting(
            to: result,
            paragraphStyle: paragraphStyle,
            listId: listId,
            level: level,
            isOrdered: true,
            itemNumber: itemNumber
        )
        
        return result
    }
    
    /// Process task list item (checkbox)
    func createTaskListItem<S: StringProtocol>(_ text: S, isChecked: Bool, level: Int, context: ParsingContext) -> NSAttributedString {
        let checkbox = isChecked ? "☑ " : "☐ "
        
        let result = NSMutableAttributedString(string: checkbox)
        result.addAttributes([.font: context.font(for: .listItem)], range: NSRange(location: 0, length: result.length))
        
        let content = inlineProcessor.processInlineMarkdown(
            String(text),
            baseFont: context.font(for: .listItem),
            codeFont: context.codeFont
        )
        let mutableContent = NSMutableAttributedString(attributedString: content)
        
        if isChecked {
            mutableContent.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: NSRange(location: 0, length: mutableContent.length))
            mutableContent.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: NSRange(location: 0, length: mutableContent.length))
        }
        result.append(mutableContent)
        
        // Apply proper paragraph style with hanging indent and level-based indentation
        let paragraphStyle = NSMutableParagraphStyle()
        let baseIndent: CGFloat = 20.0 * CGFloat(level)
        let hangingIndent: CGFloat = 20.0 // Space for checkbox
        
        paragraphStyle.firstLineHeadIndent = baseIndent
        paragraphStyle.headIndent = baseIndent + hangingIndent
        paragraphStyle.tailIndent = 0
        paragraphStyle.paragraphSpacing = 2.0
        
        // For task lists, we only use the indentation but not the automatic bullets
        // since we're already adding our own checkbox character
        result.addAttribute(.paragraphStyle, value: paragraphStyle, range: NSRange(location: 0, length: result.length))
        
        return result
    }
    
    /// Create a continuation aligned with the preceding item's text.
    func createListContinuation(_ text: String, item: ListContext.ListInfo, context: ParsingContext) -> NSAttributedString {
        let result = NSMutableAttributedString(attributedString: inlineProcessor.processInlineMarkdown(
            text,
            baseFont: context.font(for: .listItem),
            codeFont: context.codeFont
        ))

        let style = NSMutableParagraphStyle()
        switch item.type {
        case .unordered, .ordered:
            style.headIndent = listTextIndent(for: item.level)
            style.paragraphSpacing = 6
        case .task:
            style.headIndent = 20 * CGFloat(item.level + 1)
            style.paragraphSpacing = 2
        case .definition:
            style.headIndent = 20
        }

        style.firstLineHeadIndent = style.headIndent
        result.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: result.length))
        return result
    }

    /// Measure Markdown indentation with four-column tab stops.
    static func columnWidth(of text: some StringProtocol) -> Int {
        var column = 0
        for character in text {
            column += character == "\t" ? 4 - column % 4 : 1
        }
        return column
    }

    private func listTextIndent(for level: Int) -> CGFloat {
        28 * CGFloat(level + 1)
    }

    // MARK: - MS Word Compatibility Methods
    
    /// Get or create a unique list identifier for this list level and type
    private func getOrCreateListId(level: Int, isOrdered: Bool) -> String {
        let key = (level * 10) + (isOrdered ? 1 : 0)
        
        if let existingId = listIdentifiers[key] {
            return existingId
        }
        
        // Create new list identifier
        let newId = "List\(nextListId)"
        nextListId += 1
        listIdentifiers[key] = newId
        
        return newId
    }
    
    /// Apply Word-compatible RTF list formatting to the attributed string
    private func applyWordCompatibleListFormatting(
        to attributedString: NSMutableAttributedString,
        paragraphStyle: NSMutableParagraphStyle,
        listId: String,
        level: Int,
        isOrdered: Bool,
        itemNumber: Int?
    ) {
        // For maximum Word compatibility, we'll use a hybrid approach:
        // 1. Set up proper indentation and tab stops
        // 2. Add the list marker manually at the beginning of the text
        // 3. Configure paragraph style for proper alignment
        
        // Configure tab stops for proper alignment in Word
        paragraphStyle.tabStops = []
        
        // Set up proper indentation for the list level
        let levelIndent = listTextIndent(for: level)
        
        // Configure indentation with hanging indent for the marker
        paragraphStyle.firstLineHeadIndent = levelIndent - 18.0  // Hanging indent for marker
        paragraphStyle.headIndent = levelIndent
        paragraphStyle.tailIndent = 0
        
        // Add tab stop for text alignment after marker
        let tabStop = NSTextTab(textAlignment: .left, location: levelIndent)
        paragraphStyle.addTabStop(tabStop)
        
        // Set line spacing for better readability
        paragraphStyle.lineSpacing = 0
        paragraphStyle.paragraphSpacing = 6.0  // Space between list items
        paragraphStyle.paragraphSpacingBefore = 0
        
        // Generate the appropriate list marker
        let marker: String
        if isOrdered {
            let number = itemNumber ?? 1
            marker = "\(number).\t"
        } else {
            // Use appropriate bullet styles based on level
            switch level % 3 {
            case 0: marker = "•\t"      // Bullet
            case 1: marker = "◦\t"      // Circle
            case 2: marker = "▪\t"      // Square
            default: marker = "•\t"
            }
        }
        
        // Insert the marker at the beginning of the text
        let markerString = NSMutableAttributedString(string: marker)
        
        // Apply the same formatting to the marker as the rest of the text
        if attributedString.length > 0 {
            let existingAttributes = attributedString.attributes(at: 0, effectiveRange: nil)
            markerString.addAttributes(existingAttributes, range: NSRange(location: 0, length: markerString.length))
        }
        
        // Insert marker at the beginning
        attributedString.insert(markerString, at: 0)
        
        // Apply the paragraph style to the entire string
        let fullRange = NSRange(location: 0, length: attributedString.length)
        attributedString.addAttribute(.paragraphStyle, value: paragraphStyle, range: fullRange)
        
        // Add Word-specific RTF attributes for better compatibility
        // These attributes help Word recognize the structure when pasting RTF
        let listAttributes: [NSAttributedString.Key: Any] = [
            .init(rawValue: "RTFListLevel"): level,
            .init(rawValue: "RTFListType"): isOrdered ? "numbered" : "bulleted",
            .init(rawValue: "RTFListID"): listId
        ]
        
        attributedString.addAttributes(listAttributes, range: fullRange)
        
        // For ordered lists, track the number for continuation
        if isOrdered, let number = itemNumber {
            attributedString.addAttribute(.init(rawValue: "RTFListItemNumber"), value: number, range: fullRange)
        }
    }
}
