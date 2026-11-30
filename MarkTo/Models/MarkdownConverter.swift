import Foundation
import AppKit

// MARK: - Markdown Conversion Error
enum MarkdownConversionError: Error, LocalizedError {
    case invalidInput
    case conversionFailed
    case rtfGenerationFailed
    case parsingError(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidInput:
            return "Invalid markdown input"
        case .conversionFailed:
            return "Failed to convert markdown"
        case .rtfGenerationFailed:
            return "Failed to generate RTF"
        case .parsingError(let details):
            return "Parsing error: \(details)"
        }
    }
}

// MARK: - Refactored Markdown Converter
/// Main interface for converting markdown to RTF using the new modular architecture
final class MarkdownConverter: @unchecked Sendable {
    
    private let parser: MarkdownParser
    
    // Configuration options
    struct Configuration: @unchecked Sendable {
        let baseFont: NSFont
        let codeFont: NSFont
        let preserveWhitespace: Bool
        let strictMode: Bool
        
        static let `default` = Configuration(
            baseFont: NSFont.systemFont(ofSize: 14),
            codeFont: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular),
            preserveWhitespace: false,
            strictMode: false
        )
    }
    
    init(
        configuration: Configuration = .default,
        formatting: FormattingSnapshot = .defaults
    ) {
        self.parser = MarkdownParser(
            baseFont: configuration.baseFont,
            codeFont: configuration.codeFont,
            formatting: formatting
        )
    }
    
    // MARK: - Public API
    
    /// Convert markdown text to RTF
    /// - Parameter markdown: Raw markdown text
    /// - Returns: Result containing NSAttributedString or error
    func convertToRTF(_ markdown: String) -> Result<NSAttributedString, MarkdownConversionError> {
        guard !markdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(.invalidInput)
        }
        
        let parseResult = parser.parse(markdown)
        
        switch parseResult {
        case .success(let attributedString):
            return .success(attributedString)
        case .failure(let parsingError):
            return .failure(.parsingError(parsingError.localizedDescription))
        }
    }
    
    /// Convert markdown to RTF with additional processing options
    /// - Parameters:
    ///   - markdown: Raw markdown text
    ///   - options: Additional processing options
    /// - Returns: Result containing NSAttributedString or error
    func convertToRTF(_ markdown: String, options: ConversionOptions) -> Result<NSAttributedString, MarkdownConversionError> {
        guard options.normalizeWhitespace || options.removeTrailingWhitespace else {
            return convertToRTF(markdown)
        }

        let lines = MarkdownParser.lines(in: markdown)
        var processedLines: [String] = []
        var index = 0
        while index < lines.count {
            let line = lines[index]
            if let fence = MarkdownFence(line),
               let endIndex = lines.indices.dropFirst(index + 1).first(where: { fence.closes(with: lines[$0]) }) {
                processedLines.append(contentsOf: lines[index...endIndex])
                index = endIndex + 1
                continue
            }

            let indentation = line.prefix(while: \.isWhitespace)
            var content = String(line.dropFirst(indentation.count))
            if options.removeTrailingWhitespace {
                content = content.trimmingCharacters(in: .whitespaces)
            }
            if options.normalizeWhitespace {
                content = content.replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
            }

            processedLines.append(String(indentation) + content)
            index += 1
        }

        return convertToRTF(processedLines.joined(separator: "\n"))
    }
    
    // MARK: - Conversion Options
    
    struct ConversionOptions {
        let normalizeWhitespace: Bool
        let removeTrailingWhitespace: Bool
        let preserveCodeBlockLanguages: Bool
        
        static let `default` = ConversionOptions(
            normalizeWhitespace: true,
            removeTrailingWhitespace: true,
            preserveCodeBlockLanguages: false
        )
    }
}
