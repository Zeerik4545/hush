import AppKit
import CoreText
import SwiftUI

// Material 3 Expressive for the two Material themes: tonal colour roles, Roboto Flex
// emphasized type, the expressive shape library, springy shape-changing controls.
// Same design as Atlas's Material themes.

enum M3 {
    static var dark: Bool { ThemeID.current == .materialDark }

    static var surface: Color { dark ? Color(hex: 0x141218) : Color(hex: 0xE9E1F8) }
    static var container: Color { dark ? Color(hex: 0x211F26) : Color(hex: 0xF7F2FA) }
    static var containerHigh: Color { dark ? Color(hex: 0x2B2930) : Color(hex: 0xECE6F0) }
    static var containerLowest: Color { dark ? Color(hex: 0x0F0D13) : .white }
    static var onSurface: Color { dark ? Color(hex: 0xE6E0E9) : Color(hex: 0x1D1B20) }
    static var onSurfaceVariant: Color { dark ? Color(hex: 0xCAC4D0) : Color(hex: 0x49454F) }
    static var outline: Color { dark ? Color(hex: 0x938F99) : Color(hex: 0x79747E) }
    static var primary: Color { dark ? Color(hex: 0xCFBCFF) : Color(hex: 0x65558F) }
    static var onPrimary: Color { dark ? Color(hex: 0x381E72) : .white }
    static var primaryContainer: Color { dark ? Color(hex: 0x4F378B) : Color(hex: 0xE9DDFF) }
    static var onPrimaryContainer: Color { dark ? Color(hex: 0xEADDFF) : Color(hex: 0x22005D) }
    static var secondaryContainer: Color { dark ? Color(hex: 0x4A4458) : Color(hex: 0xE8DEF8) }
    static var onSecondaryContainer: Color { dark ? Color(hex: 0xE8DEF8) : Color(hex: 0x1D192B) }
    static var tertiaryContainer: Color { dark ? Color(hex: 0x6B2C62) : Color(hex: 0xFFD8F4) }
    static var onTertiaryContainer: Color { dark ? Color(hex: 0xFFD8F4) : Color(hex: 0x3B0735) }
    static var good: Color { dark ? Color(hex: 0x7EDB9A) : Color(hex: 0x1F7A45) }
    static var warn: Color { dark ? Color(hex: 0xFFB77C) : Color(hex: 0x9A5B13) }
    static var error: Color { dark ? Color(hex: 0xFFB4AB) : Color(hex: 0xBA1A1A) }

    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.6)
    static let fast = Animation.spring(response: 0.26, dampingFraction: 0.68)

    /// Roboto Flex at a weight (100–1000) and width (25–151).
    static func font(_ size: CGFloat, weight: CGFloat = 400, width: CGFloat = 100) -> Font {
        let key = "\(size)-\(weight)-\(width)"
        if let f = cache[key] { return f }
        let axes: [NSNumber: CGFloat] = [
            NSNumber(value: 0x7767_6874): weight,                 // wght
            NSNumber(value: 0x7764_7468): width,                  // wdth
            NSNumber(value: 0x6F70_737A): min(max(size, 8), 144), // opsz
        ]
        let desc = CTFontDescriptorCreateWithAttributes([
            kCTFontFamilyNameAttribute: "Roboto Flex",
            kCTFontVariationAttribute: axes,
        ] as CFDictionary)
        let f = Font(CTFontCreateWithFontDescriptor(desc, size, nil))
        cache[key] = f
        return f
    }
    nonisolated(unsafe) private static var cache: [String: Font] = [:]

    /// Big, heavy, condensed — for hero numbers and headlines.
    static func emphasized(_ size: CGFloat) -> Font { font(size, weight: 780, width: 40) }
}

/// Polar "blob" from the expressive shape library: a circle with `lobes` bumps (cookie, clover,
/// burst). Depth and rotation animate, so shapes can morph and turn.
struct M3Blob: Shape {
    var lobes: Int = 9
    var depth: CGFloat = 0.08
    var rotation: Double = 0

    var animatableData: AnimatablePair<CGFloat, Double> {
        get { AnimatablePair(depth, rotation) }
        set { depth = newValue.first; rotation = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let R = Double(min(rect.width, rect.height) / 2)
        let d = Double(depth)
        var p = Path()
        let n = 160
        for i in 0...n {
            let t = Double(i) / Double(n) * 2 * .pi
            let r = R * (1 + d * Foundation.cos(Double(lobes) * (t + rotation))) / (1 + d)
            let pt = CGPoint(x: c.x + CGFloat(r * Foundation.cos(t)), y: c.y + CGFloat(r * Foundation.sin(t)))
            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }
}

/// Rounded rectangle whose corners morph between a pill (1) and a squarer shape.
struct MorphRect: Shape {
    var roundness: CGFloat
    var animatableData: CGFloat { get { roundness } set { roundness = newValue } }
    func path(in r: CGRect) -> Path {
        Path(roundedRect: r, cornerRadius: min(r.width, r.height) / 2 * roundness, style: .continuous)
    }
}

/// M3 Expressive switch: the thumb grows and shows a check when on.
struct M3Switch: View {
    let isOn: Bool
    let set: (Bool) -> Void
    @State private var pressed = false

    var body: some View {
        Button { withAnimation(M3.spring) { set(!isOn) } } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                // Off: outlined track (outline capsule with the track inset 2pt inside it).
                Capsule().fill(isOn ? M3.primary : M3.outline)
                    .frame(width: 48, height: 30)
                    .overlay { if !isOn { Capsule().fill(M3.containerHigh).padding(2) } }
                Circle().fill(isOn ? M3.onPrimary : M3.outline)
                    .frame(width: isOn ? 22 : 14, height: isOn ? 22 : 14)
                    .overlay {
                        if isOn {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundColor(M3.primary)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .padding(isOn ? 4 : 7)
            }
            .frame(width: 48, height: 30)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(M3.spring, value: isOn)
    }
}
