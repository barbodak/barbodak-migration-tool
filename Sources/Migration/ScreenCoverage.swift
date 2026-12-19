import CoreVideo

/// An advisory cue only. A fixed-focus webcam can't measure distance or identify
/// a screen at point-blank range. Never gate decoding on this estimate.
public struct ScreenCoverage {
    private var reference: (brightness: Int, detail: Int)?
    private var streak = 0
    private var signaled = false
    private var away = 0

    public init() {}

    /// Returns true once per approach. Only scalar statistics survive this call.
    public mutating func entered(_ frame: CVPixelBuffer) -> Bool {
        guard CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_32BGRA,
            CVPixelBufferLockBaseAddress(frame, .readOnly) == kCVReturnSuccess
        else { return false }
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(frame) else { return false }
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(frame)
        let w = CVPixelBufferGetWidth(frame)
        let h = CVPixelBufferGetHeight(frame)
        // Sample the square around the lens axis, including its corners.
        let side = min(w, h) * 9 / 10
        let n = 36
        guard side >= n else { return false }
        var sum = 0
        var detail = 0
        var tiles = [Tile](repeating: Tile(), count: 9)
        for row in 0..<n {
            let y = (h - side) / 2 + (row * 2 + 1) * side / (2 * n)
            var last = 0
            for col in 0..<n {
                let x = (w - side) / 2 + (col * 2 + 1) * side / (2 * n)
                let i = y * stride + x * 4
                let b = Int(bytes[i])
                let g = Int(bytes[i + 1])
                let r = Int(bytes[i + 2])
                let light = (r + 2 * g + b) / 4
                let delta = col == 0 ? 0 : abs(light - last)
                let tile = row / 12 * 3 + col / 12
                tiles[tile].light += light
                tiles[tile].color += max(r, g, b) - min(r, g, b)
                tiles[tile].detail += delta
                sum += light
                detail += delta
                last = light
            }
        }
        let brightness = sum / (n * n)
        let texture = detail / (n * n)
        let neutral = tiles.filter { $0.color / 144 < 42 }
        // At very close range the modules blend together. Require a scene
        // change as well as defocus so a stationary white wall won't trigger.
        let changed = reference.map { brightness - $0.brightness > 35 || $0.detail - texture > 10 } ?? false
        let diffuse =
            changed && brightness > 82 && neutral.count == 9
            && neutral.allSatisfy { $0.light / 144 > 52 && $0.detail / 144 < 16 }
        // A large, still-resolved QR has alternating dark/light patches throughout.
        let patterned = neutral.count == 9 && neutral.filter { $0.detail / 144 > 34 }.count >= 8
        if signaled {
            // Require a sustained release. One noisy frame shouldn't start a new pass.
            away = diffuse || patterned ? 0 : away + 1
            if away >= 5 {
                self = ScreenCoverage()
                reference = (brightness, texture)
            }
            return false
        }
        if diffuse || patterned {
            streak += 1
        } else {
            streak = 0
            // Follow the room slowly so a gradual approach still stands out.
            if let prior = reference {
                reference = ((7 * prior.brightness + brightness + 4) / 8, (7 * prior.detail + texture + 4) / 8)
            } else if brightness > 12 {
                reference = (brightness, texture)
            }
        }
        signaled = streak >= 3
        return signaled
    }

    private struct Tile {
        var light = 0
        var color = 0
        var detail = 0
    }
}
