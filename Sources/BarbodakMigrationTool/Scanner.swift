import AVFoundation
import Migration
import SwiftUI

struct Scanner<Back: View, Steps: View>: View {
    @ObservedObject var flow: Flow
    let notch: Notch
    let back: Back
    let steps: Steps
    let reveal: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var atDisplay: Bool { notch.builtIn && flow.usesBuiltInCamera }

    private var direction: PhoneAlignment? { flow.hint == nil ? flow.alignment : nil }

    private var title: String {
        if flow.hint != nil { return "Check the code" }
        if let direction { return direction.message }
        switch flow.cue {
        case .pull: return "Pull straight back"
        case .steady: return "Hold steady"
        case .retry: return "Try another pass"
        case .place:
            return atDisplay ? "Center your phone" : "Face the camera"
        }
    }

    private var instruction: String {
        if let message = flow.hint { return message }
        if let direction {
            if direction.centered { return "Keep the phone parallel and hold it steady." }
            return "Move the phone a little. Keep the screen facing the camera."
        }
        switch flow.cue {
        case .pull: return "Move the phone toward you over one second."
        case .steady: return "Keep the whole QR code in view."
        case .place, .retry:
            return atDisplay
                ? "Place it flat, screen to screen. Leave half the phone above the camera."
                : "Center the QR code in front of the camera, with the phone facing the lens."
        }
    }

    private var cueAnimation: Animation? {
        reduce ? nil : .easeInOut(duration: 0.22)
    }

    private func pageInstruction(_ index: Int) -> Text {
        if flow.cue != .place { return Text(title) }
        if let last = flow.lastScannedIndex, index == last + 1 {
            return Text("Tap **Next** on your phone, then scan again.")
        }
        return Text("Find this QR code on your phone and scan it.")
    }

    private var guidance: some View {
        let missing = flow.hint == nil ? flow.batch.missing : nil
        return ZStack(alignment: .leading) {
            if let index = missing {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Scan screen").font(.system(size: 23, design: .serif)).tracking(-0.45)
                        .accessibilityHidden(true)
                    ScreenNumber(number: index + 1, total: flow.batch.total, height: notch.height(.scan))
                    let prompt = pageInstruction(index)
                    prompt.lineLimit(2, reservesSpace: true).font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.9)).lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity).animation(cueAnimation, value: prompt)
                }
                .transition(.opacity)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    Text(title).font(.system(size: 23, design: .serif)).tracking(-0.45)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .contentTransition(.opacity).animation(cueAnimation, value: title)
                    Text(instruction).font(.system(size: 14)).lineSpacing(3)
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(3...).fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity).animation(cueAnimation, value: instruction)
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .animation(reduce ? nil : .easeInOut(duration: 0.32), value: missing != nil)
    }

    private var motionGuide: some View {
        let caption =
            flow.cue == .steady
            ? "Hold still"
            : flow.cue == .pull ? "Keep it parallel" : "Pull back in 1 second"
        return ZStack {
            // Keep the diagram mounted so a new cue can continue the current stroke.
            VStack(spacing: 10) {
                PullDiagram(cue: flow.cue, laptop: atDisplay, demo: flow.demo)
                Text(caption).font(.system(size: 14, weight: .medium)).foregroundStyle(.white.opacity(0.9))
                    .contentTransition(.opacity).animation(cueAnimation, value: caption)
            }
            .opacity(direction == nil ? 1 : 0)
            .accessibilityHidden(direction != nil)
            if let direction {
                VStack(spacing: 20) {
                    Image(systemName: direction.symbol)
                        .font(.system(size: 66, weight: .light))
                        .frame(width: 84, height: 80)
                    Text(direction.message).font(.system(size: 16, weight: .medium))
                }
                .id(direction.symbol).transition(.opacity).accessibilityHidden(true)
            }
        }
        .animation(cueAnimation, value: direction)
    }

    var body: some View {
        let side = min(204, (notch.width - 48 - 94 * notch.guideScale) / 2)
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    back
                    steps
                    if flow.devices.count > 1 { cameraMenu }
                }.padding(.leading, -6)
                guidance
                if flow.demo {
                    Primary(name: "Try sample \(flow.batch.pages.count + 1) of 2") {
                        if let index = Samples.pages.indices.first(where: { flow.batch.pages[$0] == nil }),
                            let page = try? ExportPage(Samples.pages[index])
                        {
                            flow.receive(.success(page))
                        }
                    }.padding(.leading, -9)
                } else {
                    Color.clear.frame(height: 22)
                }
            }.frame(width: side, alignment: .leading)

            Spacer(minLength: 0)
            motionGuide.frame(width: side)
        }
        .opacity(max(0, min(1, (reveal - 0.32) / 0.68)))
        .background(alignment: .top) {
            if atDisplay {
                PlacementGuide(notch: notch)
                    .frame(width: notch.guideScale * 94, height: notch.height(.scan) + notch.barHeight)
                    .offset(y: -notch.barHeight)
            } else {
                Image(systemName: "iphone").font(.system(size: 98, weight: .ultraLight))
                    .frame(height: notch.height(.scan) - 20).accessibilityHidden(true)
            }
        }
        .task(id: flow.batch.pages.count) {
            guard flow.demo else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            flow.beginPull()
            do {
                try await Task.sleep(for: .milliseconds(1650))
                flow.alignment = PhoneAlignment(bounds: CGRect(x: 0.53, y: 0.1, width: 0.27, height: 0.5))
                try await Task.sleep(for: .seconds(1))
                flow.alignment = PhoneAlignment(bounds: CGRect(x: 0.37, y: 0.25, width: 0.26, height: 0.5))
                try await Task.sleep(for: .seconds(1))
                flow.alignment = nil
            } catch { return }
        }
    }

    private var cameraMenu: some View {
        Menu {
            ForEach(flow.devices, id: \.uniqueID) { device in
                Button(device.localizedName) {
                    flow.deviceID = device.uniqueID
                    flow.scan()
                }
            }
        } label: {
            Image(systemName: "video")
        }
        .menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Choose camera")
    }

}

private struct ScreenNumber: View {
    let number: Int
    let total: Int
    let height: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let size = min(height * 0.26, total < 10 ? 98 : total < 100 ? 76 : 52)
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(String(number)).font(.system(size: size, weight: .light)).tracking(-size * 0.05)
                .contentTransition(reduce ? .identity : .numericText(value: Double(number)))
                .animation(reduce ? nil : .smooth(duration: 0.36), value: number)
            Text("/").font(.system(size: size * 0.6, weight: .ultraLight)).foregroundStyle(.white.opacity(0.45))
            Text(String(total)).font(.system(size: size * 0.48, weight: .light)).foregroundStyle(
                .white.opacity(0.74))
        }
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.72)
        .accessibilityElement(children: .ignore).accessibilityLabel("Scan screen \(number) of \(total)")
    }
}

extension PhoneAlignment {
    fileprivate var message: String {
        switch (horizontal, vertical) {
        case (.left, .up): return "Move up and left"
        case (.left, .down): return "Move down and left"
        case (.right, .up): return "Move up and right"
        case (.right, .down): return "Move down and right"
        case (.left, nil): return "Move left"
        case (.right, nil): return "Move right"
        case (nil, .up): return "Move up"
        case (nil, .down): return "Move down"
        case (nil, nil): return "Centered"
        }
    }

    fileprivate var symbol: String {
        if centered { return "checkmark" }
        return "arrow" + (vertical.map { $0 == .up ? ".up" : ".down" } ?? "")
            + (horizontal.map { $0 == .left ? ".left" : ".right" } ?? "")
    }
}

/// Side view. The center of the phone stays level with the lens throughout the stroke.
private struct PullDiagram: View {
    let cue: Flow.Cue
    let laptop: Bool
    let demo: Bool
    @State private var distance: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        ZStack(alignment: .topLeading) {
            if laptop {
                RoundedRectangle(cornerRadius: 2).fill(.white.opacity(0.64))
                    .frame(width: 5, height: 84).offset(x: 18, y: 50)
                Capsule().fill(.white.opacity(0.7)).frame(width: 132, height: 5).offset(x: 18, y: 131)
                HStack(spacing: 1.5) {
                    ForEach(0..<6, id: \.self) { _ in
                        Capsule().fill(.white.opacity(0.4)).frame(width: 9, height: 2)
                    }
                }.offset(x: 31, y: 129)
            } else {
                RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.6))
                    .frame(width: 15, height: 29).offset(x: 8, y: 41)
            }
            Circle().fill(.black).frame(width: 3, height: 3).offset(x: 19, y: 54)
            Path { p in
                p.move(to: CGPoint(x: 26, y: 55.5))
                p.addLine(to: CGPoint(x: 137, y: 55.5))
            }.stroke(.white.opacity(0.43), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
            Image(systemName: "arrow.right").font(.system(size: 16, weight: .medium))
                .offset(x: 77, y: 30).opacity(cue == .steady || (!reduce && distance > 0) ? 0 : 1)
            if reduce {
                handset.opacity(0.4).offset(x: 24, y: 8)
            }
            handset.offset(x: 24 + 110 * (reduce ? 1 : distance), y: 8)
        }.frame(width: 160, height: 142, alignment: .topLeading)
            .accessibilityHidden(true)
            .task(id: reduce ? nil : cue) {
                guard !reduce else { return }
                let pull = Animation.timingCurve(0.28, 0, 0.72, 1, duration: 1)
                let reset = Animation.easeInOut(duration: 0.46)
                if cue == .pull || cue == .steady {
                    withAnimation(pull) { distance = 1 }
                    return
                }
                withAnimation(reset) { distance = 0 }
                // Demo mode schedules its own pull. Don't preview the same stroke twice.
                if demo && cue == .place { return }
                do {
                    while !Task.isCancelled {
                        try await Task.sleep(for: .milliseconds(900))
                        withAnimation(pull) { distance = 1 }
                        try await Task.sleep(for: .milliseconds(1700))
                        withAnimation(reset) { distance = 0 }
                        try await Task.sleep(for: .milliseconds(460))
                    }
                } catch { return }
            }
    }

    private var handset: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(
                LinearGradient(
                    colors: [.white, .gray, .white.opacity(0.85)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .frame(width: 8, height: 95)
            .overlay(alignment: .trailing) {
                Capsule().fill(.gray).frame(width: 2, height: 17).offset(x: 2, y: -30)
            }
            .overlay(alignment: .leading) {
                Capsule().fill(.white).frame(width: 2, height: 30)
            }
    }
}
