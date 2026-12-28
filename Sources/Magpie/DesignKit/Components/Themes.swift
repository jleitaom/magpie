import AppKit
import MagpieKit
import SwiftUI

// MARK: - Theme tile (Settings)

/// A theme to choose: a small Magpie window in that theme's own colors, over its name.
/// It follows Dark and Light like the real window does.
struct KitThemeTileStyle: ButtonStyle {
    let theme: Theme
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        Part(configuration: configuration, theme: theme, isSelected: isSelected)
    }

    private struct Part: View {
        let configuration: Configuration
        let theme: Theme
        let isSelected: Bool
        @Environment(\.forcedPartState) private var forced
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.isFocused) private var isFocused
        @State private var hovering = false

        var body: some View {
            let state = PartState.resolve(forced: forced, enabled: isEnabled, selected: isSelected,
                                          pressed: configuration.isPressed, hovering: hovering, focused: isFocused)
            let ink = InkSet.of(theme)
            let shape = RoundedRectangle(cornerRadius: Metric.radius, style: .continuous)
            VStack(spacing: Metric.inlineGap) {
                VStack(spacing: Space.sm) {
                    HStack(spacing: Space.xs) {
                        Capsule().fill(ink.chosen).frame(width: Space.lg)
                        Capsule().fill(ink.control)
                        Circle().fill(ink.accent).frame(width: Metric.themeTileBar)
                    }
                    .frame(height: Metric.themeTileBar)
                    HStack(spacing: Space.xs) {
                        card(ink.surface, line: ink.text)
                        card(ink.suggest, line: ink.accentText)
                        card(ink.control, line: ink.secondary)
                    }
                    .frame(height: Metric.themeTileCard)
                }
                .padding(Space.sm)
                .frame(maxWidth: .infinity, minHeight: Metric.themeTileHeight)
                .background(shape.fill(ink.window))
                .overlay(shape.strokeBorder(isSelected ? ink.accentText : state.isActive ? Ink.tertiary : Ink.edge,
                                            lineWidth: isSelected ? Metric.focusRing : 1))
                .kitFocusRing(shape, state: isFocused ? .focused : state)
                HStack(spacing: Space.xs) {
                    if isSelected { KitIconView(icon: .check, size: Metric.iconMicro).foregroundStyle(Ink.accentText) }
                    configuration.label.kitType(isSelected ? .labelStrong : .label).foregroundStyle(Ink.text)
                }
            }
            .opacity(state == .disabled ? 0.4 : 1)
            .contentShape(Rectangle())
            .kitPress(state)
            .onHover { hovering = $0 }
            .animation(Motion.hover, value: hovering)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }

        private func card(_ fill: Color, line: Color) -> some View {
            RoundedRectangle(cornerRadius: Metric.radiusBadge, style: .continuous).fill(fill)
                .overlay(alignment: .bottomLeading) {
                    Capsule().fill(line).frame(width: Space.lg, height: 2).padding(Metric.inlineGap)
                }
        }
    }
}

// MARK: - Menu bar feather

/// The app icon's feather as a one-color template image, so macOS tints it for any menu bar.
enum KitMenuBarFeather {
    static let image: NSImage = {
        // The outline from Icon/AppIcon.icon (feather.svg), 1024 units, y down.
        let feather = NSBezierPath()
        feather.move(to: NSPoint(x: 512, y: 104))
        feather.curve(to: NSPoint(x: 622, y: 452), controlPoint1: NSPoint(x: 584, y: 186), controlPoint2: NSPoint(x: 626, y: 318))
        feather.curve(to: NSPoint(x: 556, y: 752), controlPoint1: NSPoint(x: 619, y: 566), controlPoint2: NSPoint(x: 596, y: 668))
        feather.curve(to: NSPoint(x: 520, y: 818), controlPoint1: NSPoint(x: 544, y: 778), controlPoint2: NSPoint(x: 532, y: 800))
        feather.line(to: NSPoint(x: 506, y: 818))
        feather.curve(to: NSPoint(x: 448, y: 590), controlPoint1: NSPoint(x: 478, y: 760), controlPoint2: NSPoint(x: 456, y: 682))
        feather.line(to: NSPoint(x: 476, y: 572))
        feather.curve(to: NSPoint(x: 446, y: 336), controlPoint1: NSPoint(x: 446, y: 520), controlPoint2: NSPoint(x: 436, y: 430))
        feather.curve(to: NSPoint(x: 512, y: 104), controlPoint1: NSPoint(x: 458, y: 240), controlPoint2: NSPoint(x: 482, y: 164))
        feather.close()
        let quill = NSBezierPath()
        quill.move(to: NSPoint(x: 513, y: 300))
        quill.line(to: NSPoint(x: 513, y: 690))
        let stem = NSBezierPath()
        stem.move(to: NSPoint(x: 513, y: 800))
        stem.line(to: NSPoint(x: 506, y: 930))

        // Leaning like the app icon, then scaled to fit the menu bar with a little air.
        let lean = AffineTransform(rotationByDegrees: 38)
        for path in [feather, quill, stem] { path.transform(using: lean) }
        let whole = feather.bounds.union(stem.bounds)
        let size = Metric.menuBarIcon
        let scale = (size.height - 2) / max(whole.width, whole.height)
        var place = AffineTransform(translationByX: size.width / 2, byY: size.height / 2)
        place.scale(scale)
        place.translate(x: -whole.midX, y: -whole.midY)
        for path in [feather, quill, stem] { path.transform(using: place) }

        let image = NSImage(size: size, flipped: true) { _ in
            NSColor.black.set()
            feather.fill()
            stem.lineWidth = 1.4
            stem.lineCapStyle = .round
            stem.stroke()
            // The quill is cut out, so the feather still reads as one at this size.
            NSGraphicsContext.current?.compositingOperation = .clear
            quill.lineWidth = 0.8
            quill.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }()
}
