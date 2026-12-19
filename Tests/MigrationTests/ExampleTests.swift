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
        for i in [2, 0, 1] {
            let path = directory.appendingPathComponent("\(i + 1)-\(names[i].lowercased()).png")
            let text = try XCTUnwrap(QRReader.read(VNImageRequestHandler(url: path)))
            let page = try ExportPage(text)
            XCTAssertEqual(page.index, i)
            XCTAssertEqual(page.total, names.count)
            XCTAssertTrue(try batch.add(page))
            XCTAssertFalse(try batch.add(page))
        }
        XCTAssertTrue(batch.complete)
        let steps = batch.groups(selecting: Set(batch.accounts.map(\.id)), combined: false)
        XCTAssertEqual(steps.count, names.count)
        for (name, step) in zip(names, steps) {
            let account = try XCTUnwrap(step.first)
            XCTAssertEqual(account.service, "Demo " + name)
            XCTAssertEqual(account.username, name.lowercased() + "@example.com")
            XCTAssertEqual(account.setupURL()?.scheme, "apple-otpauth")
            XCTAssertEqual(account.code(at: Date())?.count, 6)
        }
    }
}
