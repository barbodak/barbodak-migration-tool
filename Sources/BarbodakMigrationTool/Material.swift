import SwiftUI

// Fade the light into black before it reaches the camera or the main text.
// A single cached monochrome image keeps the app still when the panel is idle.
struct Housing: View {
    private static let light: CGImage? = {
        let width = 796
        let height = 432
        var state: UInt32 = 0x4cf6215
        var pixels = [UInt8](repeating: 0, count: width * height)
        for row in 0..<height {
            let y = Double(row) / 2 - 32
            let fade = min(1, max(0, y / 27)) * min(1, max(0, (168 - y) / 48))
            for col in 0..<width {
                let x = (Double(col) / 2 - 350) / 100
                let d = y - 45 - 57 * x - 15 * x * x
                let ribbon = exp(-abs(d) / (d < 0 ? 21 : 7)) * exp(-x * x * 1.6)
                let haze = exp(-pow((d + 16) / 53, 2) - pow((x - 0.18) / 1.15, 2))
                state = state &* 1_664_525 &+ 1_013_904_223
                let grain = Double(state >> 16) / 65535 - 0.5
                let value = fade * (7 + 34 * haze + 75 * ribbon + grain * (4 + 17 * haze + 22 * ribbon))
                pixels[row * width + col] = UInt8(max(0, min(255, value)))
            }
        }
        guard let space = CGColorSpace(name: CGColorSpace.genericGrayGamma2_2),
            let provider = CGDataProvider(data: Data(pixels) as CFData)
        else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
            space: space, bitmapInfo: CGBitmapInfo(rawValue: 0), provider: provider,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }()

    var body: some View {
        GeometryReader { geo in
            Color.black.overlay(alignment: .top) {
                if let light = Self.light {
                    Image(decorative: light, scale: 2).resizable()
                        .frame(width: geo.size.width, height: 216)
                        .opacity(min(1, max(0, (geo.size.height - 32) / 120)))
                }
            }.overlay {
                Shell().stroke(.white.opacity(0.13), lineWidth: 1).mask {
                    LinearGradient(colors: [.clear, .white], startPoint: .top, endPoint: .bottom)
                }
            }
        }.allowsHitTesting(false)
    }
}
