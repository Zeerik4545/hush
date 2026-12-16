import AppKit
import CoreText
import SwiftUI

enum ThemeID: String, CaseIterable, Identifiable {
    case clean, brutal, vintage, material, materialDark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .clean: "Clean"; case .brutal: "Neo Brutal"; case .vintage: "Vintage"
        case .material: "Material"; case .materialDark: "Material Dark"
        }
    }
    static let key = "theme"
    /// The saved choice, for code that has no access to the environment (static palette, shapes).
    static var current: ThemeID { ThemeID(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .clean }
}

/// All colours, fonts and shapes the views use. Two looks: the original clean cards, and the
/// neo-brutalist style from Atlas (cream paper, ink borders, hard offset shadows, flat colours).
struct Theme {
    let id: ThemeID
    /// Bordered "box" look: Neo Brutal, and Vintage (same layout, hand-inked and sepia).
    var brutal: Bool { id == .brutal || id == .vintage }
    var vintage: Bool { id == .vintage }
    /// Material 3 Expressive (light or dark). Uses the clean layout with expressive overrides.
    var m3: Bool { id == .material || id == .materialDark }

    // Palette shared with Atlas. Vintage swaps in faded 1930s cartoon colours.
    private static var v: Bool { ThemeID.current == .vintage }
    static var paper: Color { v ? Color(hex: 0xE9D9B4) : Color(hex: 0xF3EDE2) }
    static var card: Color { v ? Color(hex: 0xF4E9CF) : .white }
    static var ink: Color { v ? Color(hex: 0x2A1E14) : Color(hex: 0x111111) }
    /// Hard shadow colour: solid ink for brutal, a soft sepia smudge for vintage.
    static var shadowInk: Color { v ? Color(hex: 0x2A1E14).opacity(0.28) : Color(hex: 0x111111) }
    static var yellow: Color { v ? Color(hex: 0xE8B33A) : Color(hex: 0xFFD23F) }
    static var pink: Color { v ? Color(hex: 0xD9776B) : Color(hex: 0xFF5C8A) }
    static var blueB: Color { v ? Color(hex: 0x6F97B0) : Color(hex: 0x5B8CFF) }
    static var violet: Color { v ? Color(hex: 0xA68AA6) : Color(hex: 0xB99CFF) }
    static var greenB: Color { v ? Color(hex: 0x93AE6E) : Color(hex: 0x5EE6A0) }
    static var orangeB: Color { v ? Color(hex: 0xDB8B4A) : Color(hex: 0xFF9A62) }
    static var redB: Color { v ? Color(hex: 0xC8402F) : Color(hex: 0xFF4D4D) }
    static let cleanAccent = Color(red: 0.16, green: 0.55, blue: 1.0)

    var ink: Color { m3 ? M3.onSurface : brutal ? Theme.ink : .primary }
    var sub: Color { m3 ? M3.onSurfaceVariant : brutal ? Theme.ink.opacity(0.62) : .secondary }
    var faint: Color { m3 ? M3.outline : brutal ? Theme.ink.opacity(0.45) : Color.secondary.opacity(0.7) }
    var accent: Color { m3 ? M3.primary : brutal ? Theme.blueB : Theme.cleanAccent }
    /// Selected segment / pill.
    var selFill: Color { m3 ? M3.primary : brutal ? Theme.yellow : Theme.cleanAccent }
    var selText: Color { m3 ? M3.onPrimary : brutal ? Theme.ink : .white }
    var track: Color { m3 ? M3.secondaryContainer : brutal ? Theme.ink.opacity(0.08) : Color.primary.opacity(0.1) }
    var good: Color { m3 ? M3.good : brutal ? Theme.greenB : .green }
    var warn: Color { m3 ? M3.warn : brutal ? Theme.orangeB : .orange }
    var bad: Color { m3 ? M3.error : brutal ? Theme.redB : .red }
    /// Colour scheme the panel forces, if any.
    var scheme: ColorScheme? { id == .materialDark ? .dark : (brutal || id == .material) ? .light : nil }
    var heroFill: Color { brutal ? Theme.violet : Theme.cleanAccent.opacity(0.1) }

    func display(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        // Vintage: chunky title-card face for big text, an old-style serif for the rest.
        if vintage { return size >= 19 ? .custom("Ultra", size: size) : .custom("Old Standard TT", size: size + 0.5).weight(.bold) }
        if m3 {
            let w: CGFloat = weight == .bold || weight == .heavy ? 700 : weight == .semibold ? 620 : weight == .medium ? 520 : 430
            return size >= 20 ? M3.emphasized(size) : M3.font(size + 0.5, weight: w)
        }
        return brutal ? .custom("Space Grotesk", size: size + 0.5).weight(weight == .semibold ? .bold : weight)
               : .system(size: size, weight: weight)
    }
    func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        if vintage { return .custom("Courier Prime", size: size + 0.5).weight(.bold) }
        if m3 { return M3.font(size + 0.5, weight: weight == .regular ? 460 : 640).monospacedDigit() }
        return brutal ? .custom("JetBrains Mono", size: size).weight(weight == .semibold ? .bold : weight)
               : .system(size: size, weight: weight).monospacedDigit()
    }
    /// Section label text.
    func label(_ s: String) -> Text {
        if m3 { return Text(s).font(M3.font(13, weight: 650)).foregroundColor(M3.primary) }
        return Text(s.uppercased())
            .font(vintage ? .custom("Courier Prime", size: 11).weight(.bold)
                  : brutal ? .custom("JetBrains Mono", size: 10.5).weight(.heavy) : .system(size: 10.5, weight: .semibold))
            .tracking(brutal ? 1 : 0.6)
            .foregroundColor(brutal ? Theme.ink : .secondary)
    }

    static func registerFonts() {
        var dirs: [URL] = []
        if let res = Bundle.main.resourceURL { dirs.append(res.appendingPathComponent("Fonts")) }
        if let env = ProcessInfo.processInfo.environment["HUSH_FONTS"] { dirs.append(URL(fileURLWithPath: env)) }
        for dir in dirs {
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            for f in files where f.pathExtension == "ttf" {
                CTFontManagerRegisterFontsForURL(f as CFURL, .process, nil)
            }
        }
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = Theme(id: .clean)
}

extension EnvironmentValues {
    var theme: Theme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Surfaces

/// A card: soft rounded panel (clean) or white box with ink border and hard shadow (brutal).
struct Surface: ViewModifier {
    @Environment(\.theme) var t
    var fill: Color? = nil
    var radius: CGFloat = 14
    var shadow: CGFloat = 5
    var border: CGFloat = 2.5

    func body(content: Content) -> some View {
        if t.brutal {
            content
                .background(fill ?? Theme.card)
                .clipShape(InkShape(seed: shadow + border))
                .overlay(InkShape(seed: shadow + border).strokeBorder(Theme.ink, lineWidth: border))
                .background(InkShape(seed: shadow + border).fill(Theme.shadowInk).offset(x: shadow, y: shadow))
        } else if t.m3 {
            content.background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(fill ?? M3.container))
        } else {
            content
                .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill ?? Color.primary.opacity(0.055)))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(.primary.opacity(0.07)))
        }
    }
}

extension View {
    func surface(_ fill: Color? = nil, radius: CGFloat = 14, shadow: CGFloat = 5, border: CGFloat = 2.5) -> some View {
        modifier(Surface(fill: fill, radius: radius, shadow: shadow, border: border))
    }
}

/// Button that presses down onto its shadow (brutal) or a soft pill (clean).
struct ThemedButtonStyle: ButtonStyle {
    let t: Theme
    var prominent = false
    var small = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let label = configuration.label
            .font(t.display(small ? 11.5 : 13, .semibold))
            .padding(.horizontal, small ? 9 : 14).padding(.vertical, small ? 4 : 7)
        if t.brutal {
            let s: CGFloat = small ? 2.5 : 3.5
            if t.vintage {
                // Rubber-hose squash: wider and shorter while held, springs back on release.
                label
                    .foregroundColor(Theme.ink)
                    .background(prominent ? Theme.yellow : Theme.card)
                    .clipShape(InkShape(radius: 9, seed: s))
                    .overlay(InkShape(radius: 9, seed: s).strokeBorder(Theme.ink, lineWidth: 2))
                    .background(InkShape(radius: 9, seed: s).fill(Theme.shadowInk.opacity(pressed ? 0 : 1)).offset(x: 2, y: 3))
                    .scaleEffect(x: pressed ? 1.07 : 1, y: pressed ? 0.88 : 1, anchor: .bottom)
                    .animation(.spring(response: 0.25, dampingFraction: 0.45), value: pressed)
                    .contentShape(Rectangle())
            } else {
                label
                    .foregroundColor(Theme.ink)
                    .background(prominent ? Theme.yellow : .white)
                    .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 2))
                    .background(Rectangle().fill(Theme.ink).offset(x: pressed ? 0 : s, y: pressed ? 0 : s))
                    .offset(x: pressed ? s : 0, y: pressed ? s : 0)
                    .contentShape(Rectangle())
            }
        } else if t.m3 {
            // Expressive: pill at rest, corners squash toward a rounded square while pressed.
            label
                .font(M3.font(small ? 12 : 13.5, weight: 620))
                .foregroundColor(prominent ? M3.onPrimary : M3.onSecondaryContainer)
                .padding(.vertical, small ? 2 : 2)
                .background(MorphRect(roundness: pressed ? 0.4 : 1).fill(prominent ? M3.primary : M3.secondaryContainer))
                .contentShape(Capsule())
                .animation(M3.fast, value: pressed)
        } else {
            label
                .foregroundColor(prominent ? .white : t.accent)
                .background(Capsule().fill(prominent ? t.accent : t.accent.opacity(0.12)))
                .scaleEffect(pressed ? 0.96 : 1)
                .contentShape(Capsule())
        }
    }
}

/// Toggle: system switch (clean) or a chunky square switch (brutal).
struct ThemedToggle: View {
    @Environment(\.theme) var t
    let isOn: Bool
    let set: (Bool) -> Void

    var body: some View {
        if t.brutal {
            Button { set(!isOn) } label: {
                ZStack(alignment: isOn ? .trailing : .leading) {
                    InkShape(radius: 11).fill(isOn ? Theme.greenB : Theme.card)
                    Group {
                        if t.vintage { Circle().fill(Theme.ink) } else { Rectangle().fill(isOn ? Theme.ink : Theme.ink.opacity(0.85)) }
                    }
                    .frame(width: 14, height: 14)
                    .padding(3)
                }
                .frame(width: 42, height: 22)
                .overlay(InkShape(radius: 11).strokeBorder(Theme.ink, lineWidth: 2))
                .background(InkShape(radius: 11).fill(Theme.shadowInk).offset(x: 2, y: 2))
                .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isOn)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else if t.m3 {
            M3Switch(isOn: isOn, set: set)
        } else {
            Toggle("", isOn: Binding(get: { isOn }, set: set))
                .toggleStyle(.switch).controlSize(.small).labelsHidden().tint(t.accent)
        }
    }
}

/// Label shown inside a pop-up menu trigger.
struct MenuChip: View {
    @Environment(\.theme) var t
    let title: String
    var dim = false
    var big = false

    var body: some View {
        HStack(spacing: 4) {
            Text(title).font(big ? t.display(13, .semibold) : t.display(12, .medium)).lineLimit(1)
                .foregroundColor(dim ? t.sub : t.ink)
            Spacer(minLength: 2)
            Image(systemName: "chevron.up.chevron.down").font(.system(size: big ? 10 : 8, weight: .bold)).foregroundColor(t.sub)
        }
        .padding(.horizontal, big ? 10 : 8).padding(.vertical, big ? 7 : 6)
        .modifier(ChipBG(t: t))
        .contentShape(Rectangle())
    }
}

private struct ChipBG: ViewModifier {
    let t: Theme
    func body(content: Content) -> some View {
        if t.brutal {
            content.background(Theme.card).clipShape(InkShape(radius: 7)).overlay(InkShape(radius: 7).strokeBorder(Theme.ink, lineWidth: 2))
        } else if t.m3 {
            content.background(Capsule().fill(M3.containerHigh))
        } else {
            content.background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.primary.opacity(0.06)))
        }
    }
}

/// Tilted sticker, as in Atlas.
struct Sticker: View {
    let text: String
    var fill: Color = Theme.yellow
    var angle: Double = -4
    var size: CGFloat = 11

    var body: some View {
        if ThemeID.current == .vintage {
            // Rubber stamp: coloured letters in a double frame. Pale fills would vanish, so use ink.
            let ink = fill == Theme.yellow ? Theme.redB : fill == Theme.card ? Theme.ink : fill == Theme.greenB ? Color(hex: 0x557538) : fill
            Text(text)
                .font(.custom("Courier Prime", size: size).weight(.bold)).tracking(1.2)
                .foregroundColor(ink)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(Theme.card.opacity(0.85))
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(ink, lineWidth: 2.2))
                .overlay(RoundedRectangle(cornerRadius: 1).stroke(ink, lineWidth: 0.8).padding(3))
                .rotationEffect(.degrees(angle * 1.6))
        } else {
            neo
        }
    }

    private var neo: some View {
        Text(text)
            .font(.custom("Space Grotesk", size: size).weight(.bold))
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(fill)
            .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 2))
            .background(Rectangle().fill(Theme.ink).offset(x: 2, y: 2))
            .rotationEffect(.degrees(angle))
    }
}

// MARK: - Vintage ink shapes

/// Box outline: a plain rectangle for Neo Brutal and Clean, a hand-inked wobbly rounded box for
/// Vintage. Thin bars (dividers, ticks) stay straight.
struct InkShape: InsettableShape {
    var radius: CGFloat = 10
    var seed: CGFloat = 0
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        guard ThemeID.current == .vintage, r.width >= 14, r.height >= 14 else { return Path(r) }
        // Seed from the outer size so a fill and its inset outline wobble identically.
        return WobblyRect(radius: radius, seed: seed + rect.width.rounded().truncatingRemainder(dividingBy: 7)).path(in: r)
    }
    func inset(by amount: CGFloat) -> InkShape { var s = self; s.inset += amount; return s }
}

/// Rounded rectangle whose edges wobble slightly, like a hand-inked outline. Seeded, so stable.
struct WobblyRect: Shape {
    var radius: CGFloat = 10
    var seed: CGFloat = 0
    var amount: CGFloat = 1.1

    private func jitter(_ i: Int) -> CGFloat {
        let v = sin(CGFloat(i) * 12.9898 + seed * 78.233) * 43758.5453
        return (v - v.rounded(.down) - 0.5) * 2 * amount
    }

    func path(in rect: CGRect) -> Path {
        let r = min(radius, rect.width / 2, rect.height / 2)
        let b = rect.insetBy(dx: amount, dy: amount)
        var i = 0
        func edge(_ a: CGPoint, _ z: CGPoint) -> [CGPoint] {
            let len = hypot(z.x - a.x, z.y - a.y)
            if len < 12 { return [a] }   // pill ends: no straight run to wobble
            let steps = max(2, Int(len / 24))
            let nx = -(z.y - a.y) / max(len, 1), ny = (z.x - a.x) / max(len, 1)
            return (0..<steps).map { s in
                let t = CGFloat(s) / CGFloat(steps)
                let j = s == 0 ? 0 : jitter(i); i += 1
                return CGPoint(x: a.x + (z.x - a.x) * t + nx * j, y: a.y + (z.y - a.y) * t + ny * j)
            }
        }
        let top = edge(CGPoint(x: b.minX + r, y: b.minY), CGPoint(x: b.maxX - r, y: b.minY))
        let right = edge(CGPoint(x: b.maxX, y: b.minY + r), CGPoint(x: b.maxX, y: b.maxY - r))
        let bottom = edge(CGPoint(x: b.maxX - r, y: b.maxY), CGPoint(x: b.minX + r, y: b.maxY))
        let left = edge(CGPoint(x: b.minX, y: b.maxY - r), CGPoint(x: b.minX, y: b.minY + r))
        var p = Path()
        p.move(to: top[0]); top.dropFirst().forEach { p.addLine(to: $0) }
        p.addLine(to: CGPoint(x: b.maxX - r, y: b.minY))
        p.addQuadCurve(to: CGPoint(x: b.maxX, y: b.minY + r), control: CGPoint(x: b.maxX, y: b.minY))
        right.dropFirst().forEach { p.addLine(to: $0) }
        p.addLine(to: CGPoint(x: b.maxX, y: b.maxY - r))
        p.addQuadCurve(to: CGPoint(x: b.maxX - r, y: b.maxY), control: CGPoint(x: b.maxX, y: b.maxY))
        bottom.dropFirst().forEach { p.addLine(to: $0) }
        p.addLine(to: CGPoint(x: b.minX + r, y: b.maxY))
        p.addQuadCurve(to: CGPoint(x: b.minX, y: b.maxY - r), control: CGPoint(x: b.minX, y: b.maxY))
        left.dropFirst().forEach { p.addLine(to: $0) }
        p.addLine(to: CGPoint(x: b.minX, y: b.minY + r))
        p.addQuadCurve(to: CGPoint(x: b.minX + r, y: b.minY), control: CGPoint(x: b.minX, y: b.minY))
        p.closeSubpath()
        return p
    }
}
