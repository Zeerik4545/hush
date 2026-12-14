import Foundation

// Soundcore R60i NC (model D1202) wire protocol.
// Byte layouts follow the open-source OpenSCQ30 project (github.com/Oppzippy/OpenSCQ30).
//
// Packet: 5-byte direction marker, 2-byte command, u16 LE total length, body, 1-byte additive checksum.

struct Command: Hashable, CustomStringConvertible {
    let a: UInt8, b: UInt8
    init(_ a: UInt8, _ b: UInt8) { self.a = a; self.b = b }
    var description: String { String(format: "%02X %02X", a, b) }

    // Inbound
    static let state = Command(0x01, 0x01)
    static let twsStatus = Command(0x01, 0x02)
    static let batteryLevel = Command(0x01, 0x03)
    static let batteryCharging = Command(0x01, 0x04)
    static let ldacUpdate = Command(0x01, 0x7F)
    static let soundModesUpdate = Command(0x06, 0x01)

    // Outbound
    static let setSoundModes = Command(0x06, 0x81)
    static let setEqualizer = Command(0x03, 0x87)
    static let setSpatialAudio = Command(0x10, 0x81)
    static let setTouchTone = Command(0x01, 0x83)
    static let setLowBatteryPrompt = Command(0x10, 0x82)
    static let setLdac = Command(0x01, 0xFF)
    static let setDualConnections = Command(0x0B, 0x84)
    static let setAutoPowerOff = Command(0x01, 0x86)
    static let setLimitHighVolume = Command(0x20, 0x82)
    static let setButtonAction = Command(0x04, 0x81)
    static let resetButtons = Command(0x04, 0x82)
}

enum Packet {
    static let outboundPrefix: [UInt8] = [0x08, 0xEE, 0x00, 0x00, 0x00]
    static let inboundPrefix: [UInt8] = [0x09, 0xFF, 0x00, 0x00, 0x01]

    static func encode(_ command: Command, _ body: [UInt8] = []) -> [UInt8] {
        let length = outboundPrefix.count + 2 + 2 + body.count + 1
        var bytes = outboundPrefix + [command.a, command.b, UInt8(length & 0xFF), UInt8(length >> 8)] + body
        bytes.append(checksum(bytes))
        return bytes
    }

    static func checksum(_ bytes: some Sequence<UInt8>) -> UInt8 {
        bytes.reduce(0) { $0 &+ $1 }
    }

    /// Pulls every complete inbound packet out of `buffer`, leaving any partial packet behind.
    static func drain(_ buffer: inout [UInt8]) -> [(Command, [UInt8])] {
        var out: [(Command, [UInt8])] = []
        while true {
            // Resync to the next header.
            guard let start = findPrefix(buffer) else {
                // keep a few trailing bytes in case a header is split across reads
                if buffer.count > 4 { buffer.removeFirst(buffer.count - 4) }
                return out
            }
            if start > 0 { buffer.removeFirst(start) }
            guard buffer.count >= 9 else { return out }
            let length = Int(buffer[7]) | Int(buffer[8]) << 8
            guard length >= 10, length < 4096 else { buffer.removeFirst(1); continue }
            guard buffer.count >= length else { return out }
            let packet = Array(buffer[0..<length])
            buffer.removeFirst(length)
            guard checksum(packet.dropLast()) == packet[length - 1] else { continue }
            out.append((Command(packet[5], packet[6]), Array(packet[9..<(length - 1)])))
        }
    }

    private static func findPrefix(_ buffer: [UInt8]) -> Int? {
        guard buffer.count >= inboundPrefix.count else { return nil }
        for i in 0...(buffer.count - inboundPrefix.count) where buffer[i] == inboundPrefix[0] {
            if Array(buffer[i..<(i + inboundPrefix.count)]) == inboundPrefix { return i }
        }
        return nil
    }
}

// MARK: - Device state

enum AmbientMode: UInt8, CaseIterable, Identifiable {
    case noiseCanceling = 0, transparency = 1, normal = 2
    var id: UInt8 { rawValue }
    var title: String {
        switch self {
        case .noiseCanceling: "Noise Cancelling"
        case .transparency: "Transparency"
        case .normal: "Normal"
        }
    }
    var shortTitle: String {
        switch self {
        case .noiseCanceling: "ANC"
        case .transparency: "Aware"
        case .normal: "Off"
        }
    }
    var symbol: String {
        switch self {
        case .noiseCanceling: "person.wave.2.fill"
        case .transparency: "ear.fill"
        case .normal: "headphones"
        }
    }
}

enum NCMode: UInt8, CaseIterable, Identifiable {
    case manual = 0, adaptive = 1, multiScene = 2
    var id: UInt8 { rawValue }
    var title: String {
        switch self {
        case .adaptive: "Adaptive"
        case .manual: "Manual"
        case .multiScene: "Scene"
        }
    }
}

enum TransparencyMode: UInt8, CaseIterable, Identifiable {
    case full = 0, vocal = 1
    var id: UInt8 { rawValue }
    var title: String { self == .full ? "Fully Transparent" : "Vocal Mode" }
}

enum NCScene: UInt8, CaseIterable, Identifiable {
    case transport = 0, outdoor = 1, indoor = 2
    var id: UInt8 { rawValue }
    var title: String {
        switch self {
        case .transport: "Transport"
        case .outdoor: "Outdoor"
        case .indoor: "Indoor"
        }
    }
    var symbol: String {
        switch self {
        case .transport: "tram.fill"
        case .outdoor: "tree.fill"
        case .indoor: "house.fill"
        }
    }
}

enum SpatialMode: UInt8, CaseIterable, Identifiable {
    case music = 0, movie = 2, gaming = 3
    var id: UInt8 { rawValue }
    var title: String {
        switch self {
        case .music: "Music"
        case .movie: "Movie"
        case .gaming: "Gaming"
        }
    }
}

struct SoundModes: Equatable {
    var ambient: AmbientMode = .normal
    var manualStrength: UInt8 = 3     // 1...5
    var adaptiveStrength: UInt8 = 0   // read-only: 0 weak, 1 moderate, 2 strong
    var transparency: TransparencyMode = .full
    var ncMode: NCMode = .adaptive
    var windSuppression = false
    var windDetected = false
    var unknown: UInt8 = 0
    var scene: NCScene = .transport
    var realTimeAdaptive = false

    init() {}

    init?(_ b: ArraySlice<UInt8>) {
        guard b.count >= 8 else { return nil }
        let b = Array(b)
        ambient = AmbientMode(rawValue: b[0]) ?? .normal
        manualStrength = min(max((b[1] & 0xF0) >> 4, 1), 5)
        adaptiveStrength = b[1] & 0x0F
        transparency = TransparencyMode(rawValue: b[2]) ?? .full
        ncMode = NCMode(rawValue: b[3]) ?? .adaptive
        windSuppression = b[4] & 1 != 0
        windDetected = b[4] & 2 != 0
        unknown = b[5]
        scene = NCScene(rawValue: b[6]) ?? .transport
        realTimeAdaptive = b[7] != 0
    }

    var bytes: [UInt8] {
        [ambient.rawValue,
         (manualStrength << 4) | adaptiveStrength,
         transparency.rawValue,
         ncMode.rawValue,
         (windSuppression ? 1 : 0) | (windDetected ? 2 : 0),
         0,
         scene.rawValue,
         realTimeAdaptive ? 1 : 0]
    }

    var adaptiveTitle: String {
        switch adaptiveStrength { case 0: "Weak"; case 1: "Moderate"; default: "Strong" }
    }
}

struct Battery: Equatable {
    var left: UInt8 = 0, right: UInt8 = 0      // 0...9, shown as (n+1)*10 %
    var leftCharging = false, rightCharging = false
    var caseLevel: UInt8? = nil
}

enum Gesture: Int, CaseIterable, Identifiable {
    case single, double, triple, long
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .single: "Single tap"
        case .double: "Double tap"
        case .triple: "Triple tap"
        case .long: "Press & hold"
        }
    }
    /// Device-side button id.
    var buttonId: UInt8 {
        switch self { case .single: 2; case .double: 0; case .triple: 5; case .long: 1 }
    }
    var actions: [ButtonAction] {
        self == .single ? ButtonAction.minimal : ButtonAction.common
    }
}

enum Side: Int, CaseIterable, Identifiable {
    case left = 0, right = 1
    var id: Int { rawValue }
    var title: String { self == .left ? "Left" : "Right" }
}

struct ButtonAction: Hashable, Identifiable {
    let id: UInt8
    let title: String
    static let none = ButtonAction(id: 0xF, title: "Nothing")
    static let common: [ButtonAction] = [
        .init(id: 6, title: "Play / Pause"),
        .init(id: 3, title: "Next track"),
        .init(id: 2, title: "Previous track"),
        .init(id: 0, title: "Volume up"),
        .init(id: 1, title: "Volume down"),
        .init(id: 4, title: "Sound mode"),
        .init(id: 5, title: "Voice assistant"),
        .none,
    ]
    static let minimal: [ButtonAction] = common.filter { ![4, 5].contains($0.id) }
}

struct EQPreset: Identifiable, Hashable {
    let id: UInt16
    let name: String
    let bands: [Int]   // 8 visible bands in tenths of a dB

    static let customId: UInt16 = 0xFEFE
    static let all: [EQPreset] = [
        .init(id: 0, name: "Signature", bands: [0, 0, 0, 0, 0, 0, 0, 0]),
        .init(id: 1, name: "Acoustic", bands: [40, 10, 20, 20, 40, 40, 40, 20]),
        .init(id: 2, name: "Bass Booster", bands: [40, 30, 10, 0, 0, 0, 0, 0]),
        .init(id: 3, name: "Bass Reducer", bands: [-40, -30, -10, 0, 0, 0, 0, 0]),
        .init(id: 4, name: "Classical", bands: [30, 30, -20, -20, 0, 20, 30, 40]),
        .init(id: 5, name: "Podcast", bands: [-30, 20, 40, 40, 30, 20, 0, -20]),
        .init(id: 6, name: "Dance", bands: [20, -30, -10, 10, 20, 20, 10, -30]),
        .init(id: 7, name: "Deep", bands: [20, 10, 30, 30, 20, -20, -40, -50]),
        .init(id: 8, name: "Electronic", bands: [30, 20, -20, 20, 10, 20, 30, 30]),
        .init(id: 9, name: "Flat", bands: [-20, -20, -10, 0, 0, 0, -20, -20]),
        .init(id: 10, name: "Hip-Hop", bands: [20, 30, -10, -10, 20, -10, 20, 30]),
        .init(id: 11, name: "Jazz", bands: [20, 20, -20, -20, 0, 20, 30, 40]),
        .init(id: 12, name: "Latin", bands: [0, 0, -20, -20, -20, 0, 30, 50]),
        .init(id: 13, name: "Lounge", bands: [-10, 20, 40, 30, 0, -20, 20, 10]),
        .init(id: 14, name: "Piano", bands: [0, 30, 30, 20, 40, 50, 30, 40]),
        .init(id: 15, name: "Pop", bands: [-10, 10, 30, 30, 10, -10, -20, -30]),
        .init(id: 16, name: "R&B", bands: [60, 20, -20, -20, 20, 30, 30, 40]),
        .init(id: 17, name: "Rock", bands: [30, 20, -10, -10, 10, 30, 40, 50]),
        .init(id: 18, name: "Small Speakers", bands: [40, 30, 10, 0, -20, -30, -40, -40]),
        .init(id: 19, name: "Spoken Word", bands: [-30, -20, 10, 20, 20, 10, 0, -30]),
        .init(id: 20, name: "Treble Booster", bands: [-20, -20, -20, -10, 10, 20, 20, 40]),
        .init(id: 21, name: "Treble Reducer", bands: [0, 0, 0, -20, -30, -40, -40, -60]),
    ]
    static let bandLabels = ["100", "200", "400", "800", "1.6k", "3.2k", "6.4k", "12.8k"]
}

struct DeviceState: Equatable {
    var hostIsRight = false
    var twsConnected = true
    var battery = Battery()
    var firmware = ""
    var serial = ""
    var eqPresetId: UInt16 = 0
    var eqLeft: [UInt8] = Array(repeating: 120, count: 10)   // raw bytes, value = byte - 120 (tenths of dB)
    var eqRight: [UInt8] = Array(repeating: 120, count: 10)
    var hearId: [UInt8] = []                                  // 48 raw bytes, echoed back on EQ writes
    var buttons: [UInt8] = Array(repeating: 0xFF, count: 8)   // order: single L,R / double L,R / triple L,R / long L,R
    var sound = SoundModes()
    var touchTone = true
    var lowBatteryPrompt = true
    var ldac = false
    var dualConnections = false
    var autoPowerOffEnabled = false
    var autoPowerOffIndex: UInt8 = 2    // 0:10m 1:20m 2:30m 3:60m
    var limitVolume = false
    var limitVolumeDb: UInt8 = 85
    var limitVolumeRefresh: UInt8 = 0
    var spatialEnabled = false
    var spatialMode: SpatialMode = .music

    /// Parses the full 0x01 0x01 state body.
    init?(stateBody b: [UInt8]) {
        guard b.count >= 139 else { return nil }
        hostIsRight = b[0] == 1
        twsConnected = b[1] != 0
        battery = Battery(left: b[2], right: b[3], leftCharging: b[4] == 1, rightCharging: b[5] == 1,
                          caseLevel: b[37] == 0xFF ? nil : b[37])
        func version(_ r: Range<Int>) -> String? {
            guard let v = String(bytes: b[r], encoding: .ascii), v.allSatisfy({ $0.isNumber || $0 == "." }) else { return nil }
            return v
        }
        let fw = version(6..<11), fwR = version(11..<16)
        firmware = switch (fw, fwR) {
        case let (l?, r?) where l != r: "\(l) / \(r)"
        case let (l?, _): l
        case let (nil, r?): r
        default: ""
        }
        serial = String(bytes: b[16..<32], encoding: .ascii) ?? ""
        eqPresetId = UInt16(b[38]) | UInt16(b[39]) << 8
        eqLeft = Array(b[40..<50])
        eqRight = b[50] == 0xFF ? eqLeft : Array(b[50..<60])
        hearId = Array(b[61..<109])
        buttons = Array(b[110..<118])
        sound = SoundModes(b[119..<127]) ?? SoundModes()
        touchTone = b[128] != 0
        lowBatteryPrompt = b[129] != 0
        ldac = b[130] != 0
        dualConnections = b[131] != 0
        autoPowerOffEnabled = b[132] != 0
        autoPowerOffIndex = min(b[133], 3)
        limitVolume = b[134] != 0
        limitVolumeDb = b[135]
        limitVolumeRefresh = b[136]
        spatialEnabled = b[137] != 0
        spatialMode = SpatialMode(rawValue: b[138]) ?? .music
    }

    init() {}

    // MARK: Equalizer

    /// The 8 visible bands in tenths of a dB.
    var eqBands: [Int] { eqLeft.prefix(8).map { Int($0) - 120 } }

    var eqPreset: EQPreset? { EQPreset.all.first { $0.id == eqPresetId } }

    /// Builds the 0x03 0x87 body. Hear ID is always written back as disabled.
    func equalizerPacketBody(presetId: UInt16, bands: [Int]) -> [UInt8] {
        let channel = Self.eqBytes(bands)
        var hear = hearId.count == 48 ? hearId : Array(repeating: 0, count: 48)
        hear[0] = 0 // hear id disabled
        let genre = Array(hear[46..<48])
        var body: [UInt8] = [UInt8(presetId & 0xFF), UInt8(presetId >> 8)]
        body += genre
        body += channel + channel
        body += [0, 0]
        body += hear[0..<46]   // enabled, adjustments(20), time(4), type(1), custom(20)
        for v in channel + channel { body += [v, 0] }
        body += [0, 0]
        return body
    }

    static func eqBytes(_ bands: [Int]) -> [UInt8] {
        // 8 visible bands, then two fixed hidden bands (0 dB, and -12 dB which is the "off" value).
        let visible = (0..<8).map { i -> UInt8 in
            let v = i < bands.count ? bands[i] : 0
            return UInt8(clamping: min(max(v, -120), 134) + 120)
        }
        return visible + [120, 0]
    }

    // MARK: Buttons

    func buttonIndex(_ g: Gesture, _ s: Side) -> Int { g.rawValue * 2 + s.rawValue }

    func action(_ g: Gesture, _ s: Side) -> UInt8 {
        let raw = buttons[buttonIndex(g, s)]
        return twsConnected ? raw & 0x0F : raw >> 4
    }

    func buttonByte(_ g: Gesture, _ s: Side, action: UInt8) -> UInt8 {
        let raw = buttons[buttonIndex(g, s)]
        return twsConnected ? (raw & 0xF0) | (action & 0x0F) : (raw & 0x0F) | ((action & 0x0F) << 4)
    }

    static let autoPowerOffChoices = ["10 min", "20 min", "30 min", "60 min"]
}
