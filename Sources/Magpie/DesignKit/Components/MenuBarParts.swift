import SwiftUI

// MARK: - Icon button (the menu bar panel)

/// A quiet button that is only an icon. Always give it `.help` and an accessibility label.
struct KitIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Part(configuration: configuration) }

    private struct Part: View {
        let configuration: Configuration
        @Environment(\.forcedPartState) private var forced
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @State private var hovering = false

        var body: some View {
            let state = PartState.resolve(forced: forced, enabled: isEnabled, pressed: configuration.isPressed,
                                          hovering: hovering, focused: isFocused)
            let shape = RoundedRectangle(cornerRadius: Metric.radiusField, style: .continuous)
            configuration.label
                .foregroundStyle(state.isActive ? Ink.text : Ink.secondary)
                .frame(width: Metric.control, height: Metric.control)
                .background(shape.fill(state.isActive ? Ink.hover : .clear))
                .kitFocusRing(shape, state: state)
                .opacity(state == .disabled ? 0.4 : 1)
                .contentShape(shape)
                .kitPress(state)
                .onHover { hovering = $0 }
        }
    }
}

// MARK: - Block row

/// A Block's picture in a small rounded square, or an icon when it has none.
struct KitBlockMark: View {
    enum Mark { case image(NSImage), icon(KitIcon) }
    let mark: Mark

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metric.radiusField, style: .continuous)
        Group {
            switch mark {
            case .image(let image): Image(nsImage: image).resizable().scaledToFill()
            case .icon(let icon): KitIconView(icon: icon, size: Metric.iconLarge).foregroundStyle(Ink.secondary)
            }
        }
        .frame(width: Metric.blockMark, height: Metric.blockMark)
        .background(Ink.control)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Ink.hairline))
        .accessibilityHidden(true)
    }
}

/// A Block in a short list: its picture, its title, and one detail under it.
struct KitBlockRowStyle: ButtonStyle {
    let detail: String
    let mark: KitBlockMark.Mark

    func makeBody(configuration: Configuration) -> some View { Part(configuration: configuration, detail: detail, mark: mark) }

    private struct Part: View {
        let configuration: Configuration
        let detail: String
        let mark: KitBlockMark.Mark
        @Environment(\.forcedPartState) private var forced
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @State private var hovering = false

        var body: some View {
            let state = PartState.resolve(forced: forced, enabled: isEnabled, pressed: configuration.isPressed,
                                          hovering: hovering, focused: isFocused)
            let shape = RoundedRectangle(cornerRadius: Metric.radius, style: .continuous)
            HStack(spacing: Space.md) {
                KitBlockMark(mark: mark)
                VStack(alignment: .leading, spacing: 2) {
                    configuration.label.kitType(.labelStrong).foregroundStyle(Ink.text)
                    Text(detail).kitType(.meta).foregroundStyle(Ink.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.sm)
            .padding(.vertical, Metric.inlineGap)
            .background(shape.fill(state.isActive ? Ink.hover : .clear))
            .kitFocusRing(shape, state: state)
            .opacity(state == .disabled ? 0.4 : 1)
            .contentShape(shape)
            .onHover { hovering = $0 }
        }
    }
}

// MARK: - Drop row

/// A pile to drop something on. Under the pointer: accent ring and "Drop here".
struct KitDropRow: View {
    let name: String
    /// The pile it's inside, to tell two piles with one name apart.
    var detail: String?
    let swatch: Color
    var isTargeted = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metric.menuRowRadius, style: .continuous)
        HStack(spacing: Space.md) {
            RoundedRectangle(cornerRadius: Metric.swatchRadius).fill(swatch).frame(width: Metric.swatch, height: Metric.swatch)
            Text(name).kitType(.label).foregroundStyle(Ink.text)
            Spacer(minLength: Space.sm)
            if isTargeted {
                Text("Drop here").kitType(.meta).foregroundStyle(Ink.accentText)
            } else if let detail {
                Text(detail).kitType(.meta).foregroundStyle(Ink.secondary)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, Metric.rowInset)
        .frame(height: Metric.menuRowHeight)
        .background(shape.fill(isTargeted ? Ink.suggest : .clear))
        .overlay(shape.strokeBorder(Ink.accentText, lineWidth: isTargeted ? 1.5 : 0))
        .contentShape(shape)
    }
}
