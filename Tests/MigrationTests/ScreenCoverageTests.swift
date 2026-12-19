import CoreImage
import CoreVideo
import XCTest

@testable import Migration

final class ScreenCoverageTests: XCTestCase {
    let area = CGRect(x: 0, y: 0, width: 640, height: 360)
    let context = CIContext(options: [.useSoftwareRenderer: true])
    let room = CIImage(color: CIColor(red: 0.18, green: 0.15, blue: 0.1))
    let white = CIImage(color: .white)

    func buffer(_ image: CIImage) throws -> CVPixelBuffer {
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            nil, Int(area.width), Int(area.height),
            kCVPixelFormatType_32BGRA, nil, &pixelBuffer)
        XCTAssertEqual(status, kCVReturnSuccess)
        let result = try XCTUnwrap(pixelBuffer)
        context.render(image.cropped(to: area), to: result)
        return result
    }

    func testBlankWallAndDarkRoomDoNotSignal() throws {
        for scene in [room, white, CIImage(color: .black)] {
            let frame = try buffer(scene)
            var detector = ScreenCoverage()
            for _ in 0..<12 { XCTAssertFalse(detector.entered(frame)) }
        }
    }

    func testPartialCoverageAndFlashDoNotSignal() throws {
        var detector = ScreenCoverage()
        let background = try buffer(room)
        let flash = try buffer(white)
        let partial = try buffer(
            white.cropped(to: CGRect(x: 250, y: 0, width: 140, height: 360)).composited(over: room))
        for _ in 0..<4 {
            XCTAssertFalse(detector.entered(background))
            XCTAssertFalse(detector.entered(flash))
            XCTAssertFalse(detector.entered(flash))
        }
        for _ in 0..<8 { XCTAssertFalse(detector.entered(partial)) }
    }

    func testRepeatPassesAfterReleaseButNotDuringBriefOcclusion() throws {
        let background = try buffer(room)
        let phone = try buffer(white)
        var detector = ScreenCoverage()
        for _ in 0..<4 {
            for _ in 0..<12 { XCTAssertFalse(detector.entered(background)) }
            XCTAssertFalse(detector.entered(phone))
            XCTAssertFalse(detector.entered(phone))
            XCTAssertTrue(detector.entered(phone))
            for _ in 0..<3 { XCTAssertFalse(detector.entered(background)) }
            for _ in 0..<20 { XCTAssertFalse(detector.entered(phone)) }
        }
    }

    func testGradualApproach() throws {
        var detector = ScreenCoverage()
        var cues = 0
        for level in stride(from: 40, through: 180, by: 10) {
            let v = CGFloat(level) / 255
            let frame = try buffer(CIImage(color: CIColor(red: v, green: v, blue: v)))
            if detector.entered(frame) { cues += 1 }
        }
        XCTAssertEqual(cues, 1)
    }

    func testOversizedCodeAndDefocusedScreenSignalOnlyOnce() throws {
        let qr = try XCTUnwrap(
            CIFilter(
                name: "CIQRCodeGenerator",
                parameters: ["inputMessage": Data(repeating: 49, count: 260)])?.outputImage)
        let zoomed = qr.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let centered = zoomed.transformed(
            by: CGAffineTransform(
                translationX: area.midX - zoomed.extent.midX, y: area.midY - zoomed.extent.midY))
        for image in [centered, centered.applyingGaussianBlur(sigma: 24)] {
            var detector = ScreenCoverage()
            let frame = try buffer(image)
            XCTAssertFalse(detector.entered(try buffer(room)))
            XCTAssertFalse(detector.entered(frame))
            XCTAssertFalse(detector.entered(frame))
            XCTAssertTrue(detector.entered(frame))
            for _ in 0..<8 { XCTAssertFalse(detector.entered(frame)) }
        }
    }
}
