import AppKit
import SwiftUI

// Use the physical display edge. visibleFrame excludes the menu bar and the camera.
struct Notch {
    let center: CGFloat
    let top: CGFloat
    let cameraWidth: CGFloat
    let barHeight: CGFloat
    let width: CGFloat
    let guideScale: CGFloat
    let builtIn: Bool

    init(_ screen: NSScreen) {
        let frame = screen.frame
        top = frame.maxY
        let display =
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
            ?? CGMainDisplayID()
        builtIn = CGDisplayIsBuiltin(display) != 0
        // Reserve about 100 mm around the lens for the handset and case.
        // Leave the two instructions outside this area even on scaled displays.
        let mm = CGDisplayScreenSize(display).width
        let spacing = mm > 0 ? 100 * frame.width / mm : 500
        width = min(frame.width - 44, max(340, min(740, spacing)) + 456).rounded(.down)
        guideScale = min(spacing / 100, (width - 428) / 96, (frame.height - 110) / 96)
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea,
            right.minX > left.maxX, screen.safeAreaInsets.top > 0
        {
            center = (left.maxX + right.minX) / 2
            cameraWidth = right.minX - left.maxX
            barHeight = screen.safeAreaInsets.top
        } else {
            center = frame.midX
            cameraWidth = 174
            barHeight = 32
        }
    }

    static var preferredScreen: NSScreen? {
        NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 && $0.auxiliaryTopLeftArea != nil })
            ?? NSScreen.screens.first(where: { Notch($0).builtIn })
            ?? NSScreen.main ?? NSScreen.screens.first
    }

    static let ear: CGFloat = 12

    func height(_ stage: Flow.Stage) -> CGFloat {
        switch stage {
        case .permission, .guide, .select: return 254
        case .done: return 239
        case .scan: return ceil(max(270, guideScale * 87 + 32))
        case .review: return 392
        case .transfer: return 239
        }
    }

    func rect(_ stage: Flow.Stage, compact: Bool, initial: Bool = false) -> CGRect {
        let w =
            ceil((initial ? cameraWidth : compact ? cameraWidth + 78 : width) / 2) * 2 + 2
            * Self.ear
        let h = barHeight + (compact ? 0 : height(stage))
        return CGRect(x: center - w / 2, y: top - h, width: w, height: h)
    }
}

// The upper corners curve out into the bezel. Only the lower corners curve inward.
struct Shell: Shape {
    func path(in rect: CGRect) -> Path {
        let e = Notch.ear
        let h = rect.height
        let w = rect.width
        let radius = min(25, 10 + max(0, h - 32) * 0.1)
        var p = Path()
        p.move(to: .zero)
        p.addQuadCurve(to: CGPoint(x: e, y: e), control: CGPoint(x: e, y: 0))
        p.addLine(to: CGPoint(x: e, y: h - radius))
        p.addCurve(
            to: CGPoint(x: e + radius, y: h), control1: CGPoint(x: e, y: h - 0.32 * radius),
            control2: CGPoint(x: e + 0.32 * radius, y: h))
        p.addLine(to: CGPoint(x: w - e - radius, y: h))
        p.addCurve(
            to: CGPoint(x: w - e, y: h - radius), control1: CGPoint(x: w - e - 0.32 * radius, y: h),
            control2: CGPoint(x: w - e, y: h - 0.32 * radius))
        p.addLine(to: CGPoint(x: w - e, y: e))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - e, y: 0))
        p.closeSubpath()
        return p
    }
}
