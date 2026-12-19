import Vision

public enum QRReader {
    public static func detect(_ handler: VNImageRequestHandler) -> VNBarcodeObservation? {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        guard (try? handler.perform([request])) != nil else { return nil }
        let items = request.results ?? []
        // A readable export wins even at the edge of the frame.
        return items.first { $0.payloadStringValue?.hasPrefix("otpauth-migration://") == true }
            ?? items.max { $0.boundingBox.height < $1.boundingBox.height }
    }

    public static func read(_ handler: VNImageRequestHandler) -> String? {
        detect(handler)?.payloadStringValue
    }
}
