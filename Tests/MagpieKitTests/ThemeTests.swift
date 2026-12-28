import Testing
@testable import MagpieKit

/// Every theme, dark and light, reads as well as Magpie's own colors.
struct ThemeTests {
    @Test("Text reads on every background", arguments: Theme.allCases)
    func textReads(theme: Theme) {
        for look in [theme.dark, theme.light] {
            for ground in [look.window, look.surface, look.control].map(RGB.init(hex:)) {
                #expect(RGB(hex: look.text).contrast(with: ground) >= 7)
                #expect(RGB(hex: look.secondary).contrast(with: ground) >= 4.5)
                #expect(RGB(hex: look.accentText).contrast(with: ground) >= 4.5)
            }
            #expect(RGB(hex: look.accentText).contrast(with: RGB(hex: look.suggest)) >= 4.5)
            #expect(RGB(hex: look.tertiary).contrast(with: RGB(hex: look.window)) >= 3)
        }
        #expect(RGB(hex: 0xFFFFFF).contrast(with: RGB(hex: theme.accentFill)) >= 4.5)
    }

    @Test("Card tints read in every theme", arguments: Theme.allCases)
    func cardsRead(theme: Theme) {
        for color in [0xF3D9BD, 0x1F3A5F, 0xF2DE9B, 0xFFFFFF, 0x000000, 0xC8553D].map(RGB.init(hex:)) {
            let dark = RGB(hex: theme.dark.text), light = RGB(hex: theme.light.text)
            #expect(CardTint.dark(from: color, background: RGB(hex: theme.dark.window), text: dark).contrast(with: dark) >= 7)
            #expect(CardTint.light(from: color, text: light).contrast(with: light) >= 7)
        }
    }

    @Test func savedNamesStayTheSame() {
        // The choice is saved by raw value, so renaming a case would lose it.
        #expect(Theme.allCases.map(\.rawValue) == ["magpie", "midnight", "forest", "plum", "ember", "graphite"])
        #expect(Theme.magpie.title == "Magpie")
    }
}
