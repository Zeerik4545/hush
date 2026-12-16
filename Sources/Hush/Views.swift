import SwiftUI

// MARK: - Panel

enum Tab: String, CaseIterable, Identifiable {
    case sound = "Sound", eq = "EQ", controls = "Controls", settings = "Settings"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .sound: "waveform"
        case .eq: "slider.vertical.3"
        case .controls: "hand.tap"
        case .settings: "gearshape"
        }
    }
}

struct PanelView: View {
    @ObservedObject var c: EarbudsController
    @AppStorage(ThemeID.key) private var themeRaw = ThemeID.clean.rawValue
    @AppStorage(Seed.key) private var seedRaw = Seed.purple.rawValue
    @AppStorage(Seed.customKey) private var customSeed = 0
    @State var tab: Tab = .sound

    var t: Theme { Theme(id: ThemeID(rawValue: themeRaw) ?? .clean) }
    var ready: Bool { c.status == .connected && c.hasState }

    var body: some View {
        VStack(spacing: t.brutal ? 14 : 12) {
            HeaderCard(c: c)
            if ready {
                VStack(spacing: t.brutal ? 14 : 12) {
                    Segmented(items: Tab.allCases, selection: tab, label: { $0.rawValue }, symbol: { $0.symbol }) { new in
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { tab = new }
                    }
                    Group {
                        switch tab {
                        case .sound: SoundTab(c: c)
                        case .eq: EQTab(c: c)
                        case .controls: ControlsTab(c: c)
                        case .settings: SettingsTab(c: c)
                        }
                    }
                    .id(tab)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 10)), removal: .opacity))
                    .frame(maxWidth: .infinity, alignment: .top)
                }
                .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .bottom)), removal: .opacity))
            } else {
                StatusCard(c: c).transition(.opacity)
            }
            Footer(c: c)
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.82), value: ready)
        .padding(14)
        .padding(.trailing, t.brutal ? 2 : 0)
        .frame(width: 390)
        .background(t.brutal ? Theme.paper : t.m3 ? M3.surface : Color.clear)
        .environment(\.theme, t)
        .modifier(ForceScheme(scheme: t.scheme))
        .id("\(seedRaw)-\(customSeed)")   // colours are read statically: redraw when the seed changes
    }
}

struct ForceScheme: ViewModifier {
    let scheme: ColorScheme?
    func body(content: Content) -> some View {
        if let scheme { content.environment(\.colorScheme, scheme) } else { content }
    }
}

// MARK: - Building blocks

struct Card<Content: View>: View {
    @Environment(\.theme) var t
    var title: String?
    var accessory: AnyView? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                HStack {
                    t.label(title)
                    Spacer()
                    if let accessory { accessory }
                }
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface()
    }
}

/// Segmented control with a selection pill that slides between options.
struct Segmented<T: Hashable & Identifiable>: View {
    @Environment(\.theme) var t
    @Namespace private var ns
    let items: [T]
    let selection: T
    let label: (T) -> String
    var symbol: ((T) -> String)? = nil
    let onSelect: (T) -> Void

    var body: some View {
        if t.m3 { connected } else { classic }
    }

    /// Expressive connected button group: tight inner corners; the selected item rounds out
    /// fully, takes the primary colour and shows a check.
    private var connected: some View {
        HStack(spacing: 3) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                let on = item == selection
                let first = i == 0, last = i == items.count - 1
                let outer: CGFloat = 18, inner: CGFloat = 6
                Button {
                    withAnimation(M3.spring) { onSelect(item) }
                } label: {
                    HStack(spacing: 4) {
                        if on { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).transition(.scale.combined(with: .opacity)) }
                        else if let symbol { Image(systemName: symbol(item)).font(.system(size: 11, weight: .semibold)) }
                        Text(label(item)).font(M3.font(12.5, weight: on ? 660 : 520)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity).frame(height: 36)
                    .foregroundColor(on ? M3.onPrimary : M3.onSecondaryContainer)
                    .background(UnevenRoundedRectangle(
                        topLeadingRadius: on || first ? outer : inner, bottomLeadingRadius: on || first ? outer : inner,
                        bottomTrailingRadius: on || last ? outer : inner, topTrailingRadius: on || last ? outer : inner,
                        style: .continuous).fill(on ? M3.primary : M3.secondaryContainer))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var classic: some View {
        HStack(spacing: t.brutal ? 0 : 4) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                let on = item == selection
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) { onSelect(item) }
                } label: {
                    HStack(spacing: 5) {
                        if let symbol { Image(systemName: symbol(item)).font(.system(size: 11, weight: .semibold)) }
                        Text(label(item)).font(t.display(12, on ? .semibold : .medium)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .foregroundColor(on ? t.selText : t.ink)
                    .background {
                        if on {
                            if t.brutal {
                                Rectangle().fill(Theme.yellow).matchedGeometryEffect(id: "pill", in: ns)
                            } else {
                                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(t.selFill)
                                    .matchedGeometryEffect(id: "pill", in: ns)
                            }
                        }
                    }
                    .overlay(alignment: .leading) {
                        if t.brutal && i > 0 { Rectangle().fill(Theme.ink).frame(width: 2) }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .modifier(SegmentedBG(t: t))
    }
}

private struct SegmentedBG: ViewModifier {
    let t: Theme
    func body(content: Content) -> some View {
        if t.brutal {
            content
                .background(Theme.card).clipShape(InkShape())
                .overlay(InkShape().strokeBorder(Theme.ink, lineWidth: 2.5))
                .background(InkShape().fill(Theme.shadowInk).offset(x: 3, y: 3))
        } else {
            content
                .padding(3)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.primary.opacity(0.06)))
        }
    }
}

struct ToggleRow: View {
    @Environment(\.theme) var t
    let title: String
    var subtitle: String? = nil
    let isOn: Bool
    let set: (Bool) -> Void
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(t.display(13, .medium)).foregroundColor(t.ink)
                if let subtitle { Text(subtitle).font(t.display(11, .regular)).foregroundColor(t.sub) }
            }
            Spacer()
            ThemedToggle(isOn: isOn, set: set)
        }
    }
}

struct Rule: View {
    @Environment(\.theme) var t
    var body: some View {
        if t.brutal { Rectangle().fill(Theme.ink).frame(height: 2) } else { Divider().opacity(0.5) }
    }
}

// MARK: - Header

struct HeaderCard: View {
    @ObservedObject var c: EarbudsController
    @Environment(\.theme) var t

    var connected: Bool { c.status == .connected && c.hasState }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                EarbudsBadge(connecting: c.status == .connecting, connected: connected,
                             ping: c.connectionCount, mode: c.state.sound.ambient)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(c.deviceName).font(t.display(16, .semibold)).foregroundColor(t.ink)
                        if t.brutal && connected {
                            Sticker(text: c.state.sound.ambient.shortTitle.uppercased(),
                                    fill: c.state.sound.ambient == .noiseCanceling ? Theme.yellow
                                        : c.state.sound.ambient == .transparency ? Theme.greenB : Theme.card)
                                .id(c.state.sound.ambient)
                                .transition(.scale(scale: 0.4).combined(with: .opacity))
                        }
                    }
                    HStack(spacing: 5) {
                        StatusDot(color: statusColor, pulsing: c.status == .connecting)
                        Text(statusText).font(t.display(11.5, .regular)).foregroundColor(t.sub)
                            .contentTransition(.opacity)
                    }
                }
                Spacer()
                if c.status == .connected {
                    RefreshButton(c: c)
                }
            }
            if connected {
                HStack(spacing: 10) {
                    BatteryTile(label: "L", level: c.state.battery.left, charging: c.state.battery.leftCharging,
                                trigger: c.connectionCount, delay: 0.05)
                    BatteryTile(label: "R", level: c.state.battery.right, charging: c.state.battery.rightCharging,
                                trigger: c.connectionCount, delay: 0.15)
                    if let caseLevel = c.state.battery.caseLevel {
                        BatteryTile(label: "Case", level: caseLevel, charging: false,
                                    trigger: c.connectionCount, delay: 0.25)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: c.state.sound.ambient)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: connected)
        .padding(14)
        .modifier(HeroBG(t: t))
    }

    var statusText: String {
        switch c.status {
        case .connected: c.state.sound.ambient.title
        case .connecting: "Connecting…"
        case .disconnected: "Not connected"
        case .notPaired: "Not paired"
        case .failed: "Connection problem"
        }
    }
    var statusColor: Color {
        switch c.status {
        case .connected: t.good
        case .connecting: t.warn
        default: t.faint
        }
    }
}

private struct HeroBG: ViewModifier {
    let t: Theme
    func body(content: Content) -> some View {
        if t.brutal {
            content.surface(Theme.violet, shadow: 6, border: 3)
        } else if t.m3 {
            // Primary container with oversized expressive shapes cropped by the card.
            content.background {
                Rectangle().fill(M3.primaryContainer).overlay(alignment: .topTrailing) {
                    M3Blob(lobes: 12, depth: 0.07).fill(M3.onPrimaryContainer.opacity(0.07))
                        .frame(width: 200, height: 200).offset(x: 80, y: -90)
                }
                .overlay(alignment: .topTrailing) {
                    M3Blob(lobes: 4, depth: 0.17, rotation: 0.4).fill(M3.tertiaryContainer)
                        .frame(width: 56, height: 56).offset(x: -96, y: -18)
                }
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 32, bottomLeadingRadius: 32,
                                                  bottomTrailingRadius: 32, topTrailingRadius: 12, style: .continuous))
            }
        } else {
            content
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LinearGradient(colors: [t.accent.opacity(0.16), t.accent.opacity(0.04)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing)))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(t.accent.opacity(0.18)))
        }
    }
}

struct RefreshButton: View {
    @ObservedObject var c: EarbudsController
    @Environment(\.theme) var t
    @State private var spins = 0.0

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.6)) { spins += 360 }
            Task { await c.refresh() }
        } label: {
            Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .bold))
                .rotationEffect(.degrees(spins))
        }
        .buttonStyle(ThemedButtonStyle(t: t, small: true))
        .help("Refresh")
    }
}

struct StatusDot: View {
    let color: Color
    let pulsing: Bool
    @State private var on = false
    var body: some View {
        Circle().fill(color).frame(width: 7, height: 7)
            .opacity(pulsing && on ? 0.25 : 1)
            .onAppear { animate() }
            .onChange(of: pulsing) { _, _ in animate() }
    }
    private func animate() {
        guard pulsing else { on = false; return }
        withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { on = true }
    }
}

/// Earbuds icon. Rings ripple out while connecting, and ping once when a connection completes.
struct EarbudsBadge: View {
    @Environment(\.theme) var t
    let connecting: Bool
    let connected: Bool
    let ping: Int
    let mode: AmbientMode
    @State private var pingStart: Date?

    var body: some View {
        TimelineView(.animation(paused: !connecting && pingStart == nil)) { tl in
            let now = tl.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let p = progress(now: now, ring: i)
                    ringShape
                        .stroke(t.brutal ? Theme.ink : t.accent, lineWidth: t.brutal ? 2 : 1.5)
                        .frame(width: 42, height: 42)
                        .scaleEffect(1 + p * 0.9)
                        .opacity(p > 0 ? (1 - p) * 0.8 : 0)
                }
                badgeFill.frame(width: 42, height: 42)
                Image(systemName: mode == .transparency && connected ? "ear" : "earbuds")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(t.brutal ? Theme.ink : t.m3 ? M3.onPrimary : t.accent)
                    .symbolEffect(.bounce, value: ping)
                    .contentTransition(.symbolEffect(.replace))
                    .opacity(connected || connecting ? 1 : 0.5)
            }
            .frame(width: 46, height: 46)
        }
        .onChange(of: ping) { _, _ in
            pingStart = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { pingStart = nil }
        }
    }

    private var ringShape: AnyShape {
        t.brutal ? AnyShape(Rectangle()) : AnyShape(Circle())
    }

    @ViewBuilder private var badgeFill: some View {
        if t.brutal {
            InkShape().fill(Theme.yellow)
                .overlay(InkShape().strokeBorder(Theme.ink, lineWidth: 2.5))
                .background(InkShape().fill(Theme.shadowInk).offset(x: 3, y: 3))
        } else if t.m3 {
            M3Blob(lobes: 9, depth: 0.09, rotation: connected ? .pi / 9 : 0).fill(M3.primary)
                .animation(M3.spring, value: connected)
        } else {
            Circle().fill(t.accent.opacity(0.18))
        }
    }

    /// 0…1 expansion of ring `i`, or 0 when idle.
    private func progress(now: TimeInterval, ring i: Int) -> Double {
        if let start = pingStart {
            let p = (now - start.timeIntervalSinceReferenceDate - Double(i) * 0.18) / 1.0
            return p > 0 && p < 1 ? p : 0
        }
        if connecting {
            let period = 1.8
            return (now / period + Double(i) / 3).truncatingRemainder(dividingBy: 1)
        }
        return 0
    }
}

struct BatteryTile: View {
    @Environment(\.theme) var t
    let label: String
    let level: UInt8
    let charging: Bool
    var trigger = 0
    var delay = 0.0
    @State private var shown: Double = 0

    var available: Bool { level <= 9 }
    var percent: Int { available ? (Int(level) + 1) * 10 : 0 }
    var color: Color { percent <= 20 ? t.bad : percent <= 40 ? t.warn : t.good }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 4) {
                Text(label).font(t.brutal ? t.mono(11, .semibold) : t.display(11, .semibold)).foregroundColor(t.sub)
                if charging {
                    Image(systemName: "bolt.fill").font(.system(size: 9)).foregroundColor(t.brutal ? Theme.ink : .yellow)
                        .symbolEffect(.pulse, options: .repeating)
                }
                Spacer()
                Text(available ? "\(percent)%" : "—")
                    .font(t.mono(13))
                    .foregroundColor(available ? t.ink : t.sub)
                    .contentTransition(.numericText())
            }
            bar
        }
        .padding(10)
        .modifier(TileBG(t: t))
        .onAppear { fill() }
        .onChange(of: trigger) { _, _ in shown = 0; fill() }
        .onChange(of: percent) { _, _ in fill() }
    }

    private func fill() {
        withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(delay)) {
            shown = Double(percent) / 100
        }
    }

    @ViewBuilder private var bar: some View {
        GeometryReader { g in
            if t.brutal {
                ZStack(alignment: .leading) {
                    Rectangle().fill(Theme.card)
                    Rectangle().fill(color).frame(width: g.size.width * shown)
                    // 10 segments, one per step the earbuds report
                    HStack(spacing: 0) {
                        ForEach(0..<10, id: \.self) { i in
                            Spacer(minLength: 0)
                            if i < 9 { Rectangle().fill(Theme.ink.opacity(0.35)).frame(width: 1) }
                        }
                    }
                }
                .clipShape(InkShape(radius: 6))
                .overlay(InkShape(radius: 6).strokeBorder(Theme.ink, lineWidth: 2))
            } else {
                ZStack(alignment: .leading) {
                    Capsule().fill(t.track)
                    Capsule().fill(color).frame(width: g.size.width * shown)
                }
            }
        }
        .frame(height: t.brutal ? 10 : t.m3 ? 8 : 5)
    }
}

private struct TileBG: ViewModifier {
    let t: Theme
    func body(content: Content) -> some View {
        if t.brutal {
            content.surface(Theme.card, shadow: 3, border: 2)
        } else if t.m3 {
            content.background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(M3.containerLowest.opacity(M3.dark ? 0.55 : 0.85)))
        } else {
            content.background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.background.opacity(0.6)))
        }
    }
}

struct StatusCard: View {
    @ObservedObject var c: EarbudsController
    @Environment(\.theme) var t

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                switch c.status {
                case .notPaired:
                    title("No compatible earbuds are paired with this Mac.")
                    note("Pair them in System Settings → Bluetooth, then come back here.")
                case .disconnected:
                    title("Earbuds aren't connected.")
                    note("Take them out of the case and connect them from the Bluetooth menu. Hush picks them up automatically.")
                case .connecting:
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        title("Opening the control channel…")
                    }
                case .failed(let msg):
                    title(msg)
                    note("If the earbuds app on your phone is open, close it — the earbuds only allow one controller at a time.")
                case .connected:
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        title("Reading settings…")
                    }
                }
                if c.status != .connecting && c.status != .connected {
                    Button("Connect") { c.connect() }.buttonStyle(ThemedButtonStyle(t: t, prominent: true))
                }
            }
        }
    }

    func title(_ s: String) -> some View { Text(s).font(t.display(13, .medium)).foregroundColor(t.ink) }
    func note(_ s: String) -> some View { Text(s).font(t.display(12, .regular)).foregroundColor(t.sub) }
}

struct Footer: View {
    @ObservedObject var c: EarbudsController
    @Environment(\.theme) var t
    var body: some View {
        HStack {
            if c.hasState && !c.state.firmware.isEmpty {
                Text(t.brutal ? "FW \(c.state.firmware)" : "Firmware \(c.state.firmware)")
                    .font(t.brutal ? t.mono(10, .medium) : .system(size: 10.5)).foregroundColor(t.faint)
            }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }.buttonStyle(ThemedButtonStyle(t: t, small: true))
        }
        .padding(.horizontal, 2)
    }
}

// MARK: - Sound tab

struct SoundTab: View {
    @ObservedObject var c: EarbudsController
    @Environment(\.theme) var t
    var m: SoundModes { c.state.sound }

    var body: some View {
        VStack(spacing: t.brutal ? 14 : 10) {
            Card(title: "Mode") {
                Segmented(items: [AmbientMode.noiseCanceling, .normal, .transparency], selection: m.ambient,
                          label: { $0.shortTitle }, symbol: { $0.symbol }) { mode in c.update { $0.ambient = mode } }
            }

            if m.ambient == .noiseCanceling {
                Card(title: "Noise cancelling") {
                    Segmented(items: [NCMode.adaptive, .manual, .multiScene], selection: m.ncMode,
                              label: { $0.title }) { mode in c.update { $0.ncMode = mode } }

                    Group {
                        switch m.ncMode {
                        case .adaptive:
                            HStack {
                                Text("Currently adapting to").font(t.display(12, .regular)).foregroundColor(t.sub)
                                Text(m.adaptiveTitle).font(t.display(12, .semibold)).foregroundColor(t.ink)
                            }
                            ToggleRow(title: "Real-time adaptive", subtitle: "Keeps adjusting as your surroundings change",
                                      isOn: m.realTimeAdaptive) { on in c.update { $0.realTimeAdaptive = on } }
                        case .manual:
                            StrengthPicker(value: m.manualStrength) { v in c.update { $0.manualStrength = v } }
                        case .multiScene:
                            Segmented(items: NCScene.allCases, selection: m.scene, label: { $0.title },
                                      symbol: { $0.symbol }) { s in c.update { $0.scene = s } }
                        }
                    }
                    .transition(.opacity)
                    Rule()
                    ToggleRow(title: "Wind noise reduction",
                              subtitle: m.windDetected ? "Wind detected" : nil,
                              isOn: m.windSuppression) { on in c.update { $0.windSuppression = on } }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }

            if m.ambient == .transparency {
                Card(title: "Transparency") {
                    Segmented(items: TransparencyMode.allCases, selection: m.transparency,
                              label: { $0.title }) { tm in c.update { $0.transparency = tm } }
                    Text(m.transparency == .vocal ? "Brings voices forward so you can hold a conversation."
                                                  : "Lets all outside sound through.")
                        .font(t.display(11.5, .regular)).foregroundColor(t.sub)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }

            Card(title: "Spatial audio") {
                ToggleRow(title: "Spatial audio", isOn: c.state.spatialEnabled) { on in
                    withAnimation(.spring(response: 0.35)) { c.setSpatial(enabled: on, mode: c.state.spatialMode) }
                }
                if c.state.spatialEnabled {
                    Segmented(items: SpatialMode.allCases, selection: c.state.spatialMode, label: { $0.title }) { mode in
                        c.setSpatial(enabled: true, mode: mode)
                    }
                    .transition(.opacity)
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: m.ambient)
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: m.ncMode)
    }
}

struct StrengthPicker: View {
    @Environment(\.theme) var t
    let value: UInt8
    let set: (UInt8) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Strength").font(t.display(12, .regular)).foregroundColor(t.sub)
                Spacer()
                Text("\(value) of 5").font(t.mono(12)).foregroundColor(t.ink).contentTransition(.numericText())
            }
            HStack(alignment: .bottom, spacing: 5) {
                ForEach(1...5, id: \.self) { i in
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { set(UInt8(i)) }
                    } label: {
                        bar(on: i <= value).frame(height: 8 + CGFloat(i) * 4).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder func bar(on: Bool) -> some View {
        if t.brutal {
            InkShape().fill(on ? Theme.blueB : Theme.card)
                .overlay(InkShape().strokeBorder(Theme.ink, lineWidth: 2))
        } else {
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(on ? t.accent : t.track)
        }
    }
}

// MARK: - EQ tab

struct EQTab: View {
    @ObservedObject var c: EarbudsController
    @Environment(\.theme) var t

    var tuned: TunedProfile? {
        c.state.eqPresetId == EQPreset.customId ? TunedProfile.matching(c.state.eqBands) : nil
    }
    var presetName: String {
        if c.state.eqPresetId == EQPreset.customId { return tuned?.name ?? "Custom" }
        return c.state.eqPreset?.name ?? "Custom"
    }

    var body: some View {
        VStack(spacing: t.brutal ? 14 : 10) {
            Card(title: "Tuned for your buds") {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(TunedProfile.all) { p in
                        ProfileChip(name: p.name, on: tuned?.id == p.id) {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { c.selectTuned(p) }
                        }
                    }
                }
                if let tuned {
                    Text(tuned.blurb).font(t.display(11.5, .regular)).foregroundColor(t.sub)
                        .fixedSize(horizontal: false, vertical: true)
                        .id(tuned.id).transition(.opacity)
                }
            }
            Card(title: "Built-in presets") {
                Menu {
                    ForEach(EQPreset.all) { p in
                        Button(p.name) {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { c.selectPreset(p) }
                        }
                    }
                } label: {
                    MenuChip(title: c.state.eqPresetId == EQPreset.customId ? "Choose a preset…" : presetName,
                             dim: c.state.eqPresetId == EQPreset.customId, big: true)
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden)
                if c.state.spatialEnabled {
                    Text("Changing the EQ turns spatial audio off.").font(t.display(11, .regular)).foregroundColor(t.sub)
                }
            }
            Card(title: "Custom EQ", accessory: AnyView(
                Text(presetName).font(t.brutal ? t.mono(10.5, .semibold) : .system(size: 11, weight: .semibold))
                    .foregroundColor(t.accent)
            )) {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<8, id: \.self) { i in
                        BandSlider(value: c.state.eqBands[i], label: EQPreset.bandLabels[i]) { v in
                            c.setBand(i, to: v)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                HStack {
                    Spacer()
                    Button("Flatten") {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { c.selectPreset(EQPreset.all[0]) }
                    }
                    .buttonStyle(ThemedButtonStyle(t: t, small: true))
                }
            }
        }
    }
}

struct ProfileChip: View {
    @Environment(\.theme) var t
    let name: String
    let on: Bool
    var symbol = "waveform.path"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: on ? "checkmark" : symbol)
                    .font(.system(size: 10, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text(name).font(t.display(12, on ? .semibold : .medium)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9).padding(.vertical, 7)
            .foregroundColor(on ? t.selText : t.ink)
            .modifier(ChipFill(t: t, on: on))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct ChipFill: ViewModifier {
    let t: Theme
    let on: Bool
    func body(content: Content) -> some View {
        if t.brutal {
            content
                .background(on ? Theme.yellow : Theme.card).clipShape(InkShape())
                .overlay(InkShape().strokeBorder(Theme.ink, lineWidth: 2))
                .background(InkShape().fill(Theme.shadowInk).offset(x: on ? 1 : 3, y: on ? 1 : 3))
                .offset(x: on ? 2 : 0, y: on ? 2 : 0)
        } else if t.m3 {
            // Selected chip morphs from a rounded square into a pill.
            content.background(MorphRect(roundness: on ? 1 : 0.42).fill(on ? M3.primary : M3.containerHigh))
                .animation(M3.spring, value: on)
        } else {
            content.background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(on ? t.selFill : Color.primary.opacity(0.06)))
        }
    }
}

/// Vertical slider for one EQ band, -6 dB…+6 dB (stored in tenths).
struct BandSlider: View {
    @Environment(\.theme) var t
    let value: Int
    let label: String
    let set: (Int) -> Void

    @State private var dragValue: Int?
    private let range = -60...60
    private let height: CGFloat = 130

    var shown: Int { dragValue ?? value }

    var body: some View {
        VStack(spacing: 6) {
            Text(String(format: "%+.0f", Double(shown) / 10))
                .font(t.mono(10))
                .foregroundColor(shown == 0 ? t.sub : (t.brutal ? Theme.ink : t.accent))
                .contentTransition(.numericText())
            GeometryReader { g in
                let h = g.size.height
                let frac = CGFloat(min(max(shown, range.lowerBound), range.upperBound) - range.lowerBound)
                    / CGFloat(range.upperBound - range.lowerBound)
                let y = h * (1 - frac)
                ZStack(alignment: .top) {
                    track
                    Rectangle().fill(t.brutal ? Theme.ink : Color.primary.opacity(0.15))
                        .frame(width: t.brutal ? 14 : 12, height: t.brutal ? 2 : 1).offset(y: h / 2)
                    fill.frame(width: t.brutal ? 6 : 4, height: abs(y - h / 2)).offset(y: min(y, h / 2))
                    knob.offset(y: y - 8)
                }
                .frame(width: g.size.width, height: h)
                .animation(dragValue == nil ? .spring(response: 0.45, dampingFraction: 0.72) : nil, value: shown)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { d in
                        let f = 1 - min(max(d.location.y / h, 0), 1)
                        let raw = Double(range.lowerBound) + f * Double(range.upperBound - range.lowerBound)
                        dragValue = Int((raw / 5).rounded()) * 5   // 0.5 dB steps
                    }
                    .onEnded { _ in
                        if let v = dragValue { set(v) }
                        dragValue = nil
                    })
            }
            .frame(height: height)
            Text(label).font(t.brutal ? t.mono(9, .medium) : .system(size: 9.5)).foregroundColor(t.sub)
        }
    }

    @ViewBuilder private var track: some View {
        if t.brutal {
            Rectangle().fill(Theme.card).frame(width: 8).overlay(InkShape().strokeBorder(Theme.ink, lineWidth: 2))
        } else {
            Capsule().fill(Color.primary.opacity(0.1)).frame(width: 4)
        }
    }

    @ViewBuilder private var fill: some View {
        if t.brutal { Rectangle().fill(Theme.blueB) } else { Capsule().fill(t.accent) }
    }

    @ViewBuilder private var knob: some View {
        if t.brutal {
            InkShape().fill(Theme.yellow)
                .overlay(InkShape().strokeBorder(Theme.ink, lineWidth: 2))
                .background(InkShape().fill(Theme.shadowInk).offset(x: 2, y: 2))
                .frame(width: 16, height: 16)
        } else {
            Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 1.5, y: 0.5)
                .overlay(Circle().strokeBorder(t.accent, lineWidth: 2))
                .frame(width: 16, height: 16)
        }
    }
}

// MARK: - Controls tab

struct ControlsTab: View {
    @ObservedObject var c: EarbudsController
    @Environment(\.theme) var t

    var body: some View {
        Card(title: "Touch controls") {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    Text("")
                    t.label("Left")
                    t.label("Right")
                }
                ForEach(Gesture.allCases) { g in
                    GridRow {
                        Text(g.title).font(t.display(12.5, .medium)).foregroundColor(t.ink)
                        ActionMenu(c: c, gesture: g, side: .left)
                        ActionMenu(c: c, gesture: g, side: .right)
                    }
                }
            }
            HStack {
                Spacer()
                Button("Reset to defaults") { c.resetButtons() }.buttonStyle(ThemedButtonStyle(t: t, small: true))
            }
        }
    }
}

struct ActionMenu: View {
    @ObservedObject var c: EarbudsController
    let gesture: Gesture
    let side: Side

    var body: some View {
        let current = c.state.action(gesture, side)
        let title = gesture.actions.first { $0.id == current }?.title ?? "Nothing"
        Menu {
            ForEach(gesture.actions) { a in
                Button {
                    c.setAction(gesture, side, a)
                } label: {
                    if a.id == current { Label(a.title, systemImage: "checkmark") } else { Text(a.title) }
                }
            }
        } label: {
            MenuChip(title: title, dim: current == 0xF)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden)
        .frame(width: 118)
    }
}

// MARK: - Settings tab

struct SettingsTab: View {
    @ObservedObject var c: EarbudsController
    @Environment(\.theme) var t
    @AppStorage(ThemeID.key) private var themeRaw = ThemeID.clean.rawValue
    @AppStorage("connectPopup") private var connectPopup = true

    var body: some View {
        VStack(spacing: t.brutal ? 14 : 10) {
            Card(title: "Appearance") {
                // Five themes don't fit one row: chips in a grid.
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(ThemeID.allCases) { id in
                        ProfileChip(name: id.title, on: themeRaw == id.rawValue, symbol: "paintpalette") {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { themeRaw = id.rawValue }
                        }
                    }
                }
                if t.m3 {
                    Text("Colour").font(t.display(12, .medium)).foregroundColor(t.sub)
                    SeedPicker()
                }
                Rule()
                ToggleRow(title: "Pop-up when earbuds connect", subtitle: "Shows battery at the top of the screen",
                          isOn: connectPopup) { connectPopup = $0 }
            }
            Card(title: "Connection") {
                ToggleRow(title: "Dual connection", subtitle: "Stay connected to two devices at once",
                          isOn: c.state.dualConnections) { c.setDualConnections($0) }
                Rule()
                ToggleRow(title: "LDAC", subtitle: "Hi-res audio on devices that support it",
                          isOn: c.state.ldac) { c.setLdac($0) }
            }
            Card(title: "Sounds") {
                ToggleRow(title: "Touch tone", isOn: c.state.touchTone) { c.setTouchTone($0) }
                Rule()
                ToggleRow(title: "Low battery prompt", isOn: c.state.lowBatteryPrompt) { c.setLowBatteryPrompt($0) }
            }
            Card(title: "Power & safety") {
                ToggleRow(title: "Auto power off", isOn: c.state.autoPowerOffEnabled) { on in
                    withAnimation(.spring(response: 0.35)) { c.setAutoPowerOff(enabled: on, index: c.state.autoPowerOffIndex) }
                }
                if c.state.autoPowerOffEnabled {
                    Segmented(items: Array(0..<4).map(IdInt.init), selection: IdInt(Int(c.state.autoPowerOffIndex)),
                              label: { DeviceState.autoPowerOffChoices[$0.id] }) {
                        c.setAutoPowerOff(enabled: true, index: UInt8($0.id))
                    }
                    .transition(.opacity)
                }
                Rule()
                ToggleRow(title: "Limit high volume", isOn: c.state.limitVolume) { on in
                    withAnimation(.spring(response: 0.35)) { c.setLimitVolume(enabled: on, db: c.state.limitVolumeDb) }
                }
                if c.state.limitVolume {
                    HStack(spacing: 8) {
                        Text("Max level").font(t.display(12, .regular)).foregroundColor(t.sub)
                        Spacer()
                        Button { c.setLimitVolume(enabled: true, db: c.state.limitVolumeDb &- 5) } label: {
                            Image(systemName: "minus").font(.system(size: 10, weight: .heavy)).frame(width: 12, height: 12)
                        }
                        .buttonStyle(ThemedButtonStyle(t: t, small: true))
                        Text("\(c.state.limitVolumeDb) dB").font(t.mono(12)).foregroundColor(t.ink)
                            .contentTransition(.numericText()).frame(minWidth: 46)
                        Button { c.setLimitVolume(enabled: true, db: c.state.limitVolumeDb &+ 5) } label: {
                            Image(systemName: "plus").font(.system(size: 10, weight: .heavy)).frame(width: 12, height: 12)
                        }
                        .buttonStyle(ThemedButtonStyle(t: t, small: true))
                    }
                    .transition(.opacity)
                }
            }
            if !c.state.serial.isEmpty {
                Text("Serial \(c.state.serial)").font(t.brutal ? t.mono(10, .medium) : .system(size: 10.5))
                    .foregroundColor(t.faint)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                    .textSelection(.enabled)
            }
        }
    }
}

struct IdInt: Identifiable, Hashable {
    let id: Int
    init(_ id: Int) { self.id = id }
}
