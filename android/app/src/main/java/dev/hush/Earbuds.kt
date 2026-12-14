package dev.hush

import android.annotation.SuppressLint
import android.app.Application
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.util.Log
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import java.io.IOException
import java.util.UUID

sealed interface Status {
    data object NoPermission : Status
    data object BluetoothOff : Status
    data object NotPaired : Status
    data object Disconnected : Status
    data object Connecting : Status
    data object Connected : Status
    data class Failed(val message: String) : Status
}

/** Owns the RFCOMM socket to the earbuds and exposes their state. Mirrors EarbudsController.swift. */
@SuppressLint("MissingPermission") // every entry point checks BLUETOOTH_CONNECT first
class Earbuds(app: Application) : AndroidViewModel(app) {
    private val _status = MutableStateFlow<Status>(Status.Disconnected)
    val status: StateFlow<Status> = _status
    private val _state = MutableStateFlow(DeviceState())
    val state: StateFlow<DeviceState> = _state
    private val _hasState = MutableStateFlow(false)
    val hasState: StateFlow<Boolean> = _hasState
    private val _name = MutableStateFlow("R60i NC")
    val name: StateFlow<String> = _name
    /** Bumped each time a fresh connection finishes reading the earbuds; drives the connect animations. */
    private val _connectionCount = MutableStateFlow(0)
    val connectionCount: StateFlow<Int> = _connectionCount

    var hasPermission: () -> Boolean = { false }

    private var socket: BluetoothSocket? = null
    private var readJob: Job? = null
    private var pollJob: Job? = null
    private val sendLock = Mutex()
    private var pending: Pair<Command, CompletableDeferred<List<Int>?>>? = null
    private var announcePending = false
    private var eqJob: Job? = null

    private val adapter get() = getApplication<Application>().getSystemService(BluetoothManager::class.java)?.adapter

    // MARK: Connection

    fun connect() {
        val s = _status.value
        if (s == Status.Connecting || s == Status.Connected) return
        if (!hasPermission()) { _status.value = Status.NoPermission; return }
        val adapter = adapter
        if (adapter == null || !adapter.isEnabled) { _status.value = Status.BluetoothOff; return }
        val device = adapter.bondedDevices.orEmpty()
            .filter { val n = (it.name ?: "").lowercase(); n.contains("soundcore") || n.contains("r60") }
            .sortedByDescending { (it.name ?: "").lowercase().contains("r60") }
            .firstOrNull()
        if (device == null) { _status.value = Status.NotPaired; return }
        _name.value = displayName(device.name)
        _status.value = Status.Connecting

        viewModelScope.launch {
            val sock = withContext(Dispatchers.IO) { open(device) }
            if (sock == null) {
                // The control channel takes one controller at a time.
                _status.value = Status.Failed("Earbuds are busy.")
                return@launch
            }
            socket = sock
            _status.value = Status.Connected
            announcePending = true
            startReading(sock)
            repeat(3) { if (!_hasState.value) refresh() }
            if (!_hasState.value) {
                handleClosed()
                _status.value = Status.Failed("Earbuds didn't answer.")
                return@launch
            }
            startPolling()
        }
    }

    private fun open(device: BluetoothDevice): BluetoothSocket? {
        for (uuid in candidateUuids(device)) {
            try {
                val sock = device.createRfcommSocketToServiceRecord(uuid)
                sock.connect()
                Log.i(TAG, "connected via $uuid")
                return sock
            } catch (e: Exception) {
                Log.w(TAG, "rfcomm $uuid failed: ${e.message}")
            }
        }
        return null
    }

    /** Soundcore's vendor service (0cf12d31-fac3-4553-bd80-d6832e7xxxxx) first, then Serial Port. */
    private fun candidateUuids(device: BluetoothDevice): List<UUID> {
        val advertised = device.uuids.orEmpty().map { it.uuid }
        val vendor = advertised.filter { isVendor(it) || isVendor(reversed(it)) }
            .map { if (isVendor(it)) it else reversed(it) }
        return (vendor + KNOWN_VENDOR).distinct()
    }

    private fun handleClosed() {
        readJob?.cancel(); pollJob?.cancel()
        try { socket?.close() } catch (_: IOException) {}
        socket = null
        pending?.second?.complete(null)
        pending = null
        if (_status.value == Status.Connected) _status.value = Status.Disconnected
    }

    fun onAclDisconnected() = handleClosed()

    fun onAclConnected() {
        viewModelScope.launch { delay(2500); connect() }
    }

    private fun startReading(sock: BluetoothSocket) {
        readJob?.cancel()
        readJob = viewModelScope.launch(Dispatchers.IO) {
            val input = sock.inputStream
            val buf = ByteArray(1024)
            val buffer = mutableListOf<Int>()
            try {
                while (isActive) {
                    val n = input.read(buf)
                    if (n < 0) break
                    for (i in 0 until n) buffer += buf[i].toInt() and 0xFF
                    val packets = Packet.drain(buffer)
                    withContext(Dispatchers.Main) { packets.forEach { (c, b) -> receive(c, b) } }
                }
            } catch (_: IOException) {
            }
            withContext(Dispatchers.Main) { handleClosed() }
        }
    }

    private fun startPolling() {
        pollJob?.cancel()
        pollJob = viewModelScope.launch {
            while (isActive) { delay(90_000); refresh() }
        }
    }

    fun refreshNow() { viewModelScope.launch { refresh() } }

    suspend fun refresh() {
        val body = request(Command.STATE) ?: return
        DeviceState.parse(body)?.let { applyState(it) }
    }

    private fun applyState(s: DeviceState) {
        _state.value = s
        _hasState.value = true
        if (announcePending) {
            announcePending = false
            _connectionCount.update { it + 1 }
        }
    }

    // MARK: Packet IO

    private fun receive(command: Command, body: List<Int>) {
        when (command) {
            Command.STATE -> DeviceState.parse(body)?.let { applyState(it) }
            Command.SOUND_MODES_UPDATE -> SoundModes.parse(body)?.let { m -> _state.update { it.copy(sound = m) } }
            Command.BATTERY_LEVEL -> if (body.size >= 2) _state.update {
                it.copy(battery = it.battery.copy(left = body[0], right = body[1]))
            }
            Command.BATTERY_CHARGING -> if (body.size >= 2) _state.update {
                it.copy(battery = it.battery.copy(leftCharging = body[0] == 1, rightCharging = body[1] == 1))
            }
            Command.TWS_STATUS -> if (body.size >= 2) {
                val was = _state.value.twsConnected
                val now = body[1] != 0
                _state.update { it.copy(twsConnected = now) }
                val b = _state.value.battery
                // A bud joining or leaving changes info that isn't pushed separately.
                if (was != now || !now || b.left > 9 || b.right > 9) {
                    viewModelScope.launch { delay(1000); refresh() }
                }
            }
            Command.LDAC_UPDATE -> if (body.isNotEmpty()) _state.update { it.copy(ldac = body[0] != 0) }
        }
        pending?.let { (cmd, deferred) -> if (cmd == command) deferred.complete(body) }
    }

    /** Sends a packet and waits briefly for the reply with the same command. One request at a time. */
    private suspend fun request(command: Command, body: List<Int> = emptyList()): List<Int>? = sendLock.withLock {
        val sock = socket ?: return null
        val deferred = CompletableDeferred<List<Int>?>()
        pending = command to deferred
        val ok = withContext(Dispatchers.IO) {
            try { sock.outputStream.write(Packet.encode(command, body)); sock.outputStream.flush(); true }
            catch (_: IOException) { false }
        }
        val result = if (ok) withTimeoutOrNull(1500) { deferred.await() } else null
        if (pending?.second === deferred) pending = null
        result
    }

    private fun send(command: Command, body: List<Int> = emptyList()) {
        viewModelScope.launch { request(command, body) }
    }

    // MARK: Sound modes

    fun update(change: (SoundModes) -> SoundModes) {
        val m = change(_state.value.sound)
        if (m == _state.value.sound) return
        _state.update { it.copy(sound = m) }
        send(Command.SET_SOUND_MODES, m.bytes)
    }

    // MARK: Equalizer

    fun selectPreset(p: EQPreset) {
        _state.update { it.copy(eqPresetId = p.id) }
        writeEqualizer(p.bands)
    }

    fun selectTuned(p: TunedProfile) {
        _state.update { it.copy(eqPresetId = EQPreset.CUSTOM_ID) }
        writeEqualizer(p.bands)
    }

    fun setBand(index: Int, value: Int) {
        val bands = _state.value.eqBands.toMutableList().also { it[index] = value }
        _state.update { it.copy(eqPresetId = EQPreset.CUSTOM_ID, eqLeft = DeviceState.eqBytes(bands)) }
        eqJob?.cancel()
        eqJob = viewModelScope.launch { delay(250); writeEqualizer(bands) }
    }

    private fun writeEqualizer(bands: List<Int>) {
        // Writing the EQ turns spatial audio off on this model.
        _state.update {
            it.copy(eqLeft = DeviceState.eqBytes(bands), spatialEnabled = false,
                hearId = if (it.hearId.isNotEmpty()) listOf(0) + it.hearId.drop(1) else it.hearId)
        }
        val s = _state.value
        send(Command.SET_EQUALIZER, s.equalizerPacketBody(s.eqPresetId, bands))
    }

    // MARK: Spatial audio

    fun setSpatial(enabled: Boolean, mode: SpatialMode) {
        val modeChanged = mode != _state.value.spatialMode
        _state.update { it.copy(spatialMode = mode) }
        if (enabled) {
            _state.update { it.copy(spatialEnabled = true) }
            send(Command.SET_SPATIAL_AUDIO, listOf(1, 0, mode.raw))
        } else {
            if (modeChanged) send(Command.SET_SPATIAL_AUDIO, listOf(1, 0, mode.raw))
            writeEqualizer(_state.value.eqBands) // the Soundcore app turns spatial off by re-sending the EQ
        }
    }

    // MARK: Buttons

    fun setAction(g: Gesture, s: Side, a: ButtonAction) {
        val byte = _state.value.buttonByte(g, s, a.id)
        _state.update { st -> st.copy(buttons = st.buttons.toMutableList().also { it[st.buttonIndex(g, s)] = byte }) }
        send(Command.SET_BUTTON_ACTION, listOf(s.raw, g.buttonId, byte))
    }

    fun resetButtons() {
        viewModelScope.launch { request(Command.RESET_BUTTONS); refresh() }
    }

    // MARK: Misc

    fun setTouchTone(on: Boolean) { _state.update { it.copy(touchTone = on) }; send(Command.SET_TOUCH_TONE, listOf(on.b)) }
    fun setLowBatteryPrompt(on: Boolean) { _state.update { it.copy(lowBatteryPrompt = on) }; send(Command.SET_LOW_BATTERY_PROMPT, listOf(on.b)) }
    fun setLdac(on: Boolean) { _state.update { it.copy(ldac = on) }; send(Command.SET_LDAC, listOf(on.b)) }
    fun setDualConnections(on: Boolean) { _state.update { it.copy(dualConnections = on) }; send(Command.SET_DUAL_CONNECTIONS, listOf(on.b)) }

    fun setAutoPowerOff(enabled: Boolean, index: Int) {
        _state.update { it.copy(autoPowerOffEnabled = enabled, autoPowerOffIndex = index) }
        send(Command.SET_AUTO_POWER_OFF, listOf(enabled.b, index))
    }

    fun setLimitVolume(enabled: Boolean, db: Int) {
        val clamped = (db / 5 * 5).coerceIn(75, 100)
        _state.update { it.copy(limitVolume = enabled, limitVolumeDb = clamped) }
        send(Command.SET_LIMIT_HIGH_VOLUME, listOf(enabled.b, clamped))
    }

    override fun onCleared() { handleClosed() }

    companion object {
        private const val TAG = "Hush"
        private val SPP = UUID.fromString("00001101-0000-1000-8000-00805f9b34fb")
        /** What the R60i NC advertises (seen on macOS SDP). */
        private val KNOWN_VENDOR = UUID.fromString("0cf12d31-fac3-4553-bd80-d6832e71202c")
        private const val VENDOR_MSB = 0x0cf12d31fac34553L

        private fun isVendor(u: UUID) =
            u.mostSignificantBits == VENDOR_MSB && (u.leastSignificantBits ushr 20) == (0xbd80d6832e7L)

        /** Some Android builds report SDP UUIDs byte-reversed. */
        private fun reversed(u: UUID): UUID {
            val bb = java.nio.ByteBuffer.allocate(16).putLong(u.mostSignificantBits).putLong(u.leastSignificantBits).array()
            bb.reverse()
            val w = java.nio.ByteBuffer.wrap(bb)
            return UUID(w.long, w.long)
        }

        fun displayName(n: String?): String {
            val t = (n ?: "").replace("soundcore", "", ignoreCase = true).trim()
            return t.ifEmpty { n ?: "Earbuds" }
        }
    }
}

private val Boolean.b get() = if (this) 1 else 0
