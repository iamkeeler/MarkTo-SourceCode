import Foundation
import AppKit

// MARK: - Markdown Parser Errors
enum MarkdownParsingError: Error, LocalizedError {
    case invalidInput
    case parsingFailed(String)
    case memoryError
    
    var errorDescription: String? {
        switch self {
        case .invalidInput:
            return "Invalid markdown input"
        case .parsingFailed(let details):
            return "Parsing failed: \(details)"
        case .memoryError:
            return "Memory allocation error during parsing"
        }
    }
}

// MARK: - Main Markdown Parser
/// Orchestrates the parsing of markdown content using specialized processors
final class MarkdownParser: @unchecked Sendable {
    
    // Component processors
    private let inlineProcessor: InlineProcessor
    private let blockProcessor: BlockProcessor
    private let tableProcessor: TableProcessor
    
    // Configuration
    private let baseFont: NSFont
    private let codeFont: NSFont
    private let formatting: FormattingSnapshot
    
    // Cached common strings to avoid reallocation
    private static var newlineString: NSAttributedString {
        NSAttributedString(string: "\n")
    }

    init(baseFont: NSFont = NSFont.systemFont(ofSize: 14),
         codeFont: NSFont = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
         formatting: FormattingSnapshot = .defaults) {
        
        self.baseFont = baseFont
        self.codeFont = codeFont
        self.formatting = formatting
        
        // Initialize processors
        self.inlineProcessor = InlineProcessor(formatting: formatting)
        self.blockProcessor = BlockProcessor(inlineProcessor: inlineProcessor)
        self.tableProcessor = TableProcessor(inlineProcessor: inlineProcessor)
    }
    
    // MARK: - Public API
    
    /// Parse markdown text into NSAttributedString
    /// - Parameter markdown: Raw markdown text
    /// - Returns: Result containing attributed string or error
    func parse(_ markdown: String) -> Result<NSAttributedString, MarkdownParsingError> {
        guard !markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(.invalidInput)
        }
        
        do {
            let result = try parseMarkdown(markdown)
            return .success(result)
        } catch {
            if let parsingError = error as? MarkdownParsingError {
                return .failure(parsingError)
            } else {
                return .failure(.parsingFailed(error.localizedDescription))
            }
        }
    }
    
    // MARK: - Core Parsing Logic

    static func lines(in markdown: String) -> [String] {
        markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: .newlines)
    }
    
    private func parseMarkdown(_ markdown: String) throws -> NSAttributedString {
        let lines = Self.lines(in: markdown)
        let listProcessor = ListProcessor(inlineProcessor: inlineProcessor)
        let context = ParsingContext(
            baseFont: baseFont,
            codeFont: codeFont,
            formatting: formatting
        )
        context.setTotalLines(lines.count)
        
        let result = NSMutableAttributedString()
        var i = 0
        let totalLines = lines.count
        
        while i < totalLines {
            let line = lines[i]
            let trimmedLine = line.trimmingCharacters(in: .whitespaces)
            
            context.currentLineIndex = i
            
            // Handle empty lines
            if trimmedLine.isEmpty {
                result.append(Self.newlineString)
                i += 1
                continue
            }
            
            // Handle code blocks (fenced)
            if let fence = MarkdownFence(trimmedLine) {
                let codeBlockResult = parseCodeBlock(fence, lines: lines, startIndex: i, context: context)
                result.append(codeBlockResult.content)
                i = codeBlockResult.nextIndex
                if i < totalLines, codeBlockResult.content.length > 0 {
                    result.append(Self.newlineString)
                }
                continue
            }
            
            // Parse the line based on its type
            let lineContent = parseLine(line, context: context, listProcessor: listProcessor, lines: lines, currentIndex: &i)
            result.append(lineContent)
            result.append(Self.newlineString)
            
            i += 1
        }
        
        return result
    }
    
    // MARK: - Line Parsing
    
    private func parseLine(
        _ line: String,
        context: ParsingContext,
        listProcessor: ListProcessor,
        lines: [String],
        currentIndex: inout Int
    ) -> NSAttributedString {
        let trimmedLine = line.trimmingCharacters(in: .whitespaces)
        
        // Check for tables first (they can contain other markdown)
        if tableProcessor.isTableRow(trimmedLine) {
            let tableResult = tableProcessor.parseTable(lines: lines, startIndex: currentIndex, context: context)
            currentIndex = tableResult.endIndex - 1 // Adjust for loop increment
            context.listContext.reset() // Tables break lists
            return tableResult.content
        }
        
        // Check for horizontal rules
        if blockProcessor.isHorizontalRule(trimmedLine) {
            context.listContext.reset()
            return blockProcessor.createHorizontalRule()
        }
        
        // Check for headers
        if let headerLevel = blockProcessor.getHeaderLevel(trimmedLine) {
            let headerText = blockProcessor.getHeaderText(trimmedLine)
            context.listContext.reset()
            return blockProcessor.createHeading(headerText, level: headerLevel, context: context)
        }
        
        // Check for blockquotes
        if trimmedLine.hasPrefix("> ") {
            let text = String(trimmedLine.dropFirst(2))
            context.listContext.reset()
            return blockProcessor.createBlockquote(text, context: context)
        }
        
        let nsLine = line as NSString
        let lineRange = NSRange(location: 0, length: nsLine.length)

        // Task lists must be detected before unordered lists because both begin
        // with the same bullet marker.
        if let match = ParsingContext.taskListPattern.firstMatch(in: line, range: lineRange) {
            let markerEnd = match.range(at: 2).upperBound
            let markerPadding = nsLine.substring(from: markerEnd).prefix(while: \.isWhitespace)
            let level = listLevel(in: nsLine, match: match, contentStart: markerEnd + max(1, markerPadding.utf16.count), type: .task, context: context)
            let checkbox = nsLine.substring(with: match.range(at: 3))
            let isChecked = checkbox == "x" || checkbox == "X"
            let text = nsLine.substring(from: match.range.upperBound)
            return listProcessor.createTaskListItem(text, isChecked: isChecked, level: level, context: context)
        }

        if let match = ParsingContext.unorderedListPattern.firstMatch(in: line, range: lineRange) {
            let level = listLevel(in: nsLine, match: match, contentStart: match.range.upperBound, type: .unordered, context: context)
            let text = nsLine.substring(from: match.range.upperBound)
            return listProcessor.createUnorderedListItem(text, level: level, context: context)
        }

        if let match = ParsingContext.orderedListPattern.firstMatch(in: line, range: lineRange) {
            let level = listLevel(in: nsLine, match: match, contentStart: match.range.upperBound, type: .ordered, context: context)
            let number = nsLine.substring(with: match.range(at: 2))
            let text = nsLine.substring(from: match.range.upperBound)
            return listProcessor.createOrderedListItem(text, number: number, level: level, context: context)
        }

        let indentation = ListProcessor.columnWidth(of: line.prefix(while: \.isWhitespace))
        if trimmedLine.hasPrefix(": ") {
            let text = String(trimmedLine.dropFirst(2))
            context.listContext.startItem(markerIndent: indentation, contentIndent: indentation + 2, type: .definition)
            return blockProcessor.createDefinition(text, context: context)
        }

        if let item = context.listContext.continuation(at: indentation) {
            return listProcessor.createListContinuation(trimmedLine, item: item, context: context)
        }

        // Regular paragraph - this breaks lists unless it's clearly a continuation
        context.listContext.reset()
        return processRegularText(line, context: context)
    }
    
    private func listLevel(
        in line: NSString,
        match: NSTextCheckingResult,
        contentStart: Int,
        type: ListContext.ListType,
        context: ParsingContext
    ) -> Int {
        let markerIndent = ListProcessor.columnWidth(of: line.substring(with: match.range(at: 1)))
        let contentIndent = ListProcessor.columnWidth(of: line.substring(to: contentStart))
        return context.listContext.startItem(markerIndent: markerIndent, contentIndent: contentIndent, type: type)
    }

    // MARK: - Specialized Parsing Methods
    
    private func parseCodeBlock(
        _ fence: MarkdownFence,
        lines: [String],
        startIndex: Int,
        context: ParsingContext
    ) -> (content: NSAttributedString, nextIndex: Int) {
        context.listContext.reset()

        if let endIndex = lines.indices.dropFirst(startIndex + 1).first(where: { fence.closes(with: lines[$0]) }) {
            let codeLines = Array(lines[(startIndex + 1)..<endIndex])
            let content = blockProcessor.createCodeBlock(codeLines, language: fence.language, context: context)
            return (content: content, nextIndex: endIndex + 1)
        }

        // Keep an unmatched opening marker as regular text.
        return (content: processRegularText(lines[startIndex], context: context), nextIndex: startIndex + 1)
    }
    
    // MARK: - Text Processing Helpers
    
    private func processRegularText(_ text: String, context: ParsingContext) -> NSAttributedString {
        let bodyFormatting = context.formatting.formatting(for: .body)
        let result = NSMutableAttributedString(
            attributedString: inlineProcessor.processInlineMarkdown(
                text,
                baseFont: context.baseFont,
                codeFont: context.codeFont
            )
        )
        guard result.length > 0 else { return result }
        result.addAttributes(
            [
                .paragraphStyle: context.paragraphStyle(for: .body),
                .kern: bodyFormatting.characterSpacing
            ],
            range: NSRange(location: 0, length: result.length)
        )
        return result
    }
}

struct MarkdownFence {
    let length: Int
    let language: String?

    init?(_ line: String) {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let marks = trimmed.prefix(while: { $0 == "`" })
        guard marks.count >= 3 else { return nil }

        let info = trimmed.dropFirst(marks.count).trimmingCharacters(in: .whitespaces)
        guard !info.contains("`") else { return nil }
        length = marks.count
        language = info.isEmpty ? nil : info
    }

    func closes(with line: String) -> Bool {
        guard let closing = MarkdownFence(line) else { return false }
        return closing.length >= length && closing.language == nil
    }
}
