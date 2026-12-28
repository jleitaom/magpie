/// One look's raw colors, 0xRRGGBB. The app's `Ink` tokens are made from these.
public struct ThemeColors: Equatable, Sendable {
    public let window, surface, control: UInt32
    public let text, secondary, tertiary: UInt32
    /// The accent as text and marks, and the fill behind it on a chosen chip.
    public let accentText, suggest: UInt32

    init(_ window: UInt32, _ surface: UInt32, _ control: UInt32, text: UInt32, _ secondary: UInt32, _ tertiary: UInt32,
         accent: UInt32, _ suggest: UInt32) {
        self.window = window
        self.surface = surface
        self.control = control
        self.text = text
        self.secondary = secondary
        self.tertiary = tertiary
        accentText = accent
        self.suggest = suggest
    }
}

/// The themes to choose from in Settings. Each has a dark and a light look, so the theme and
/// Dark / Light / Match my Mac are separate choices. ThemeTests holds every one to the same contrast.
public enum Theme: String, CaseIterable, Identifiable, Sendable {
    case magpie, midnight, forest, plum, ember, graphite

    public var id: String { rawValue }

    public var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// Behind white text on primary buttons, the same in dark and light.
    public var accentFill: UInt32 {
        switch self {
        case .magpie: 0x127A76
        case .midnight: 0x3D63D2
        case .forest: 0x2F7A45
        case .plum: 0x8A4BB8
        case .ember: 0xB4501E
        case .graphite: 0x5E5E5E
        }
    }

    public var dark: ThemeColors {
        switch self {
        case .magpie: ThemeColors(0x0E0F11, 0x17181B, 0x22242A, text: 0xECECEE, 0xA1A1A8, 0x6E6E75, accent: 0x7FD9D3, 0x132322)
        case .midnight: ThemeColors(0x0B1020, 0x141B2E, 0x1F2840, text: 0xE8ECF6, 0x9FA9C2, 0x69738C, accent: 0x9DB8FF, 0x16224A)
        case .forest: ThemeColors(0x0C120E, 0x151D17, 0x202B23, text: 0xE9EFE9, 0x9FAEA2, 0x6A786D, accent: 0x8FD9A0, 0x14291A)
        case .plum: ThemeColors(0x130E17, 0x1D1622, 0x2A2132, text: 0xF0EAF3, 0xB1A3BA, 0x7A6C84, accent: 0xD7AEF5, 0x2A1A38)
        case .ember: ThemeColors(0x140F0C, 0x1F1814, 0x2D2420, text: 0xF3ECE7, 0xB8A89D, 0x7F7168, accent: 0xF5B48A, 0x331E12)
        case .graphite: ThemeColors(0x0F0F0F, 0x1A1A1A, 0x262626, text: 0xEDEDED, 0xA6A6A6, 0x707070, accent: 0xD6D6D6, 0x2B2B2B)
        }
    }

    public var light: ThemeColors {
        switch self {
        case .magpie: ThemeColors(0xF4F5F2, 0xFFFFFF, 0xECEEEA, text: 0x1C1D1B, 0x55584F, 0x8A8D86, accent: 0x0E6662, 0xE3F2F1)
        case .midnight: ThemeColors(0xF2F4F9, 0xFFFFFF, 0xE8ECF4, text: 0x171C2A, 0x505A70, 0x7D869B, accent: 0x2F4FB5, 0xE4EAFB)
        case .forest: ThemeColors(0xF3F6F1, 0xFFFFFF, 0xE8EEE6, text: 0x19211B, 0x505C52, 0x848F86, accent: 0x246238, 0xE1F1E4)
        case .plum: ThemeColors(0xF7F3F8, 0xFFFFFF, 0xEFE8F1, text: 0x221A26, 0x5F5266, 0x8D8294, accent: 0x73389F, 0xF1E4F9)
        case .ember: ThemeColors(0xF9F4EF, 0xFFFFFF, 0xF1E9E2, text: 0x261D18, 0x645548, 0x998B80, accent: 0x94400F, 0xFBE8DB)
        case .graphite: ThemeColors(0xF5F5F5, 0xFFFFFF, 0xEBEBEB, text: 0x1C1C1C, 0x575757, 0x8C8C8C, accent: 0x3D3D3D, 0xE6E6E6)
        }
    }
}
