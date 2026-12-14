import AppKit
import CoreText
import SwiftUI

enum ThemeID: String, CaseIterable, Identifiable {
    case clean, brutal
    var id: String { rawValue }
    var title: String { self == .clean ? "Clean" : "Neo Brutal" }
    static let key = "theme"
}

/// All colours, fonts and shapes the views use. Two looks: the original clean cards, and the
/// neo-brutalist style from Atlas (cream paper, ink borders, hard offset shadows, flat colours).
struct Theme {
    let id: ThemeID
    var brutal: Bool { id == .brutal }

    // Palette shared with Atlas
    static let paper = Color(hex: 0xF3EDE2)
    static let ink = Color(hex: 0x111111)
    static let yellow = Color(hex: 0xFFD23F)
    static let pink = Color(hex: 0xFF5C8A)
    static let blueB = Color(hex: 0x5B8CFF)
    static let violet = Color(hex: 0xB99CFF)
    static let greenB = Color(hex: 0x5EE6A0)
    static let orangeB = Color(hex: 0xFF9A62)
    static let redB = Color(hex: 0xFF4D4D)
    static let cleanAccent = Color(red: 0.16, green: 0.55, blue: 1.0)

    var ink: Color { brutal ? Theme.ink : .primary }
    var sub: Color { brutal ? Theme.ink.opacity(0.62) : .secondary }
    var faint: Color { brutal ? Theme.ink.opacity(0.45) : Color.secondary.opacity(0.7) }
    var accent: Color { brutal ? Theme.blueB : Theme.cleanAccent }
    /// Selected segment / pill.
    var selFill: Color { brutal ? Theme.yellow : Theme.cleanAccent }
    var selText: Color { brutal ? Theme.ink : .white }
    var track: Color { brutal ? Theme.ink.opacity(0.08) : Color.primary.opacity(0.1) }
    var good: Color { brutal ? Theme.greenB : .green }
    var warn: Color { brutal ? Theme.orangeB : .orange }
    var bad: Color { brutal ? Theme.redB : .red }
    var heroFill: Color { brutal ? Theme.violet : Theme.cleanAccent.opacity(0.1) }

    func display(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        brutal ? .custom("Space Grotesk", size: size + 0.5).weight(weight == .semibold ? .bold : weight)
               : .system(size: size, weight: weight)
    }
    func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        brutal ? .custom("JetBrains Mono", size: size).weight(weight == .semibold ? .bold : weight)
               : .system(size: size, weight: weight).monospacedDigit()
    }
    /// Section label text.
    func label(_ s: String) -> Text {
        Text(s.uppercased())
            .font(brutal ? .custom("JetBrains Mono", size: 10.5).weight(.heavy) : .system(size: 10.5, weight: .semibold))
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
                .background(fill ?? .white)
                .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: border))
                .background(Rectangle().fill(Theme.ink).offset(x: shadow, y: shadow))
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
            label
                .foregroundColor(Theme.ink)
                .background(prominent ? Theme.yellow : .white)
                .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 2))
                .background(Rectangle().fill(Theme.ink).offset(x: pressed ? 0 : s, y: pressed ? 0 : s))
                .offset(x: pressed ? s : 0, y: pressed ? s : 0)
                .contentShape(Rectangle())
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
                    Rectangle().fill(isOn ? Theme.greenB : Color.white)
                    Rectangle().fill(isOn ? Theme.ink : Theme.ink.opacity(0.85))
                        .frame(width: 14, height: 14)
                        .padding(3)
                }
                .frame(width: 42, height: 22)
                .overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 2))
                .background(Rectangle().fill(Theme.ink).offset(x: 2, y: 2))
                .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isOn)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
            content.background(Color.white).overlay(Rectangle().strokeBorder(Theme.ink, lineWidth: 2))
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
