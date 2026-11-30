import Foundation
import AppKit

// MARK: - Inline Processor
/// Handles inline markdown formatting: bold, italic, code, links, etc.
final class InlineProcessor {
    private struct ProtectedSpan {
        let token: String
        let replacement: Replacement
    }

    private enum Replacement {
        case literal(String)
        case code(String)
        case link(label: String, destination: String)
        case rendered(NSAttributedString)
    }

    private let formatting: FormattingSnapshot
    
    // Pre-compiled patterns for performance - using safe, simple patterns
    private static let literalPattern = try! NSRegularExpression(
        pattern: ##"\\([!"#$%&'()*+,\-./:;<=>?@\[\\\]^_`{|}~])|`([^`]+)`"##
    )
    private static let boldPattern = try! NSRegularExpression(pattern: #"\*\*(.*?)\*\*"#)
    private static let boldUnderscorePattern = try! NSRegularExpression(pattern: #"__(.*?)__"#)
    private static let italicPattern = try! NSRegularExpression(pattern: #"\*(.*?)\*"#)
    private static let italicUnderscorePattern = try! NSRegularExpression(pattern: #"_(.*?)_"#)
    private static let strikethroughPattern = try! NSRegularExpression(pattern: #"~~(.*?)~~"#)
    private static let referencePattern = try! NSRegularExpression(
        pattern: #"(!?)\[([^\[\]]*)\]\(|<(https?://[^\s<>]+|[^<>@\s]+@[^<>@\s]+\.[^<>@\s]+)>"#
    )
    private static let bareURLPattern = try! NSRegularExpression(pattern: #"(?<![\p{L}\p{N}])https?://[^\s<>"“”‘’`{}\\\uE000\uE001]+"#)
    private static let emphasisDelimiters = ["**", "__", "~~", "*", "_"]
    private static let urlTrailingPunctuation = ".,!?;:"
    private static let emojiPattern = try! NSRegularExpression(pattern: #":([a-zA-Z0-9_+-]{1,32}):"#)
    private static let markupCharacters = CharacterSet(charactersIn: "\\`*_~[<:")

    init(formatting: FormattingSnapshot = .defaults) {
        self.formatting = formatting
    }
    
    /// Process inline markdown formatting in text
    /// - Parameters:
    ///   - text: Raw text with markdown formatting
    ///   - baseFont: Font to use for regular text
    ///   - codeFont: Font to use for code spans
    /// - Returns: NSAttributedString with applied formatting
    func processInlineMarkdown(_ text: String, baseFont: NSFont, codeFont: NSFont) -> NSAttributedString {
        guard text.rangeOfCharacter(from: Self.markupCharacters) != nil else {
            return NSAttributedString(string: text, attributes: [.font: baseFont])
        }

        // Scan escapes and code together so escaped delimiters stay literal
        // and backslashes inside code go straight through to the output.
        let literals = protectMatches(in: text, pattern: Self.literalPattern) { source, match, _ in
            let escapeRange = match.range(at: 1)
            if escapeRange.location != NSNotFound {
                return .literal(source.substring(with: escapeRange))
            }
            return .code(source.substring(with: match.range(at: 2)))
        }
        let references = protectMatches(in: literals.text, pattern: Self.referencePattern) { source, match, range in
            renderReference(source: source, match: match, range: &range, literals: literals.spans, baseFont: baseFont)
        }
        let bareURLs = protectMatches(in: references.text, pattern: Self.bareURLPattern) { source, _, range in
            let url = trimBareURL(in: source, range: &range)
            guard range.length > (url.hasPrefix("https://") ? 8 : 7) else { return nil }
            return .link(label: url, destination: url)
        }
        let result = NSMutableAttributedString(string: bareURLs.text, attributes: [.font: baseFont])
        processEmphasis(in: result, baseFont: baseFont)
        processEmojis(in: result, baseFont: baseFont)

        restoreSpans(bareURLs.spans, in: result, codeFont: codeFont)
        restoreSpans(references.spans, in: result, codeFont: codeFont)
        restoreSpans(literals.spans, in: result, codeFont: codeFont)
        return result
    }

    private func processEmphasis(in result: NSMutableAttributedString, baseFont: NSFont) {
        processStrikethrough(in: result, baseFont: baseFont)
        processBold(in: result, baseFont: baseFont)
        processItalic(in: result, baseFont: baseFont)
    }
    
    // MARK: - Private Processing Methods
    
    private func processStrikethrough(in attributedString: NSMutableAttributedString, baseFont: NSFont) {
        let string = attributedString.string
        let nsString = string as NSString
        let range = NSRange(location: 0, length: nsString.length)
        
        let matches = Self.strikethroughPattern.matches(in: string, range: range)
        guard !matches.isEmpty else { return }

        let attributes: [NSAttributedString.Key: Any] = [
            .font: baseFont,
            .strikethroughStyle: NSUnderlineStyle.single.rawValue
        ]
        
        // Process in reverse order to maintain indices
        for match in matches.reversed() {
            let fullRange = match.range
            let contentRange = match.range(at: 1)
            
            let content = nsString.substring(with: contentRange)
            // Replace with styled content
            attributedString.replaceCharacters(in: fullRange, with: NSAttributedString(
                string: content,
                attributes: attributes
            ))
        }
    }
    
    private func processBold(in attributedString: NSMutableAttributedString, baseFont: NSFont) {
        // Process ** bold ** first
        processBoldPattern(Self.boldPattern, in: attributedString, baseFont: baseFont)
        
        // Then process __ bold __
        processBoldPattern(Self.boldUnderscorePattern, in: attributedString, baseFont: baseFont)
    }
    
    private func processBoldPattern(_ pattern: NSRegularExpression, in attributedString: NSMutableAttributedString, baseFont: NSFont) {
        let string = attributedString.string
        let nsString = string as NSString
        let range = NSRange(location: 0, length: nsString.length)
        
        let matches = pattern.matches(in: string, range: range)
        guard !matches.isEmpty else { return }

        let boldFormatting = formatting.formatting(for: .bold)
        let boldFont = NSFont.systemFont(
            ofSize: boldFormatting.fontSize,
            weight: boldFormatting.fontWeight.nsWeight
        )
        let attributes: [NSAttributedString.Key: Any] = [.font: boldFont]
        
        for match in matches.reversed() {
            let fullRange = match.range
            let contentRange = match.range(at: 1)
            
            let content = nsString.substring(with: contentRange)
            attributedString.replaceCharacters(in: fullRange, with: NSAttributedString(
                string: content,
                attributes: attributes
            ))
        }
    }
    
    private func processItalic(in attributedString: NSMutableAttributedString, baseFont: NSFont) {
        processItalicPattern(Self.italicPattern, in: attributedString, baseFont: baseFont)
        processItalicPattern(Self.italicUnderscorePattern, in: attributedString, baseFont: baseFont)
    }
    
    private func processItalicPattern(_ pattern: NSRegularExpression, in attributedString: NSMutableAttributedString, baseFont: NSFont) {
        let string = attributedString.string
        let nsString = string as NSString
        let range = NSRange(location: 0, length: nsString.length)
        
        let matches = pattern.matches(in: string, range: range)
        guard !matches.isEmpty else { return }

        let italicFormatting = formatting.formatting(for: .italic)
        let italicBaseFont = NSFont.systemFont(
            ofSize: italicFormatting.fontSize,
            weight: italicFormatting.fontWeight.nsWeight
        )
        let italicFont = NSFontManager.shared.convert(italicBaseFont, toHaveTrait: .italicFontMask)
        let attributes: [NSAttributedString.Key: Any] = [.font: italicFont]
        
        for match in matches.reversed() {
            let fullRange = match.range
            let contentRange = match.range(at: 1)
            
            let content = nsString.substring(with: contentRange)
            attributedString.replaceCharacters(in: fullRange, with: NSAttributedString(
                string: content,
                attributes: attributes
            ))
        }
    }
    
    private func renderReference(
        source: NSString,
        match: NSTextCheckingResult,
        range: inout NSRange,
        literals: [ProtectedSpan],
        baseFont: NSFont
    ) -> Replacement? {
        let autolink = match.range(at: 3)
        if autolink.location != NSNotFound {
            let label = source.substring(with: autolink)
            let target = restoreDestination(label, literals: literals)
            let destination = target.hasPrefix("http://") || target.hasPrefix("https://") ? target : "mailto:\(target)"
            return .link(label: label, destination: destination)
        }

        let destinationStart = match.range.upperBound
        guard let destinationEnd = closingParenthesis(in: source, after: destinationStart),
              destinationEnd > destinationStart else { return nil }
        range.length = destinationEnd + 1 - range.location

        let label = source.substring(with: match.range(at: 2))
        if match.range(at: 1).length > 0 {
            let altText = label.isEmpty ? "Image" : label
            return .rendered(NSAttributedString(
                string: "[Image: \(altText)]",
                attributes: [
                    .font: baseFont.withTraits(.italic),
                    .foregroundColor: NSColor.secondaryLabelColor
                ]
            ))
        }

        guard !label.isEmpty else { return nil }
        let destinationRange = NSRange(location: destinationStart, length: destinationEnd - destinationStart)
        let destination = restoreDestination(source.substring(with: destinationRange), literals: literals)
        let result = NSMutableAttributedString(string: label)
        let labelRange = NSRange(location: 0, length: result.length)
        if Self.bareURLPattern.firstMatch(in: label, range: labelRange)?.range != labelRange {
            processEmphasis(in: result, baseFont: baseFont)
            processEmojis(in: result, baseFont: baseFont)
        }
        result.addAttributes(linkAttributes(for: destination), range: NSRange(location: 0, length: result.length))
        return .rendered(result)
    }

    private func closingParenthesis(in source: NSString, after start: Int) -> Int? {
        var depth = 0
        for index in start..<source.length {
            switch source.character(at: index) {
            case 0x28: // (
                depth += 1
            case 0x29: // )
                if depth == 0 { return index }
                depth -= 1
            default:
                break
            }
        }
        return nil
    }

    private func linkAttributes(for destination: String) -> [NSAttributedString.Key: Any] {
        [
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .link: destination
        ]
    }
    
    private func trimBareURL(in source: NSString, range: inout NSRange) -> String {
        var url = source.substring(with: range)[...]
        var parentheses = 0
        var brackets = 0
        for character in url {
            switch character {
            case "(": parentheses += 1
            case ")": parentheses -= 1
            case "[": brackets += 1
            case "]": brackets -= 1
            default: break
            }
        }

        let prefix = source.substring(to: range.location)
        let opener = Self.emphasisDelimiters.first { delimiter in
            guard let opening = prefix.range(of: delimiter, options: .backwards) else { return false }
            let before = prefix[..<opening.lowerBound].last
            let after = prefix[opening.upperBound...].first
            return before.map { $0.isWhitespace || "([{".contains($0) } ?? true
                ? after?.isWhitespace != true
                : false
        }
        var removedDelimiter = false

        while let last = url.last {
            if last == ")" && parentheses < 0 {
                parentheses += 1
            } else if last == "]" && brackets < 0 {
                brackets += 1
            } else if Self.urlTrailingPunctuation.contains(last) || (last == "'" && prefix.hasSuffix("'")) {
                // A sentence delimiter or punctuation just inside a closing bracket.
            } else if let opener, !removedDelimiter, url.hasSuffix(opener) {
                url.removeLast(opener.count)
                removedDelimiter = true
                continue
            } else {
                break
            }
            url.removeLast()
        }

        range.length = url.utf16.count
        return String(url)
    }

    private func processEmojis(in attributedString: NSMutableAttributedString, baseFont: NSFont) {
        let string = attributedString.string
        let nsString = string as NSString
        
        // Safety check: skip processing if string is too long to prevent hangs
        guard string.count < 10000 else { return }
        
        let range = NSRange(location: 0, length: nsString.length)
        
        let matches = Self.emojiPattern.matches(in: string, range: range)
        guard !matches.isEmpty else { return }

        // Simple emoji mapping for common emojis
        let emojiMap: [String: String] = [
            "smile": "😄", "laugh": "😆", "grin": "😁", "joy": "😂",
            "heart": "❤️", "thumbsup": "👍", "+1": "👍", "thumbsdown": "👎", "-1": "👎",
            "fire": "🔥", "rocket": "🚀", "star": "⭐", "check": "✅",
            "x": "❌", "warning": "⚠️", "info": "ℹ️", "question": "❓",
            "exclamation": "❗", "tada": "🎉", "clap": "👏", "wave": "👋"
        ]
        
        for match in matches.reversed() {
            let fullRange = match.range
            let emojiNameRange = match.range(at: 1)
            
            let emojiName = nsString.substring(with: emojiNameRange)
            if let emoji = emojiMap[emojiName] {
                attributedString.replaceCharacters(in: fullRange, with: NSAttributedString(
                    string: emoji,
                    attributes: [.font: baseFont]
                ))
                // If emoji not found in map, leave the original :emoji: syntax
            }
        }
    }
    
    // MARK: - Protected Inline Spans
    
    private func protectMatches(
        in text: String,
        pattern: NSRegularExpression,
        replacement: (NSString, NSTextCheckingResult, inout NSRange) -> Replacement?
    ) -> (text: String, spans: [ProtectedSpan]) {
        let source = text as NSString
        let matches = pattern.matches(
            in: text,
            range: NSRange(location: 0, length: source.length)
        )
        guard !matches.isEmpty else { return (text, []) }
        let mutable = NSMutableString(string: text)
        let nonce = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        var spans: [ProtectedSpan] = []
        var ranges: [NSRange] = []
        var previousEnd = 0

        for (index, match) in matches.enumerated() {
            var range = match.range
            guard range.location >= previousEnd,
                  let value = replacement(source, match, &range),
                  range.length > 0 else { continue }
            let token = "\u{E000}\(nonce)X\(index)\u{E001}"
            spans.append(ProtectedSpan(token: token, replacement: value))
            ranges.append(range)
            previousEnd = range.upperBound
        }
        for (range, span) in zip(ranges.reversed(), spans.reversed()) {
            mutable.replaceCharacters(in: range, with: span.token)
        }

        return (mutable as String, spans)
    }

    private func restoreSpans(
        _ spans: [ProtectedSpan],
        in attributedString: NSMutableAttributedString,
        codeFont: NSFont
    ) {
        for span in spans {
            let range = (attributedString.string as NSString).range(of: span.token)
            guard range.location != NSNotFound else { continue }
            switch span.replacement {
            case .literal(let content):
                attributedString.replaceCharacters(in: range, with: content)
            case .code(let content):
                let attributes = attributedString.attributes(at: range.location, effectiveRange: nil)
                    .merging([.font: codeFont, .backgroundColor: NSColor.controlBackgroundColor]) { _, code in code }
                attributedString.replaceCharacters(in: range, with: NSAttributedString(string: content, attributes: attributes))
            case .link(let label, let destination):
                attributedString.replaceCharacters(in: range, with: label)
                let labelRange = NSRange(location: range.location, length: label.utf16.count)
                attributedString.addAttributes(linkAttributes(for: destination), range: labelRange)
            case .rendered(let content):
                attributedString.replaceCharacters(in: range, with: content)
            }
        }
    }

    private func restoreDestination(_ destination: String, literals spans: [ProtectedSpan]) -> String {
        guard destination.contains("\u{E000}") else { return destination }
        var result = destination
        for span in spans {
            switch span.replacement {
            case .literal(let content):
                result = result.replacingOccurrences(of: span.token, with: content)
            case .code(let content):
                result = result.replacingOccurrences(of: span.token, with: "`\(content)`")
            case .link, .rendered:
                break
            }
        }
        return result
    }
}

// MARK: - NSFont Extension
extension NSFont {
    func withTraits(_ traits: NSFontDescriptor.SymbolicTraits) -> NSFont {
        let descriptor = fontDescriptor.withSymbolicTraits(traits)
        return NSFont(descriptor: descriptor, size: pointSize) ?? self
    }
}
