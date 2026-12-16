import AppKit
import SwiftUI

/// AirPods-style pop-up that drops in at the top of the screen when the earbuds connect.
@MainActor
final class ConnectHUD {
    static let shared = ConnectHUD()

    private let model = HUDModel()
    private var panel: NSPanel?
    private var hideWork: DispatchWorkItem?
    private let size = NSSize(width: 400, height: 180)

    func show(_ c: EarbudsController) {
        let panel = self.panel ?? makePanel(c)
        self.panel = panel
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: f.midX - size.width / 2, y: f.maxY - size.height - 4))
        }
        model.visible = false
        model.showCount += 1
        panel.orderFrontRegardless()
        DispatchQueue.main.async { self.model.visible = true }

        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: work)
    }

    func hide() {
        hideWork?.cancel()
        model.visible = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self, !self.model.visible else { return }
            self.panel?.orderOut(nil)
        }
    }

    private func makePanel(_ c: EarbudsController) -> NSPanel {
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.isMovable = false
        p.hidesOnDeactivate = false
        let host = NSHostingView(rootView: HUDView(c: c, model: model, dismiss: { [weak self] in self?.hide() }))
        host.frame = NSRect(origin: .zero, size: size)
        p.contentView = host
        return p
    }
}

@MainActor
final class HUDModel: ObservableObject {
    @Published var visible = false
    @Published var showCount = 0
}

struct HUDView: View {
    @ObservedObject var c: EarbudsController
    @ObservedObject var model: HUDModel
    let dismiss: () -> Void
    @AppStorage(ThemeID.key) private var themeRaw = ThemeID.clean.rawValue
    @AppStorage(Seed.key) private var seedRaw = Seed.purple.rawValue
    @AppStorage(Seed.customKey) private var customSeed = 0

    var t: Theme { Theme(id: ThemeID(rawValue: themeRaw) ?? .clean) }

    var body: some View {
        VStack {
            card
                .scaleEffect(model.visible ? 1 : 0.82, anchor: .top)
                .offset(y: model.visible ? 0 : -36)
                .opacity(model.visible ? 1 : 0)
                .animation(.spring(response: 0.5, dampingFraction: 0.7), value: model.visible)
                .onTapGesture(perform: dismiss)
            Spacer(minLength: 0)
        }
        .padding(.top, 6).padding(.horizontal, 12)
        .frame(width: 400, height: 180, alignment: .top)
        .environment(\.theme, t)
        .environment(\.colorScheme, t.scheme ?? .dark)
        .id("\(seedRaw)-\(customSeed)")
    }

    var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                EarbudsBadge(connecting: false, connected: true, ping: model.showCount, mode: c.state.sound.ambient)
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.deviceName).font(t.display(16, .semibold)).foregroundColor(t.ink)
                    Text("\(c.state.sound.ambient.title) · ready").font(t.display(11.5, .regular)).foregroundColor(t.sub)
                }
                Spacer()
                if t.m3 {
                    Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundColor(M3.onTertiaryContainer)
                        .frame(width: 38, height: 38)
                        .background(M3Blob(lobes: 12, depth: 0.1, rotation: model.visible ? .pi / 12 : 0).fill(M3.tertiaryContainer))
                        .scaleEffect(model.visible ? 1 : 0.3)
                        .animation(.spring(response: 0.45, dampingFraction: 0.5).delay(0.25), value: model.visible)
                } else if t.brutal {
                    Sticker(text: "CONNECTED!", fill: Theme.greenB, angle: 5, size: 12)
                        .scaleEffect(model.visible ? 1 : 0.3)
                        .animation(.spring(response: 0.4, dampingFraction: 0.5).delay(0.25), value: model.visible)
                } else {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 20))
                        .foregroundStyle(.green)
                        .symbolEffect(.bounce, value: model.showCount)
                }
            }
            HStack(spacing: 10) {
                BatteryTile(label: "L", level: c.state.battery.left, charging: c.state.battery.leftCharging,
                            trigger: model.showCount, delay: 0.2)
                BatteryTile(label: "R", level: c.state.battery.right, charging: c.state.battery.rightCharging,
                            trigger: model.showCount, delay: 0.3)
                if let caseLevel = c.state.battery.caseLevel {
                    BatteryTile(label: "Case", level: caseLevel, charging: false, trigger: model.showCount, delay: 0.4)
                }
            }
        }
        .padding(16)
        .modifier(HUDBackground(t: t))
    }
}

private struct HUDBackground: ViewModifier {
    let t: Theme
    func body(content: Content) -> some View {
        if t.brutal {
            content.surface(Theme.paper, shadow: 7, border: 3)
                .padding(.trailing, 7).padding(.bottom, 7)
        } else if t.m3 {
            content
                .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(M3.surface))
                .shadow(color: .black.opacity(M3.dark ? 0.45 : 0.2), radius: 14, y: 6)
                .padding(.bottom, 16)
        } else {
            content
                .background(VisualEffect().clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous)))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.12)))
                .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
                .padding(.bottom, 16)
        }
    }
}

/// Real behind-window blur for the borderless pop-up.
struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
