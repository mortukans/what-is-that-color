import SwiftUI

/// Interface tokens. Values live in Resources/Assets.xcassets (light + dark) and match Color Tokens/tokens.json exactly.
/// Brand colours are for the mark and marketing only — they never appear in UI chrome or swatch positions.
extension Color {
    static let ink = Color("ink", bundle: .module)                     // primary buttons, selection, focus
    static let onInk = Color("onInk", bundle: .module)
    static let labelSecondary = Color("labelSecondary", bundle: .module) // darker than .secondaryLabel: 6.45 : 1 on white
    static let controlBorder = Color("controlBorder", bundle: .module)
    static let fill = Color("fill", bundle: .module)
    static let success = Color("success", bundle: .module)
    static let successTint = Color("successTint", bundle: .module)
    static let warning = Color("warning", bundle: .module)
    static let warningTint = Color("warningTint", bundle: .module)
    static let error = Color("error", bundle: .module)
    static let errorTint = Color("errorTint", bundle: .module)
    static let cameraBacking = Color.black.opacity(0.58)
    // Brand (mark / marketing only)
    static let brandVermilion = Color("brandVermilion", bundle: .module)
    static let brandBay = Color("brandBay", bundle: .module)
    static let brandFog = Color("brandFog", bundle: .module)
    static let brandInk = Color("brandInk", bundle: .module)
}

/// Motion tokens — see Motion/Motion-sheet.pdf. Only outlines, positions and chrome opacity animate; sample fills never do.
enum Motion {
    static let identity = Animation.smooth(duration: 0.30)
    static let targetEntry = Animation.spring(response: 0.16, dampingFraction: 0.9)
    static let labelFade = Animation.linear(duration: 0.12)
    static let freezeOutline = Animation.smooth(duration: 0.33)
    static let savePulse = Animation.spring(response: 0.18, dampingFraction: 0.6)
    static let openTone = Animation.smooth(duration: 0.26)
    static let reorderSettle = Animation.spring(response: 0.18, dampingFraction: 0.85)
    static let undo = Animation.easeOut(duration: 0.16)
    static let export = Animation.easeOut(duration: 0.24)
    /// Reduce Motion: short fades or instant updates.
    static func resolve(_ a: Animation, reduce: Bool) -> Animation? { reduce ? .linear(duration: 0.12) : a }
}

/// Swatch fill: flat, opaque, with a hairline only when the edge would vanish. No glass, gradient, blur or shadow — ever.
struct SampleFill: View {
    let tone: Tone
    var corner: CGFloat = 10
    var body: some View {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(tone.color)
            .overlay {
                if ColorMath.needsHairline(tone.rgb) {
                    RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(Color.controlBorder.opacity(0.6), lineWidth: 0.5)
                }
            }
            .transaction { $0.animation = nil }   // colour changes are always instant
    }
}

/// Liquid Glass on iOS 26, material fallback before, opaque with Reduce Transparency.
struct GlassBackground: ViewModifier {
    var shape: AnyShape = AnyShape(Capsule())
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Color(.secondarySystemGroupedBackground), in: shape).overlay(shape.stroke(Color(.separator), lineWidth: 0.5))
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) { content.glassEffect(.regular, in: shape) } else { content.background(.regularMaterial, in: shape) }
            #else
            content.background(.regularMaterial, in: shape)
            #endif
        }
    }
}
extension View {
    func glass<S: Shape>(_ s: S) -> some View { modifier(GlassBackground(shape: AnyShape(s))) }
}
