import SwiftUI

/// A cropped phone illustration. All touches are simulated, and the rows contain no account data.
struct PhoneGuide: View {
    let export: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var step = 0

    private var instructions: String {
        export
            ? "On your phone, tap Export accounts, choose your logins, then tap Next."
            : "On your phone, open the menu and tap Transfer accounts."
    }

    var body: some View {
        let bezel = RoundedRectangle(cornerRadius: 30, style: .continuous)
        ZStack(alignment: .top) {
            bezel.fill(Color(white: 0.065))
                .overlay(bezel.strokeBorder(.white.opacity(0.13), lineWidth: 4))
                .overlay(
                    bezel.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.22), .white.opacity(0.92), .white.opacity(0.23)],
                            startPoint: .topLeading, endPoint: .trailing), lineWidth: 1))
            Capsule().fill(.black).frame(width: 46, height: 10).padding(.top, 10)
            if export {
                selection
            } else {
                menu
            }
        }
        .frame(width: 232, height: 186)
        .clipShape(bezel)
        .frame(height: 126, alignment: .top).clipped()
        .mask(
            LinearGradient(
                stops: [.init(color: .white, location: 0.75), .init(color: .clear, location: 1)],
                startPoint: .top, endPoint: .bottom)
        )
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore).accessibilityLabel(instructions)
        .task(id: reduce) {
            step = 0
            guard !reduce else { return }
            // Sleep between touches so the illustration is idle during each reading pause.
            let beats = export ? [1250, 520, 750, 520, 800, 550, 1150] : [1250, 520, 1100, 550, 1500]
            while !Task.isCancelled {
                for (index, delay) in beats.enumerated() {
                    do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
                    withAnimation(.easeInOut(duration: 0.32)) {
                        step = (index + 1) % beats.count
                    }
                }
            }
        }
    }

    private var menu: some View {
        let open = reduce || step >= 2
        return VStack(spacing: 7) {
            HStack(spacing: 12) {
                Image(systemName: "line.3.horizontal").font(.system(size: 17, weight: .medium))
                    .overlay { touch(step == 1) }
                Text("Authenticator").foregroundStyle(.white.opacity(0.62))
                Spacer()
                Image(systemName: "person.crop.circle.fill").font(.system(size: 17)).foregroundStyle(.gray)
            }
            .padding(.horizontal, 12).frame(height: 33)
            .background(.white.opacity(0.08), in: Capsule())
            ZStack(alignment: .leading) {
                bars.opacity(open ? 0 : 1).padding(.leading, 14)
                action("Transfer accounts", symbol: "arrow.left.arrow.right", pressed: step == 3)
                    .offset(x: open ? 0 : -194).opacity(open ? 1 : 0)
            }
        }.font(.system(size: 13)).padding(.horizontal, 15).padding(.top, 27)
    }

    private var selection: some View {
        let list = step >= 2
        return ZStack(alignment: .top) {
            action("Export accounts", symbol: "square.and.arrow.up", pressed: step == 1)
                .offset(x: list ? -225 : 0, y: reduce ? 0 : 20)
            VStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { i in
                    let checked = reduce || step >= 3 + i
                    HStack {
                        Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 16)).foregroundStyle(.white.opacity(checked ? 1 : 0.43))
                            .overlay { touch(step == 3 + i) }
                        bars
                        Spacer()
                    }
                }
            }.frame(height: 60)
                .overlay(alignment: .trailing) {
                    Text("Next").font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(.white.opacity(0.14), in: Capsule())
                        .opacity(reduce || step >= 3 ? 1 : 0.4)
                        .overlay { touch(step == 5) }
                }
                .padding(.horizontal, 12)
                .offset(x: reduce || list ? 0 : 225, y: reduce ? 33 : 4)
        }.padding(.horizontal, 15).padding(.top, 27)
    }

    private var bars: some View {
        VStack(alignment: .leading, spacing: 5) {
            Capsule().fill(.white.opacity(0.36)).frame(width: 66, height: 4)
            Capsule().fill(.white.opacity(0.17)).frame(width: 40, height: 4)
        }
    }

    private func action(_ title: String, symbol: String, pressed: Bool) -> some View {
        HStack(spacing: 11) {
            Image(systemName: symbol).frame(width: 16).overlay { touch(pressed) }
            Text(title)
            Spacer()
        }
        .font(.system(size: 14, weight: .medium))
        .padding(.horizontal, 12).frame(height: 34)
        .background(.white.opacity(pressed ? 0.22 : 0.11), in: RoundedRectangle(cornerRadius: 10))
    }

    private func touch(_ active: Bool) -> some View {
        Circle().fill(.white.opacity(0.24))
            .overlay(Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1.2))
            .frame(width: 32, height: 32)
            .scaleEffect(active ? 1 : 0.44).opacity(active ? 1 : 0)
    }
}
