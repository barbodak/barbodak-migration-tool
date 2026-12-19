import AVFoundation
import Migration
import Vision

final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "barbodak.migration.camera", qos: .userInitiated)
    private var lastFrame = 0.0
    private var lastValue: String?
    private var deliver: ((Result<ExportPage, ScanError>) -> Void)?
    private var coverage = ScreenCoverage()
    private var onCover: (() -> Void)?
    private var tracker = AlignmentTracker()
    private var lastAlignment = 0.0
    private var onAlignment: ((PhoneAlignment?) -> Void)?
    private var failure: (() -> Void)?
    private var observers: [NSObjectProtocol] = []

    func start(
        deviceID: String?, onPage: @escaping (Result<ExportPage, ScanError>) -> Void,
        covered: @escaping () -> Void, alignment: @escaping (PhoneAlignment?) -> Void,
        failed: @escaping () -> Void
    ) {
        queue.async { [self] in
            closeSession()
            let device =
                deviceID.flatMap { AVCaptureDevice(uniqueID: $0) } ?? AVCaptureDevice.default(for: .video)
            guard let device, let input = try? AVCaptureDeviceInput(device: device) else {
                failed()
                return
            }
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.setSampleBufferDelegate(self, queue: queue)
            session.beginConfiguration()
            if session.canSetSessionPreset(.high) { session.sessionPreset = .high }
            guard session.canAddInput(input) else {
                session.commitConfiguration()
                failed()
                return
            }
            session.addInput(input)
            guard session.canAddOutput(output) else {
                session.commitConfiguration()
                closeSession()
                failed()
                return
            }
            session.addOutput(output)
            if let connection = output.connection(with: .video), connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
            session.commitConfiguration()
            deliver = onPage
            onCover = covered
            onAlignment = alignment
            failure = failed
            for notification in [
                AVCaptureSession.runtimeErrorNotification, AVCaptureSession.wasInterruptedNotification,
            ] {
                observers.append(
                    NotificationCenter.default.addObserver(forName: notification, object: session, queue: nil) {
                        [weak self] _ in self?.queue.async { [weak self] in self?.failure?() }
                    })
            }
            session.startRunning()
            if !session.isRunning { failed() }
        }
    }

    func stop() { queue.async { [self] in closeSession() } }
    private func closeSession() {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        coverage = ScreenCoverage()
        tracker = AlignmentTracker()
        onAlignment = nil
        onCover = nil
        failure = nil
        deliver = nil
        lastValue = nil
        if session.isRunning { session.stopRunning() }
        for output in session.outputs { session.removeOutput(output) }
        for input in session.inputs { session.removeInput(input) }
    }

    func captureOutput(
        _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let now = CACurrentMediaTime()
        guard now - lastFrame > 0.045, let deliver else { return }
        lastFrame = now
        autoreleasepool {
            let handler = VNImageRequestHandler(cmSampleBuffer: sampleBuffer)
            let qr = QRReader.detect(handler)
            guard let text = qr?.payloadStringValue else {
                lastValue = nil
                guard let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
                if coverage.entered(pixels) {
                    tracker = AlignmentTracker()
                    onCover?()
                } else if now - lastAlignment >= 0.14 {
                    lastAlignment = now
                    let size = CGSize(
                        width: CVPixelBufferGetWidth(pixels), height: CVPixelBufferGetHeight(pixels))
                    let old = tracker.current
                    tracker.observe(qr?.boundingBox ?? AlignmentTracker.phone(in: handler, size: size))
                    if tracker.current != old { onAlignment?(tracker.current) }
                }
                return
            }
            tracker = AlignmentTracker()
            coverage = ScreenCoverage()
            guard lastValue != text else { return }
            lastValue = text
            do { deliver(.success(try ExportPage(text))) } catch {
                deliver(.failure(error as? ScanError ?? .invalid))
            }
        }
    }
}
