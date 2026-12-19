import AVFoundation
import Migration
import SwiftUI

struct Island: View {
    @ObservedObject var flow: Flow
    let notch: Notch
    @State private var copied = false
    @State private var reveal = false
    @State private var selectionVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        GeometryReader { size in
            let width = notch.width
            let progress = min(
                1, max(0, (size.size.height - notch.barHeight) / min(115, notch.height(flow.stage))))
            VStack(spacing: 0) {
                if flow.collapsed {
                    Button {
                        flow.toggle()
                    } label: {
                        HStack {
                            Finder().stroke(lineWidth: 1.6).frame(width: 13, height: 13)
                            Spacer()
                            Image(systemName: "chevron.down").font(.system(size: 11, weight: .regular))
                        }.padding(.horizontal, 13).frame(width: notch.cameraWidth + 78, height: notch.barHeight)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Resume Barbodak’s Migration Tool").help(
                        "Resume Barbodak’s Migration Tool")
                } else {
                    HStack(spacing: 1) {
                        SmallButton(symbol: "minus", label: "Collapse") { flow.toggle() }
                        SmallButton(symbol: "xmark", label: "Quit Barbodak’s Migration Tool") {
                            NSApp.terminate(nil)
                        }
                    }.padding(.trailing, 13)
                        .frame(width: width, height: notch.barHeight, alignment: .trailing)
                        .opacity(min(1, max(0, (size.size.width - width + 18) / 38)))
                    Group {
                        switch flow.stage {
                        case .permission:
                            cameraAccess
                        case .guide:
                            instructions(export: false) { flow.stage = .select }
                        case .select, .scan: scan(panelHeight: size.size.height)
                        case .review: review
                        case .transfer: transfer
                        case .done: done
                        }
                    }
                    .padding(.horizontal, flow.stage == .scan || flow.stage == .select ? 0 : 14)
                    .frame(width: width - 48, height: notch.height(flow.stage) - 20, alignment: .top)
                    .id(flow.stage == .scan ? Flow.Stage.select : flow.stage)
                    .transition(.opacity).opacity(progress)
                    .animation(reduce ? nil : .easeOut(duration: 0.18), value: flow.stage)
                }
            }.frame(width: size.size.width, height: size.size.height, alignment: .top)
        }
        .ignoresSafeArea()
        .foregroundStyle(.white).background { Housing() }
        .clipShape(Shell())
        .preferredColorScheme(.dark)
        .onChange(of: flow.stage) { _, _ in reveal = false }
        .onChange(of: flow.collapsed) { _, _ in reveal = false }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            reveal = false
        }
    }

    private var back: some View {
        SmallButton(symbol: "arrow.left", label: flow.stage == .review ? "Start over" : "Back") {
            switch flow.stage {
            case .select: flow.stage = .guide
            case .scan: flow.reset(to: .select)
            case .review: flow.reset()
            case .transfer: flow.returnToReview()
            default: break
            }
        }.disabled(flow.inFlight)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 29, design: .serif)).tracking(-0.8)
            .lineLimit(1).minimumScaleFactor(0.82)
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.system(size: 15)).lineSpacing(3)
            .foregroundStyle(.white.opacity(0.73))
            .multilineTextAlignment(.center).frame(maxWidth: 460).fixedSize(horizontal: false, vertical: true)
    }

    private var stepNumber: some View {
        HStack(spacing: 4) {
            ForEach(0..<4, id: \.self) { i in
                Capsule().fill(i <= flow.stage.rawValue ? Color(white: 0.93) : Color.white.opacity(0.19))
                    .frame(width: 14, height: 3)
            }
        }.accessibilityElement(children: .ignore).accessibilityLabel("Step \(flow.stage.rawValue+1) of 4")
    }

    private func instructions(export: Bool, next: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 22) {
                heading(export ? "Choose your accounts" : "Open Google Authenticator")
                    .fontWeight(.regular)
                Spacer(minLength: 0)
                PhoneGuide(export: export)
                    .scaleEffect(min(1.25, notch.width / 700))
                    .frame(width: min(320, notch.width * 0.37))
            }.frame(maxHeight: .infinity)
                .padding(.horizontal, max(0, (notch.width - 780) / 4))
            HStack(spacing: 10) {
                if export { back }
                stepNumber
                Spacer()
                Primary(name: export ? "Scan" : "Next", action: next)
            }.padding(.trailing, -9).padding(.bottom, -6)
        }
    }

    private func navigation(_ title: String) -> some View {
        HStack {
            back
            Spacer()
        }.overlay { heading(title).padding(.horizontal, 28) }
    }
    private var cameraAccess: some View {
        VStack(spacing: 14) {
            Spacer()
            heading(flow.cameraFailed ? "Camera unavailable" : "Allow camera access")
            if flow.denied {
                caption("Enable this app in System Settings under Privacy & Security → Camera.")
                Button("Open camera settings") {
                    NSWorkspace.shared.open(
                        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
                }.buttonStyle(Secondary())
            } else if flow.cameraFailed {
                caption("Connect a camera or close other apps using it, then try again.")
            } else {
                caption("Allow access in the macOS prompt. The camera stays off until you choose Scan.")
            }
            Spacer()
            if flow.denied || flow.cameraFailed {
                HStack {
                    if flow.stage == .scan { back }
                    Spacer()
                    Primary(name: "Try again") {
                        if flow.stage == .permission { flow.requestPermission() } else { flow.scan() }
                    }
                }
            }
        }
    }

    private func scan(panelHeight: CGFloat) -> some View {
        let selecting = flow.stage == .select
        let height = notch.height(.scan)
        let visible = max(0, panelHeight - notch.barHeight)
        let start = notch.height(.select)
        let fraction = reduce ? 1 : min(1, max(0, (visible - start) / (height - start)))
        // Keep the live illustration through the first part of the expansion.
        // On resume there is no outgoing illustration to show.
        return ZStack(alignment: .top) {
            if selecting || (selectionVisible && fraction < 0.4) {
                instructions(export: true) { flow.scan() }
                    .padding(.horizontal, 14)
                    .frame(height: start - 20)
                    .scaleEffect(selecting ? 1 : 1 - fraction * 0.19, anchor: .top)
                    .opacity(selecting ? 1 : max(0, 1 - fraction / 0.4))
                    .allowsHitTesting(selecting).accessibilityHidden(!selecting)
                    .onAppear { selectionVisible = true }
                    .onDisappear { selectionVisible = false }
            }
            if !selecting {
                if flow.denied || flow.cameraFailed {
                    cameraAccess.frame(maxHeight: 254)
                } else {
                    Scanner(flow: flow, notch: notch, back: back, steps: stepNumber, reveal: fraction)
                        .frame(height: height - 20)
                        .scaleEffect(reduce ? 1 : min(1, visible / height), anchor: .top)
                        .opacity(min(1, fraction * 2.4))
                }
            }
        }
    }

    private var reviewStatus: String {
        if let hint = flow.hint { return hint }
        if let field = flow.copiedField { return field == .service ? "Service copied" : "Username copied" }
        return flow.batch.total == 1 ? "Scan complete" : "All \(flow.batch.total) screens scanned"
    }

    private var review: some View {
        VStack(spacing: 9) {
            navigation("Choose accounts")
            Text(reviewStatus)
                .font(.system(size: 13)).foregroundStyle(.white.opacity(0.65)).padding(.top, -5)
            HStack {
                Button(flow.selected.count == flow.eligible.count ? "Deselect all" : "Select all") {
                    flow.selected =
                        flow.selected.count == flow.eligible.count ? [] : Set(flow.eligible.map(\.id))
                }.disabled(flow.eligible.isEmpty)
                Spacer()
                Button(reveal ? "Hide codes" : "Show codes") { reveal.toggle() }
            }.buttonStyle(Secondary())
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(flow.batch.accounts) { item in
                        Button {
                            if !flow.selected.insert(item.id).inserted { flow.selected.remove(item.id) }
                        } label: {
                            HStack(spacing: 12) {
                                Selector(
                                    selected: flow.selected.contains(item.id),
                                    unsupported: item.unsupported != nil)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.service).font(.system(size: 14, weight: .medium))
                                    if !item.username.isEmpty {
                                        Text(item.username).font(.system(size: 12)).foregroundStyle(
                                            .white.opacity(0.65))
                                    }
                                }.lineLimit(1).truncationMode(.middle)
                                Spacer()
                                if let reason = item.unsupported {
                                    Text(reason).font(.system(size: 11)).foregroundStyle(.white.opacity(0.72))
                                } else if reveal {
                                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                                        Text(item.code(at: tick.date) ?? "").font(
                                            .system(size: 14, weight: .medium, design: .monospaced)
                                        ).fixedSize().privacySensitive()
                                    }
                                }
                            }.padding(.horizontal, 14).frame(height: 47).contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(item.unsupported != nil)
                            .accessibilityValue(flow.selected.contains(item.id) ? "Selected" : "Unselected")
                            .help(item.service + " " + item.username)
                            .contextMenu {
                                Button("Copy service") { flow.copySearch(.service, from: item) }
                                if !item.username.isEmpty {
                                    Button("Copy username") { flow.copySearch(.username, from: item) }
                                }
                            }
                        Rectangle().fill(.white.opacity(0.11)).frame(height: 0.5).padding(.leading, 48)
                    }
                }
            }.background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 13)).clipShape(
                RoundedRectangle(cornerRadius: 13))
            HStack {
                stepNumber
                Spacer()
                Primary(name: flow.demo ? "Preview transfer" : "Open in Passwords (\(flow.selected.count))") {
                    flow.beginTransfer()
                }
                .disabled(flow.selected.isEmpty)
            }.padding(.trailing, -9).padding(.bottom, -6)
        }.disabled(flow.inFlight)
    }

    private var transfer: some View {
        let last = flow.position + 1 == flow.groups.count
        return VStack(spacing: 12) {
            Spacer()
            heading(flow.demo ? "Demo transfer" : "Check Passwords")
            caption(
                flow.hint
                    ?? (flow.demo
                        ? "No codes were sent to Passwords."
                        : "Confirm that your codes match Google Authenticator before clearing this session."))
            if flow.groups.count > 1 {
                Text("Group \(flow.position + 1) of \(flow.groups.count)").font(.system(size: 13))
            }
            Spacer()
            HStack(spacing: 14) {
                back
                if !flow.demo && flow.sent {
                    Button("Open again") { flow.send() }.buttonStyle(Secondary())
                }
                Spacer()
                Primary(
                    name: flow.sent ? (last ? "Finish and clear" : "Open next group") : "Try again",
                    symbol: last && flow.sent ? "checkmark" : "arrow.right"
                ) {
                    if flow.sent { flow.advance() } else { flow.send() }
                }
            }.padding(.trailing, -9).padding(.bottom, -6)
        }.disabled(flow.inFlight)
    }

    private var done: some View {
        VStack(spacing: 14) {
            Spacer()
            heading("Session cleared")
            caption("Keep Google Authenticator until you’ve tested every login.")
            HStack(spacing: 10) {
                Link("Made by @barbodak", destination: URL(string: "https://github.com/barbodak")!)
                    .help("View @barbodak on GitHub")
                Text("·").accessibilityHidden(true)
                Link(
                    destination: URL(
                        string: "https://github.com/barbodak/google-auth-to-apple-passwords-migration-tool")!
                ) {
                    HStack(spacing: 5) {
                        Image(systemName: "star").accessibilityHidden(true)
                        Text("Star on GitHub")
                    }
                }.help("Open the project on GitHub")
            }
            .font(.system(size: 13, weight: .medium))
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(0.7))
            Spacer()
            HStack {
                Button(copied ? "Copied uninstall command" : "Copy Homebrew uninstall command") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("brew uninstall barbodak-migration-tool", forType: .string)
                    copied = true
                }.buttonStyle(Secondary())
                Spacer()
                Primary(name: "Quit", symbol: "checkmark") { NSApp.terminate(nil) }
            }.padding(.trailing, -9).padding(.bottom, -6)
        }
    }
}
