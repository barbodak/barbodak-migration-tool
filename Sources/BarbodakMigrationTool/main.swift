import AppKit
import Combine
import Migration
import SwiftUI

final class Panel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        // AppKit normally moves panels below the menu bar.
        frameRect
    }
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { NSApp.terminate(nil) }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "q" {
            NSApp.terminate(nil)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

@MainActor
final class Delegate: NSObject, NSApplicationDelegate {
    let flow = Flow()
    var window: Panel!
    var observer: AnyCancellable?
    var timer: Timer?
    var notch: Notch!
    var host: NSHostingView<Island>!

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let screen = Notch.preferredScreen else {
            NSApp.terminate(nil)
            return
        }
        notch = Notch(screen)
        let start = notch.rect(flow.stage, compact: true, initial: true)
        flow.collapsed = true
        window = Panel(
            contentRect: start, styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 1)
        window.isMovable = false
        window.animationBehavior = .none
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.sharingType = .none
        host = NSHostingView(rootView: Island(flow: flow, notch: notch))
        host.sizingOptions = []
        window.contentView = host
        window.setFrame(start, display: true)
        observer = flow.$collapsed.combineLatest(flow.$stage).dropFirst().sink { [weak self] compact, stage in
            self?.resize(compact, stage: stage)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(sleep),
            name: NSWorkspace.screensDidSleepNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(wake),
            name: NSWorkspace.screensDidWakeNotification, object: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) { [weak self] in self?.flow.collapsed = false }
        #if DEBUG
            if flow.demo && CommandLine.arguments.contains("--snapshots") {
                window.alphaValue = 0
                window.ignoresMouseEvents = true
                window.orderFront(nil)
                snapshots()
                return
            }
        #endif
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        if flow.stage == .permission && !flow.denied {
            flow.requestPermission()
        }
    }

    func resize(_ compact: Bool, stage: Flow.Stage) {
        timer?.invalidate()
        let start = window.frame
        let end = notch.rect(stage, compact: compact)
        guard start != end else { return }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            window.setFrame(end, display: true)
            return
        }
        let began = CACurrentMediaTime()
        let opening = start.height <= notch.barHeight + 1 && !compact
        let duration = opening ? 0.53 : compact ? 0.28 : 0.32
        let timer = Timer(timeInterval: 1 / 120, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else {
                    timer.invalidate()
                    return
                }
                let t = min(1, (CACurrentMediaTime() - began) / duration)
                // Spread around the lens first, then lower the bottom edge. Reverse when closing.
                let x = opening ? min(1, t * 1.95) : compact ? max(0, (t - 0.42) / 0.58) : t
                let y = opening ? max(0, (t - 0.15) / 0.85) : compact ? min(1, t * 1.35) : t
                let fx = x * x * (3 - 2 * x)
                let fy = compact ? y * y * (3 - 2 * y) : 1 + 2.1 * pow(y - 1, 3) + 1.1 * pow(y - 1, 2)
                let w = round(start.width + (end.width - start.width) * fx)
                let h = round(start.height + (end.height - start.height) * fy)
                let rect = NSRect(x: end.midX - w / 2, y: end.maxY - h, width: w, height: h)
                self.window.setFrame(t == 1 ? end : rect, display: true)
                if t == 1 {
                    timer.invalidate()
                    self.window.invalidateShadow()
                }
            }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }
    @objc func sleep() { flow.pause(true) }
    @objc func wake() { flow.pause(false) }
    func applicationDidBecomeActive(_ notification: Notification) {
        if flow.stage == .permission && flow.denied { flow.requestPermission() }
    }
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        guard let window, let screen = Notch.preferredScreen else { return }
        timer?.invalidate()
        notch = Notch(screen)
        host.rootView = Island(flow: flow, notch: notch)
        window.setFrame(notch.rect(flow.stage, compact: flow.collapsed), display: true)
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if flow.collapsed { flow.toggle() }
        window.makeKeyAndOrderFront(nil)
        return true
    }
    func applicationWillTerminate(_ notification: Notification) { flow.stop() }

    #if DEBUG
        // Snapshot the demo window only, with no permission to access the camera or Passwords.
        func snapshots() {
            _ = Task {
                for i in 0...9 {
                    try await Task.sleep(for: .milliseconds(i == 0 ? 850 : 590))
                    let view = window.contentView!
                    let target = notch.rect(flow.stage, compact: flow.collapsed)
                    if !flow.collapsed && target.width != notch.rect(.scan, compact: false).width {
                        print("Expanded width changed during walkthrough")
                        exit(1)
                    }
                    guard window.frame == target else {
                        print("Expected", target, "got", window.frame)
                        exit(1)
                    }
                    print("Demo", i, window.frame)
                    let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
                    view.cacheDisplay(in: view.bounds, to: bitmap)
                    try bitmap.representation(using: .png, properties: [:])!.write(
                        to: URL(fileURLWithPath: ".build/demo-\(i).png"))
                    if i < 3 {
                        let times = [[830, 1600], [1000, 1700, 1000], [1850, 1100, 1100, 1100, 1100]]
                        for (frame, delay) in times[i].enumerated() {
                            try await Task.sleep(for: .milliseconds(delay))
                            view.cacheDisplay(in: view.bounds, to: bitmap)
                            try bitmap.representation(using: .png, properties: [:])!.write(
                                to: URL(fileURLWithPath: ".build/demo-\(i)-\(frame).png"))
                        }
                    }
                    switch i {
                    case 0: flow.stage = .select
                    case 1: flow.scan()
                    case 2, 3: flow.receive(.success(try ExportPage(Samples.pages[i - 2])))
                    case 4: flow.beginTransfer()
                    case 5:
                        precondition(flow.groups.count == 5 && flow.current.first?.service == "GitHub")
                        flow.send()
                        precondition(flow.position == 0 && !flow.collapsed)
                        flow.toggle()
                    case 6:
                        flow.toggle()
                        for account in flow.eligible.dropFirst() {
                            flow.advance()
                            precondition(flow.current == [account] && !flow.collapsed)
                            try await Task.sleep(for: .milliseconds(450))
                            let header = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
                            view.cacheDisplay(in: view.bounds, to: header)
                            try header.representation(using: .png, properties: [:])!.write(
                                to: URL(fileURLWithPath: ".build/demo-transfer-\(flow.position).png"))
                        }
                        flow.advance()
                        precondition(flow.stage == .done && flow.groups.isEmpty && flow.batch.pages.isEmpty)
                    case 7: flow.stage = .permission
                    case 8: flow.denied = true
                    default: NSApp.terminate(nil)
                    }
                }
            }
        }
    #endif
}

if CommandLine.arguments.contains("--version") {
    print("Barbodak’s Migration Tool 0.1.0")
} else if !CommandLine.arguments.contains("--demo")
    && Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") == nil
{
    print("Use make run to launch the camera-enabled app, or make demo for sample data.")
    exit(1)
} else {
    MainActor.assumeIsolated {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = Delegate()
        app.delegate = delegate
        app.run()
    }
}
