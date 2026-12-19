import CoreImage
import Vision
import XCTest

@testable import Migration

final class ExportTests: XCTestCase {
    private func sample(
        _ i: UInt8 = 0, total: UInt8 = 1, batch: UInt8 = 17,
        service: String = "Example", kind: UInt8 = 2, algorithm: UInt8 = 1,
        digits: UInt8 = 1, key: String = "foobar", version: UInt8 = 1
    ) -> String {
        let row =
            Message.block(1, Data(key.utf8)) + Message.block(2, Data((service + ":alex+test@example.org").utf8))
            + Message.block(3, Data(service.utf8)) + Data([32, algorithm, 40, digits, 48, kind])
        let data = Message.block(1, row) + Data([16, version, 24, total, 32, i, 40, batch])
        return "otpauth-migration://offline?data=" + data.base64EncodedString()
    }

    func testCameraPipelineWithSyntheticQR() throws {
        let code = sample(service: "Example Ltd", version: 2)
        let image = try XCTUnwrap(
            CIFilter(name: "CIQRCodeGenerator", parameters: ["inputMessage": Data(code.utf8)])?.outputImage)
        let padded = image.composited(
            over: CIImage(color: .white).cropped(to: image.extent.insetBy(dx: -6, dy: -6)))
        let scaled = padded.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let bitmap = try XCTUnwrap(CIContext().createCGImage(scaled, from: scaled.extent))
        let text = try XCTUnwrap(QRReader.read(VNImageRequestHandler(cgImage: bitmap)))
        XCTAssertEqual(try ExportPage(text).accounts.first?.service, "Example Ltd")
    }

    func testPullBackWithDifferentPhoneWidths() throws {
        let area = CGRect(x: 0, y: 0, width: 1280, height: 720)
        let context = CIContext(options: [.useSoftwareRenderer: true])
        var batch = Batch()
        for (page, scale) in [0.85, 1.15].enumerated() {
            let code = sample(UInt8(page), total: 2, service: "Sample \(page)")
            let qr = try XCTUnwrap(
                CIFilter(
                    name: "CIQRCodeGenerator",
                    parameters: ["inputMessage": Data(code.utf8)])?.outputImage)
            let padded = qr.composited(
                over: CIImage(color: .white).cropped(to: qr.extent.insetBy(dx: -6, dy: -6)))
            // Simulate 15 frames of a straight pull, starting too close to see all four corners.
            for tick in 0..<15 {
                let zoom = round(44 * scale / (1 + Double(tick) * 0.32))
                let scaled = padded.transformed(by: CGAffineTransform(scaleX: zoom, y: zoom))
                let centered = scaled.transformed(
                    by: CGAffineTransform(
                        translationX: round(area.midX - scaled.extent.midX),
                        y: round(area.midY - scaled.extent.midY)))
                let frame = centered.composited(over: CIImage(color: .black)).cropped(to: area)
                let bitmap = try XCTUnwrap(context.createCGImage(frame, from: area))
                if let text = QRReader.read(VNImageRequestHandler(cgImage: bitmap)) {
                    XCTAssertGreaterThan(tick, 0)
                    XCTAssertTrue(try batch.add(ExportPage(text)))
                    break
                }
            }
            XCTAssertEqual(batch.pages.count, page + 1)
        }
        XCTAssertTrue(batch.complete)
    }

    func testCompatibleVersionsThroughSelectionAndHandoff() throws {
        for version: UInt8 in [0, 1, 2, 3, 42] {
            var batch = Batch()
            try batch.add(ExportPage(sample(1, total: 2, service: "Second", version: version)))
            try batch.add(ExportPage(sample(0, total: 2, service: "First", version: version)))
            XCTAssertTrue(batch.complete)
            let group = try XCTUnwrap(batch.groups(selecting: [0, 128]).first)
            let handoff = try XCTUnwrap(batch.handoffURL(for: group))
            let result = try ExportPage(handoff.absoluteString)
            XCTAssertEqual(result.accounts.map(\.service), ["First", "Second"])
            XCTAssertEqual(result.accounts.map(\.username), group.map(\.username))
            let date = Date(timeIntervalSince1970: 59)
            XCTAssertEqual(result.accounts.map { $0.code(at: date) }, group.map { $0.code(at: date) })
        }
    }

    func testExtensionsAndUnpaddedBase64() throws {
        let row =
            Message.block(1, Data([0xfa, 0xfe, 0xff, 0xff])) + Message.block(2, Data("Name".utf8))
            + Data([32, 1, 40, 1, 48, 2, 64, 1]) + Message.block(9, Data("extra".utf8))
        let wire = Message.block(1, row) + Data([16, 2, 24, 1, 49, 1, 2, 3, 4, 5, 6, 7, 8, 61, 1, 2, 3, 4])
        let data = wire.base64EncodedString().replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "=", with: "")
        var batch = Batch()
        try batch.add(ExportPage("otpauth-migration://offline?data=" + data))
        let url = try XCTUnwrap(batch.handoffURL(for: batch.accounts))
        let outgoing = try XCTUnwrap(
            URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value)
        let parsed = try Message(XCTUnwrap(Data(base64Encoded: outgoing)), recurring: 1)
        XCTAssertEqual(parsed.numbers[2], 1)
        let normalized = try Message(XCTUnwrap(parsed.bytes[1]?.first))
        XCTAssertNil(normalized.bytes[9])
        XCTAssertNil(normalized.numbers[8])
        XCTAssertEqual(normalized.bytes[1]?.first, Data([0xfa, 0xfe, 0xff, 0xff]))
    }

    func testVersionDoesNotOverrideFieldValidation() {
        for bytes: [UInt8] in [
            [16, 2, 24, 1], [10, 0, 16, 2, 24, 1], [16, 2, 24, 1, 49, 0], [16, 2, 24, 1, 61, 1],
        ] {
            let code = "otpauth-migration://offline?data=" + Data(bytes).base64EncodedString()
            XCTAssertThrowsError(try ExportPage(code))
        }
        XCTAssertThrowsError(try ExportPage(sample(2, total: 2, version: 2)))
    }

    func testIncompleteDuplicateAndMixed() throws {
        var batch = Batch()
        let page = try ExportPage(sample(1, total: 2))
        XCTAssertTrue(try batch.add(page))
        XCTAssertFalse(try batch.add(page))
        XCTAssertEqual(batch.missing, 0)
        XCTAssertFalse(batch.complete)
        XCTAssertTrue(batch.groups(selecting: [128]).isEmpty)
        XCTAssertThrowsError(try batch.add(ExportPage(sample(0, total: 2, batch: 18))))
        XCTAssertThrowsError(try batch.add(ExportPage(sample(1, total: 2, service: "Conflict"))))
        XCTAssertThrowsError(try batch.add(ExportPage(sample())))
        XCTAssertEqual(batch.pages.count, 1)
    }

    func testTenSelectedAccountsUseOneImport() throws {
        var batch = Batch()
        for index in (0..<12).reversed() {
            try batch.add(
                ExportPage(
                    sample(
                        UInt8(index), total: 12, service: "Login \(index)",
                        kind: index == 4 ? 1 : 2, key: "sample-\(index)")))
        }
        let selection = Set(batch.accounts.filter { $0.service != "Login 7" }.map(\.id))
        let groups = batch.groups(selecting: selection)
        XCTAssertEqual(groups.count, 1)
        let url = try XCTUnwrap(batch.handoffURL(for: XCTUnwrap(groups.first)))
        let imported = try ExportPage(url.absoluteString)
        let expected = [0, 1, 2, 3, 5, 6, 8, 9, 10, 11].map { batch.accounts[$0] }
        XCTAssertEqual(imported.accounts.map(\.service), expected.map(\.service))
        XCTAssertEqual(imported.accounts.map(\.username), expected.map(\.username))
        let date = Date(timeIntervalSince1970: 59)
        XCTAssertEqual(imported.accounts.map { $0.code(at: date) }, expected.map { $0.code(at: date) })
    }

    func testSelectionAndCombinedHandoff() throws {
        var batch = Batch()
        try batch.add(ExportPage(sample(1, total: 2, service: "Second")))
        try batch.add(ExportPage(sample(0, total: 2, service: "First")))
        XCTAssertTrue(batch.complete)
        XCTAssertEqual(batch.accounts.map(\.service), ["First", "Second"])
        XCTAssertTrue(batch.groups(selecting: []).isEmpty)
        let both = batch.groups(selecting: [0, 128])
        XCTAssertEqual(both.count, 1)
        let url = try XCTUnwrap(batch.handoffURL(for: both[0]))
        let decoded = try ExportPage(url.absoluteString)
        XCTAssertEqual(decoded.total, 1)
        XCTAssertEqual(decoded.index, 0)
        XCTAssertEqual(decoded.accounts.map(\.service), ["First", "Second"])
        let one = try XCTUnwrap(batch.handoffURL(for: batch.groups(selecting: [128])[0]))
        XCTAssertEqual(try ExportPage(one.absoluteString).accounts.map(\.service), ["Second"])
    }

    func testPreviewAgainstRFC6238() throws {
        let entry = try ExportPage(sample(digits: 2, key: "12345678901234567890")).accounts[0]
        XCTAssertEqual(entry.code(at: Date(timeIntervalSince1970: 59)), "94287082")
        XCTAssertEqual(entry.code(at: Date(timeIntervalSince1970: 1_111_111_109)), "07081804")
    }

    func testOversizedSelectionSplitsIntoBoundedImportsInOrder() throws {
        var batch = Batch()
        for i in 0..<110 {
            try batch.add(ExportPage(sample(UInt8(i), total: 110, service: "Long test service name \(i)")))
        }
        let groups = batch.groups(selecting: Set(batch.accounts.map(\.id)))
        XCTAssertGreaterThan(groups.count, 1)
        XCTAssertLessThan(groups.count, batch.accounts.count)
        var services: [String] = []
        for group in groups {
            XCTAssertLessThanOrEqual(group.count, 128)
            let url = try XCTUnwrap(batch.handoffURL(for: group))
            XCTAssertLessThanOrEqual(url.absoluteString.utf8.count, 8192)
            services += try ExportPage(url.absoluteString).accounts.map(\.service)
        }
        XCTAssertEqual(services, batch.accounts.map(\.service))
    }

    func testUnsupportedAccounts() throws {
        for value in [sample(kind: 1), sample(algorithm: 3), sample(digits: 4)] {
            var batch = Batch()
            try batch.add(ExportPage(value))
            XCTAssertTrue(batch.groups(selecting: [0]).isEmpty)
            XCTAssertNil(batch.handoffURL(for: batch.accounts))
        }
    }

    func testCorruptAndNonMigrationCodes() {
        for code in [
            "https://example.org", "otpauth://totp/foo", "otpauth-migration://offline?data=AQ==",
            sample(total: 0), sample(2, total: 2), sample(service: "bad\nname"),
            sample() + "&data=x", sample() + String(repeating: "1", count: 8193),
        ] {
            XCTAssertThrowsError(try ExportPage(code))
        }
        for data in [
            Data([0]), Data([10, 4, 2]), Data([8, 128]), Data(repeating: 255, count: 20),
            Data([8, 1, 8, 2]), Data([10]) + Message.varint(UInt64.max),
        ] {
            XCTAssertThrowsError(try Message(data))
        }
    }
}
