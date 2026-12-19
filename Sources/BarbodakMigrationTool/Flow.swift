import AVFoundation
import AppKit
import Migration
import SwiftUI

@MainActor
final class Flow: ObservableObject {
    enum Stage: Int {
        case permission = -1
        case guide, select, scan, review, transfer, done
    }
    @Published var stage: Stage = .guide
    @Published var collapsed = false
    @Published var batch = Batch()
    @Published var selected = Set<Int>()
    @Published var hint: String?
    @Published var denied = false
    enum Cue { case place, pull, steady, retry }
    @Published var alignment: PhoneAlignment?
    @Published private(set) var cue: Cue = .place
    private var pacing: Task<Void, Never>?
    @Published var cameraFailed = false
    @Published var devices: [AVCaptureDevice] = []
    @Published var deviceID: String?
    @Published var inFlight = false
    @Published var sent = false
    @Published var combined = false
    @Published private(set) var groups: [[Account]] = []
    @Published var position = 0
    let demo = CommandLine.arguments.contains("--demo")
    let camera = Camera()
    private var generation = 0
    private var paused = false
    var eligible: [Account] { batch.accounts.filter { $0.unsupported == nil } }
    var current: [Account] { groups.indices.contains(position) ? groups[position] : [] }

    init() {
        guard !demo else { return }
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status != .authorized {
            stage = .permission
            denied = status != .notDetermined
        }
    }

    func requestPermission() {
        guard !demo, stage == .permission else { return }
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            Task { @MainActor [weak self] in
                guard let self, self.stage == .permission else { return }
                self.denied = !granted
                if granted { self.stage = .guide }
            }
        }
    }

    var usesBuiltInCamera: Bool {
        demo || devices.first(where: { $0.uniqueID == deviceID })?.deviceType == .builtInWideAngleCamera
    }

    func reset(to destination: Stage = .guide) {
        stop()
        stage = destination
        batch = Batch()
        selected = []
        combined = false
        groups = []
        position = 0
        sent = false
        inFlight = false
        hint = nil
        denied = false
        cameraFailed = false
    }
    func stop() {
        pacing?.cancel()
        cue = .place
        alignment = nil
        generation += 1
        camera.stop()
    }
    func toggle() {
        collapsed.toggle()
        if stage == .scan {
            if collapsed { stop() } else { scan() }
        }
    }
    func scan() {
        stage = .scan
        hint = nil
        denied = false
        cameraFailed = false
        stop()
        guard !demo, !collapsed, !paused else { return }
        let token = generation
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            Task { @MainActor [weak self] in
                guard let self, self.generation == token else { return }
                guard granted else {
                    self.denied = true
                    return
                }
                let discovery = AVCaptureDevice.DiscoverySession(
                    deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera],
                    mediaType: .video, position: .unspecified)
                self.devices = discovery.devices
                if !self.devices.contains(where: { $0.uniqueID == self.deviceID }) {
                    self.deviceID =
                        (self.devices.first { $0.deviceType == .builtInWideAngleCamera }
                        ?? self.devices.first)?.uniqueID
                }
                self.camera.start(deviceID: self.deviceID) { [weak self] result in
                    Task { @MainActor [weak self] in
                        guard let self, self.generation == token else { return }
                        self.receive(result)
                    }
                } covered: { [weak self] in
                    Task { @MainActor [weak self] in
                        guard let self, self.generation == token else { return }
                        self.beginPull()
                    }
                } alignment: { [weak self] direction in
                    Task { @MainActor [weak self] in
                        guard let self, self.generation == token else { return }
                        self.alignment = direction
                    }
                } failed: { [weak self] in
                    Task { @MainActor [weak self] in
                        guard let self, self.generation == token else { return }
                        self.stop()
                        self.cameraFailed = true
                    }
                }
            }
        }
    }
    // Keep decoding throughout the gesture. These cues only pace the user.
    func beginPull() {
        guard stage == .scan, !collapsed, !paused, cue != .pull else { return }
        pacing?.cancel()
        hint = nil
        alignment = nil
        cue = .pull
        if !demo { NSSound(named: "Tink")?.play() }
        pacing = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(1))
                self?.cue = .steady
                try await Task.sleep(for: .milliseconds(1500))
                self?.cue = .retry
            } catch { return }
        }
    }

    func pause(_ value: Bool) {
        paused = value
        if stage == .scan && !collapsed {
            if value { stop() } else { scan() }
        }
    }
    func receive(_ result: Result<ExportPage, ScanError>) {
        alignment = nil
        do {
            let page = try result.get()
            let added = try batch.add(page)
            pacing?.cancel()
            cue = .place
            hint = nil
            guard added else { return }
            if !demo { NSSound(named: "Pop")?.play() }
            if batch.complete {
                stop()
                selected = Set(eligible.map(\.id))
                stage = .review
            }
        } catch {
            pacing?.cancel()
            cue = .place
            switch error as? ScanError {
            case .differentBatch, .conflict: hint = "Different export. Go back to start over."
            case .wrongQR: hint = "Scan an export from Google Authenticator."
            default: hint = "Can’t read this export. Try a new QR code."
            }
        }
    }

    func beginTransfer() {
        guard !inFlight else { return }
        groups = batch.groups(selecting: selected, combined: combined && selected.count > 1)
        guard !groups.isEmpty else { return }
        position = 0
        sent = false
        hint = nil
        stage = .transfer
        send()
    }
    func send() {
        guard !inFlight, !current.isEmpty else { return }
        hint = nil
        if demo {
            sent = true
            return
        }
        let url: URL?
        if current.count == 1 {
            url = current.first?.setupURL()
        } else {
            url = batch.handoffURL(for: current)
        }
        // Never route a setup key to a third-party default URL handler.
        let passwords = URL(fileURLWithPath: "/System/Applications/Passwords.app")
        guard let url, Bundle(url: passwords)?.bundleIdentifier == "com.apple.Passwords" else {
            hint = "Apple Passwords is unavailable."
            return
        }
        let token = generation
        inFlight = true
        let options = NSWorkspace.OpenConfiguration()
        options.addsToRecentItems = false
        NSWorkspace.shared.open([url], withApplicationAt: passwords, configuration: options) {
            [weak self] app, error in
            let opened = app != nil && error == nil
            Task { @MainActor in
                guard let self, self.generation == token else { return }
                self.inFlight = false
                self.sent = opened
                // Opening the URL doesn't tell us whether the user saved the code.
                // Keep the header unchanged until the user explicitly advances.
                if !opened { self.hint = "Couldn’t open Passwords. Try again." }
            }
        }
    }
    func advance() {
        guard stage == .transfer, sent, !inFlight, !current.isEmpty else { return }
        if position + 1 == groups.count {
            reset(to: .done)
        } else {
            position += 1
            sent = false
            send()
        }
    }
    func returnToReview() {
        guard !inFlight else { return }
        // Preserve the current and remaining selections, excluding completed steps.
        for group in groups.prefix(position) {
            selected.subtract(group.map(\.id))
        }
        stage = .review
        position = 0
        groups = []
        combined = false
        sent = false
        hint = nil
    }
}
