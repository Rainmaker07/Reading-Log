package com.rainmaker07.readinglog.art

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.FillLayer
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/** A colour written as 0xRRGGBB. */
fun rgb(value: Int) = Color(0xFF000000L or value.toLong())

val Ink = rgb(0x1D1D1F)
val Sun = rgb(0xFFC94A)
val Wood = rgb(0xA8651C)
val CoverColor.color: Color get() = rgb(rgb)
/** Text that stays readable on top of the colour. */
val CoverColor.onColor: Color get() = if (hasDarkText) Ink else Color.White

enum class Detail { FULL, GLASSES, NONE }

private object Face {
    val bridge = Outline.parse("M140 95Q150 87 160 95").path
    val pages = Outline.parse("M150 226L84 206L78 212L78 274L150 294L222 274L222 212L216 206Z").path
    val leftCover = Outline.parse("M150 234L76 214L76 278L150 298Z").path
    val rightCover = Outline.parse("M150 234L224 214L224 278L150 298Z").path
}

/** Shapes that take some working out, so each is prepared once. */
private object Shapes {
    private val silhouettes = ConcurrentHashMap<Picture, Path>()
    private val under = ConcurrentHashMap<Picture, List<Pair<Mark, Path>>>()

    fun silhouette(picture: Picture): Path = silhouettes.getOrPut(picture) {
        val parts = Artwork.of(picture)?.parts.orEmpty().map { it.path }
        val all = if (picture.kind == Kind.CREATURE) listOf(BODY.path, HEAD.path) + parts else parts
        all.reduce { a, b -> Path.combine(PathOperation.Union, a, b) }
    }

    fun under(picture: Picture): List<Pair<Mark, Path>> = under.getOrPut(picture) {
        val art = Artwork.of(picture) ?: return@getOrPut emptyList()
        val core by lazy {
            if (picture.kind == Kind.CREATURE) Path.combine(PathOperation.Union, HEAD.path, BODY.path) else art.parts[0].path
        }
        art.under.map { mark ->
            mark to if (mark.isBehind) Path.combine(PathOperation.Difference, mark.outline.path, core) else mark.outline.path
        }
    }
}

/**
 * A picture filled up to the top of its highest layer. It keeps its shape, sits at the
 * bottom of the space it is given, and scenes cover that space.
 *
 * @param base the colour of the part that is still empty
 * @param isWavy moves the surface like water
 * @param isAnimated rises smoothly when the layers change
 */
@Composable
fun PictureView(
    picture: Picture,
    layers: List<FillLayer>,
    modifier: Modifier = Modifier,
    detail: Detail = Detail.FULL,
    book: CoverColor? = null,
    base: Color? = null,
    isWavy: Boolean = false,
    isAnimated: Boolean = false,
) {
    val tops: List<State<Float>>? = if (isAnimated) animatedTops(layers) else null
    val phase = if (isWavy) wavePhase() else null
    val wave = remember { Path() }
    val full = ((layers.maxOfOrNull { it.top } ?: 0.0) * 100).roundToInt()
    val description = "${picture.title}, $full percent full"
    // Values that move are read while drawing, so a wave never lays the screen out again.
    fun top(i: Int): Float = tops?.getOrNull(i)?.value ?: layers[i].top.toFloat()

    Canvas(modifier.semantics { contentDescription = description }) {
        when (picture.kind) {
            Kind.SCENE -> drawScene(picture, layers.indices.maxOfOrNull(::top) ?: 0f, detail == Detail.NONE, base, wave)
            Kind.STACK -> inBox(picture.box) { drawStack(layers, ::top, detail == Detail.NONE, base) }
            else -> inBox(picture.box) {
                val silhouette = Shapes.silhouette(picture)
                drawPath(silhouette, base ?: rgb(picture.base))
                clipPath(silhouette) {
                    val box = picture.box
                    for (i in layers.indices.reversed()) {
                        wave.setToWave(top(i), phase?.value ?: 0f, box.left.toFloat(), box.top.toFloat(), box.width.toFloat(), box.height.toFloat())
                        drawPath(wave, layers[i].color.color)
                    }
                    if (detail != Detail.NONE) Shapes.under(picture).forEach { (mark, path) -> drawMark(mark, path) }
                }
                if (detail != Detail.NONE && picture.kind == Kind.CREATURE) {
                    drawFace(picture, detail, book, base ?: rgb(picture.base))
                }
            }
        }
    }
}

@Composable
private fun animatedTops(layers: List<FillLayer>): List<State<Float>> {
    // The first time it shows, a picture is simply as full as it is.
    val hasShown = remember { booleanArrayOf(false) }
    val tops = layers.mapIndexed { i, layer ->
        key(layer.id) {
            val target = layer.top.toFloat()
            val top = remember {
                Animatable(if (hasShown[0]) layers.getOrNull(i - 1)?.top?.toFloat() ?: 0f else target)
            }
            LaunchedEffect(target) { top.animateTo(target, spring(dampingRatio = 0.65f, stiffness = 120f)) }
            top.asState()
        }
    }
    SideEffect { hasShown[0] = true }
    return tops
}

/** Stands still when the phone's animations are turned off. */
@Composable
private fun wavePhase(): State<Float> =
    rememberInfiniteTransition(label = "wave").animateFloat(
        initialValue = 0f,
        targetValue = (2 * PI).toFloat(),
        animationSpec = infiniteRepeatable(tween(3142, easing = LinearEasing)),
        label = "phase",
    )

/** Draws in the picture's own coordinates. */
private fun DrawScope.inBox(box: Box, draw: DrawScope.() -> Unit) {
    val scale = min(size.width / box.width, size.height / box.height)
    withTransform({
        translate((size.width - box.width * scale) / 2, size.height - box.height * scale)
        scale(scale, scale, Offset.Zero)
        translate(-box.left.toFloat(), -box.top.toFloat())
    }, draw)
}

private fun Path.setToWave(level: Float, phase: Float, left: Float, top: Float, width: Float, height: Float) {
    rewind()
    if (level <= 0.001f) return
    val bottom = top + height
    val y = bottom - height * (0.03f + 0.985f * level)
    moveTo(left, bottom)
    for (step in 0..40) {
        val t = step / 40f
        lineTo(left + width * t, y + height * 0.014f * sin(t * PI.toFloat() * 4 + phase))
    }
    lineTo(left + width, bottom)
    close()
}

private fun DrawScope.drawMark(mark: Mark, path: Path) {
    val color = rgb(mark.color).copy(alpha = mark.opacity)
    if (mark.line == null) drawPath(path, color)
    else drawPath(path, color, style = Stroke(mark.line, cap = StrokeCap.Round, join = StrokeJoin.Round))
}

private fun DrawScope.drawFace(picture: Picture, detail: Detail, book: CoverColor?, base: Color) {
    val frame = Stroke(if (detail == Detail.FULL) 5f else 8f)
    for (x in floatArrayOf(115f, 185f)) {
        drawCircle(Color.White, 25f, Offset(x, 98f))
        drawCircle(Ink, 25f, Offset(x, 98f), style = frame)
    }
    if (detail != Detail.FULL) return
    drawPath(Face.bridge, Ink, style = Stroke(5f, cap = StrokeCap.Round))
    for (x in floatArrayOf(119f, 181f)) {
        drawCircle(Ink, 9f, Offset(x, 106f))
        drawCircle(Color.White, 3f, Offset(x + 3, 102f))
    }
    Artwork.of(picture)?.over?.forEach { drawMark(it, it.outline.path) }
    if (book == null) return
    drawPath(Face.pages, Color.White)
    for ((side, shade) in listOf(Face.leftCover to 0.2f, Face.rightCover to 0.34f)) {
        drawPath(side, book.color)
        drawPath(side, Color.Black.copy(alpha = shade))
    }
    for (x in floatArrayOf(80f, 220f)) {
        drawOval(base, Offset(x - 15, 233f), Size(30f, 38f))
        drawOval(Ink.copy(alpha = 0.18f), Offset(x - 15, 233f), Size(30f, 38f), style = Stroke(2f))
    }
}

private const val SHEETS = 40

/** Pages piling up towards the goal line. */
private fun DrawScope.drawStack(layers: List<FillLayer>, top: (Int) -> Float, isSimple: Boolean, base: Color?) {
    for (i in 0 until SHEETS) {
        val position = (i + 0.5f) / SHEETS
        val layer = layers.indices.firstOrNull { top(it) >= position }
        val fill = layer?.let { layers[it].color.color }
        val corner = Offset(36f + (i * 23) % 12, 330f - (i + 1) * 7 - 28)
        val sheet = Size(216f + (i * 37) % 13, 7f)
        if (isSimple) {
            drawRect(fill ?: base ?: Color.Gray.copy(alpha = 0.2f), corner, sheet)
        } else if (fill != null) {
            drawRect(Color.White, corner, sheet)
            drawRect(fill, corner, Size(36f, 7f))
            drawRect(Color.Black.copy(alpha = 0.16f), corner + Offset(0f, 5.5f), Size(sheet.width, 1.5f))
        }
    }
    drawRoundRect(if (isSimple) Color.Gray.copy(alpha = 0.5f) else Ink, Offset(24f, 302f), Size(252f, 28f), CornerRadius(5f))
    if (!isSimple) {
        drawLine(
            Ink.copy(alpha = 0.6f), Offset(0f, 20f), Offset(300f, 20f), strokeWidth = 3f,
            pathEffect = PathEffect.dashPathEffect(floatArrayOf(10f, 7f)),
        )
    }
}

/** A landscape painted from the ground up. */
private fun DrawScope.drawScene(picture: Picture, level: Float, isSimple: Boolean, base: Color?, wave: Path) = clipRect {
    val box = picture.box
    val scale = max(size.width / box.width, size.height / box.height)
    fun cover(draw: DrawScope.() -> Unit) = withTransform({
        translate((size.width - box.width * scale) / 2, size.height - box.height * scale)
        scale(scale, scale, Offset.Zero)
    }, draw)

    val pieces = Scenes.of(picture)
    if (isSimple) {
        drawRect(base ?: Color.Gray.copy(alpha = 0.2f))
    } else {
        drawRect(Color.White)
        val dotted = Stroke(2.5f, cap = StrokeCap.Round, pathEffect = PathEffect.dashPathEffect(floatArrayOf(2f, 7f)))
        cover {
            for (piece in pieces) if (piece.isOutlined) {
                drawPath(piece.outline.path, Color.White)
                drawPath(piece.outline.path, rgb(0xA9A39A), style = dotted)
            }
        }
    }
    wave.setToWave(level, 0f, 0f, 0f, size.width, size.height)
    if (!wave.isEmpty) clipPath(wave) {
        cover { for (piece in pieces) drawPath(piece.outline.path, rgb(piece.color)) }
    }
}
