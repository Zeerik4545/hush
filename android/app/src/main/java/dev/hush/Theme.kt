@file:OptIn(ExperimentalTextApi::class)

package dev.hush

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

enum class ThemeID(val title: String) { Clean("Clean"), Brutal("Neo Brutal") }

private fun variable(res: Int, w: Int) =
    Font(res, FontWeight(w), variationSettings = FontVariation.Settings(FontVariation.weight(w)))

val SpaceGrotesk = FontFamily(variable(R.font.space_grotesk, 400), variable(R.font.space_grotesk, 500), variable(R.font.space_grotesk, 700))
val JetBrainsMono = FontFamily(variable(R.font.jetbrains_mono, 400), variable(R.font.jetbrains_mono, 500), variable(R.font.jetbrains_mono, 700), variable(R.font.jetbrains_mono, 800))

/** Same tokens as Theme.swift: clean cards, or Atlas-style neo-brutalism. */
data class Theme(val id: ThemeID, val dark: Boolean) {
    val brutal get() = id == ThemeID.Brutal

    companion object {
        val Paper = Color(0xFFF3EDE2)
        val Ink = Color(0xFF111111)
        val Yellow = Color(0xFFFFD23F)
        val Pink = Color(0xFFFF5C8A)
        val BlueB = Color(0xFF5B8CFF)
        val Violet = Color(0xFFB99CFF)
        val GreenB = Color(0xFF5EE6A0)
        val OrangeB = Color(0xFFFF9A62)
        val RedB = Color(0xFFFF4D4D)
        val CleanAccent = Color(0xFF2A8CFF)
    }

    private val fg get() = if (dark) Color.White else Color(0xFF16161A)
    val bg get() = if (brutal) Paper else if (dark) Color(0xFF141416) else Color(0xFFF4F4F6)
    val ink get() = if (brutal) Ink else fg
    val sub get() = if (brutal) Ink.copy(alpha = 0.62f) else fg.copy(alpha = 0.6f)
    val faint get() = if (brutal) Ink.copy(alpha = 0.45f) else fg.copy(alpha = 0.38f)
    val accent get() = if (brutal) BlueB else CleanAccent
    val selFill get() = if (brutal) Yellow else CleanAccent
    val selText get() = if (brutal) Ink else Color.White
    val track get() = if (brutal) Ink.copy(alpha = 0.08f) else fg.copy(alpha = 0.1f)
    val cardFill get() = if (brutal) Color.White else fg.copy(alpha = 0.055f)
    val cardLine get() = fg.copy(alpha = 0.07f)
    val good get() = if (brutal) GreenB else Color(0xFF34C759)
    val warn get() = if (brutal) OrangeB else Color(0xFFFF9F0A)
    val bad get() = if (brutal) RedB else Color(0xFFFF453A)

    fun display(size: Float, weight: Int = 600): TextStyle =
        if (brutal) TextStyle(fontFamily = SpaceGrotesk, fontWeight = FontWeight(if (weight >= 600) 700 else weight), fontSize = (size + 0.5f).sp)
        else TextStyle(fontWeight = FontWeight(weight), fontSize = size.sp)

    fun mono(size: Float, weight: Int = 600): TextStyle =
        if (brutal) TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight(if (weight >= 600) 700 else weight), fontSize = size.sp)
        else TextStyle(fontWeight = FontWeight(weight), fontSize = size.sp, fontFeatureSettings = "tnum")
}

val LocalTheme = compositionLocalOf { Theme(ThemeID.Clean, true) }

// Android text is a touch smaller than macOS points at the same number; scale up for phones.
const val K = 1.18f

@Composable
fun SectionLabel(text: String) {
    val t = LocalTheme.current
    Text(
        text.uppercase(),
        style = if (t.brutal) TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight(800), fontSize = (10.5f * K).sp, letterSpacing = 1.sp)
        else TextStyle(fontWeight = FontWeight.SemiBold, fontSize = (10.5f * K).sp, letterSpacing = 0.6.sp),
        color = if (t.brutal) Theme.Ink else t.sub,
    )
}

/** Hard offset shadow behind a box, drawn before the fill. */
fun Modifier.hardShadow(offset: Dp, color: Color = Theme.Ink) = drawBehind {
    val o = offset.toPx()
    drawRect(color, topLeft = Offset(o, o), size = size)
}

/** A card: soft rounded panel (clean) or white box with ink border and hard shadow (brutal). */
@Composable
fun Modifier.surface(fill: Color? = null, radius: Dp = 16.dp, shadow: Dp = 5.dp, border: Dp = 2.5.dp): Modifier {
    val t = LocalTheme.current
    return if (t.brutal) {
        this.hardShadow(shadow).background(fill ?: Color.White).border(border, Theme.Ink)
    } else {
        val shape = RoundedCornerShape(radius)
        this.clip(shape).background(fill ?: t.cardFill).border(1.dp, t.cardLine, shape)
    }
}

@Composable
fun ThemedButton(
    onClick: () -> Unit,
    prominent: Boolean = false,
    small: Boolean = false,
    content: @Composable () -> Unit,
) {
    val t = LocalTheme.current
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    if (t.brutal) {
        val s = if (small) 2.5.dp else 3.5.dp
        val px = with(LocalDensity.current) { s.toPx() }
        Box(
            Modifier
                .graphicsLayer { translationX = if (pressed) px else 0f; translationY = if (pressed) px else 0f }
                .hardShadow(if (pressed) 0.dp else s)
                .background(if (prominent) Theme.Yellow else Color.White)
                .border(2.dp, Theme.Ink)
                .clickable(source, null, onClick = onClick)
                .padding(horizontal = if (small) 10.dp else 16.dp, vertical = if (small) 5.dp else 9.dp),
            contentAlignment = Alignment.Center,
        ) { content() }
    } else {
        val scale by animateFloatAsState(if (pressed) 0.96f else 1f, label = "press")
        Box(
            Modifier
                .graphicsLayer { scaleX = scale; scaleY = scale }
                .clip(RoundedCornerShape(50))
                .background(if (prominent) t.accent else t.accent.copy(alpha = 0.14f))
                .clickable(source, null, onClick = onClick)
                .padding(horizontal = if (small) 11.dp else 16.dp, vertical = if (small) 5.dp else 9.dp),
            contentAlignment = Alignment.Center,
        ) { content() }
    }
}

@Composable
fun ButtonText(text: String, small: Boolean = false, prominent: Boolean = false) {
    val t = LocalTheme.current
    Text(
        text, style = t.display((if (small) 11.5f else 13f) * K, 600),
        color = if (t.brutal) Theme.Ink else if (prominent) Color.White else t.accent,
    )
}

/** Toggle: Material switch (clean) or a chunky square switch (brutal). */
@Composable
fun ThemedToggle(on: Boolean, set: (Boolean) -> Unit) {
    val t = LocalTheme.current
    if (t.brutal) {
        val x by animateFloatAsState(if (on) 1f else 0f, spring(dampingRatio = 0.7f, stiffness = 600f), label = "knob")
        Box(
            Modifier
                .size(48.dp, 26.dp)
                .hardShadow(2.dp)
                .background(if (on) Theme.GreenB else Color.White)
                .border(2.dp, Theme.Ink)
                .clickable { set(!on) },
        ) {
            Box(
                Modifier
                    .padding(4.dp)
                    .graphicsLayer { translationX = x * 22.dp.toPx() }
                    .size(18.dp)
                    .background(Theme.Ink.copy(alpha = if (on) 1f else 0.85f)),
            )
        }
    } else {
        Switch(
            checked = on, onCheckedChange = set,
            colors = SwitchDefaults.colors(checkedTrackColor = t.accent, checkedThumbColor = Color.White),
        )
    }
}

/** Tilted sticker, as in Atlas. */
@Composable
fun Sticker(text: String, fill: Color = Theme.Yellow, angle: Float = -4f, size: Float = 11f) {
    Box(
        Modifier
            .rotate(angle)
            .hardShadow(2.dp)
            .background(fill)
            .border(2.dp, Theme.Ink)
            .padding(horizontal = 7.dp, vertical = 2.dp),
    ) {
        Text(text, style = TextStyle(fontFamily = SpaceGrotesk, fontWeight = FontWeight.Bold, fontSize = (size * K).sp), color = Theme.Ink)
    }
}
