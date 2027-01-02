import SwiftUI

// The colors of the pills and bars, close to those of her sheet. The word always stands with the color, so the color alone never says anything.
enum Tint: CaseIterable {
    case high, medium, low, calm
    // A color in light and in dark, and for more contrast
    struct Shade { let light: Int, dark: Int; var strong: (light: Int, dark: Int)?
        var color: Color { .hex(light, dark, strong: strong.map { ($0.light, $0.dark) }) }
    }
    static func of(_ f: Fact, _ name: String) -> Tint {
        switch (f, name) {
        case (.priority, "Very High"), (.priority, "High"): .high
        case (.priority, "Medium"): .medium
        case (.priority, "Low"), (.priority, "Very Low"), (.status, "In Progress"): .low
        default: .calm
        }
    }
    var fill: Shade {
        switch self {
        case .high: Shade(light: 0xF9D3CF, dark: 0x5A2722)
        case .medium: Shade(light: 0xFBE5A9, dark: 0x51400F)
        case .low: Shade(light: 0xD7EBC6, dark: 0x29461F)
        case .calm: Shade(light: 0xECECEF, dark: 0x2F2F35)
        }
    }
    var text: Shade {
        switch self {
        case .high: Shade(light: 0x8E241C, dark: 0xFFCAC4, strong: (0x5E0F0A, 0xFFFFFF))
        case .medium: Shade(light: 0x634700, dark: 0xFFE19A, strong: (0x3D2B00, 0xFFFFFF))
        case .low: Shade(light: 0x2B5A2A, dark: 0xC6E9B6, strong: (0x143613, 0xFFFFFF))
        case .calm: Shade(light: 0x3C3C41, dark: 0xD2D2D8, strong: (0x19191B, 0xFFFFFF))
        }
    }
    var bar: Shade {
        switch self {
        case .high: Shade(light: 0xDE8278, dark: 0xD4776D, strong: (0x8E241C, 0xFFCAC4))
        case .medium: Shade(light: 0xE0B64A, dark: 0xCDA23A, strong: (0x7A5900, 0xFFE19A))
        case .low: Shade(light: 0x8FBF7C, dark: 0x79A868, strong: (0x2B5A2A, 0xC6E9B6))
        case .calm: Shade(light: 0xB3B3BA, dark: 0x6A6A73, strong: (0x5A5A60, 0xA8A8B0))
        }
    }
    // The bars of the types, and work on hold in the ring
    static let slate = Shade(light: 0x8A828C, dark: 0x918996, strong: (0x4A434C, 0xD0C9D4))
    static func bar(_ s: Sieve) -> Color { s.fact == .type || s.name == "On Hold" ? slate.color : of(s.fact, s.name).bar.color }
}

extension Color {
    // The line that names a subject or a day, the words beside its name, the rule under it, and the headings of the columns
    static let band = hex(0xFBE8F0, 0x38242E), bandSoft = hex(0x5B4A52, 0xDBC1CC, strong: (0x2E2429, 0xFFFFFF)), bandLine = hex(0xF3D5E2, 0x4B303D, strong: (0xA06F85, 0xA98194)), headings = hex(0xFDF6F9, 0x211C1F)
}
