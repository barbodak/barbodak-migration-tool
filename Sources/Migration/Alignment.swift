import Vision

/// Directions are relative to the person facing the Mac. Vision's unmirrored
/// image has its origin at bottom left and its horizontal axis faces the user.
public struct PhoneAlignment: Equatable {
    public enum Horizontal { case left, right }
    public enum Vertical { case up, down }
    public let horizontal: Horizontal?
    public let vertical: Vertical?
    public var centered: Bool { horizontal == nil && vertical == nil }

    public init(bounds: CGRect) {
        let x = bounds.midX - 0.5
        let y = bounds.midY - 0.5
        horizontal = abs(x) < 0.055 ? nil : x < 0 ? .left : .right
        vertical = abs(y) < 0.085 ? nil : y < 0 ? .up : .down
    }
}

/// Keep guidance independent of reading. Never wait for alignment to accept a code.
public struct AlignmentTracker {
    private var candidate: PhoneAlignment?
    private var consecutive = 0
    public private(set) var current: PhoneAlignment?

    public init() {}

    public mutating func observe(_ bounds: CGRect?) {
        let next = bounds.map { PhoneAlignment(bounds: $0) }
        if next != candidate {
            candidate = next
            consecutive = 0
        }
        consecutive += 1
        if consecutive >= 2 { current = next }
    }

    /// Use a visible, upright phone screen as a fallback while the QR is out of focus.
    /// Ignore clipped rectangles, competing devices, and small background objects.
    public static func phone(in handler: VNImageRequestHandler, size: CGSize) -> CGRect? {
        let request = VNDetectRectanglesRequest()
        request.minimumAspectRatio = 0.37
        request.maximumAspectRatio = 0.59
        request.quadratureTolerance = 15
        request.minimumConfidence = 0.75
        request.minimumSize = 0.15
        request.maximumObservations = 4
        guard (try? handler.perform([request])) != nil else { return nil }
        return phoneBounds(request.results?.map(\.boundingBox) ?? [], size: size)
    }

    static func phoneBounds(_ candidates: [CGRect], size: CGSize) -> CGRect? {
        let visible = candidates.filter { rect in
            let ratio = rect.width * size.width / (rect.height * size.height)
            return (0.36...0.64).contains(ratio) && rect.height > 0.38
                && rect.minX > 0.01 && rect.maxX < 0.99 && rect.minY > 0.01 && rect.maxY < 0.99
        }
        guard let largest = visible.max(by: { $0.height < $1.height }),
            visible.allSatisfy({ abs($0.midX - largest.midX) < 0.05 && abs($0.midY - largest.midY) < 0.08 })
        else { return nil }
        return largest
    }
}
