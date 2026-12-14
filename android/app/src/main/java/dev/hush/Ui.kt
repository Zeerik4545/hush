package dev.hush

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Earbuds
import androidx.compose.material.icons.filled.Forest
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Headphones
import androidx.compose.material.icons.filled.Hearing
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.NoiseAware
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.TouchApp
import androidx.compose.material.icons.filled.Train
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material.icons.filled.UnfoldMore
import androidx.compose.material.icons.filled.Waves
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

enum class Tab(val title: String, val icon: ImageVector) {
    Sound("Sound", Icons.Filled.GraphicEq), EQ("EQ", Icons.Filled.Tune),
    Controls("Controls", Icons.Filled.TouchApp), Settings("Settings", Icons.Filled.Settings)
}

val AmbientMode.icon get() = when (this) {
    AmbientMode.NoiseCanceling -> Icons.Filled.NoiseAware
    AmbientMode.Transparency -> Icons.Filled.Hearing
    AmbientMode.Normal -> Icons.Filled.Headphones
}
val NCScene.icon get() = when (this) {
    NCScene.Transport -> Icons.Filled.Train
    NCScene.Outdoor -> Icons.Filled.Forest
    NCScene.Indoor -> Icons.Filled.Home
}

class UiPrefs(
    val theme: ThemeID, val setTheme: (ThemeID) -> Unit,
    val popup: Boolean, val setPopup: (Boolean) -> Unit,
    val requestPermission: () -> Unit,
)

// MARK: - Screen

@Composable
fun HushScreen(
    status: Status, state: DeviceState, hasState: Boolean, name: String, connectionCount: Int,
    vm: Earbuds?, prefs: UiPrefs, initialTab: Tab = Tab.Sound,
) {
    val t = LocalTheme.current
    var tab by remember { mutableStateOf(initialTab) }
    val ready = status == Status.Connected && hasState
    val gap = if (t.brutal) 16.dp else 12.dp

    Box(Modifier.fillMaxSize().background(t.bg)) {
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .windowInsetsPadding(WindowInsets.systemBars)
                .padding(horizontal = 16.dp, vertical = 12.dp)
                .padding(end = if (t.brutal) 4.dp else 0.dp),
            verticalArrangement = Arrangement.spacedBy(gap),
        ) {
            Header(status, state, hasState, name, connectionCount, vm)
            AnimatedContent(
                targetState = ready,
                transitionSpec = { (fadeIn() + slideInVertically { it / 6 }) togetherWith fadeOut() },
                label = "ready",
            ) { isReady ->
                if (isReady) {
                    Column(verticalArrangement = Arrangement.spacedBy(gap)) {
                        Segmented(Tab.entries, tab, { it.title }, { it.icon }) { tab = it }
                        AnimatedContent(
                            targetState = tab,
                            transitionSpec = { (fadeIn(tween(220)) + slideInVertically { 24 }) togetherWith fadeOut(tween(120)) },
                            label = "tab",
                        ) { current ->
                            Column(verticalArrangement = Arrangement.spacedBy(gap)) {
                                when (current) {
                                    Tab.Sound -> SoundTab(state, vm)
                                    Tab.EQ -> EQTab(state, vm)
                                    Tab.Controls -> ControlsTab(state, vm)
                                    Tab.Settings -> SettingsTab(state, vm, prefs)
                                }
                            }
                        }
                    }
                } else {
                    StatusCard(status, vm, prefs)
                }
            }
            Footer(state, hasState)
            Spacer(Modifier.height(8.dp))
        }
        ConnectBanner(connectionCount, state, name, prefs.popup)
    }
}

// MARK: - Building blocks

@Composable
fun Card(title: String? = null, accessory: (@Composable () -> Unit)? = null, content: @Composable () -> Unit) {
    Column(
        Modifier.fillMaxWidth().surface().padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        if (title != null) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                SectionLabel(title)
                Spacer(Modifier.weight(1f))
                accessory?.invoke()
            }
        }
        content()
    }
}

/** Segmented control with a selection pill that slides between options. */
@Composable
fun <T> Segmented(items: List<T>, selection: T, label: (T) -> String, icon: ((T) -> ImageVector)? = null, onSelect: (T) -> Unit) {
    val t = LocalTheme.current
    val index = items.indexOf(selection).coerceAtLeast(0)
    val container = if (t.brutal)
        Modifier.fillMaxWidth().hardShadow(3.dp).background(Color.White).border(2.5.dp, Theme.Ink)
    else Modifier.fillMaxWidth().clip(RoundedCornerShape(13.dp)).background(t.track.copy(alpha = 0.6f)).padding(3.dp)

    BoxWithConstraints(container) {
        val itemW = maxWidth / items.size
        val x by animateDpAsState(itemW * index, spring(dampingRatio = 0.78f, stiffness = 500f), label = "pill")
        Box(
            Modifier.offset(x = x).width(itemW).height(if (t.brutal) 40.dp else 38.dp)
                .then(if (t.brutal) Modifier.background(Theme.Yellow) else Modifier.clip(RoundedCornerShape(10.dp)).background(t.selFill)),
        )
        Row {
            items.forEachIndexed { i, item ->
                val on = i == index
                Row(
                    Modifier
                        .width(itemW).height(if (t.brutal) 40.dp else 38.dp)
                        .clickable(remember { androidx.compose.foundation.interaction.MutableInteractionSource() }, null) { onSelect(item) },
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    val color = if (on) t.selText else t.ink
                    if (icon != null) {
                        Icon(icon(item), null, tint = color, modifier = Modifier.size(15.dp))
                        Spacer(Modifier.width(5.dp))
                    }
                    Text(label(item), style = t.display(12f * K, if (on) 600 else 500), color = color, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                if (t.brutal && i < items.size - 1) {
                    Box(Modifier.width(0.dp)) { Box(Modifier.offset(x = (-1).dp).width(2.dp).height(40.dp).background(Theme.Ink)) }
                }
            }
        }
    }
}

@Composable
fun ToggleRow(title: String, subtitle: String? = null, on: Boolean, set: (Boolean) -> Unit) {
    val t = LocalTheme.current
    Row(verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = t.display(13f * K, 500), color = t.ink)
            if (subtitle != null) Text(subtitle, style = t.display(11f * K, 400), color = t.sub)
        }
        Spacer(Modifier.width(12.dp))
        ThemedToggle(on, set)
    }
}

@Composable
fun Rule() {
    val t = LocalTheme.current
    if (t.brutal) Box(Modifier.fillMaxWidth().height(2.dp).background(Theme.Ink))
    else HorizontalDivider(color = t.cardLine)
}

@Composable
fun Note(text: String) {
    val t = LocalTheme.current
    Text(text, style = t.display(11.5f * K, 400), color = t.sub)
}

/** Dropdown trigger + menu, styled per theme. */
@Composable
fun <T> Picker(title: String, options: List<T>, optionTitle: (T) -> String, selected: (T) -> Boolean, dim: Boolean = false,
               big: Boolean = false, modifier: Modifier = Modifier, onPick: (T) -> Unit) {
    val t = LocalTheme.current
    var open by remember { mutableStateOf(false) }
    Box(modifier) {
        Row(
            Modifier
                .fillMaxWidth()
                .then(if (t.brutal) Modifier.background(Color.White).border(2.dp, Theme.Ink)
                      else Modifier.clip(RoundedCornerShape(10.dp)).background(t.track.copy(alpha = 0.6f)))
                .clickable { open = true }
                .padding(horizontal = 10.dp, vertical = if (big) 10.dp else 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(title, style = t.display((if (big) 13f else 12f) * K, if (big) 600 else 500),
                color = if (dim) t.sub else t.ink, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
            Icon(Icons.Filled.UnfoldMore, null, tint = t.sub, modifier = Modifier.size(16.dp))
        }
        DropdownMenu(
            expanded = open, onDismissRequest = { open = false },
            shape = if (t.brutal) RectangleShape else RoundedCornerShape(12.dp),
            containerColor = if (t.brutal) Color.White else if (t.dark) Color(0xFF2A2A2E) else Color.White,
            border = if (t.brutal) BorderStroke(2.dp, Theme.Ink) else null,
        ) {
            options.forEach { o ->
                DropdownMenuItem(
                    text = { Text(optionTitle(o), style = t.display(13f * K, if (selected(o)) 600 else 400), color = t.ink) },
                    trailingIcon = if (selected(o)) ({ Icon(Icons.Filled.Check, null, tint = t.ink, modifier = Modifier.size(16.dp)) }) else null,
                    onClick = { open = false; onPick(o) },
                )
            }
        }
    }
}

// MARK: - Header

@Composable
fun Header(status: Status, state: DeviceState, hasState: Boolean, name: String, connectionCount: Int, vm: Earbuds?) {
    val t = LocalTheme.current
    val connected = status == Status.Connected && hasState
    val mode = state.sound.ambient
    val bg = if (t.brutal) Modifier.surface(Theme.Violet, shadow = 6.dp, border = 3.dp)
    else Modifier.clip(RoundedCornerShape(20.dp))
        .background(Brush.linearGradient(listOf(t.accent.copy(alpha = 0.2f), t.accent.copy(alpha = 0.05f))))
        .border(1.dp, t.accent.copy(alpha = 0.2f), RoundedCornerShape(20.dp))

    Column(Modifier.fillMaxWidth().then(bg).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            EarbudsBadge(connecting = status == Status.Connecting, active = connected || status == Status.Connecting, ping = connectionCount, mode = mode)
            Spacer(Modifier.width(14.dp))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(name, style = t.display(17f * K, 600), color = t.ink)
                    if (t.brutal && connected) {
                        Spacer(Modifier.width(10.dp))
                        AnimatedContent(mode, transitionSpec = { scaleIn(initialScale = 0.4f) + fadeIn() togetherWith fadeOut() }, label = "sticker") { m ->
                            Sticker(m.short.uppercase(), when (m) {
                                AmbientMode.NoiseCanceling -> Theme.Yellow
                                AmbientMode.Transparency -> Theme.GreenB
                                AmbientMode.Normal -> Color.White
                            })
                        }
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    StatusDot(
                        when (status) { Status.Connected -> t.good; Status.Connecting -> t.warn; else -> t.faint },
                        pulsing = status == Status.Connecting,
                    )
                    Spacer(Modifier.width(6.dp))
                    Text(statusText(status, mode), style = t.display(11.5f * K, 400), color = t.sub)
                }
            }
            if (status == Status.Connected && vm != null) {
                var spins by remember { mutableStateOf(0f) }
                val angle by animateFloatAsState(spins, tween(600), label = "spin")
                ThemedButton({ spins += 360f; vm.refreshNow() }, small = true) {
                    Icon(Icons.Filled.Refresh, "Refresh", tint = if (t.brutal) Theme.Ink else t.accent,
                        modifier = Modifier.size(16.dp).graphicsLayer { rotationZ = angle })
                }
            }
        }
        AnimatedVisibility(connected, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            BatteryRow(state.battery, connectionCount)
        }
    }
}

@Composable
fun BatteryRow(b: Battery, trigger: Int, baseDelay: Long = 0) {
    Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        BatteryTile("L", b.left, b.leftCharging, trigger, baseDelay + 50, Modifier.weight(1f))
        BatteryTile("R", b.right, b.rightCharging, trigger, baseDelay + 150, Modifier.weight(1f))
        b.case?.let { BatteryTile("Case", it, false, trigger, baseDelay + 250, Modifier.weight(1f)) }
    }
}

fun statusText(s: Status, mode: AmbientMode) = when (s) {
    Status.Connected -> mode.title
    Status.Connecting -> "Connecting…"
    Status.Disconnected -> "Not connected"
    Status.NotPaired -> "Not paired"
    Status.BluetoothOff -> "Bluetooth is off"
    Status.NoPermission -> "Needs Bluetooth access"
    is Status.Failed -> "Connection problem"
}

@Composable
fun StatusDot(color: Color, pulsing: Boolean) {
    val alpha = if (pulsing) {
        val inf = rememberInfiniteTransition(label = "dot")
        inf.animateFloat(1f, 0.25f, infiniteRepeatable(tween(600), RepeatMode.Reverse), label = "a").value
    } else 1f
    Box(Modifier.size(8.dp).graphicsLayer { this.alpha = alpha }.clip(CircleShape).background(color))
}

/** Earbuds icon. Rings ripple out while connecting, and ping once when a connection completes. */
@Composable
fun EarbudsBadge(connecting: Boolean, active: Boolean, ping: Int, mode: AmbientMode, size: Dp = 50.dp) {
    val t = LocalTheme.current
    val ringColor = if (t.brutal) Theme.Ink else t.accent
    val loop = if (connecting) {
        rememberInfiniteTransition(label = "ripple").animateFloat(0f, 1f, infiniteRepeatable(tween(1800, easing = LinearEasing)), label = "p").value
    } else 0f
    val pingAnim = remember { Animatable(1f) }
    LaunchedEffect(ping) {
        if (ping > 0) { pingAnim.snapTo(0f); pingAnim.animateTo(1f, tween(1400, easing = LinearEasing)) }
    }
    val bounce = remember { Animatable(1f) }
    LaunchedEffect(ping, mode) {
        bounce.snapTo(0.82f); bounce.animateTo(1f, spring(dampingRatio = 0.35f, stiffness = 400f))
    }

    Box(Modifier.size(size + 6.dp), contentAlignment = Alignment.Center) {
        Canvas(Modifier.size(size)) {
            val stroke = Stroke(width = (if (t.brutal) 2.dp else 1.5.dp).toPx())
            for (i in 0 until 3) {
                val p = when {
                    pingAnim.value < 1f -> ((pingAnim.value * 1.36f) - i * 0.18f).let { if (it in 0f..1f) it else 0f }
                    connecting -> (loop + i / 3f) % 1f
                    else -> 0f
                }
                if (p <= 0f) continue
                val scale = 1f + p * 0.9f
                val s = this.size.width * scale
                val c = ringColor.copy(alpha = (1 - p) * 0.8f)
                val tl = Offset((this.size.width - s) / 2, (this.size.height - s) / 2)
                if (t.brutal) drawRect(c, tl, Size(s, s), style = stroke)
                else drawCircle(c, radius = s / 2, style = stroke)
            }
        }
        val fill = if (t.brutal) Modifier.size(size).hardShadow(3.dp).background(Theme.Yellow).border(2.5.dp, Theme.Ink)
        else Modifier.size(size).clip(CircleShape).background(t.accent.copy(alpha = 0.18f))
        Box(fill, contentAlignment = Alignment.Center) {
            Icon(
                if (mode == AmbientMode.Transparency && active) Icons.Filled.Hearing else Icons.Filled.Earbuds, null,
                tint = if (t.brutal) Theme.Ink else t.accent,
                modifier = Modifier.size(size * 0.5f).graphicsLayer {
                    scaleX = bounce.value; scaleY = bounce.value; alpha = if (active) 1f else 0.5f
                },
            )
        }
    }
}

@Composable
fun BatteryTile(label: String, level: Int, charging: Boolean, trigger: Int, delayMs: Long, modifier: Modifier = Modifier) {
    val t = LocalTheme.current
    val available = level <= 9
    val percent = if (available) (level + 1) * 10 else 0
    val color = if (percent <= 20) t.bad else if (percent <= 40) t.warn else t.good
    val shown = remember { Animatable(0f) }
    LaunchedEffect(trigger) {
        shown.snapTo(0f); delay(delayMs)
        shown.animateTo(percent / 100f, spring(dampingRatio = 0.85f, stiffness = 60f))
    }
    LaunchedEffect(percent) { shown.animateTo(percent / 100f, spring(dampingRatio = 0.85f, stiffness = 80f)) }

    val bg = if (t.brutal) Modifier.surface(Color.White, shadow = 3.dp, border = 2.dp)
    else Modifier.clip(RoundedCornerShape(12.dp)).background(if (t.dark) Color.Black.copy(alpha = 0.25f) else Color.White.copy(alpha = 0.7f))

    Column(modifier.then(bg).padding(10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(label, style = if (t.brutal) t.mono(11f * K) else t.display(11f * K), color = t.sub)
            if (charging) {
                val inf = rememberInfiniteTransition(label = "bolt")
                val a by inf.animateFloat(1f, 0.35f, infiniteRepeatable(tween(700), RepeatMode.Reverse), label = "b")
                Icon(Icons.Filled.Bolt, null, tint = if (t.brutal) Theme.Ink else Color(0xFFFFD60A),
                    modifier = Modifier.size(13.dp).graphicsLayer { alpha = a })
            }
            Spacer(Modifier.weight(1f))
            Text(if (available) "$percent%" else "—", style = t.mono(13f * K), color = if (available) t.ink else t.sub)
        }
        if (t.brutal) {
            Box(Modifier.fillMaxWidth().height(11.dp).background(Color.White).border(2.dp, Theme.Ink)) {
                Box(Modifier.fillMaxWidth(shown.value).height(11.dp).background(color))
                Canvas(Modifier.fillMaxWidth().height(11.dp)) {
                    for (i in 1 until 10) {
                        val x = this.size.width * i / 10f
                        drawLine(Theme.Ink.copy(alpha = 0.35f), Offset(x, 0f), Offset(x, this.size.height), 1.dp.toPx())
                    }
                }
                Box(Modifier.matchParentSize().border(2.dp, Theme.Ink))
            }
        } else {
            Box(Modifier.fillMaxWidth().height(5.dp).clip(RoundedCornerShape(50)).background(t.track)) {
                Box(Modifier.fillMaxWidth(shown.value).height(5.dp).clip(RoundedCornerShape(50)).background(color))
            }
        }
    }
}

@Composable
fun StatusCard(status: Status, vm: Earbuds?, prefs: UiPrefs) {
    val t = LocalTheme.current
    Card {
        @Composable fun title(s: String) = Text(s, style = t.display(13f * K, 500), color = t.ink)
        when (status) {
            Status.NoPermission -> { title("Hush needs Bluetooth access."); Note("It only talks to your paired earbuds.") }
            Status.BluetoothOff -> { title("Bluetooth is off."); Note("Turn it on from Quick Settings, then tap Connect.") }
            Status.NotPaired -> { title("No compatible earbuds are paired."); Note("Pair them in Settings → Bluetooth, then come back here.") }
            Status.Disconnected -> { title("Earbuds aren't connected."); Note("Take them out of the case. Hush picks them up automatically.") }
            Status.Connecting, Status.Connected -> Row(verticalAlignment = Alignment.CenterVertically) {
                CircularProgressIndicator(Modifier.size(18.dp), color = t.accent, strokeWidth = 2.dp)
                Spacer(Modifier.width(10.dp))
                title(if (status == Status.Connecting) "Opening the control channel…" else "Reading settings…")
            }
            is Status.Failed -> { title(status.message); Note("They take one controller at a time — quit Hush on your Mac or the soundcore app, then tap Connect.") }
        }
        if (status != Status.Connecting && status != Status.Connected) {
            ThemedButton({ if (status == Status.NoPermission) prefs.requestPermission() else vm?.connect() }, prominent = true) {
                ButtonText(if (status == Status.NoPermission) "Allow Bluetooth" else "Connect", prominent = true)
            }
        }
    }
}

@Composable
fun Footer(state: DeviceState, hasState: Boolean) {
    val t = LocalTheme.current
    if (hasState && state.firmware.isNotEmpty()) {
        Text(
            if (t.brutal) "FW ${state.firmware}" else "Firmware ${state.firmware}",
            style = if (t.brutal) t.mono(10f * K, 500) else t.display(10.5f * K, 400), color = t.faint,
            modifier = Modifier.padding(horizontal = 4.dp),
        )
    }
}

// MARK: - Connect banner (the phone version of the Mac pop-up)

@Composable
fun ConnectBanner(count: Int, state: DeviceState, name: String, enabled: Boolean) {
    val t = LocalTheme.current
    var visible by remember { mutableStateOf(false) }
    LaunchedEffect(count) {
        if (count > 0 && enabled) { visible = true; delay(4500); visible = false }
    }
    AnimatedVisibility(
        visible,
        enter = slideInVertically(spring(dampingRatio = 0.7f, stiffness = 300f)) { -it } + fadeIn() + scaleIn(initialScale = 0.85f),
        exit = slideOutVertically { -it } + fadeOut(),
        modifier = Modifier.windowInsetsPadding(WindowInsets.systemBars).padding(horizontal = 14.dp, vertical = 8.dp),
    ) {
        val bg = if (t.brutal) Modifier.surface(Theme.Paper, shadow = 7.dp, border = 3.dp)
        else Modifier.clip(RoundedCornerShape(26.dp)).background(Color(0xF01E1E22)).border(1.dp, Color.White.copy(alpha = 0.12f), RoundedCornerShape(26.dp))
        Column(
            Modifier.fillMaxWidth().then(bg).clickable { visible = false }.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            val dark = if (t.brutal) t else t.copy(dark = true)
            androidx.compose.runtime.CompositionLocalProvider(LocalTheme provides dark) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    EarbudsBadge(connecting = false, active = true, ping = count, mode = state.sound.ambient, size = 44.dp)
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text(name, style = dark.display(16f * K, 600), color = dark.ink)
                        Text("${state.sound.ambient.title} · ready", style = dark.display(11.5f * K, 400), color = dark.sub)
                    }
                    if (t.brutal) Sticker("CONNECTED!", Theme.GreenB, 5f, 12f)
                    else Icon(Icons.Filled.CheckCircle, null, tint = Color(0xFF34C759), modifier = Modifier.size(26.dp))
                }
                BatteryRow(state.battery, count, 200)
            }
        }
    }
}

// MARK: - Sound tab

@Composable
fun SoundTab(s: DeviceState, vm: Earbuds?) {
    val m = s.sound
    Card("Mode") {
        Segmented(listOf(AmbientMode.NoiseCanceling, AmbientMode.Normal, AmbientMode.Transparency), m.ambient, { it.short }, { it.icon }) { mode ->
            vm?.update { it.copy(ambient = mode) }
        }
    }
    AnimatedVisibility(m.ambient == AmbientMode.NoiseCanceling, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
        Card("Noise cancelling") {
            Segmented(listOf(NCMode.Adaptive, NCMode.Manual, NCMode.MultiScene), m.ncMode, { it.title }) { mode ->
                vm?.update { it.copy(ncMode = mode) }
            }
            AnimatedContent(m.ncMode, transitionSpec = { fadeIn() togetherWith fadeOut() }, label = "nc") { mode ->
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    when (mode) {
                        NCMode.Adaptive -> {
                            val t = LocalTheme.current
                            Row {
                                Text("Currently adapting to ", style = t.display(12f * K, 400), color = t.sub)
                                Text(m.adaptiveTitle, style = t.display(12f * K, 600), color = t.ink)
                            }
                            ToggleRow("Real-time adaptive", "Keeps adjusting as your surroundings change", m.realTimeAdaptive) { on ->
                                vm?.update { it.copy(realTimeAdaptive = on) }
                            }
                        }
                        NCMode.Manual -> StrengthPicker(m.manualStrength) { v -> vm?.update { it.copy(manualStrength = v) } }
                        NCMode.MultiScene -> Segmented(NCScene.entries, m.scene, { it.title }, { it.icon }) { sc -> vm?.update { it.copy(scene = sc) } }
                    }
                }
            }
            Rule()
            ToggleRow("Wind noise reduction", if (m.windDetected) "Wind detected" else null, m.windSuppression) { on ->
                vm?.update { it.copy(windSuppression = on) }
            }
        }
    }
    AnimatedVisibility(m.ambient == AmbientMode.Transparency, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
        Card("Transparency") {
            Segmented(TransparencyMode.entries, m.transparency, { it.title }) { tm -> vm?.update { it.copy(transparency = tm) } }
            Note(if (m.transparency == TransparencyMode.Vocal) "Brings voices forward so you can hold a conversation." else "Lets all outside sound through.")
        }
    }
    Card("Spatial audio") {
        ToggleRow("Spatial audio", on = s.spatialEnabled) { vm?.setSpatial(it, s.spatialMode) }
        AnimatedVisibility(s.spatialEnabled, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            Segmented(SpatialMode.entries, s.spatialMode, { it.title }) { vm?.setSpatial(true, it) }
        }
    }
}

@Composable
fun StrengthPicker(value: Int, set: (Int) -> Unit) {
    val t = LocalTheme.current
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row {
            Text("Strength", style = t.display(12f * K, 400), color = t.sub)
            Spacer(Modifier.weight(1f))
            Text("$value of 5", style = t.mono(12f * K), color = t.ink)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.Bottom) {
            for (i in 1..5) {
                val on = i <= value
                val h by animateDpAsState((10 + i * 5).dp * (if (on) 1f else 0.85f), spring(dampingRatio = 0.5f), label = "bar")
                Box(
                    Modifier.weight(1f).height(h)
                        .then(if (t.brutal) Modifier.background(if (on) Theme.BlueB else Color.White).border(2.dp, Theme.Ink)
                              else Modifier.clip(RoundedCornerShape(5.dp)).background(if (on) t.accent else t.track))
                        .clickable { set(i) },
                )
            }
        }
    }
}

// MARK: - EQ tab

@Composable
fun EQTab(s: DeviceState, vm: Earbuds?) {
    val t = LocalTheme.current
    val tuned = if (s.eqPresetId == EQPreset.CUSTOM_ID) TunedProfile.matching(s.eqBands) else null
    val presetName = if (s.eqPresetId == EQPreset.CUSTOM_ID) tuned?.name ?: "Custom" else s.eqPreset?.name ?: "Custom"

    Card("Tuned for your buds") {
        TunedProfile.all.chunked(2).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                row.forEach { p -> ProfileChip(p.name, tuned?.id == p.id, Modifier.weight(1f)) { vm?.selectTuned(p) } }
            }
        }
        AnimatedContent(tuned, transitionSpec = { fadeIn() togetherWith fadeOut() }, label = "blurb") { p ->
            if (p != null) Note(p.blurb) else Spacer(Modifier.height(0.dp))
        }
    }
    Card("Built-in presets") {
        Picker(
            if (s.eqPresetId == EQPreset.CUSTOM_ID) "Choose a preset…" else presetName,
            EQPreset.all, { it.name }, { it.id == s.eqPresetId }, dim = s.eqPresetId == EQPreset.CUSTOM_ID, big = true,
        ) { vm?.selectPreset(it) }
        if (s.spatialEnabled) Note("Changing the EQ turns spatial audio off.")
    }
    Card("Custom EQ", accessory = {
        Text(presetName, style = if (t.brutal) t.mono(10.5f * K) else t.display(11f * K, 600), color = t.accent)
    }) {
        Row {
            for (i in 0 until 8) {
                BandSlider(s.eqBands[i], EQPreset.bandLabels[i], Modifier.weight(1f)) { v -> vm?.setBand(i, v) }
            }
        }
        Row {
            Spacer(Modifier.weight(1f))
            ThemedButton({ vm?.selectPreset(EQPreset.all[0]) }, small = true) { ButtonText("Flatten", small = true) }
        }
    }
}

@Composable
fun ProfileChip(name: String, on: Boolean, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val t = LocalTheme.current
    val shift by animateDpAsState(if (on) 2.dp else 0.dp, spring(dampingRatio = 0.6f), label = "chip")
    val bg = if (t.brutal) Modifier.offset(shift, shift).hardShadow(3.dp - shift).background(if (on) Theme.Yellow else Color.White).border(2.dp, Theme.Ink)
    else Modifier.clip(RoundedCornerShape(10.dp)).background(if (on) t.selFill else t.track.copy(alpha = 0.6f))
    Row(
        modifier.then(bg).clickable(onClick = onClick).padding(horizontal = 10.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(if (on) Icons.Filled.Check else Icons.Filled.Waves, null, tint = if (on) t.selText else t.ink, modifier = Modifier.size(14.dp))
        Spacer(Modifier.width(7.dp))
        Text(name, style = t.display(12f * K, if (on) 600 else 500), color = if (on) t.selText else t.ink, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** Vertical slider for one EQ band, -6 dB…+6 dB (stored in tenths). */
@Composable
fun BandSlider(value: Int, label: String, modifier: Modifier = Modifier, set: (Int) -> Unit) {
    val t = LocalTheme.current
    var drag by remember { mutableStateOf<Int?>(null) }
    val shown = drag ?: value
    val animated by animateFloatAsState(shown.toFloat(), if (drag == null) spring(dampingRatio = 0.72f, stiffness = 200f) else spring(stiffness = 10_000f), label = "band")
    val onSet by rememberUpdatedState(set)
    val height = 160.dp

    Column(modifier, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text("%+.0f".format(shown / 10.0), style = t.mono(10f * K), color = if (shown == 0) t.sub else if (t.brutal) Theme.Ink else t.accent)
        Box(
            Modifier.fillMaxWidth().height(height).pointerInput(Unit) {
                fun valueAt(y: Float): Int {
                    val f = 1f - (y / size.height).coerceIn(0f, 1f)
                    return Math.round((-60 + f * 120) / 5f) * 5
                }
                awaitEachGesture {
                    val down = awaitFirstDown()
                    down.consume()
                    drag = valueAt(down.position.y)
                    while (true) {
                        val ev = awaitPointerEvent()
                        val c = ev.changes.firstOrNull() ?: break
                        if (!c.pressed) break
                        drag = valueAt(c.position.y)
                        c.consume()
                    }
                    drag?.let { onSet(it) }
                    drag = null
                }
            },
        ) {
            Canvas(Modifier.matchParentSize()) {
                val w = this.size.width; val h = this.size.height
                val cx = w / 2
                val frac = (animated.coerceIn(-60f, 60f) + 60f) / 120f
                val y = h * (1 - frac)
                val trackW = (if (t.brutal) 8.dp else 4.dp).toPx()
                if (t.brutal) {
                    drawRect(Color.White, Offset(cx - trackW / 2, 0f), Size(trackW, h))
                    drawRect(Theme.Ink, Offset(cx - trackW / 2, 0f), Size(trackW, h), style = Stroke(2.dp.toPx()))
                    drawRect(Theme.Ink, Offset(cx - 7.dp.toPx(), h / 2 - 1.dp.toPx()), Size(14.dp.toPx(), 2.dp.toPx()))
                    drawRect(Theme.BlueB, Offset(cx - 3.dp.toPx(), minOf(y, h / 2)), Size(6.dp.toPx(), kotlin.math.abs(y - h / 2)))
                    val k = 18.dp.toPx()
                    drawRect(Theme.Ink, Offset(cx - k / 2 + 2.dp.toPx(), y - k / 2 + 2.dp.toPx()), Size(k, k))
                    drawRect(Theme.Yellow, Offset(cx - k / 2, y - k / 2), Size(k, k))
                    drawRect(Theme.Ink, Offset(cx - k / 2, y - k / 2), Size(k, k), style = Stroke(2.dp.toPx()))
                } else {
                    drawRoundRect(t.track, Offset(cx - trackW / 2, 0f), Size(trackW, h), androidx.compose.ui.geometry.CornerRadius(trackW))
                    drawRect(t.ink.copy(alpha = 0.15f), Offset(cx - 6.dp.toPx(), h / 2), Size(12.dp.toPx(), 1.dp.toPx()))
                    drawRoundRect(t.accent, Offset(cx - trackW / 2, minOf(y, h / 2)), Size(trackW, kotlin.math.abs(y - h / 2)), androidx.compose.ui.geometry.CornerRadius(trackW))
                    val r = 9.dp.toPx()
                    drawCircle(Color.Black.copy(alpha = 0.2f), r, Offset(cx, y + 1.dp.toPx()))
                    drawCircle(Color.White, r, Offset(cx, y))
                    drawCircle(t.accent, r - 1.dp.toPx(), Offset(cx, y), style = Stroke(2.dp.toPx()))
                }
            }
        }
        Text(label, style = if (t.brutal) t.mono(9f * K, 500) else t.display(9.5f * K, 400), color = t.sub, maxLines = 1)
    }
}

// MARK: - Controls tab

@Composable
fun ControlsTab(s: DeviceState, vm: Earbuds?) {
    val t = LocalTheme.current
    Card("Touch controls") {
        Row {
            Spacer(Modifier.weight(0.9f))
            Box(Modifier.weight(1f)) { SectionLabel("Left") }
            Spacer(Modifier.width(8.dp))
            Box(Modifier.weight(1f)) { SectionLabel("Right") }
        }
        Gesture.entries.forEach { g ->
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(g.title, style = t.display(12.5f * K, 500), color = t.ink, modifier = Modifier.weight(0.9f))
                for (side in Side.entries) {
                    if (side == Side.Right) Spacer(Modifier.width(8.dp))
                    val current = s.action(g, side)
                    Picker(
                        g.actions.firstOrNull { it.id == current }?.title ?: "Nothing",
                        g.actions, { it.title }, { it.id == current }, dim = current == 0xF, modifier = Modifier.weight(1f),
                    ) { vm?.setAction(g, side, it) }
                }
            }
        }
        Row {
            Spacer(Modifier.weight(1f))
            ThemedButton({ vm?.resetButtons() }, small = true) { ButtonText("Reset to defaults", small = true) }
        }
    }
}

// MARK: - Settings tab

@Composable
fun SettingsTab(s: DeviceState, vm: Earbuds?, prefs: UiPrefs) {
    val t = LocalTheme.current
    Card("Appearance") {
        Segmented(ThemeID.entries, prefs.theme, { it.title }) { prefs.setTheme(it) }
        Rule()
        ToggleRow("Banner when earbuds connect", "Slides in with battery levels", prefs.popup) { prefs.setPopup(it) }
    }
    Card("Connection") {
        ToggleRow("Dual connection", "Stay connected to two devices at once", s.dualConnections) { vm?.setDualConnections(it) }
        Rule()
        ToggleRow("LDAC", "Hi-res audio on devices that support it", s.ldac) { vm?.setLdac(it) }
    }
    Card("Sounds") {
        ToggleRow("Touch tone", on = s.touchTone) { vm?.setTouchTone(it) }
        Rule()
        ToggleRow("Low battery prompt", on = s.lowBatteryPrompt) { vm?.setLowBatteryPrompt(it) }
    }
    Card("Power & safety") {
        ToggleRow("Auto power off", on = s.autoPowerOffEnabled) { vm?.setAutoPowerOff(it, s.autoPowerOffIndex) }
        AnimatedVisibility(s.autoPowerOffEnabled, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            Segmented((0..3).toList(), s.autoPowerOffIndex, { DeviceState.autoPowerOffChoices[it] }) { vm?.setAutoPowerOff(true, it) }
        }
        Rule()
        ToggleRow("Limit high volume", on = s.limitVolume) { vm?.setLimitVolume(it, s.limitVolumeDb) }
        AnimatedVisibility(s.limitVolume, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Max level", style = t.display(12f * K, 400), color = t.sub)
                Spacer(Modifier.weight(1f))
                ThemedButton({ vm?.setLimitVolume(true, s.limitVolumeDb - 5) }, small = true) {
                    Icon(Icons.Filled.Remove, "Lower", tint = if (t.brutal) Theme.Ink else t.accent, modifier = Modifier.size(14.dp))
                }
                Text("${s.limitVolumeDb} dB", style = t.mono(12f * K), color = t.ink, modifier = Modifier.padding(horizontal = 12.dp))
                ThemedButton({ vm?.setLimitVolume(true, s.limitVolumeDb + 5) }, small = true) {
                    Icon(Icons.Filled.Add, "Raise", tint = if (t.brutal) Theme.Ink else t.accent, modifier = Modifier.size(14.dp))
                }
            }
        }
    }
    if (s.serial.isNotBlank()) {
        Text("Serial ${s.serial}", style = if (t.brutal) t.mono(10f * K, 500) else t.display(10.5f * K, 400), color = t.faint,
            modifier = Modifier.padding(horizontal = 4.dp))
    }
}
