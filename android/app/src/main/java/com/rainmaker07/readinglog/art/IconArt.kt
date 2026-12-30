package com.rainmaker07.readinglog.art

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.ColorMatrix

/** One shape of an icon. A fill of -1 is the icon's own tint, and a liquid shape fills from the bottom up. */
class IconLayer(d: String, val fill: Int?, val stroke: Int?, val width: Float, val liquid: Boolean = false) {
    private val outline = Outline.parse(d)
    val path: Path get() = outline.path
}

/** An outlined drawing in the app's style, as used for challenges, badges and genres. */
@Composable
fun IconArt(layers: List<IconLayer>, modifier: Modifier = Modifier, fraction: Double = 1.0, tint: Color = Sun) {
    Canvas(modifier.aspectRatio(1f)) { icon(layers, fraction, tint) }
}

/** A ribbon medal with a picture in it, grey until it is earned. */
@Composable
fun Medal(picture: List<IconLayer>, color: Color, isEarned: Boolean, modifier: Modifier = Modifier) {
    Canvas(modifier.aspectRatio(1f)) {
        icon(if (isEarned) IconData.medal else IconData.lockedMedal, 1.0, color)
        if (isEarned) {
            icon(picture, 1.0, Sun)
            icon(IconData.sparkle, 1.0, Sun)
        } else {
            val grey = Paint().apply {
                alpha = 0.55f
                colorFilter = ColorFilter.colorMatrix(ColorMatrix().apply { setToSaturation(0f) })
            }
            drawIntoCanvas { canvas ->
                canvas.saveLayer(Rect(Offset.Zero, size), grey)
                icon(picture, 1.0, Sun)
                canvas.restore()
            }
        }
    }
}

private fun DrawScope.icon(layers: List<IconLayer>, fraction: Double, tint: Color) {
    val k = size.minDimension / 96
    fun colour(value: Int) = if (value < 0) tint else rgb(value)
    scale(k, k, Offset.Zero) {
        for (layer in layers) {
            if (layer.liquid) {
                clipPath(layer.path) { drawPath(surface(layer.path.getBounds(), fraction), tint) }
                continue
            }
            layer.fill?.let { drawPath(layer.path, colour(it)) }
            layer.stroke?.let { drawPath(layer.path, colour(it), style = Stroke(layer.width, cap = StrokeCap.Round, join = StrokeJoin.Round)) }
        }
    }
}

private fun surface(box: Rect, fraction: Double) = Path().apply {
    if (fraction <= 0) return@apply
    val y = box.bottom - box.height * fraction.coerceAtMost(1.0).toFloat()
    moveTo(0f, y)
    for (i in 0 until 4) {
        val x = i * 24f
        quadraticTo(x + 12, y + if (i % 2 == 0) -4 else 4, x + 24, y)
    }
    lineTo(96f, 96f)
    lineTo(0f, 96f)
    close()
}
