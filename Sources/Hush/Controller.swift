import Foundation
import IOBluetooth
import SwiftUI

@MainActor
final class EarbudsController: ObservableObject {
    enum Status: Equatable {
        case notPaired, disconnected, connecting, connected, failed(String)
    }

    @Published private(set) var status: Status = .disconnected {
        didSet { if status != oldValue { slog("status \(status)") } }
    }
    @Published var state = DeviceState()
    @Published private(set) var hasState = false
    @Published private(set) var deviceName = "R60i NC"
    /// Bumped each time a fresh connection finishes reading the earbuds; drives the connect animations.
    @Published private(set) var connectionCount = 0
    private var announcePending = false
    var onConnected: (() -> Void)?

    private let link = RFCOMMLink()
    private var device: IOBluetoothDevice?
    private var buffer: [UInt8] = []
    private var pending: (command: Command, id: UUID, cont: CheckedContinuation<[UInt8]?, Never>)?
    private var sendChain: Task<Void, Never>?
    private var connectNotification: IOBluetoothUserNotification?
    private var pollTimer: Timer?
    private var eqDebounce: Task<Void, Never>?

    init() {
        link.onData = { [weak self] bytes in
            MainActor.assumeIsolated { self?.receive(bytes) }
        }
        link.onClosed = { [weak self] in
            MainActor.assumeIsolated { self?.handleClosed() }
        }
        // IOBluetooth's first call blocks while it waits on Bluetooth to come up, and that wait can
        // deadlock on the main thread during launch. Warm it up in the background first.
        DispatchQueue.global(qos: .userInitiated).async {
            _ = IOBluetoothDevice.pairedDevices()
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.start() }
            }
        }
    }

    private func start() {
        connectNotification = IOBluetoothDevice.register(forConnectNotifications: self,
                                                         selector: #selector(deviceConnected(_:device:)))
        pollTimer = Timer.scheduledTimer(withTimeInterval: 90, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        connect()
    }

    /// Offline instance for rendering previews.
    init(preview: DeviceState) {
        state = preview
        hasState = true
        status = .connected
    }

    /// "soundcore R60i NC" -> "R60i NC"
    static func displayName(_ name: String?) -> String? {
        guard let name else { return nil }
        let trimmed = name.replacingOccurrences(of: "soundcore", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? name : trimmed
    }

    // MARK: Connection

    func connect() {
        guard status != .connecting, status != .connected else { return }
        slog("connect: paired devices = \(RFCOMMLink.pairedSoundcoreDevices().map { $0.name ?? "?" })")
        guard let d = RFCOMMLink.pairedSoundcoreDevices().first else {
            status = .notPaired
            return
        }
        device = d
        deviceName = Self.displayName(d.name) ?? deviceName
        guard d.isConnected() else {
            status = .disconnected
            return
        }
        status = .connecting
        // Give a freshly connected device a moment before opening the control channel.
        link.open(d) { [weak self] error in
            guard let self else { return }
            if let error {
                self.status = .failed(error)
                return
            }
            self.status = .connected
            self.announcePending = true
            self.buffer.removeAll()
            Task { await self.refresh() }
        }
    }

    @objc nonisolated private func deviceConnected(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        let name = (device.name ?? "").lowercased()
        guard name.contains("soundcore") || name.contains("r60") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            MainActor.assumeIsolated { self?.connect() }
        }
    }

    private func handleClosed() {
        status = .disconnected
        if let p = pending { pending = nil; p.cont.resume(returning: nil) }
    }

    private func poll() {
        if status == .connected {
            Task { await refresh() }
        } else if case .failed = status {
            connect()
        } else if status == .disconnected, device?.isConnected() == true {
            connect()
        }
    }

    func refresh() async {
        guard let body = await request(.state) else { return }
        if let s = DeviceState(stateBody: body) {
            state = s
            hasState = true
            if announcePending {
                announcePending = false
                connectionCount += 1
                onConnected?()
            }
            slog("state: fw \(s.firmware) battery \(s.battery) mode \(s.sound.ambient) nc \(s.sound.ncMode) eq \(s.eqPresetId) spatial \(s.spatialEnabled) ldac \(s.ldac) dual \(s.dualConnections)")
        }
    }

    // MARK: Packet IO

    private func receive(_ bytes: [UInt8]) {
        buffer += bytes
        for (command, body) in Packet.drain(&buffer) {
            slog("rx \(command) \(body.count) bytes: \(body.prefix(40).map { String(format: "%02x", $0) }.joined(separator: " "))")
            handle(command, body)
            if let p = pending, p.command == command { finish(p.id, body) }
        }
    }

    private func handle(_ command: Command, _ body: [UInt8]) {
        switch command {
        case .state:
            if let s = DeviceState(stateBody: body) { state = s; hasState = true }
        case .soundModesUpdate:
            if let m = SoundModes(body[...]) { state.sound = m }
        case .batteryLevel where body.count >= 2:
            state.battery.left = body[0]
            state.battery.right = body[1]
        case .batteryCharging where body.count >= 2:
            state.battery.leftCharging = body[0] == 1
            state.battery.rightCharging = body[1] == 1
        case .twsStatus where body.count >= 2:
            let wasConnected = state.twsConnected
            state.hostIsRight = body[0] == 1
            state.twsConnected = body[1] != 0
            // A bud joining or leaving changes battery/firmware info that isn't pushed separately.
            if wasConnected != state.twsConnected || !state.twsConnected || state.battery.right > 9 || state.battery.left > 9 {
                Task { try? await Task.sleep(for: .seconds(1)); await refresh() }
            }
        case .ldacUpdate where body.count >= 1:
            state.ldac = body[0] != 0
        default:
            break
        }
    }

    /// Sends a packet and waits (briefly) for the device's reply with the same command.
    /// Sends are serialised so the earbuds never see overlapping requests.
    @discardableResult
    private func request(_ command: Command, _ body: [UInt8] = []) async -> [UInt8]? {
        let previous = sendChain
        let task = Task { () -> [UInt8]? in
            await previous?.value
            guard link.isOpen else { return nil }
            let id = UUID()
            return await withCheckedContinuation { (cont: CheckedContinuation<[UInt8]?, Never>) in
                pending = (command, id, cont)
                guard link.write(Packet.encode(command, body)) else {
                    finish(id, nil)
                    return
                }
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    self.finish(id, nil)
                }
            }
        }
        sendChain = Task { _ = await task.value }
        return await task.value
    }

    private func finish(_ id: UUID, _ value: [UInt8]?) {
        guard let p = pending, p.id == id else { return }
        pending = nil
        p.cont.resume(returning: value)
    }

    private func send(_ command: Command, _ body: [UInt8] = []) {
        Task { await request(command, body) }
    }

    // MARK: Sound modes

    func update(_ change: (inout SoundModes) -> Void) {
        var m = state.sound
        change(&m)
        guard m != state.sound else { return }
        state.sound = m
        send(.setSoundModes, m.bytes)
    }

    func cycleAmbient() {
        let next: AmbientMode = switch state.sound.ambient {
        case .noiseCanceling: .transparency
        case .transparency: .normal
        case .normal: .noiseCanceling
        }
        update { $0.ambient = next }
    }

    // MARK: Equalizer

    func selectPreset(_ preset: EQPreset) {
        state.eqPresetId = preset.id
        writeEqualizer(bands: preset.bands)
    }

    func selectTuned(_ profile: TunedProfile) {
        state.eqPresetId = EQPreset.customId
        writeEqualizer(bands: profile.bands)
    }

    func setBand(_ index: Int, to value: Int) {
        var bands = state.eqBands
        bands[index] = value
        state.eqPresetId = EQPreset.customId
        let bytes = DeviceState.eqBytes(bands)
        state.eqLeft = bytes
        state.eqRight = bytes
        eqDebounce?.cancel()
        eqDebounce = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            writeEqualizer(bands: bands)
        }
    }

    private func writeEqualizer(bands: [Int]) {
        let bytes = DeviceState.eqBytes(bands)
        state.eqLeft = bytes
        state.eqRight = bytes
        state.spatialEnabled = false // writing the EQ turns spatial audio off on this model
        if !state.hearId.isEmpty { state.hearId[0] = 0 }
        send(.setEqualizer, state.equalizerPacketBody(presetId: state.eqPresetId, bands: bands))
    }

    // MARK: Spatial audio

    func setSpatial(enabled: Bool, mode: SpatialMode) {
        let modeChanged = mode != state.spatialMode
        state.spatialMode = mode
        if enabled {
            state.spatialEnabled = true
            send(.setSpatialAudio, [1, 0, mode.rawValue])
        } else {
            if modeChanged { send(.setSpatialAudio, [1, 0, mode.rawValue]) }
            // The Soundcore app turns spatial audio off by re-sending the EQ.
            writeEqualizer(bands: state.eqBands)
        }
    }

    // MARK: Buttons

    func setAction(_ gesture: Gesture, _ side: Side, _ action: ButtonAction) {
        let byte = state.buttonByte(gesture, side, action: action.id)
        state.buttons[state.buttonIndex(gesture, side)] = byte
        send(.setButtonAction, [UInt8(side.rawValue), gesture.buttonId, byte])
    }

    func resetButtons() {
        Task {
            await request(.resetButtons)
            await refresh()
        }
    }

    // MARK: Misc settings

    func setTouchTone(_ on: Bool) { state.touchTone = on; send(.setTouchTone, [on ? 1 : 0]) }
    func setLowBatteryPrompt(_ on: Bool) { state.lowBatteryPrompt = on; send(.setLowBatteryPrompt, [on ? 1 : 0]) }
    func setLdac(_ on: Bool) { state.ldac = on; send(.setLdac, [on ? 1 : 0]) }
    func setDualConnections(_ on: Bool) { state.dualConnections = on; send(.setDualConnections, [on ? 1 : 0]) }

    func setAutoPowerOff(enabled: Bool, index: UInt8) {
        state.autoPowerOffEnabled = enabled
        state.autoPowerOffIndex = index
        send(.setAutoPowerOff, [enabled ? 1 : 0, index])
    }

    func setLimitVolume(enabled: Bool, db: UInt8) {
        let db = UInt8(min(max(Int(db) / 5 * 5, 75), 100))
        state.limitVolume = enabled
        state.limitVolumeDb = db
        send(.setLimitHighVolume, [enabled ? 1 : 0, db])
    }
}
