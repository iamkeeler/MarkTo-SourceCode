import XCTest
import AppKit
@testable import MarkTo

final class TableConversionTests: XCTestCase {
    
    private var converter: MarkdownConverter!
    
    override func setUp() {
        super.setUp()
        converter = MarkdownConverter()
    }
    
    override func tearDown() {
        converter = nil
        super.tearDown()
    }
    
    func testSimpleTable() {
        let markdown = """
        | Name | Age | City |
        |------|-----|------|
        | John | 25 | NYC |
        | Jane | 30 | LA |
        """
        
        let result = converter.convertToRTF(markdown)
        
        switch result {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("Name"), "Table header should be present")
            XCTAssertTrue(string.contains("Age"), "Table header should be present")
            XCTAssertTrue(string.contains("City"), "Table header should be present")
            XCTAssertTrue(string.contains("John"), "Table data should be present")
            XCTAssertTrue(string.contains("Jane"), "Table data should be present")
            XCTAssertTrue(string.contains("│"), "Table should have column separators")
            XCTAssertTrue(string.contains("─"), "Table should have row separators")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }
    }
    
    func testTableWithFormatting() {
        let markdown = """
        | **Feature** | *Status* | `Priority` |
        |-------------|----------|------------|
        | **Tables** | *In Progress* | `High` |
        | Lists | Complete | `Medium` |
        """
        
        let result = converter.convertToRTF(markdown)
        
        switch result {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("Feature"), "Formatted header should be present")
            XCTAssertTrue(string.contains("Status"), "Formatted header should be present")
            XCTAssertTrue(string.contains("Priority"), "Formatted header should be present")
            XCTAssertTrue(string.contains("Tables"), "Formatted content should be present")
            XCTAssertTrue(string.contains("In Progress"), "Formatted content should be present")
            XCTAssertTrue(string.contains("High"), "Formatted content should be present")
            
            // Check for formatting attributes
            let fullRange = NSRange(location: 0, length: attributedString.length)
            var foundBold = false
            var foundItalic = false
            var foundCode = false
            
            attributedString.enumerateAttributes(in: fullRange, options: []) { attributes, range, _ in
                if let font = attributes[.font] as? NSFont {
                    if font.fontDescriptor.symbolicTraits.contains(.bold) {
                        foundBold = true
                    }
                    if font.fontDescriptor.symbolicTraits.contains(.italic) {
                        foundItalic = true
                    }
                    if font.familyName?.contains("Mono") == true {
                        foundCode = true
                    }
                }
            }
            
            XCTAssertTrue(foundBold, "Table should preserve bold formatting")
            XCTAssertTrue(foundItalic, "Table should preserve italic formatting")
            XCTAssertTrue(foundCode, "Table should preserve inline-code formatting")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }
    }
    
    func testTableWithoutHeaderSeparator() {
        let markdown = """
        | Syntax | Description |
        | Header | Title |
        | Paragraph | Text |
        """
        
        let result = converter.convertToRTF(markdown)
        
        switch result {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("Syntax"), "Table content should be present")
            XCTAssertTrue(string.contains("Description"), "Table content should be present")
            XCTAssertTrue(string.contains("Header"), "Table content should be present")
            XCTAssertTrue(string.contains("Title"), "Table content should be present")
            XCTAssertTrue(string.contains("Paragraph"), "Table content should be present")
            XCTAssertTrue(string.contains("Text"), "Table content should be present")
            XCTAssertTrue(string.contains("│"), "Table should have column separators")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }
    }
    
    func testTableWithLinks() {
        let markdown = """
        | Site | URL |
        |------|-----|
        | GitHub | [GitHub](https://github.com) |
        | Google | <https://google.com> |
        """
        
        let result = converter.convertToRTF(markdown)
        
        switch result {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("Site"), "Table header should be present")
            XCTAssertTrue(string.contains("URL"), "Table header should be present")
            XCTAssertTrue(string.contains("GitHub"), "Link text should be present")
            XCTAssertTrue(string.contains("Google"), "Link text should be present")
            
            // Check for link attributes
            let fullRange = NSRange(location: 0, length: attributedString.length)
            var foundLink = false
            
            attributedString.enumerateAttributes(in: fullRange, options: []) { attributes, range, _ in
                if attributes[.link] != nil {
                    foundLink = true
                }
            }
            
            XCTAssertTrue(foundLink, "Table should preserve link formatting")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }
    }
    
    func testMinimalTable() {
        let markdown = """
        | A | B |
        |---|---|
        | 1 | 2 |
        """
        
        let result = converter.convertToRTF(markdown)
        
        switch result {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("A"), "Table header should be present")
            XCTAssertTrue(string.contains("B"), "Table header should be present")
            XCTAssertTrue(string.contains("1"), "Table data should be present")
            XCTAssertTrue(string.contains("2"), "Table data should be present")
            XCTAssertTrue(string.contains("│"), "Table should have column separators")
            XCTAssertTrue(string.contains("─"), "Table should have row separators")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }
    }
    
    func testEmptyTable() {
        let markdown = """
        | | |
        |---|---|
        | | |
        """
        
        let result = converter.convertToRTF(markdown)
        
        switch result {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("│"), "Table should have column separators even if empty")
            XCTAssertTrue(string.contains("─"), "Table should have row separators even if empty")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }
    }
    
    func testTableMixedWithOtherContent() {
        let markdown = """
        # Test Document
        
        This is a paragraph before the table.
        
        | Name | Age |
        |------|-----|
        | John | 25 |
        
        This is a paragraph after the table.
        
        - List item 1
        - List item 2
        """
        
        let result = converter.convertToRTF(markdown)
        
        switch result {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("Test Document"), "Header should be present")
            XCTAssertTrue(string.contains("This is a paragraph before"), "Content before table should be present")
            XCTAssertTrue(string.contains("Name"), "Table header should be present")
            XCTAssertTrue(string.contains("Age"), "Table header should be present")
            XCTAssertTrue(string.contains("John"), "Table data should be present")
            XCTAssertTrue(string.contains("This is a paragraph after"), "Content after table should be present")
            XCTAssertTrue(string.contains("List item 1"), "List content should be present")
            XCTAssertTrue(string.contains("│"), "Table should have column separators")
            XCTAssertTrue(string.contains("─"), "Table should have row separators")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }
    }

    func testMalformedHeaderSeparator() {
        let markdownNoDash = """
        | Name | Age |
        | :  : |  :  |
        | John | 25  |
        """

        let resultNoDash = converter.convertToRTF(markdownNoDash)

        switch resultNoDash {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("Name"), "Table header data should be present as normal row")
            XCTAssertTrue(string.contains(":  :"), "Invalid separator should be present as data")
            XCTAssertFalse(string.contains("─"), "Table should not have header row separators since it lacks a valid separator")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }

        let markdownInvalidChars = """
        | Name | Age |
        |--x---|-----|
        | John | 25  |
        """

        let resultInvalidChars = converter.convertToRTF(markdownInvalidChars)

        switch resultInvalidChars {
        case .success(let attributedString):
            let string = attributedString.string
            XCTAssertTrue(string.contains("--x---"), "Invalid separator with invalid characters should be treated as data")
            XCTAssertFalse(string.contains("─"), "Table should not have header row separators since it lacks a valid separator")
        case .failure(let error):
            XCTFail("Table conversion failed: \(error)")
        }
    }

    func testIsHeaderSeparatorDirectly() {
        let inlineProcessor = InlineProcessor()
        let tableProcessor = TableProcessor(inlineProcessor: inlineProcessor)

        // Valid separators
        XCTAssertTrue(tableProcessor.isHeaderSeparator(" |---|---| "), "Standard separator should be valid")
        XCTAssertTrue(tableProcessor.isHeaderSeparator("|:--:|:--|"), "Colons in separator should be valid")
        XCTAssertFalse(
            tableProcessor.isHeaderSeparator("---"),
            "A bare horizontal rule must not be misclassified as a table separator"
        )

        // Invalid separators
        XCTAssertFalse(tableProcessor.isHeaderSeparator("| : | : |"), "Missing dash should be invalid")
        XCTAssertFalse(tableProcessor.isHeaderSeparator("|---x---|"), "Invalid character 'x' should be invalid")
        XCTAssertFalse(tableProcessor.isHeaderSeparator("====="), "Equals signs instead of dashes should be invalid")
        XCTAssertFalse(tableProcessor.isHeaderSeparator(""), "Empty string should be invalid")
    }

    func testEscapedPipesAndEmphasisSurviveRTF() throws {
        let markdown = #"""
        | Example | Status |
        | --- | --- |
        | \*literal\* and A \| B | *Italic* |
        | `C:\Users\name` | trailing pipe \|
        """#
        let converted = try converter.convertToRTF(markdown).get()
        let data = try converted.data(
            from: NSRange(location: 0, length: converted.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        )
        let output = try NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        )

        XCTAssertTrue(output.string.contains("*literal* and A | B"))
        XCTAssertTrue(output.string.contains(#"C:\Users\name"#))
        XCTAssertTrue(output.string.contains("trailing pipe |"))
        XCTAssertEqual(output.string.filter { $0 == "│" }.count, 3)

        for (text, isItalic) in [("*literal*", false), ("Italic", true)] {
            let range = (output.string as NSString).range(of: text)
            let index = try XCTUnwrap(range.location == NSNotFound ? nil : range.location)
            let font = try XCTUnwrap(output.attribute(.font, at: index, effectiveRange: nil) as? NSFont)
            XCTAssertEqual(font.fontDescriptor.symbolicTraits.contains(.italic), isItalic)
        }
    }

}
