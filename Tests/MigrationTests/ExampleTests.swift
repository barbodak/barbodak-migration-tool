import Foundation
import Vision
import XCTest

@testable import Migration

final class ExampleTests: XCTestCase {
    func testSharedQRsAsOneBatch() throws {
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")
        let names = ["Orbit", "Maple", "Harbor"]
        var batch = Batch()
        let order: [(scanned: Int, next: Int?)] = [(2, 0), (0, 1), (1, nil)]
        for (i, next) in order {
            let path = directory.appendingPathComponent("\(i + 1)-\(names[i].lowercased()).png")
            let text = try XCTUnwrap(QRReader.read(VNImageRequestHandler(url: path)))
            let page = try ExportPage(text)
            XCTAssertEqual(page.index, i)
            XCTAssertEqual(page.total, names.count)
            XCTAssertTrue(try batch.add(page))
            XCTAssertEqual(batch.missing, next)
            XCTAssertFalse(try batch.add(page))
            XCTAssertEqual(batch.missing, next)
        }
        XCTAssertTrue(batch.complete)
        let groups = batch.groups(selecting: Set(batch.accounts.map(\.id)))
        XCTAssertEqual(groups.count, 1)
        let url = try XCTUnwrap(batch.handoffURL(for: XCTUnwrap(groups.first)))
        XCTAssertEqual(url.scheme, "otpauth-migration")
        let imported = try ExportPage(url.absoluteString)
        XCTAssertEqual(imported.accounts.count, names.count)
        for (name, account) in zip(names, imported.accounts) {
            XCTAssertEqual(account.service, "Demo " + name)
            XCTAssertEqual(account.username, name.lowercased() + "@example.com")
            XCTAssertEqual(account.code(at: Date())?.count, 6)
        }
    }
}
