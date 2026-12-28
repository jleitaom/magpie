import AppKit
import MagpieKit
import SwiftUI

// Magpie design tokens, in three layers (notes/design/KIT.md):
//   Theme    raw colors for each theme (MagpieKit/Theme.swift, contrast unit-tested). Palette holds
//            the few that every theme shares. Only this file reads them.
//   Ink      meaning, with a light and a dark value. Parts read only this.
//   Metric, Motion, KitType (KitType.swift)  scales.
// A new look is a new Theme; a light or dark fix changes InkSet. Neither touches a part.

enum Palette {
    static let paper0: UInt32 = 0xFFFFFF
    static let amber300: UInt32 = 0xE8CF8A
    static let amber700: UInt32 = 0x8A6A12
}

/// The theme in use. Observable: a view that reads any `Ink` color redraws when the theme changes.
@Observable
final class ThemeStore {
    static let shared = ThemeStore()

    var theme: Theme {
        didSet { ink = InkSet.of(theme) }
    }
    fileprivate private(set) var ink: InkSet

    private init() {
        let saved = Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .magpie
        theme = saved
        ink = InkSet.of(saved)
    }
}

/// The colors a theme decides, each with a light and a dark value. Made once per theme.
struct InkSet {
    let window, surface, control, text, secondary, tertiary: Color
    let accent, accentText, chosen, onChosen, suggest: Color

    private static let all = Dictionary(uniqueKeysWithValues: Theme.allCases.map { ($0, InkSet($0)) })

    /// A theme's colors, to show it before it is chosen (`KitThemeTile`). Everything else reads `Ink`.
    static func of(_ theme: Theme) -> InkSet { all[theme]! }

    private init(_ theme: Theme) {
        let light = theme.light, dark = theme.dark
        window = Color(light: light.window, dark: dark.window)
        surface = Color(light: light.surface, dark: dark.surface)
        control = Color(light: light.control, dark: dark.control)
        text = Color(light: light.text, dark: dark.text)
        secondary = Color(light: light.secondary, dark: dark.secondary)
        tertiary = Color(light: light.tertiary, dark: dark.tertiary)
        accent = Color(hex: theme.accentFill)
        accentText = Color(light: light.accentText, dark: dark.accentText)
        chosen = text
        onChosen = Color(light: light.surface, dark: dark.window)
        suggest = Color(light: light.suggest, dark: dark.suggest)
    }
}

enum Ink {
    private static var current: InkSet { ThemeStore.shared.ink }

    static var window: Color { current.window }
    static var surface: Color { current.surface }
    static var control: Color { current.control }
    static var text: Color { current.text }
    static var secondary: Color { current.secondary }
    static var tertiary: Color { current.tertiary }
    static var accent: Color { current.accent }
    static var accentText: Color { current.accentText }
    static var chosen: Color { current.chosen }
    static var onChosen: Color { current.onChosen }
    static var suggest: Color { current.suggest }
    static let hairline = Color(lightAlpha: (0x000000, 0.08), darkAlpha: (0xFFFFFF, 0.08))
    /// A border that must show on its own: a text field on a panel, a dark swatch on a dark window.
    static let edge = Color(lightAlpha: (0x000000, 0.10), darkAlpha: (0xFFFFFF, 0.16))
    static let hover = Color(lightAlpha: (0x000000, 0.05), darkAlpha: (0xFFFFFF, 0.06))
    static let onAccent = Color(hex: Palette.paper0)
    static let noteLabel = Color(light: Palette.amber700, dark: Palette.amber300)
    static let shadow = Color(lightAlpha: (0x000000, 0.10), darkAlpha: (0x000000, 0.50))
    static let mapGround = Color(light: 0xDCE6E0, dark: 0x1C2A24)
    static let mapRoad = Color(light: 0xC3D3CA, dark: 0x2E4A3E)
    static let mapGrid = Color(lightAlpha: (0x000000, 0.06), darkAlpha: (0xFFFFFF, 0.06))
    static let badge = Color.black.opacity(0.66)
    static let onBadge = Color.white

    /// A card background from an image's main color (KIT.md "Card"): text on it reads at 7:1 in both modes.
    static func card(tint hex: UInt32?) -> Color {
        guard let hex else { return surface }
        let color = RGB(hex: hex), theme = ThemeStore.shared.theme
        let dark = CardTint.dark(from: color, background: RGB(hex: theme.dark.window), text: RGB(hex: theme.dark.text))
        let light = CardTint.light(from: color, text: RGB(hex: theme.light.text))
        return Color(light: light.hex, dark: dark.hex)
    }

    /// A raw image color for thumbnails and placeholder art (not a theme color).
    static func swatch(_ hex: UInt32) -> Color { Color(hex: hex) }
}

enum Metric {
    static let barHeight: CGFloat = 56
    static let control: CGFloat = 32
    static let controlLarge: CGFloat = 44
    static let roundButton: CGFloat = 36
    static let closeButton: CGFloat = 28      // the round close button on the details panel
    static let segmentWidth: CGFloat = 34
    static let segmentHeight: CGFloat = 30
    static let radiusField: CGFloat = 10
    static let radius: CGFloat = 12
    static let radiusCard: CGFloat = 16
    static let radiusPanel: CGFloat = 20
    static let radiusBadge: CGFloat = 6
    static let radiusCheck: CGFloat = 4
    static let menuRowHeight: CGFloat = 40
    static let menuRowRadius: CGFloat = 9
    static let cardGap: CGFloat = 16
    static let cardPadding: CGFloat = 14
    static let panelWidth: CGFloat = 340
    static let popoverWidth: CGFloat = 270
    static let check: CGFloat = 14
    static let swatch: CGFloat = 10
    static let progressHeight: CGFloat = 6
    static let pillInset: CGFloat = 4
    /// Small values measured from the mockup; named so views never hard-code them.
    static let inlineGap: CGFloat = 6        // icon + label, kind label to title
    static let chevron: CGFloat = 10         // the chevron on a menu button and on "N more"
    static let trackInset: CGFloat = 3       // segment track padding
    static let rowInset: CGFloat = 10        // menu rows, fields, chip-like capsules
    static let fieldVertical: CGFloat = 7
    static let badgePadding = EdgeInsets(top: 3, leading: 7, bottom: 3, trailing: 7)
    static let badgeInset: CGFloat = 10      // badge distance from the thumbnail corner
    static let segmentRadius: CGFloat = 9
    static let swatchRadius: CGFloat = 3
    static let dividerHeight: CGFloat = 18
    static let popoverPadding: CGFloat = 6
    static let treeIndent: CGFloat = 16      // one nesting level in the Collections panel
    static let dropLine: CGFloat = 2         // where a dragged row will land
    static let collectionsWidth: CGFloat = 400
    static let collectionsMaxHeight: CGFloat = 360
    static let keyCap: CGFloat = 24
    static let tagChip: CGFloat = 24
    static let searchWidth: CGFloat = 560
    static let quickSaveWidth: CGFloat = 440
    static let importWidth: CGFloat = 520
    static let hudLift: CGFloat = 24          // the Dock drop message, above the Dock
    static let importListHeight: CGFloat = 320
    /// Choose Picture (#2): one picture tile, and the sheet holding three across.
    static let pictureTile = CGSize(width: 160, height: 120)
    static let pictureChooserWidth: CGFloat = 576
    static let journalRow: CGFloat = 48
    static let journalHeader: CGFloat = 36
    static let journalNumber: CGFloat = 40
    static let journalDetails: CGFloat = 96
    static let journalCollection: CGFloat = 128
    static let journalSaved: CGFloat = 72
    static let tagDot: CGFloat = 8
    static let celebrationRing: CGFloat = 120
    static let celebrationWidth: CGFloat = 520
    static let dipSidebar: CGFloat = 332      // Lucky Dip's Pick from column
    static let dipPickMaxWidth: CGFloat = 760
    static let dipPickHero: CGFloat = 280     // the pick's picture, on its left
    static let dipPickMinHeight: CGFloat = 280          // the key in a key button
    static let sortWidth: CGFloat = 560      // Sort Inbox's card and progress line
    static let sortHero: CGFloat = 232       // the big card's picture
    static let radiusSortCard: CGFloat = 22
    static let stackStep: CGFloat = 12       // how far each card behind the big one is inset and lowered
    static let mapRoad: CGFloat = 10
    static let tabPadding: CGFloat = 14
    static let tabGap: CGFloat = 2
    static let holdMargin: CGFloat = 64      // how far below the top bar the window already holds still
    static let tabDragStart: CGFloat = 4     // a press that moves less is still a click
    static let chipPadding: CGFloat = 12
    static let buttonPadding: CGFloat = 14
    static let focusRing: CGFloat = 2
    static let barShadowRadius: CGFloat = 15
    static let barShadowY: CGFloat = 6        // how far a floating bar's shadow drops
    /// Icon sizes. `KitIconView` draws at `icon` unless told otherwise.
    static let icon: CGFloat = 14
    static let iconLarge: CGFloat = 16        // the mark in a source tile
    static let iconSmall: CGFloat = 12        // beside a label: Sort, pin, check
    static let iconCompact: CGFloat = 11      // the details panel's close
    static let iconMicro: CGFloat = 9         // remove a checklist item
    /// Top bar: the width kept free on each side, so the pill stays centered.
    static let barSideWidth: CGFloat = 360
    /// Gallery: the narrowest a column gets before one is dropped.
    static let galleryColumnMin: CGFloat = 220
    /// Details panel: its picture is at most this tall and never treated as narrower than this aspect; the map's height.
    static let detailsPictureMax: CGFloat = 260
    static let detailsPictureMinAspect: CGFloat = 0.6
    static let detailsMapHeight: CGFloat = 160
    static let settingsWidth: CGFloat = 520
    /// The Dock drop message's size before its text is measured.
    static let hudFallback = CGSize(width: 220, height: 44)
    /// The dashes of the "Drop to save" outline.
    static let dropDash: [CGFloat] = [8, 6]
    static let pressScale: CGFloat = 0.97
    static let windowDefault = CGSize(width: 1200, height: 800)
    static let windowMinimum = CGSize(width: 1040, height: 560)
    /// Settings tabs grow to fit their content up to this, then scroll (fits a 13-inch screen).
    static let settingsMaxHeight: CGFloat = 800
    /// Theme tiles in Settings: a small window drawn in the theme's own colors.
    static let themeTileHeight: CGFloat = 64
    static let themeTileBar: CGFloat = 8
    static let themeTileCard: CGFloat = 28
    /// The feather in the Mac's menu bar.
    static let menuBarPanelWidth: CGFloat = 320
    /// A Block's small picture in the menu bar panel.
    static let blockMark: CGFloat = 40
    static let menuBarIcon = CGSize(width: 18, height: 18)
    /// Traffic lights: center of the close button, and the distance between buttons.
    static let trafficLights = CGPoint(x: 28, y: 28)
    static let trafficLightSpacing: CGFloat = 20
}

enum Motion {
    static let hover = Animation.easeOut(duration: 0.12)
    static let press = Animation.spring(response: 0.25, dampingFraction: 0.7)
    static let panel = Animation.spring(response: 0.35, dampingFraction: 0.85)
    static let progress = Animation.easeInOut(duration: 0.3)
}

extension View {
    /// The kit's environment for every scene root: accent tint and no system focus ring
    /// (kit parts draw their own).
    func kitScene() -> some View { modifier(KitScene()) }
}

/// A modifier, not a plain function, so the tint follows the theme.
private struct KitScene: ViewModifier {
    func body(content: Content) -> some View {
        content.tint(Ink.accentText).focusEffectDisabled()
    }
}

/// The window's ground, behind everything. A view, so it follows the theme.
struct KitGround: View {
    var body: some View { Ink.window }
}

// MARK: - Color helpers

extension Color {
    init(hex: UInt32) {
        self.init(nsColor: NSColor(hex: hex))
    }

    /// A color with a light and a dark value.
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light)
        })
    }

    /// A translucent color with a light and a dark value: (hex, alpha).
    init(lightAlpha: (UInt32, CGFloat), darkAlpha: (UInt32, CGFloat)) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let (hex, alpha) = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkAlpha : lightAlpha
            return NSColor(hex: hex).withAlphaComponent(alpha)
        })
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}
