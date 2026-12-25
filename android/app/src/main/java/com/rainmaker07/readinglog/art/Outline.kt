package com.rainmaker07.readinglog.art

import androidx.compose.ui.graphics.Path
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/**
 * A shape made of moves, lines and curves. It holds plain numbers, so it can be
 * tested without a phone, and turns into something drawable only when needed.
 */
class Outline private constructor(private val commands: String, private val points: FloatArray) {
    val path: Path by lazy {
        Path().also { path ->
            var i = 0
            fun next() = points[i++]
            for (command in commands) when (command) {
                'M' -> path.moveTo(next(), next())
                'L' -> path.lineTo(next(), next())
                'Q' -> path.quadraticTo(next(), next(), next(), next())
                'C' -> path.cubicTo(next(), next(), next(), next(), next(), next())
                'Z' -> path.close()
            }
        }
    }

    operator fun plus(other: Outline) = Outline(commands + other.commands, points + other.points)

    fun map(move: (Float, Float) -> Pair<Float, Float>): Outline {
        val moved = FloatArray(points.size)
        for (i in points.indices step 2) {
            val (x, y) = move(points[i], points[i + 1])
            moved[i] = x
            moved[i + 1] = y
        }
        return Outline(commands, moved)
    }

    val isEmpty: Boolean get() = points.isEmpty()

    /** Left, top, right and bottom of every point, including the ones that only steer a curve. */
    val bounds: List<Float>
        get() {
            val xs = points.filterIndexed { i, _ -> i % 2 == 0 }
            val ys = points.filterIndexed { i, _ -> i % 2 == 1 }
            return listOf(xs.min(), ys.min(), xs.max(), ys.max())
        }

    private class Builder {
        val commands = StringBuilder()
        val points = ArrayList<Float>()

        fun add(command: Char, vararg numbers: Float) {
            commands.append(command)
            numbers.forEach(points::add)
        }

        fun ellipse(x: Float, y: Float, rx: Float, ry: Float, degrees: Float) {
            val angle = degrees * PI / 180
            val c = cos(angle).toFloat()
            val s = sin(angle).toFloat()
            // How far the steering points sit from the corners to make a circle.
            val k = 0.5522848f
            fun at(vararg unit: Float): FloatArray {
                val out = FloatArray(unit.size)
                for (i in unit.indices step 2) {
                    val px = unit[i] * rx
                    val py = unit[i + 1] * ry
                    out[i] = x + px * c - py * s
                    out[i + 1] = y + px * s + py * c
                }
                return out
            }
            add('M', *at(1f, 0f))
            add('C', *at(1f, k, k, 1f, 0f, 1f))
            add('C', *at(-k, 1f, -1f, k, -1f, 0f))
            add('C', *at(-1f, -k, -k, -1f, 0f, -1f))
            add('C', *at(k, -1f, 1f, -k, 1f, 0f))
            add('Z')
        }
    }

    companion object {
        private val token = Regex("[A-Z]|-?[0-9.]+")

        /**
         * Reads the small part of SVG path syntax the artwork uses (absolute M L H V C S Q Z),
         * plus E for an ellipse: centre x and y, radius x and y, then degrees.
         */
        fun parse(text: String): Outline {
            val tokens = token.findAll(text).map { it.value }.toList()
            val out = Builder()
            var i = 0
            var command = 'M'
            var x = 0f
            var y = 0f
            // Where the last curve was heading, for S.
            var steer: Pair<Float, Float>? = null
            fun number() = tokens[i++].toFloat()
            while (i < tokens.size) {
                if (tokens[i][0].isLetter()) command = tokens[i++][0]
                var nextSteer: Pair<Float, Float>? = null
                when (command) {
                    'M' -> { x = number(); y = number(); out.add('M', x, y); command = 'L' }
                    'L' -> { x = number(); y = number(); out.add('L', x, y) }
                    'H' -> { x = number(); out.add('L', x, y) }
                    'V' -> { y = number(); out.add('L', x, y) }
                    'Q' -> {
                        val cx = number()
                        val cy = number()
                        x = number(); y = number()
                        out.add('Q', cx, cy, x, y)
                    }
                    'C', 'S' -> {
                        val ax: Float
                        val ay: Float
                        if (command == 'C') {
                            ax = number(); ay = number()
                        } else {
                            ax = steer?.let { 2 * x - it.first } ?: x
                            ay = steer?.let { 2 * y - it.second } ?: y
                        }
                        val bx = number()
                        val by = number()
                        x = number(); y = number()
                        out.add('C', ax, ay, bx, by, x, y)
                        nextSteer = bx to by
                    }
                    'Z' -> out.add('Z')
                    'E' -> out.ellipse(number(), number(), number(), number(), number())
                    else -> error("Unknown path command $command")
                }
                steer = nextSteer
            }
            return Outline(out.commands.toString(), out.points.toFloatArray())
        }
    }
}
