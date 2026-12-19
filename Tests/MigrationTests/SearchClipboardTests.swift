import AppKit
import XCTest

@testable import Migration

final class SearchClipboardTests: XCTestCase {
    private func sample(username: String = "alex+demo@example.org") throws -> Account {
        let row =
            Message.block(1, Data("synthetic-key".utf8)) + Message.block(2, Data(username.utf8))
            + Message.block(3, Data("Example Ltd".utf8)) + Data([32, 1, 40, 1, 48, 2])
        let data = Message.block(1, row)
        let page = try ExportPage("otpauth-migration://offline?data=" + data.base64EncodedString())
        return try XCTUnwrap(page.accounts.first)
    }

    @MainActor func testPlainTextOnlyAndClear() async throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let clipboard = SearchClipboard(board: board)
        let account = try sample()
        XCTAssertTrue(clipboard.copy(.service, from: account))
        XCTAssertEqual(board.string(forType: .string), "Example Ltd")
        XCTAssertTrue(clipboard.copy(.username, from: account))
        XCTAssertEqual(board.string(forType: .string), "alex+demo@example.org")
        XCTAssertNil(board.string(forType: .URL))
        XCTAssertTrue(clipboard.isCurrent)
        clipboard.clear()
        XCTAssertNil(board.string(forType: .string))
    }

    @MainActor func testMissingUsernameLeavesClipboardAlone() async throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("existing", forType: .string)
        let clipboard = SearchClipboard(board: board)
        XCTAssertFalse(clipboard.copy(.username, from: try sample(username: "")))
        clipboard.clear()
        XCTAssertEqual(board.string(forType: .string), "existing")
    }

    @MainActor func testCleanupPreservesNewerCopy() async throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let clipboard = SearchClipboard(board: board)
        XCTAssertTrue(clipboard.copy(.service, from: try sample()))
        board.clearContents()
        board.setString("new text", forType: .string)
        XCTAssertFalse(clipboard.isCurrent)
        clipboard.clear()
        XCTAssertEqual(board.string(forType: .string), "new text")
    }
}
