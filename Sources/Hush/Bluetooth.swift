import Foundation
import IOBluetooth

/// Owns the RFCOMM channel to the earbuds. All callbacks arrive on the main run loop.
final class RFCOMMLink: NSObject, IOBluetoothRFCOMMChannelDelegate {
    var onData: (([UInt8]) -> Void)?
    var onClosed: (() -> Void)?

    private(set) var channel: IOBluetoothRFCOMMChannel?
    private var sdpCompletion: ((Bool) -> Void)?

    var isOpen: Bool { channel?.isOpen() ?? false }

    /// Paired Soundcore devices, R60i first.
    static func pairedSoundcoreDevices() -> [IOBluetoothDevice] {
        let paired = (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? []
        let matches = paired.filter {
            let n = ($0.name ?? "").lowercased()
            return n.contains("soundcore") || n.contains("r60")
        }
        return matches.sorted { a, _ in (a.name ?? "").lowercased().contains("r60") }
    }

    /// Opens the vendor RFCOMM channel. Calls back with nil on success, or an error message.
    func open(_ device: IOBluetoothDevice, completion: @escaping (String?) -> Void) {
        close()
        if !device.isConnected() {
            // Earbuds must be connected for audio anyway; this nudges the baseband link up.
            let r = device.openConnection()
            if r != kIOReturnSuccess { return completion("Couldn't reach the earbuds. Take them out of the case.") }
        }
        withServices(device) { [weak self] in
            guard let self else { return }
            let records = (device.services as? [IOBluetoothSDPServiceRecord]) ?? []
            slog("sdp: \(records.count) records, channel = \(String(describing: Self.findChannel(device)))")
            guard let channelId = Self.findChannel(device) else {
                return completion("The earbuds didn't advertise a control channel.")
            }
            var ch: IOBluetoothRFCOMMChannel?
            let r = device.openRFCOMMChannelSync(&ch, withChannelID: channelId, delegate: self)
            guard r == kIOReturnSuccess, let ch else {
                return completion(String(format: "Couldn't open the control channel (0x%08X).", r))
            }
            self.channel = ch
            completion(nil)
        }
    }

    func close() {
        if let ch = channel {
            ch.setDelegate(nil)
            ch.close()
        }
        channel = nil
    }

    @discardableResult
    func write(_ bytes: [UInt8]) -> Bool {
        guard let ch = channel, ch.isOpen() else { return false }
        var data = bytes
        let mtu = max(Int(ch.getMTU()), 64)
        var offset = 0
        while offset < data.count {
            let n = min(mtu, data.count - offset)
            let r = data.withUnsafeMutableBytes { buf in
                ch.writeSync(buf.baseAddress!.advanced(by: offset), length: UInt16(n))
            }
            if r != kIOReturnSuccess { return false }
            offset += n
        }
        return true
    }

    // MARK: SDP

    private func withServices(_ device: IOBluetoothDevice, _ then: @escaping () -> Void) {
        if Self.findChannel(device) != nil { return then() }
        sdpCompletion = { _ in then() }
        if device.performSDPQuery(self) != kIOReturnSuccess {
            sdpCompletion = nil
            then()
        }
    }

    @objc func sdpQueryComplete(_ device: IOBluetoothDevice!, status: IOReturn) {
        let c = sdpCompletion
        sdpCompletion = nil
        c?(status == kIOReturnSuccess)
    }

    /// Prefers Soundcore's vendor service (0cf12d31-fac3-4553-bd80-d6832e7xxxxx), then Serial Port.
    static func findChannel(_ device: IOBluetoothDevice) -> BluetoothRFCOMMChannelID? {
        let records = (device.services as? [IOBluetoothSDPServiceRecord]) ?? []
        var spp: BluetoothRFCOMMChannelID?
        for record in records {
            var id: BluetoothRFCOMMChannelID = 0
            guard record.getRFCOMMChannelID(&id) == kIOReturnSuccess else { continue }
            for uuid in serviceClassUUIDs(record) {
                if isVendorUUID(uuid) { return id }
                if uuid == serialPortUUID { spp = spp ?? id }
            }
        }
        return spp
    }

    private static let vendorPrefix: [UInt8] = [0x0C, 0xF1, 0x2D, 0x31, 0xFA, 0xC3, 0x45, 0x53,
                                                0xBD, 0x80, 0xD6, 0x83, 0x2E]
    private static let serialPortUUID: [UInt8] = [0x00, 0x00, 0x11, 0x01, 0x00, 0x00, 0x10, 0x00,
                                                  0x80, 0x00, 0x00, 0x80, 0x5F, 0x9B, 0x34, 0xFB]

    private static func isVendorUUID(_ u: [UInt8]) -> Bool {
        u.count == 16 && Array(u[0..<13]) == vendorPrefix && u[13] & 0xF0 == 0x70
    }

    private static func serviceClassUUIDs(_ record: IOBluetoothSDPServiceRecord) -> [[UInt8]] {
        guard let element = record.getAttributeDataElement(1) else { return [] }
        // Usually a sequence of UUIDs, but some records (including Soundcore's) carry a bare UUID.
        let list = (element.getArrayValue() as? [IOBluetoothSDPDataElement]) ?? [element]
        return list.compactMap { el in
            guard let uuid = el.getUUIDValue()?.getWithLength(16) else { return nil }
            return [UInt8](uuid as Data)
        }
    }

    // MARK: RFCOMM delegate

    func rfcommChannelData(_ rfcommChannel: IOBluetoothRFCOMMChannel!, data dataPointer: UnsafeMutableRawPointer!, length dataLength: Int) {
        let bytes = [UInt8](UnsafeRawBufferPointer(start: dataPointer, count: dataLength))
        onData?(bytes)
    }

    func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        channel = nil
        onClosed?()
    }
}
