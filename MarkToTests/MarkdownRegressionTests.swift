import XCTest
import AppKit
@testable import MarkTo

final class MarkdownRegressionTests: XCTestCase {
    func testNestedListsPreserveIndentation() throws {
        let markdown = """
        - Parent
          - Child
        """
        let attributed = try XCTUnwrap(MarkdownConverter().convertToRTF(markdown).value)
        let parentRange = (attributed.string as NSString).range(of: "Parent")
        let childRange = (attributed.string as NSString).range(of: "Child")
        let parentStyle = attributed.attribute(.paragraphStyle, at: parentRange.location, effectiveRange: nil) as? NSParagraphStyle
        let childStyle = attributed.attribute(.paragraphStyle, at: childRange.location, effectiveRange: nil) as? NSParagraphStyle

        XCTAssertGreaterThan(
            try XCTUnwrap(childStyle).firstLineHeadIndent,
            try XCTUnwrap(parentStyle).firstLineHeadIndent
        )
    }

    func testTaskListsRenderCheckboxes() throws {
        let attributed = try XCTUnwrap(
            MarkdownConverter().convertToRTF("- [x] Complete\n- [ ] Pending").value
        )

        XCTAssertTrue(attributed.string.contains("☑ Complete"))
        XCTAssertTrue(attributed.string.contains("☐ Pending"))
        XCTAssertFalse(attributed.string.contains("[x]"))
    }

    func testProsePipeIsNotATable() throws {
        let attributed = try XCTUnwrap(
            MarkdownConverter().convertToRTF("Use A | B in prose").value
        )

        XCTAssertTrue(attributed.string.contains("Use A | B in prose"))
        XCTAssertFalse(attributed.string.contains("─┼─"))
    }

    func testFormattingSnapshotAffectsOutput() throws {
        var settings = FormattingSnapshot.defaults.settings
        settings[.body] = TextFormatting(
            fontSize: 19,
            fontWeight: .medium,
            lineSpacing: 1.5
        )
        let converter = MarkdownConverter(
            formatting: FormattingSnapshot(settings: settings)
        )
        let attributed = try XCTUnwrap(converter.convertToRTF("Customized body").value)
        let font = try XCTUnwrap(
            attributed.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        )

        XCTAssertEqual(font.pointSize, 19)
    }

    func testEscapedEmphasisRemainsLiteral() throws {
        let attributed = try XCTUnwrap(
            MarkdownConverter().convertToRTF(#"\*literal\* and \_also literal\_"#).value
        )

        XCTAssertTrue(attributed.string.contains("*literal* and _also literal_"))
        let font = try XCTUnwrap(attributed.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        XCTAssertFalse(font.fontDescriptor.symbolicTraits.contains(.italic))
    }

    func testInlineCodeDoesNotParseNestedMarkdown() throws {
        let attributed = try XCTUnwrap(
            MarkdownConverter().convertToRTF("`**literal**` outside").value
        )

        XCTAssertTrue(attributed.string.contains("**literal** outside"))
        let font = try XCTUnwrap(attributed.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)
        XCTAssertTrue(font.familyName?.localizedCaseInsensitiveContains("mono") == true)
    }

    func testCRLFFencedCodeEndsBeforeProse() throws {
        let markdown = [
            "````swift",
            #"  let path = "C:\Users\name""#,
            "```",
            "```` with info",
            "still code",
            "````",
            "After"
        ].joined(separator: "\n")
        let lf = try rtfRoundTrip(markdown)
        let crlf = try rtfRoundTrip(markdown.replacingOccurrences(of: "\n", with: "\r\n"))

        XCTAssertEqual(lf.string, crlf.string)
        XCTAssertTrue(crlf.string.contains("still code\nAfter"))
        XCTAssertTrue(crlf.string.contains(#"  let path = "C:\Users\name""#))
        let codeFont = try font(at: "still code", in: crlf)
        let proseFont = try font(at: "After", in: crlf)
        XCTAssertTrue(codeFont.familyName?.localizedCaseInsensitiveContains("mono") == true)
        XCTAssertFalse(proseFont.familyName?.localizedCaseInsensitiveContains("mono") == true)
    }

    func testPlainAndMarkedParagraphsKeepIndentationAndSpacing() throws {
        var settings = FormattingSnapshot.defaults.settings
        settings[.body] = TextFormatting(fontSize: 19, fontWeight: .medium, lineSpacing: 1.5)
        let converter = MarkdownConverter(formatting: FormattingSnapshot(settings: settings))
        let converted = try converter.convertToRTF("  Plain  body\n  **Marked**  body").get()

        XCTAssertEqual(converted.string, "  Plain  body\n  Marked  body\n")
        for text in ["Plain", "Marked"] {
            let style = try paragraphStyle(at: text, in: converted)
            XCTAssertEqual(style.lineSpacing, 9.5)
        }
    }

    func testWhitespaceOptionsPreserveListAndCodeIndentation() throws {
        let markdown = ["- Parent", "  - Child", "```", "  code  text  ", "```"].joined(separator: "\r\n")
        let converted = try MarkdownConverter().convertToRTF(markdown, options: .default).get()

        XCTAssertTrue(converted.string.contains("  code  text  "))
        let parent = try paragraphStyle(at: "Parent", in: converted)
        let child = try paragraphStyle(at: "Child", in: converted)
        XCTAssertGreaterThan(child.firstLineHeadIndent, parent.firstLineHeadIndent)
    }

    func testNestedAndDedentedContinuationsAlignWithItemText() throws {
        let markdown = [
            "- Parent",
            "  Parent continuation",
            "  - Child",
            "    - Grandchild",
            "      Grandchild continuation",
            "    Child continuation",
            "  Parent again",
            "**Heading:** body",
            "  Indented prose"
        ].joined(separator: "\n")
        let output = try rtfRoundTrip(markdown)
        let parent = try paragraphStyle(at: "Parent", in: output)
        let child = try paragraphStyle(at: "Child", in: output)
        let grandchild = try paragraphStyle(at: "Grandchild", in: output)

        XCTAssertGreaterThan(child.headIndent, parent.headIndent)
        XCTAssertGreaterThan(grandchild.headIndent, child.headIndent)
        XCTAssertEqual(try paragraphStyle(at: "Parent continuation", in: output).firstLineHeadIndent, parent.headIndent)
        XCTAssertEqual(try paragraphStyle(at: "Grandchild continuation", in: output).firstLineHeadIndent, grandchild.headIndent)
        XCTAssertEqual(try paragraphStyle(at: "Child continuation", in: output).firstLineHeadIndent, child.headIndent)
        XCTAssertEqual(try paragraphStyle(at: "Parent again", in: output).firstLineHeadIndent, parent.headIndent)
        XCTAssertEqual(try paragraphStyle(at: "Heading:", in: output).firstLineHeadIndent, 0)
        XCTAssertTrue(output.string.contains("\n  Indented prose"))
    }

    func testHeadingKeepsLiteralHashes() throws {
        let output = try rtfRoundTrip("""
        # C#
        ## ### Heading ###
        ### Issue \\###
        """)

        XCTAssertEqual(output.string.trimmingCharacters(in: .newlines), "C#\n### Heading\nIssue ###")
    }

    func testExplicitLinksAndLiteralContentSurviveRTF() throws {
        let url = "https://example.org/topics/(_nested_(details))/"
        let output = try rtfRoundTrip(#"`C:\Users\name` C:\Users\name [*Guide*](\#(url)) ![sample_alt_text](image.png)"#)

        XCTAssertTrue(output.string.contains(#"C:\Users\name C:\Users\name Guide [Image: sample_alt_text]"#))
        XCTAssertTrue(try font(at: "Guide", in: output).fontDescriptor.symbolicTraits.contains(.italic))
        XCTAssertEqual(try destination(at: "Guide", in: output), url)
    }

    func testBareURLMarkupAndTrailingSlashSurviveRTF() throws {
        let url = "https://example.org/\(String(repeating: "a", count: 150))/foo_bar_baz/thing~:smile:/"
        let wrappedURL = "https://example.org/(group)/"
        let output = try rtfRoundTrip("[\(url).] **\(wrappedURL)**")

        XCTAssertEqual(output.string.trimmingCharacters(in: .newlines), "[\(url).] \(wrappedURL)")
        XCTAssertEqual(try destination(at: url, in: output), url)
        XCTAssertEqual(try destination(at: "thing~:smile:/", in: output), url)
        XCTAssertNil(try destination(at: ".]", in: output))
        XCTAssertEqual(try destination(at: wrappedURL, in: output), wrappedURL)
        XCTAssertTrue(try font(at: wrappedURL, in: output).fontDescriptor.symbolicTraits.contains(.bold))
    }

    func testBareURLInBoldSentenceAndSingleQuotes() throws {
        let boldURL = "https://example.org/help"
        let quotedURL = "https://example.org/quoted"
        let output = try rtfRoundTrip("**See \(boldURL)** and '\(quotedURL)'")

        XCTAssertEqual(output.string.trimmingCharacters(in: .newlines), "See \(boldURL) and '\(quotedURL)'")
        XCTAssertTrue(try font(at: "See", in: output).fontDescriptor.symbolicTraits.contains(.bold))
        XCTAssertTrue(try font(at: boldURL, in: output).fontDescriptor.symbolicTraits.contains(.bold))
        XCTAssertEqual(try destination(at: boldURL, in: output), boldURL)
        XCTAssertEqual(try destination(at: quotedURL, in: output), quotedURL)
    }

    func testExplicitLinkRetainsURLLabelAndItsSeparateDestination() throws {
        let label = "https://example.org/foo_bar_baz"
        let url = "https://target.example/"
        let output = try rtfRoundTrip("[\(label)](\(url))")

        XCTAssertEqual(output.string.trimmingCharacters(in: .newlines), label)
        XCTAssertEqual(try destination(at: label, in: output), url)
    }

    func testEmailAutolinkUsesMailto() throws {
        let output = try rtfRoundTrip("<user_name@example.org> and <https://example.org/a(b)/>")

        XCTAssertEqual(output.string.trimmingCharacters(in: .newlines), "user_name@example.org and https://example.org/a(b)/")
        XCTAssertEqual(try destination(at: "user_name@example.org", in: output), "mailto:user_name@example.org")
        XCTAssertEqual(try destination(at: "https://example.org/a(b)/", in: output), "https://example.org/a(b)/")
    }

    private func rtfRoundTrip(_ markdown: String) throws -> NSAttributedString {
        let converted = try MarkdownConverter().convertToRTF(markdown).get()
        let data = try converted.data(
            from: NSRange(location: 0, length: converted.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        return try NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        )
    }

    private func location(of text: String, in output: NSAttributedString) throws -> Int {
        let location = (output.string as NSString).range(of: text).location
        return try XCTUnwrap(location == NSNotFound ? nil : location, "Missing \(text)")
    }

    private func destination(at text: String, in output: NSAttributedString) throws -> String? {
        let link = output.attribute(.link, at: try location(of: text, in: output), effectiveRange: nil)
        return (link as? URL)?.absoluteString ?? (link as? String)
    }

    private func font(at text: String, in output: NSAttributedString) throws -> NSFont {
        try XCTUnwrap(output.attribute(.font, at: location(of: text, in: output), effectiveRange: nil) as? NSFont)
    }

    private func paragraphStyle(at text: String, in output: NSAttributedString) throws -> NSParagraphStyle {
        try XCTUnwrap(
            output.attribute(.paragraphStyle, at: location(of: text, in: output), effectiveRange: nil) as? NSParagraphStyle
        )
    }
}

private extension Result where Failure == MarkdownConversionError {
    var value: Success? {
        guard case .success(let value) = self else { return nil }
        return value
    }
}
