import Foundation
import AppKit

enum MarkdownFileConversionError: Error, LocalizedError {
    case unsupportedFile(URL)
    case unreadableFile(URL)
    case conversionFailed(MarkdownConversionError)
    case rtfSerializationFailed
    case destinationExists(URL)
    case writeFailed(URL, Error)

    var errorDescription: String? {
        switch self {
        case .unsupportedFile(let url):
            return "\(url.lastPathComponent) is not a Markdown file"
        case .unreadableFile(let url):
            return "Could not read \(url.lastPathComponent) as UTF-8 Markdown"
        case .conversionFailed(let error):
            return error.localizedDescription
        case .rtfSerializationFailed:
            return "Could not generate RTF data"
        case .destinationExists(let url):
            return "\(url.lastPathComponent) already exists. Choose a different name to export."
        case .writeFailed(let url, let error):
            return "Could not save \(url.lastPathComponent). \(error.localizedDescription)"
        }
    }

    var requiresDestination: Bool {
        guard case .writeFailed(_, let error) = self else { return false }
        return (error as NSError).matchesFileError(
            cocoaCodes: [.fileWriteNoPermission, .fileWriteVolumeReadOnly],
            posixCodes: [.EACCES, .EPERM, .EROFS]
        )
    }
}

struct MarkdownFileConversionResult: Sendable {
    let sourceURL: URL
    let outputURL: URL
}

struct PreparedMarkdownFileExport: Sendable {
    let sourceURL: URL
    fileprivate let rtfData: Data

    var suggestedDestination: URL {
        sourceURL.deletingPathExtension().appendingPathExtension("rtf")
    }

    func writeBesideSource() -> Result<MarkdownFileConversionResult, MarkdownFileConversionError> {
        let hasSecurityScope = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if hasSecurityScope {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        let directory = sourceURL.deletingLastPathComponent()
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        var destination = suggestedDestination
        var suffix = 2

        while true {
            let result = write(to: destination)
            guard case .failure(.destinationExists) = result else { return result }

            destination = directory.appendingPathComponent("\(baseName) \(suffix)").appendingPathExtension("rtf")
            suffix += 1
        }
    }

    func write(to destination: URL) -> Result<MarkdownFileConversionResult, MarkdownFileConversionError> {
        let hasSecurityScope = destination.startAccessingSecurityScopedResource()
        defer {
            if hasSecurityScope {
                destination.stopAccessingSecurityScopedResource()
            }
        }

        do {
            try rtfData.write(to: destination, options: .withoutOverwriting)
            return .success(MarkdownFileConversionResult(sourceURL: sourceURL, outputURL: destination))
        } catch {
            if (error as NSError).matchesFileError(cocoaCodes: [.fileWriteFileExists], posixCodes: [.EEXIST]) {
                return .failure(.destinationExists(destination))
            }
            return .failure(.writeFailed(destination, error))
        }
    }
}

/// Converts a Markdown document once so it can be written to an allowed destination.
final class MarkdownFileConverter: @unchecked Sendable {
    private static let supportedExtensions: Set<String> = ["md", "markdown"]
    private let converter: MarkdownConverter

    init(formatting: FormattingSnapshot = .defaults) {
        converter = MarkdownConverter(formatting: formatting)
    }

    static func supports(_ url: URL) -> Bool {
        url.isFileURL && supportedExtensions.contains(url.pathExtension.lowercased())
    }

    func prepareFile(at sourceURL: URL) -> Result<PreparedMarkdownFileExport, MarkdownFileConversionError> {
        guard Self.supports(sourceURL) else {
            return .failure(.unsupportedFile(sourceURL))
        }

        let hasSecurityScope = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if hasSecurityScope {
                sourceURL.stopAccessingSecurityScopedResource()
            }
        }

        guard let markdown = try? String(contentsOf: sourceURL, encoding: .utf8) else {
            return .failure(.unreadableFile(sourceURL))
        }

        switch converter.convertToRTF(markdown) {
        case .success(let attributedString):
            guard let rtfData = try? attributedString.serializedRTF() else {
                return .failure(.rtfSerializationFailed)
            }
            return .success(PreparedMarkdownFileExport(sourceURL: sourceURL, rtfData: rtfData))
        case .failure(let error):
            return .failure(.conversionFailed(error))
        }
    }

    func convertFile(at sourceURL: URL) -> Result<MarkdownFileConversionResult, MarkdownFileConversionError> {
        prepareFile(at: sourceURL).flatMap { $0.writeBesideSource() }
    }
}

extension NSAttributedString {
    func serializedRTF() throws -> Data {
        try data(
            from: NSRange(location: 0, length: length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
    }
}

private extension NSError {
    func matchesFileError(cocoaCodes: Set<CocoaError.Code>, posixCodes: Set<POSIXErrorCode>) -> Bool {
        if domain == NSCocoaErrorDomain && cocoaCodes.contains(CocoaError.Code(rawValue: code)) {
            return true
        }
        if domain == NSPOSIXErrorDomain, let posixCode = POSIXErrorCode(rawValue: Int32(clamping: code)) {
            return posixCodes.contains(posixCode)
        }
        let underlyingError = userInfo[NSUnderlyingErrorKey] as? NSError
        return underlyingError?.matchesFileError(cocoaCodes: cocoaCodes, posixCodes: posixCodes) ?? false
    }
}
