import SwiftUI

/// The phone continues above the display. Align its midpoint with the lens and
/// allow different phone lengths in the shaded band below the centerline.
struct PlacementGuide: View {
    let notch: Notch
    var body: some View {
        Canvas { context, size in
            let mm = notch.guideScale
            let x = size.width / 2
            let lens = notch.barHeight / 2
            let halfWidth = 37 * mm
            let bottom = lens + 76 * mm
            let band = CGRect(x: x - 43 * mm, y: lens + 66 * mm, width: 86 * mm, height: 20 * mm)

            func line(_ a: CGPoint, _ b: CGPoint, alpha: Double, width: CGFloat = 1, dash: [CGFloat] = []) {
                var path = Path()
                path.move(to: a)
                path.addLine(to: b)
                context.stroke(
                    path, with: .color(.white.opacity(alpha)),
                    style: StrokeStyle(lineWidth: width, lineCap: .round, dash: dash))
            }

            let device = Path(
                roundedRect: CGRect(
                    x: x - halfWidth, y: lens - 76 * mm,
                    width: halfWidth * 2, height: 152 * mm),
                cornerRadius: 9 * mm, style: .continuous)
            context.fill(
                device,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(white: 0.095), Color(white: 0.025), Color(white: 0.07),
                    ]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: bottom)))
            context.stroke(device, with: .color(.white.opacity(0.52)), lineWidth: 1.4)
            context.fill(Path(roundedRect: band, cornerRadius: 3 * mm), with: .color(.white.opacity(0.07)))

            line(
                CGPoint(x: x, y: notch.barHeight + 30), CGPoint(x: x, y: bottom - 10),
                alpha: 0.38, dash: [3, 5])
            context.draw(
                Text(Image(systemName: "arrow.up")).font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white), at: CGPoint(x: x, y: notch.barHeight + 13))
            for sign: CGFloat in [-1, 1] {
                let edge = x + sign * halfWidth
                line(
                    CGPoint(x: x + sign * (notch.cameraWidth / 2 + 5), y: lens),
                    CGPoint(x: x + sign * 45 * mm, y: lens), alpha: 0.48, dash: [3, 4])
                line(CGPoint(x: edge, y: lens - 6), CGPoint(x: edge, y: lens + 6), alpha: 1, width: 2)
                for tick in -2...2 {
                    let y = bottom + CGFloat(tick) * 5 * mm
                    line(
                        CGPoint(x: x + sign * 42 * mm, y: y),
                        CGPoint(x: x + sign * (tick == 0 ? 37 : 40) * mm, y: y),
                        alpha: tick == 0 ? 1 : 0.45, width: tick == 0 ? 1.5 : 1)
                }
                context.draw(
                    Text(Image(systemName: sign < 0 ? "chevron.right" : "chevron.left"))
                        .font(.system(size: 14, weight: .medium)).foregroundColor(.white),
                    at: CGPoint(x: edge + sign * 6 * mm, y: lens + 34 * mm))
            }
            line(CGPoint(x: x - 4 * mm, y: bottom), CGPoint(x: x + 4 * mm, y: bottom), alpha: 1, width: 2)
            line(CGPoint(x: x, y: bottom - 6), CGPoint(x: x, y: bottom + 6), alpha: 1, width: 1.5)
            context.draw(
                Text("Bottom edge").font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.72)), at: CGPoint(x: x, y: band.maxY + 13))
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
