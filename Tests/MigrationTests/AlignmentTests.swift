import CoreImage
import Vision
import XCTest

@testable import Migration

final class AlignmentTests: XCTestCase {
    let size = CGSize(width: 1280, height: 720)

    func testPhysicalDirectionsFromUnmirroredCamera() {
        for (x, expectedX) in [(0.23, PhoneAlignment.Horizontal.left), (0.78, .right)] {
            for (y, expectedY) in [(0.28, PhoneAlignment.Vertical.up), (0.68, .down)] {
                let direction = PhoneAlignment(bounds: CGRect(x: x - 0.1, y: y - 0.25, width: 0.2, height: 0.5))
                XCTAssertEqual(direction.horizontal, expectedX)
                XCTAssertEqual(direction.vertical, expectedY)
            }
        }
        XCTAssertTrue(PhoneAlignment(bounds: CGRect(x: 0.39, y: 0.24, width: 0.2, height: 0.6)).centered)
    }

    func testClippedAmbiguousAndBackgroundRects() {
        let phone = CGRect(x: 0.2, y: 0.2, width: 0.16, height: 0.6)
        XCTAssertEqual(AlignmentTracker.phoneBounds([phone], size: size), phone)
        XCTAssertNil(AlignmentTracker.phoneBounds([phone.offsetBy(dx: 0, dy: -0.2)], size: size))
        XCTAssertNil(AlignmentTracker.phoneBounds([phone, phone.offsetBy(dx: 0.4, dy: 0)], size: size))
        XCTAssertNil(
            AlignmentTracker.phoneBounds([CGRect(x: 0.2, y: 0.2, width: 0.56, height: 0.6)], size: size))
    }

    func testFlickerAndLostTarget() {
        var tracker = AlignmentTracker()
        let box = CGRect(x: 0.4, y: 0.2, width: 0.2, height: 0.6)
        tracker.observe(box)
        XCTAssertNil(tracker.current)
        tracker.observe(box)
        XCTAssertTrue(tracker.current?.centered == true)
        tracker.observe(box.offsetBy(dx: 0.2, dy: 0))
        XCTAssertTrue(tracker.current?.centered == true)
        tracker.observe(nil)
        tracker.observe(nil)
        XCTAssertNil(tracker.current)
    }

    func testDetectPhoneBeforeQRCodeIsReadable() throws {
        let frame = CGRect(origin: .zero, size: size)
        let phone = CIImage(color: .white).cropped(to: CGRect(x: 220, y: 50, width: 208, height: 454))
        let scene = phone.composited(over: CIImage(color: .black)).cropped(to: frame)
        let image = try XCTUnwrap(CIContext().createCGImage(scene, from: frame))
        let handler = VNImageRequestHandler(cgImage: image)
        XCTAssertNil(QRReader.read(handler))
        let bounds = try XCTUnwrap(AlignmentTracker.phone(in: handler, size: size))
        let direction = PhoneAlignment(bounds: bounds)
        XCTAssertEqual(direction.horizontal, .left)
        XCTAssertEqual(direction.vertical, .up)
    }

    func testReadableCodeNearEdgeDoesNotNeedRepositioning() throws {
        let frame = CGRect(origin: .zero, size: size)
        let message = "Synthetic QR test"
        let qr = try XCTUnwrap(
            CIFilter(
                name: "CIQRCodeGenerator",
                parameters: ["inputMessage": Data(message.utf8)])?.outputImage)
        let moved = qr.transformed(by: CGAffineTransform(scaleX: 9, y: 9)).transformed(
            by: CGAffineTransform(translationX: 45, y: 110))
        let scene = moved.composited(over: CIImage(color: .white)).cropped(to: frame)
        let image = try XCTUnwrap(CIContext().createCGImage(scene, from: frame))
        XCTAssertEqual(QRReader.read(VNImageRequestHandler(cgImage: image)), message)
    }
}
