package com.rainmaker07.readinglog.ui

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.model.Profile
import java.time.LocalDate
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.pow
import kotlin.math.sin
import kotlinx.coroutines.delay

/**
 * What plays for a cheer or a nudge, for the one who sends it and the one who gets it:
 * the receiver's animal jumps for joy, or a book flies over from the sender and bumps it.
 * [isIncoming] is for one sent to you, rather than by you.
 */
data class Moment(val isNudge: Boolean, val sender: Profile, val receiver: Profile, val isIncoming: Boolean = false)

@Composable
fun MomentDialog(moment: Moment, today: LocalDate, onDone: () -> Unit) {
    val progress = remember(moment) { Animatable(0f) }
    LaunchedEffect(moment) {
        progress.animateTo(1f, tween(1600, easing = LinearEasing))
        delay(800)
        onDone()
    }
    Dialog(onDismissRequest = onDone) {
        Surface(Modifier.clickable(onClickLabel = "Close", onClick = onDone), RoundedCornerShape(30.dp), SunGround, Ink) {
            Stage(moment, today, progress.value)
        }
    }
}

/** Everything at a moment [t], from 0 to 1. */
@Composable
private fun Stage(moment: Moment, today: LocalDate, t: Float) {
    val isNudge = moment.isNudge
    val shake = if (isNudge && t > 0.45f && t < 0.85f) sin((t - 0.45f) * 50) * 12 * (0.85f - t) / 0.4f else 0f
    val jumping = !isNudge && t > 0.1f && t < 0.8f
    val jump = if (jumping) abs(sin((t - 0.1f) * PI.toFloat() * 2 / 0.7f)) * 55 else 0f
    val tilt = if (isNudge) shake else if (jumping) sin(t * 14) * 5 else 0f
    val name = if (moment.isIncoming) moment.sender.name else moment.receiver.name
    val words = when {
        moment.isIncoming && isNudge -> "$name nudged you 📚"
        moment.isIncoming -> "$name cheered you! 👏"
        isNudge -> "$name has been nudged 📚"
        else -> "Hooray, $name! 👏"
    }
    Box(Modifier.size(300.dp, 330.dp)) {
        At(85f, 150f) { Portrait(moment.sender, today, 130.dp) }
        At(215f + shake, 150f - jump) { Box(Modifier.rotate(tilt)) { Portrait(moment.receiver, today, 130.dp) } }
        At(85f, 235f) { Name(if (moment.isIncoming) name else "You") }
        At(215f, 235f) { Name(if (moment.isIncoming) "You" else name) }
        if (isNudge) FlyingBook(t) else Hearts(t)
        val from = if (isNudge) 0.5f else 0.35f
        if (t > from) At(150f, 285f, width = 280f) {
            Surface(Modifier.scale(pop((t - from) * 5)).semantics { liveRegion = LiveRegionMode.Polite }, CircleShape, Ink) {
                Text(
                    words, Modifier.padding(horizontal = 18.dp, vertical = 11.dp), Color.White,
                    fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}

@Composable
private fun Name(text: String) = Text(text, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)

/** Centres something on a point of the stage. */
@Composable
private fun At(x: Float, y: Float, width: Float = 130f, content: @Composable () -> Unit) {
    Box(Modifier.offset((x - width / 2).dp, (y - 70).dp).size(width.dp, 140.dp), Alignment.Center) { content() }
}

@Composable
private fun Hearts(t: Float) {
    for (i in 0 until 8) {
        val p = (t - 0.2f - i * 0.05f) * 1.6f
        if (p <= 0 || p >= 1) continue
        val angle = i / 8f * PI.toFloat() * 2
        At(215 + cos(angle) * 95 * ease(p), 135 + sin(angle) * 105 * ease(p)) {
            Text(if (i % 2 == 0) "✨" else "❤️", Modifier.scale(1 - p * 0.6f), fontSize = 22.sp)
        }
    }
}

@Composable
private fun FlyingBook(t: Float) {
    if (t <= 0.45f) {
        val p = t / 0.45f
        At(85 + 130 * p, 150 - 120 * sin(p * PI.toFloat()) - 20 * p) { Text("📕", Modifier.rotate(p * 720), fontSize = 46.sp) }
        return
    }
    At(215f, 80 - ease((t - 0.45f) * 3) * 25) { Text("📕", Modifier.rotate(-15f), fontSize = 40.sp) }
    val q = (t - 0.45f) * 3
    if (q >= 1) return
    for (i in 0 until 6) {
        val angle = i / 6f * PI.toFloat() * 2
        At(215 + cos(angle) * 70 * q, 110 + sin(angle) * 60 * q) { Text("✨", fontSize = 18.sp) }
    }
}

private fun ease(t: Float) = 1 - (1 - t.coerceIn(0f, 1f)).pow(3)

/** Grows a little past full size, then settles. */
private fun pop(value: Float): Float {
    val t = value.coerceIn(0f, 1f)
    return if (t < 0.7f) t / 0.7f * 1.15f else 1.15f - (t - 0.7f) / 0.3f * 0.15f
}
