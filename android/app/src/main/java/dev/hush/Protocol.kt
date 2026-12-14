package dev.hush

// Soundcore R60i NC (model D1202) wire protocol, ported from the macOS app (Protocol.swift).
// Byte layouts follow OpenSCQ30 (github.com/Oppzippy/OpenSCQ30). Bytes are held as Ints 0..255.

data class Command(val a: Int, val b: Int) {
    override fun toString() = "%02X %02X".format(a, b)

    companion object {
        val STATE = Command(0x01, 0x01)
        val TWS_STATUS = Command(0x01, 0x02)
        val BATTERY_LEVEL = Command(0x01, 0x03)
        val BATTERY_CHARGING = Command(0x01, 0x04)
        val LDAC_UPDATE = Command(0x01, 0x7F)
        val SOUND_MODES_UPDATE = Command(0x06, 0x01)

        val SET_SOUND_MODES = Command(0x06, 0x81)
        val SET_EQUALIZER = Command(0x03, 0x87)
        val SET_SPATIAL_AUDIO = Command(0x10, 0x81)
        val SET_TOUCH_TONE = Command(0x01, 0x83)
        val SET_LOW_BATTERY_PROMPT = Command(0x10, 0x82)
        val SET_LDAC = Command(0x01, 0xFF)
        val SET_DUAL_CONNECTIONS = Command(0x0B, 0x84)
        val SET_AUTO_POWER_OFF = Command(0x01, 0x86)
        val SET_LIMIT_HIGH_VOLUME = Command(0x20, 0x82)
        val SET_BUTTON_ACTION = Command(0x04, 0x81)
        val RESET_BUTTONS = Command(0x04, 0x82)
    }
}

object Packet {
    private val OUT_PREFIX = intArrayOf(0x08, 0xEE, 0x00, 0x00, 0x00)
    private val IN_PREFIX = intArrayOf(0x09, 0xFF, 0x00, 0x00, 0x01)

    fun encode(command: Command, body: List<Int> = emptyList()): ByteArray {
        val length = OUT_PREFIX.size + 2 + 2 + body.size + 1
        val bytes = ArrayList<Int>(length)
        OUT_PREFIX.forEach { bytes += it }
        bytes += command.a; bytes += command.b
        bytes += length and 0xFF; bytes += length shr 8
        bytes += body
        bytes += checksum(bytes)
        return ByteArray(bytes.size) { bytes[it].toByte() }
    }

    fun checksum(bytes: List<Int>): Int = bytes.sum() and 0xFF

    /** Pulls every complete inbound packet out of [buffer], leaving any partial packet behind. */
    fun drain(buffer: MutableList<Int>): List<Pair<Command, List<Int>>> {
        val out = mutableListOf<Pair<Command, List<Int>>>()
        while (true) {
            val start = findPrefix(buffer)
            if (start == null) {
                if (buffer.size > 4) buffer.subList(0, buffer.size - 4).clear()
                return out
            }
            if (start > 0) buffer.subList(0, start).clear()
            if (buffer.size < 9) return out
            val length = buffer[7] or (buffer[8] shl 8)
            if (length < 10 || length >= 4096) { buffer.removeAt(0); continue }
            if (buffer.size < length) return out
            val packet = buffer.subList(0, length).toList()
            buffer.subList(0, length).clear()
            if (checksum(packet.dropLast(1)) != packet[length - 1]) continue
            out += Command(packet[5], packet[6]) to packet.subList(9, length - 1)
        }
    }

    private fun findPrefix(b: List<Int>): Int? {
        if (b.size < IN_PREFIX.size) return null
        for (i in 0..(b.size - IN_PREFIX.size)) {
            if ((IN_PREFIX.indices).all { b[i + it] == IN_PREFIX[it] }) return i
        }
        return null
    }
}

// MARK: - Enums

enum class AmbientMode(val raw: Int, val title: String, val short: String) {
    NoiseCanceling(0, "Noise Cancelling", "ANC"),
    Transparency(1, "Transparency", "Aware"),
    Normal(2, "Normal", "Off");
    companion object { fun of(v: Int) = entries.firstOrNull { it.raw == v } ?: Normal }
}

enum class NCMode(val raw: Int, val title: String) {
    Manual(0, "Manual"), Adaptive(1, "Adaptive"), MultiScene(2, "Scene");
    companion object { fun of(v: Int) = entries.firstOrNull { it.raw == v } ?: Adaptive }
}

enum class TransparencyMode(val raw: Int, val title: String) {
    Full(0, "Fully Transparent"), Vocal(1, "Vocal Mode");
    companion object { fun of(v: Int) = entries.firstOrNull { it.raw == v } ?: Full }
}

enum class NCScene(val raw: Int, val title: String) {
    Transport(0, "Transport"), Outdoor(1, "Outdoor"), Indoor(2, "Indoor");
    companion object { fun of(v: Int) = entries.firstOrNull { it.raw == v } ?: Transport }
}

enum class SpatialMode(val raw: Int, val title: String) {
    Music(0, "Music"), Movie(2, "Movie"), Gaming(3, "Gaming");
    companion object { fun of(v: Int) = entries.firstOrNull { it.raw == v } ?: Music }
}

data class SoundModes(
    val ambient: AmbientMode = AmbientMode.Normal,
    val manualStrength: Int = 3,
    val adaptiveStrength: Int = 0,
    val transparency: TransparencyMode = TransparencyMode.Full,
    val ncMode: NCMode = NCMode.Adaptive,
    val windSuppression: Boolean = false,
    val windDetected: Boolean = false,
    val scene: NCScene = NCScene.Transport,
    val realTimeAdaptive: Boolean = false,
) {
    val bytes: List<Int>
        get() = listOf(
            ambient.raw,
            (manualStrength shl 4) or adaptiveStrength,
            transparency.raw,
            ncMode.raw,
            (if (windSuppression) 1 else 0) or (if (windDetected) 2 else 0),
            0,
            scene.raw,
            if (realTimeAdaptive) 1 else 0,
        )

    val adaptiveTitle get() = when (adaptiveStrength) { 0 -> "Weak"; 1 -> "Moderate"; else -> "Strong" }

    companion object {
        fun parse(b: List<Int>): SoundModes? {
            if (b.size < 8) return null
            return SoundModes(
                ambient = AmbientMode.of(b[0]),
                manualStrength = ((b[1] and 0xF0) shr 4).coerceIn(1, 5),
                adaptiveStrength = b[1] and 0x0F,
                transparency = TransparencyMode.of(b[2]),
                ncMode = NCMode.of(b[3]),
                windSuppression = b[4] and 1 != 0,
                windDetected = b[4] and 2 != 0,
                scene = NCScene.of(b[6]),
                realTimeAdaptive = b[7] != 0,
            )
        }
    }
}

data class Battery(
    val left: Int = 0, val right: Int = 0,          // 0..9 => (n+1)*10 %, >9 = unavailable
    val leftCharging: Boolean = false, val rightCharging: Boolean = false,
    val case: Int? = null,
)

enum class Gesture(val title: String, val buttonId: Int) {
    Single("Single tap", 2), Double("Double tap", 0), Triple("Triple tap", 5), Long("Press & hold", 1);
    val actions get() = if (this == Single) ButtonAction.minimal else ButtonAction.common
}

enum class Side(val raw: Int, val title: String) { Left(0, "Left"), Right(1, "Right") }

data class ButtonAction(val id: Int, val title: String) {
    companion object {
        val none = ButtonAction(0xF, "Nothing")
        val common = listOf(
            ButtonAction(6, "Play / Pause"), ButtonAction(3, "Next track"), ButtonAction(2, "Previous track"),
            ButtonAction(0, "Volume up"), ButtonAction(1, "Volume down"), ButtonAction(4, "Sound mode"),
            ButtonAction(5, "Voice assistant"), none,
        )
        val minimal = common.filter { it.id != 4 && it.id != 5 }
    }
}

data class EQPreset(val id: Int, val name: String, val bands: List<Int>) {
    companion object {
        const val CUSTOM_ID = 0xFEFE
        val all = listOf(
            EQPreset(0, "Signature", listOf(0, 0, 0, 0, 0, 0, 0, 0)),
            EQPreset(1, "Acoustic", listOf(40, 10, 20, 20, 40, 40, 40, 20)),
            EQPreset(2, "Bass Booster", listOf(40, 30, 10, 0, 0, 0, 0, 0)),
            EQPreset(3, "Bass Reducer", listOf(-40, -30, -10, 0, 0, 0, 0, 0)),
            EQPreset(4, "Classical", listOf(30, 30, -20, -20, 0, 20, 30, 40)),
            EQPreset(5, "Podcast", listOf(-30, 20, 40, 40, 30, 20, 0, -20)),
            EQPreset(6, "Dance", listOf(20, -30, -10, 10, 20, 20, 10, -30)),
            EQPreset(7, "Deep", listOf(20, 10, 30, 30, 20, -20, -40, -50)),
            EQPreset(8, "Electronic", listOf(30, 20, -20, 20, 10, 20, 30, 30)),
            EQPreset(9, "Flat", listOf(-20, -20, -10, 0, 0, 0, -20, -20)),
            EQPreset(10, "Hip-Hop", listOf(20, 30, -10, -10, 20, -10, 20, 30)),
            EQPreset(11, "Jazz", listOf(20, 20, -20, -20, 0, 20, 30, 40)),
            EQPreset(12, "Latin", listOf(0, 0, -20, -20, -20, 0, 30, 50)),
            EQPreset(13, "Lounge", listOf(-10, 20, 40, 30, 0, -20, 20, 10)),
            EQPreset(14, "Piano", listOf(0, 30, 30, 20, 40, 50, 30, 40)),
            EQPreset(15, "Pop", listOf(-10, 10, 30, 30, 10, -10, -20, -30)),
            EQPreset(16, "R&B", listOf(60, 20, -20, -20, 20, 30, 30, 40)),
            EQPreset(17, "Rock", listOf(30, 20, -10, -10, 10, 30, 40, 50)),
            EQPreset(18, "Small Speakers", listOf(40, 30, 10, 0, -20, -30, -40, -40)),
            EQPreset(19, "Spoken Word", listOf(-30, -20, 10, 20, 20, 10, 0, -30)),
            EQPreset(20, "Treble Booster", listOf(-20, -20, -20, -10, 10, 20, 20, 40)),
            EQPreset(21, "Treble Reducer", listOf(0, 0, 0, -20, -30, -40, -40, -60)),
        )
        val bandLabels = listOf("100", "200", "400", "800", "1.6k", "3.2k", "6.4k", "12.8k")
    }
}

data class DeviceState(
    val twsConnected: Boolean = true,
    val battery: Battery = Battery(),
    val firmware: String = "",
    val serial: String = "",
    val eqPresetId: Int = 0,
    val eqLeft: List<Int> = List(10) { 120 },
    val hearId: List<Int> = emptyList(),
    val buttons: List<Int> = List(8) { 0xFF },
    val sound: SoundModes = SoundModes(),
    val touchTone: Boolean = true,
    val lowBatteryPrompt: Boolean = true,
    val ldac: Boolean = false,
    val dualConnections: Boolean = false,
    val autoPowerOffEnabled: Boolean = false,
    val autoPowerOffIndex: Int = 2,
    val limitVolume: Boolean = false,
    val limitVolumeDb: Int = 85,
    val spatialEnabled: Boolean = false,
    val spatialMode: SpatialMode = SpatialMode.Music,
) {
    /** The 8 visible bands in tenths of a dB. */
    val eqBands: List<Int> get() = eqLeft.take(8).map { it - 120 }
    val eqPreset: EQPreset? get() = EQPreset.all.firstOrNull { it.id == eqPresetId }

    fun buttonIndex(g: Gesture, s: Side) = g.ordinal * 2 + s.raw

    fun action(g: Gesture, s: Side): Int {
        val raw = buttons[buttonIndex(g, s)]
        return if (twsConnected) raw and 0x0F else raw shr 4
    }

    fun buttonByte(g: Gesture, s: Side, action: Int): Int {
        val raw = buttons[buttonIndex(g, s)]
        return if (twsConnected) (raw and 0xF0) or (action and 0x0F) else (raw and 0x0F) or ((action and 0x0F) shl 4)
    }

    /** Builds the 0x03 0x87 body. Hear ID is always written back as disabled. */
    fun equalizerPacketBody(presetId: Int, bands: List<Int>): List<Int> {
        val channel = eqBytes(bands)
        val hear = (if (hearId.size == 48) hearId else List(48) { 0 }).toMutableList()
        hear[0] = 0
        val body = mutableListOf(presetId and 0xFF, presetId shr 8)
        body += hear.subList(46, 48)
        body += channel + channel
        body += listOf(0, 0)
        body += hear.subList(0, 46)
        for (v in channel + channel) { body += v; body += 0 }
        body += listOf(0, 0)
        return body
    }

    companion object {
        val autoPowerOffChoices = listOf("10 min", "20 min", "30 min", "60 min")

        fun eqBytes(bands: List<Int>): List<Int> =
            (0 until 8).map { (bands.getOrElse(it) { 0 }.coerceIn(-120, 134) + 120) } + listOf(120, 0)

        /** Parses the full 0x01 0x01 state body. */
        fun parse(b: List<Int>): DeviceState? {
            if (b.size < 139) return null
            fun version(from: Int): String? {
                val s = String(ByteArray(5) { b[from + it].toByte() }, Charsets.US_ASCII)
                return if (s.all { it.isDigit() || it == '.' }) s else null
            }
            val l = version(6); val r = version(11)
            val fw = when {
                l != null && r != null && l != r -> "$l / $r"
                l != null -> l
                r != null -> r
                else -> ""
            }
            return DeviceState(
                twsConnected = b[1] != 0,
                battery = Battery(b[2], b[3], b[4] == 1, b[5] == 1, if (b[37] == 0xFF) null else b[37]),
                firmware = fw,
                serial = String(ByteArray(16) { b[16 + it].toByte() }, Charsets.US_ASCII),
                eqPresetId = b[38] or (b[39] shl 8),
                eqLeft = b.subList(40, 50).toList(),
                hearId = b.subList(61, 109).toList(),
                buttons = b.subList(110, 118).toList(),
                sound = SoundModes.parse(b.subList(119, 127)) ?: SoundModes(),
                touchTone = b[128] != 0,
                lowBatteryPrompt = b[129] != 0,
                ldac = b[130] != 0,
                dualConnections = b[131] != 0,
                autoPowerOffEnabled = b[132] != 0,
                autoPowerOffIndex = b[133].coerceAtMost(3),
                limitVolume = b[134] != 0,
                limitVolumeDb = b[135],
                spatialEnabled = b[137] != 0,
                spatialMode = SpatialMode.of(b[138]),
            )
        }
    }
}

/** EQ profiles tuned for the R60i NC's bass-forward, slightly V-shaped stock sound (see Profiles.swift). */
data class TunedProfile(val id: String, val name: String, val blurb: String, val bands: List<Int>) {
    companion object {
        val all = listOf(
            TunedProfile("balanced", "Balanced", "Evens out the stock V-shape: less boom, fuller mids. A good all-rounder.",
                listOf(-20, -20, -10, 0, 10, 10, 0, -10)),
            TunedProfile("vocals", "Vocal Focus", "Pushes singers and dialogue forward. Great for acoustic, podcasts and calls.",
                listOf(-30, -20, 0, 20, 30, 20, 0, -10)),
            TunedProfile("clean-bass", "Clean Bass", "Keeps the deep sub-bass punch but trims the 200 Hz mud that makes bass sound boomy.",
                listOf(40, 0, -20, -10, 0, 10, 10, 0)),
            TunedProfile("warm", "Warm & Smooth", "Softens the top end for long listening sessions without fatigue.",
                listOf(10, 10, 0, 0, 0, -10, -20, -30)),
            TunedProfile("detail", "Detail (LDAC)", "Lighter bass with more air and sparkle. Best with LDAC on.",
                listOf(-20, -10, 0, 0, 10, 20, 30, 20)),
            TunedProfile("late-night", "Late Night", "Low-volume loudness curve: lifts the lows and highs ears miss when it's quiet.",
                listOf(30, 20, 0, -10, 0, 10, 20, 10)),
            TunedProfile("commute", "Commute", "Pair with noise cancelling: lifts the mids so vocals cut through engine rumble.",
                listOf(0, -10, 0, 10, 20, 20, 0, -10)),
            TunedProfile("gaming", "Footsteps", "Competitive gaming: cuts the explosions, boosts the footstep and reload range.",
                listOf(-30, -20, -10, 10, 20, 30, 20, 0)),
        )
        fun matching(bands: List<Int>) = all.firstOrNull { it.bands == bands }
    }
}
