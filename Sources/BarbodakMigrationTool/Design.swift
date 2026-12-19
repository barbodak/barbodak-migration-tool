import SwiftUI

struct Finder: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let reach = min(19, rect.width * 0.36)
        let bend = reach * 0.52
        for sx: CGFloat in [-1, 1] {
            for sy: CGFloat in [-1, 1] {
                let x = sx > 0 ? rect.minX : rect.maxX
                let y = sy > 0 ? rect.minY : rect.maxY
                path.move(to: .init(x: x + reach * sx, y: y))
                path.addLine(to: .init(x: x + bend * sx, y: y))
                path.addQuadCurve(to: .init(x: x, y: y + bend * sy), control: .init(x: x, y: y))
                path.addLine(to: .init(x: x, y: y + reach * sy))
            }
        }
        return path
    }
}

struct Primary: View {
    let name: String
    var symbol = "arrow.right"
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(name).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.85)
                Image(systemName: symbol).font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color(white: 0.91))
                    .offset(x: hover && !reduce && symbol == "arrow.right" ? 3 : 0)
                    .accessibilityHidden(true)
            }.frame(minHeight: 40).padding(.horizontal, 10)
                .background(.white.opacity(hover ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .opacity(enabled ? 1 : 0.38).keyboardShortcut(.defaultAction)
            .onHover { hover = $0 }.animation(.easeOut(duration: 0.17), value: hover)
    }
}

struct SmallButton: View {
    let symbol: String
    let label: String
    let action: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .regular))
                .foregroundStyle(.white.opacity(over ? 1 : 0.67)).frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(label).accessibilityLabel(label).onHover { over = $0 }
    }
}

struct Secondary: ButtonStyle {
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white.opacity(hover ? 1 : 0.76))
            .padding(.vertical, 6).contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.58 : 1).onHover { hover = $0 }
    }
}

struct Selector: View {
    let selected: Bool
    let unsupported: Bool
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        ZStack {
            shape.fill(selected ? Color(white: 0.91) : Color.clear)
            shape.strokeBorder(.white.opacity(selected ? 0 : 0.33), lineWidth: 1)
            if unsupported || selected {
                Image(systemName: unsupported ? "exclamationmark" : "checkmark").foregroundStyle(
                    selected ? .black : .white
                )
                .font(.system(size: 10, weight: .semibold))
            }
        }.frame(width: 17, height: 17).accessibilityHidden(true)
    }
}
