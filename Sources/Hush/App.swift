import SwiftUI

@main
struct HushApp: App {
    @StateObject private var controller: EarbudsController

    init() {
        Theme.registerFonts()
        let c = EarbudsController()
        c.onConnected = { [weak c] in
            guard let c, UserDefaults.standard.object(forKey: "connectPopup") as? Bool ?? true else { return }
            ConnectHUD.shared.show(c)
        }
        _controller = StateObject(wrappedValue: c)
    }

    var body: some Scene {
        MenuBarExtra {
            PanelView(c: controller)
        } label: {
            MenuLabel(c: controller)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuLabel: View {
    @ObservedObject var c: EarbudsController

    var body: some View {
        if c.status == .connected && c.hasState {
            let b = c.state.battery
            let levels = [b.left, b.right].filter { $0 <= 9 }
            HStack(spacing: 3) {
                Image(systemName: c.state.sound.ambient == .transparency ? "ear" : "earbuds")
                if let low = levels.min() { Text("\((Int(low) + 1) * 10)%") }
            }
        } else {
            Image(systemName: "earbuds").opacity(0.55)
        }
    }
}
