import SwiftUI

/// A colour with a display name. `hex` is the measured or typed value; it is never altered after creation.
struct Tone: Identifiable, Hashable, Codable, Sendable {
    var hex: String
    var name: String
    var id: String { hex }
    var rgb: RGB { ColorMath.rgb(hex: hex) ?? RGB(0, 0, 0) }
    var color: Color { Color(rgb) }
    var family: String { ColorMath.family(rgb) }
}

struct SharedTone: Identifiable, Hashable, Sendable {
    var tone: Tone
    var share: Int            // whole percent; all shares + other = 100
    var id: String { tone.hex }
}

enum SourceKind: String, Codable, Sendable { case camera, photo, manual }

struct Favorite: Identifiable, Hashable, Codable, Sendable {
    var tone: Tone
    var nickname: String = ""
    var source: SourceKind
    var savedAt: Date = .now
    var id: String { tone.hex }
}

struct Palette: Identifiable, Hashable, Codable, Sendable {
    var id = UUID()
    var name: String
    var note: String = ""
    var tones: [Tone]                  // order is the user's order; bands are equal width
    var roles: [Int] = [0, 0, 0]       // background, heading, button indexes for the preview (never reorders tones)
    var createdAt: Date = .now
}

struct RecentScan: Identifiable, Hashable, Codable, Sendable {
    var id = UUID()
    var tones: [Tone]
    var shares: [Int]
    var other: Int
    var source: SourceKind
    var at: Date = .now
}

/// Result of a scene analysis. Mirrors the prototype’s rules exactly.
struct SceneResult: Hashable, Sendable {
    enum Kind: Hashable, Sendable { case multi, single, tie, empty }
    var kind: Kind
    var tones: [SharedTone]
    var other: Int
    var isDark: Bool
    var lead: SharedTone? { tones.first }
}

enum Naming {
    /// Sample content used by previews and the prototype.
    static let fixtures: [String: Tone] = [
        "ivory": Tone(hex: "#F3E9D7", name: "Warm Ivory"), "bay": Tone(hex: "#426B83", name: "Bay Blue"),
        "tomato": Tone(hex: "#C54B36", name: "Tomato Red"), "espresso": Tone(hex: "#372923", name: "Espresso"),
        "mist": Tone(hex: "#A9C6D3", name: "Morning Mist"), "white": Tone(hex: "#FFFFFF", name: "Pure White"),
        "black": Tone(hex: "#111113", name: "Near Black"), "sail": Tone(hex: "#F7F4EE", name: "Sail White"),
        "patina": Tone(hex: "#8FB8A5", name: "Pale Weathered Copper Patina Green"), "concrete": Tone(hex: "#787878", name: "Concrete Gray"),
    ]
    static let names: [(String, String)] = [
        ("Snow","#FBFAF7"),("Bone","#E3DACB"),("Sand","#D8C3A0"),("Oat","#C9B79C"),("Stone","#A8A29A"),("Concrete Gray","#787878"),("Graphite","#4A4D52"),("Charcoal","#2B2D31"),
        ("Cherry Red","#B3192C"),("Brick","#9C3B2A"),("Coral","#F07A62"),("Terracotta","#C8653F"),("Burnt Orange","#C9601C"),("Tangerine","#F28C28"),("Amber","#F2A93B"),
        ("Mustard","#D3A72C"),("Lemon","#F4DA4A"),("Butter","#F4E3A1"),("Olive","#7C7A33"),("Moss","#5E7A3A"),("Leaf Green","#3F8F3A"),("Forest","#2F5E2A"),("Mint","#A8DCC0"),
        ("Sage","#9DB59A"),("Teal","#22777A"),("Aqua","#5FC6C9"),("Sky Blue","#8EC5EA"),("Powder Blue","#BCD6E6"),("Denim","#4F6F99"),("Cobalt","#2C4FA8"),("Navy","#1C2A4A"),
        ("Midnight","#121A2E"),("Lavender","#B9A8D8"),("Violet","#7B4BB8"),("Plum","#6B2E5E"),("Magenta","#D0287A"),("Hot Pink","#E0297A"),("Blush","#F2B8C6"),("Rose","#C9677C"),
        ("Chocolate","#5A3826"),("Cocoa","#7A5440"),("Caramel","#B07A45"),("Peach","#F6C3A1"),("Golden Yellow","#F2C12E"),("Orchid","#B02BB5"),
    ]
    private static let fixLab = fixtures.values.map { ($0, ColorMath.lab($0.rgb)) }
    private static let nameLab = names.map { ($0.0, ColorMath.lab(ColorMath.rgb(hex: $0.1)!)) }

    /// A measured colour. Sample fixtures apply within ΔE 12 (staged content); otherwise the closest plain name keeps the measured HEX.
    static func tone(measured c: RGB) -> Tone {
        let p = ColorMath.lab(c)
        if let best = fixLab.min(by: { ColorMath.deltaE(p, $0.1) < ColorMath.deltaE(p, $1.1) }), ColorMath.deltaE(p, best.1) < 12 { return best.0 }
        return Tone(hex: ColorMath.hex(c), name: closestName(p))
    }
    /// A typed or generated value: the HEX is kept exactly; fixture names only on an exact match.
    static func tone(hex: String) -> Tone {
        if let f = fixtures.values.first(where: { $0.hex == hex }) { return f }
        return Tone(hex: hex, name: closestName(ColorMath.lab(ColorMath.rgb(hex: hex) ?? RGB(0, 0, 0))))
    }
    private static func closestName(_ p: Lab) -> String {
        nameLab.min(by: { ColorMath.deltaE(p, $0.1) < ColorMath.deltaE(p, $1.1) })?.0 ?? "Color"
    }
    /// Lightest = background, darkest = heading, most vivid of the rest = button.
    static func autoRoles(_ tones: [Tone]) -> [Int] {
        guard tones.count > 1 else { return [0, 0, 0] }
        let L = tones.enumerated().map { (ColorMath.lab($0.element.rgb), $0.offset) }
        let bg = L.max(by: { $0.0.L < $1.0.L })!.1
        let hd = L.filter { $0.1 != bg }.min(by: { $0.0.L < $1.0.L })!.1
        let rest = L.filter { $0.1 != bg && $0.1 != hd }.max(by: { hypot($0.0.a, $0.0.b) < hypot($1.0.a, $1.0.b) })
        return [bg, hd, rest?.1 ?? hd]
    }
}

/// VoiceOver phrasing: “Tomato Red, red family, 12 percent, favorite”. The code is a separate element.
func accessibilityLabel(_ t: Tone, share: Int? = nil, favorite: Bool = false) -> String {
    var p = [t.name, "\(t.family) family"]
    if let share { p.append("\(share) percent") }
    if favorite { p.append("favorite") }
    return p.joined(separator: ", ")
}
