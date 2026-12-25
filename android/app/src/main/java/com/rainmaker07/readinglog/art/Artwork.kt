package com.rainmaker07.readinglog.art

import java.util.concurrent.ConcurrentHashMap

/** One painted or drawn detail on top of a picture's fill. */
class Mark(
    val outline: Outline,
    val color: Int = 0x1D1D1F,
    val opacity: Float = 1f,
    /** Line width, or null to fill the outline. */
    val line: Float? = null,
    /** Only shows where the main shape does not cover it, like a mane behind a head. */
    val isBehind: Boolean = false,
)

/**
 * The shapes and details of a creature or object: `parts` fill as you read, `under` is
 * painted over the fill, and `over` goes on top of the glasses.
 *
 * Copied from the iPhone app's Artwork.swift, so both apps show the same pictures.
 */
class Artwork(val parts: List<Outline>, val under: List<Mark>, val over: List<Mark>) {
    companion object {
        private val known = ConcurrentHashMap<Picture, Artwork>()

        /** Null for the paper stack and the scenes, which are drawn in their own way. */
        fun of(picture: Picture): Artwork? {
            if (picture.kind != Kind.CREATURE && picture.kind != Kind.OBJECT) return null
            return known.getOrPut(picture) { make(picture) }
        }
    }
}

val BODY = Outline.parse("M150 130C215 130 244 220 244 285Q244 330 205 330L95 330Q56 330 56 285C56 220 85 130 150 130Z")
val HEAD = Outline.parse("E150 98 84 68 0")

private const val NOSE = "M143 126Q150 122 157 126Q155 134 150 134Q145 134 143 126Z"
private const val SMILE = "M137 141Q144 148 150 139Q156 148 163 141"

private fun p(d: String) = Outline.parse(d)

/** The shape and its mirror image, for ears and wings. */
private fun both(d: String): Outline = p(d).let { it + it.map { x, y -> 300 - x to y } }
private fun fill(outline: Outline, color: Int, opacity: Number = 1.0) = Mark(outline, color, opacity.toFloat())
private fun shade(outline: Outline, opacity: Number = 0.16) = Mark(outline, opacity = opacity.toFloat())
private fun behind(outline: Outline, color: Int, opacity: Number) = Mark(outline, color, opacity.toFloat(), isBehind = true)
private fun line(outline: Outline, width: Number = 4, opacity: Number = 1.0) =
    Mark(outline, opacity = opacity.toFloat(), line = width.toFloat())
private fun art(parts: List<Outline>, under: List<Mark>, over: List<Mark>) = Artwork(parts, under, over)

private fun make(picture: Picture): Artwork = when (picture) {
    Picture.CAT -> art(
        parts = listOf(p("M72 84L78 16Q80 5 90 12L138 44Z"),
            p("M228 84L222 16Q220 5 210 12L162 44Z"),
            p("M222 330C302 336 314 250 280 214C269 203 250 212 257 227C274 262 262 292 222 294Z")),
        under = emptyList(),
        over = listOf(shade(p("M88 52L90 28L110 44ZM212 52L210 28L190 44Z"), 0.14), fill(p(NOSE), 0x1D1D1F), line(p(SMILE))))
    Picture.BEAR -> art(
        parts = listOf(p("E86 44 29 29 0"),
            p("E214 44 29 29 0")),
        under = emptyList(),
        over = listOf(fill(p(NOSE), 0x1D1D1F), line(p(SMILE))))
    Picture.OWL -> art(
        parts = listOf(p("M70 92C62 60 62 30 68 16C92 24 116 32 136 40Z"),
            p("M230 92C238 60 238 30 232 16C208 24 184 32 164 40Z"),
            p("M80 180C40 210 34 260 48 296L84 290Z"),
            p("M220 180C260 210 266 260 252 296L216 290Z")),
        under = emptyList(),
        over = listOf(fill(p("M139 122L161 122L150 142Z"), 0xFFB01F), line(p("M139 122L161 122L150 142Z"), 3)))
    Picture.RABBIT -> art(
        parts = listOf(p("E112 20 20 62 -8"),
            p("E188 20 20 62 8")),
        under = emptyList(),
        over = listOf(fill(p(NOSE), 0x1D1D1F), line(p(SMILE))))
    Picture.MOUSE -> art(
        parts = listOf(p("E74 48 42 42 0"),
            p("E226 48 42 42 0"),
            p("M225 330C290 334 304 300 296 262C294 250 284 252 285 264C288 300 268 316 225 314Z")),
        under = emptyList(),
        over = listOf(fill(p(NOSE), 0x1D1D1F), line(p(SMILE))))
    Picture.PENGUIN -> art(
        parts = listOf(p("M84 170C44 200 34 240 34 262Q42 274 64 262L92 236Z"),
            p("M216 170C256 200 266 240 266 262Q258 274 236 262L208 236Z")),
        under = emptyList(),
        over = listOf(fill(p("M139 122L161 122L150 142Z"), 0xFFB01F), line(p("M139 122L161 122L150 142Z"), 3)))
    Picture.FOX -> art(
        parts = listOf(p("M66 96L62 14Q64 2 76 10L140 42Z"),
            p("M234 96L238 14Q236 2 224 10L160 42Z"),
            p("M216 330C310 344 330 262 290 196C280 214 248 236 236 290Z")),
        under = emptyList(),
        over = listOf(shade(p("M88 52L90 28L110 44ZM212 52L210 28L190 44Z"), 0.14), fill(p(NOSE), 0x1D1D1F), line(p(SMILE))))
    Picture.FROG -> art(
        parts = listOf(p("E108 52 34 34 0"),
            p("E192 52 34 34 0"),
            p("E66 318 36 14 0"),
            p("E234 318 36 14 0")),
        under = emptyList(),
        over = listOf(line(p("M112 136Q150 160 188 136"), 5)))
    Picture.DOG -> art(
        parts = listOf(both("M92 44C54 28 24 56 28 108C30 148 56 162 72 138C84 118 84 88 100 62Z"),
                p("M226 326C284 326 310 282 302 236C298 220 278 222 278 238C282 268 262 290 226 290Z")),
        under = listOf(shade(both("M92 44C54 28 24 56 28 108C30 148 56 162 72 138C84 118 84 88 100 62Z"), 0.2),
                shade(p("E187 94 36 40 0"), 0.16)),
        over = listOf(fill(p("M142 146H158V156Q158 166 150 166Q142 166 142 156Z"), 0xF58FB0),
               fill(p("M138 125Q150 117 162 125Q159 137 150 137Q141 137 138 125Z"), 0x1D1D1F),
               line(p("M132 143Q142 151 150 141Q158 151 168 143"))))
    Picture.CAPYBARA -> art(
        parts = listOf(p("M74 74Q74 36 112 36H188Q226 36 226 74V130Q226 176 180 176H120Q74 176 74 130Z"),
                both("E88 40 17 15 -30"), p("E150 262 106 68 0"), p("E150 16 23 21 0")),
        under = listOf(shade(both("E88 41 9 8 -30"), 0.3), shade(p("E150 144 50 31 0"), 0.13),
                fill(p("E150 16 23 21 0"), 0xE88A12), fill(p("M150 0C156 -12 172 -10 176 -4C170 6 158 8 150 0Z"), 0x4F9D4A)),
        over = listOf(fill(both("E135 131 6 5 20"), 0x1D1D1F), line(p("M150 136V148M132 154Q142 160 150 149Q158 160 168 154"))))
    Picture.PANDA -> art(
        parts = listOf(both("E84 42 29 29 0"), both("E104 320 36 16 0")),
        under = listOf(shade(both("E84 42 29 29 0"), 0.86), shade(both("E110 103 34 40 28"), 0.86),
                shade(both("M62 208C76 176 104 166 120 170C104 196 92 220 92 268L50 290Z"), 0.86),
                shade(both("E104 322 38 18 0"), 0.86)),
        over = listOf(fill(p(NOSE), 0x1D1D1F), line(p(SMILE))))
    Picture.KOALA -> art(
        parts = listOf(both("E60 68 48 46 0"), both("E24 78 18 18 0"), both("E40 104 18 16 0")),
        under = listOf(fill(both("E60 72 27 26 0"), 0xF58FB0, 0.6)),
        over = listOf(fill(p("E150 128 16 22 0"), 0x1D1D1F), fill(p("E145 118 4 6 20"), 0xFFFFFF, 0.5), line(p("M136 155Q150 163 164 155"))))
    Picture.ELEPHANT -> art(
        parts = listOf(both("M100 44C44 12 2 46 4 104C6 160 58 182 96 150Z")),
        under = listOf(fill(both("M78 62C46 44 20 66 22 106C24 142 54 154 78 136C66 112 66 88 78 62Z"), 0xF58FB0, 0.55)),
        over = listOf(shade(p("M134 116C132 150 126 174 142 190C160 206 190 198 192 178C192 166 176 164 174 176C170 184 162 178 162 166C162 148 166 132 166 116Z"), 0.13),
               line(p("M134 116C132 150 126 174 142 190C160 206 190 198 192 178C192 166 176 164 174 176C170 184 162 178 162 166C162 148 166 132 166 116")),
               line(p("M136 142Q147 147 160 142M136 158Q147 163 159 158"), 3, 0.5)))
    Picture.GIRAFFE -> art(
        parts = listOf(both("M112 46L106 4H124L132 40Z"), both("E115 0 14 13 0"),
                both("M80 78C54 40 24 44 14 56C22 84 52 98 78 94Z")),
        under = listOf(shade(both("E115 0 14 13 0"), 0.6), shade(both("M66 80C50 58 34 56 26 62C34 78 50 86 66 86Z"), 0.2),
                shade(p("M134 40L150 32L166 40L160 60H140ZM76 70L92 56L98 70L84 82ZM224 70L208 56L202 70L216 82Z"), 0.24),
                shade(p("M92 176L118 170L122 192L100 198ZM182 172L208 176L202 200L180 194ZM140 172L162 172L164 194L148 200L136 190ZM62 292L84 300L82 326L60 318ZM112 306L140 304L144 330H110ZM170 306L196 302L202 330H168ZM218 298L238 290L242 312L224 324Z"), 0.24),
                fill(p("E150 142 46 26 0"), 0xFFFFFF, 0.4)),
        over = listOf(fill(both("E136 134 5 4 0"), 0x1D1D1F), line(p("M130 148Q150 162 170 148"))))
    Picture.LION -> art(
        parts = listOf(p("E150 4 30 30 0"), both("E102 14 32 32 0"), both("E62 46 32 32 0"), both("E44 92 32 32 0"), both("E58 138 32 32 0"), both("E92 168 30 30 0"),
                p("M224 326C278 328 304 298 290 256L276 262C284 284 264 296 226 296Z"), p("E282 246 19 25 -20")),
        under = listOf(behind(p("E150 4 30 30 0E102 14 32 32 0E198 14 32 32 0E62 46 32 32 0E238 46 32 32 0E44 92 32 32 0E256 92 32 32 0E58 138 32 32 0E242 138 32 32 0E92 168 30 30 0E208 168 30 30 0"), 0xA8400C, 0.42),
                fill(p("E282 246 19 25 -20"), 0xA8400C, 0.42), fill(p("E150 140 34 22 0"), 0xFFFFFF, 0.4)),
        over = listOf(fill(p("M138 125Q150 119 162 125Q159 136 150 136Q141 136 138 125Z"), 0x1D1D1F), line(p(SMILE)),
               line(both("M112 138L92 134M112 145L94 148"), 3, 0.5)))
    Picture.HEDGEHOG -> art(
        parts = listOf(p("M150 -4L166 20L190 2L198 30L226 18L226 48L256 44L248 72L280 78L264 102L294 118L272 136L300 160L274 172L298 202L270 208L290 240L262 242L276 274L248 272L254 304L228 296L150 320L72 296L46 304L52 272L24 274L38 242L10 240L30 208L2 202L26 172L0 160L28 136L6 118L36 102L20 78L52 72L44 44L74 48L74 18L102 30L110 2L134 20Z"), both("E86 56 17 17 0")),
        under = listOf(behind(p("M150 -4L166 20L190 2L198 30L226 18L226 48L256 44L248 72L280 78L264 102L294 118L272 136L300 160L274 172L298 202L270 208L290 240L262 242L276 274L248 272L254 304L228 296L150 320L72 296L46 304L52 272L24 274L38 242L10 240L30 208L2 202L26 172L0 160L28 136L6 118L36 102L20 78L52 72L44 44L74 48L74 18L102 30L110 2L134 20Z"), 0x5A3418, 0.5),
                shade(both("E86 56 10 10 0"), 0.25), fill(both("E84 130 12 8 0"), 0xF58FB0, 0.6)),
        over = listOf(fill(p("E150 130 11 9 0"), 0x1D1D1F), line(p("M136 145Q150 156 164 145"))))
    Picture.RACCOON -> art(
        parts = listOf(both("M70 86L62 22Q64 8 78 14L134 42Z"), p("M220 328C304 338 334 262 304 200C290 176 258 186 258 208C266 248 254 282 222 288Z")),
        under = listOf(shade(both("M80 66L76 32L104 46Z"), 0.4),
                shade(both("M60 104C74 66 128 66 148 96C136 130 88 142 62 118Z"), 0.72),
                shade(p("M250 204L320 190L322 214L262 226ZM262 246L330 244L322 268L258 266ZM250 284L312 298L292 324L234 300Z"), 0.6),
                shade(p("M142 32H158L154 74H146Z"), 0.4)),
        over = listOf(fill(p(NOSE), 0x1D1D1F), line(p(SMILE))))
    Picture.SLOTH -> art(
        parts = listOf(p("M116 40Q104 8 138 24Q150 -2 164 24Q194 8 184 40Z"),
                both("M84 164C30 176 6 240 22 296L20 318Q26 326 32 314L36 322Q42 328 46 316L52 320Q60 324 60 308C76 290 72 250 92 220Z")),
        under = listOf(fill(p("E150 106 70 50 0"), 0xFFFFFF, 0.45), shade(both("E104 110 40 22 -28"), 0.5),
                line(both("M88 214C74 244 74 280 60 304"), 4, 0.22), line(p("M132 26Q140 34 142 44M166 28Q160 34 158 44"), 4, 0.25)),
        over = listOf(fill(p("E150 128 14 9 0"), 0x1D1D1F), line(p("M118 138Q150 168 182 138"), 5)))
    Picture.PIG -> art(
        parts = listOf(both("M76 78L54 20Q54 6 70 8Q112 14 136 40Z"), both("E104 324 34 14 0")),
        under = listOf(fill(both("M80 62L68 26Q90 26 112 42Z"), 0xF2553D, 0.3), fill(both("E82 128 13 9 0"), 0xF2553D, 0.35)),
        over = listOf(fill(p("E150 133 29 19 0"), 0xF7A3BD), line(p("E150 133 29 19 0")), fill(both("E140 133 4 7 0"), 0x1D1D1F), line(p("M134 158Q150 167 166 158"))))
    Picture.SHEEP -> art(
        parts = listOf(p("E150 22 34 30 0"), both("E102 32 32 28 0"), both("E68 60 27 26 0"), both("M78 98C50 82 18 92 8 108C22 130 56 130 78 118Z"),
                both("E72 196 34 32 0"), both("E52 240 34 32 0"), both("E54 288 34 32 0"), both("E96 312 34 26 0"), p("E150 316 36 24 0")),
        under = listOf(shade(both("M66 100C46 94 28 98 20 108C32 120 52 120 66 114Z"), 0.24),
                line(both("M80 58Q88 40 106 48M40 236Q48 220 64 228M46 292Q56 276 72 286M76 196Q84 182 98 190"), 5, 0.2), line(p("M134 38Q150 20 166 38M136 312Q150 296 164 312"), 5, 0.2)),
        over = listOf(fill(p("M141 127H159L150 137Z"), 0x1D1D1F), line(p("M150 136V143M136 143Q143 151 150 143Q157 151 164 143"))))
    Picture.DUCK -> art(
        parts = listOf(p("M136 40Q122 4 154 10Q148 -8 172 0Q160 14 176 14Q162 24 166 40Z"), both("M80 178C40 200 24 246 40 280Q50 288 64 272L92 236Z"),
                p("M206 262C246 288 266 272 286 244C306 286 284 330 236 330H196Z"), both("E108 330 36 13 0")),
        under = listOf(shade(both("M76 196C48 216 38 246 46 270Q56 270 66 256L84 226Z"), 0.14), fill(both("E108 332 36 14 0"), 0xFFB01F)),
        over = listOf(fill(p("M112 130Q150 108 188 130Q192 152 150 156Q108 152 112 130Z"), 0xFFB01F), line(p("M112 130Q150 108 188 130Q192 152 150 156Q108 152 112 130Z"), 4),
               line(p("M118 135Q150 146 182 135")), fill(both("E142 124 3 2 0"), 0x1D1D1F)))
    Picture.AXOLOTL -> art(
        parts = listOf(both("E50 44 44 13 38"), both("E34 86 46 13 8"), both("E44 128 42 13 -24"),
                p("M222 326C296 340 326 280 316 214C290 216 262 244 232 280Z")),
        under = listOf(behind(both("E50 44 44 13 38"), 0xE4456F, 0.6), behind(both("E34 86 46 13 8"), 0xE4456F, 0.6), behind(both("E44 128 42 13 -24"), 0xE4456F, 0.6),
                fill(p("M250 306C286 300 304 262 306 230C286 240 262 266 244 290Z"), 0xE4456F, 0.4), fill(both("E86 128 13 9 0"), 0xE4456F, 0.5)),
        over = listOf(line(p("M118 136Q150 162 182 136"), 5), fill(both("E144 126 2.5 2.5 0"), 0x1D1D1F)))
    Picture.DRAGON -> art(
        parts = listOf(both("M112 40C108 14 90 -4 66 -8C64 18 74 44 90 58Z"), p("M136 36L150 2L164 36Z"),
                both("M86 186L18 112Q6 140 10 164Q-8 178 -8 200Q8 198 18 208Q18 226 30 238Q42 226 58 232Q66 246 80 250Z"),
                p("M224 328C290 334 316 298 300 256L322 258L296 218L268 252L286 254C292 284 266 298 226 296Z")),
        under = listOf(behind(both("M86 186L18 112Q6 140 10 164Q-8 178 -8 200Q8 198 18 208Q18 226 30 238Q42 226 58 232Q66 246 80 250Z"), 0x1D1D1F, 0.2),
                shade(both("M112 40C108 14 90 -4 66 -8C64 18 74 44 90 58Z"), 0.3), shade(p("M136 36L150 2L164 36ZM296 218L268 252H322Z"), 0.3),
                line(both("M80 196L18 118M78 208L18 206M76 222L32 234"), 3, 0.2)),
        over = listOf(fill(both("E138 130 5 4 20"), 0x1D1D1F), line(p("M122 143Q150 162 178 143"), 5), fill(p("M130 147L142 151L134 160ZM170 147L158 151L166 160Z"), 0xFFFFFF), line(p("M130 147L142 151L134 160ZM170 147L158 151L166 160Z"), 2.5)))

    Picture.OPEN_BOOK -> art(
        parts = listOf(p("M160 78C126 46 76 42 24 54V282C76 270 126 274 160 304C194 274 244 270 296 282V54C244 42 194 46 160 78Z"),
                p("M6 72H314V312H184Q160 332 136 312H6Z"), p("M196 288H226V340L211 326L196 340Z")),
        under = listOf(behind(p("M6 72H314V312H184Q160 332 136 312H6Z"), 0x8F2413, 1), fill(p("M196 304H226V340L211 326L196 340Z"), 0xE4456F),
                shade(p("M160 78C152 70 144 64 134 60V284C144 288 152 296 160 304C168 296 176 288 186 284V60C176 64 168 70 160 78Z"), 0.1),
                line(p("M160 78V304"), 4, 0.5),
                line(p("M50 92C78 88 104 92 126 102M50 122C78 118 104 122 126 132M50 152C78 148 104 152 126 162M50 182C78 178 104 182 126 192M50 212C78 208 104 212 126 222M50 242C70 239 84 240 98 244"), 6, 0.24),
                line(p("M270 92C242 88 216 92 194 102M270 122C242 118 216 122 194 132M270 152C242 148 216 152 194 162M270 182C242 178 216 182 194 192M270 212C242 208 216 212 194 222M270 242C250 239 236 240 222 244"), 6, 0.24)),
        over = listOf())
    Picture.BOOKSHELF -> art(
        parts = listOf(p("M8 0H312V340H290V328H30V340H8ZM24 16V102H296V16ZM24 118V208H296V118ZM24 224V312H296V224Z"),
                p("M30 32H56V102H30ZM60 44H80V102H60ZM84 26H114V102H84ZM118 50H138V102H118ZM142 36H170V102H142ZM190 38L212 32L230 97L208 102ZM240 60H288V72H240ZM236 74H290V87H236ZM242 89H286V102H242Z"),
                p("M32 132H62V208H32ZM66 150H86V208H66ZM90 140H112V208H90ZM150 134H178V208H150ZM182 152H202V208H182ZM206 128H232V208H206ZM236 144H258V208H236ZM262 136H288V208H262Z"),
                p("M30 270H88V282H30ZM34 284H92V297H34ZM30 299H94V312H30ZM106 238H132V312H106ZM136 252H158V312H136ZM162 234H190V312H162ZM194 248H214V312H194ZM252 236H288V312H252ZM218 256H248V312H218Z")),
        under = listOf(fill(p("M8 0H312V16H8ZM8 0H24V340H8ZM296 0H312V340H296ZM8 102H312V118H8ZM8 208H312V224H8ZM8 312H312V328H8ZM8 328H30V340H8ZM290 328H312V340H290Z"), 0xA8651C),
                fill(p("M30 46H56V52H30ZM84 40H114V45H84ZM84 84H114V89H84ZM142 50H170V56H142ZM32 146H62V152H32ZM90 154H112V159H90ZM150 190H178V196H150ZM206 142H232V148H206ZM262 150H288V155H262ZM106 252H132V257H106ZM162 292H190V298H162ZM252 250H288V256H252Z"), 0xFFFFFF, 0.6),
                shade(p("M60 88H80V92H60ZM118 62H138V66H118ZM66 162H86V166H66ZM182 164H202V168H182ZM236 156H258V160H236ZM136 264H158V268H136ZM194 260H214V264H194ZM218 268H248V272H218Z"), 0.3),
                shade(p("M50 32H56V102H50ZM76 44H80V102H76ZM108 26H114V102H108ZM134 50H138V102H134ZM164 36H170V102H164ZM56 132H62V208H56ZM82 150H86V208H82ZM107 140H112V208H107ZM172 134H178V208H172ZM198 152H202V208H198ZM227 128H232V208H227ZM254 144H258V208H254ZM283 136H288V208H283ZM127 238H132V312H127ZM154 252H158V312H154ZM184 234H190V312H184ZM210 248H214V312H210ZM282 236H288V312H282ZM243 256H248V312H243Z"), 0.13)),
        over = listOf())
    Picture.INKWELL -> art(
        parts = listOf(p("M34 214Q34 178 74 174V146H186V174Q226 178 226 214V304Q226 334 196 334H64Q34 334 34 304Z"),
                p("M62 122H198Q206 122 206 130V146Q206 154 198 154H62Q54 154 54 146V130Q54 122 62 122Z"),
                p("M136 124C142 74 190 14 304 4C312 66 268 108 226 112L240 120C212 134 178 132 150 130Z")),
        under = listOf(shade(p("M62 122H198Q206 122 206 130V146Q206 154 198 154H62Q54 154 54 146V130Q54 122 62 122Z"), 0.8),
                line(p("M138 126C174 78 226 40 292 14"), 4, 0.5), line(p("M172 88L172 62M196 68L200 42M222 52L232 26M184 78L216 88M208 60L250 74M236 44L276 56"), 3, 0.25),
                fill(p("M62 218H198V300H62Z"), 0xFFF1CC), line(p("M62 218H198V300H62Z"), 3, 0.35),
                line(p("M84 270C92 238 108 238 104 260C100 282 122 264 126 252C130 242 138 250 134 262C132 278 152 266 176 256"), 5, 0.8),
                fill(p("M46 214Q46 192 66 188V196Q54 200 54 214V290H46Z"), 0xFFFFFF, 0.5)),
        over = listOf())
    Picture.TYPEWRITER -> art(
        parts = listOf(p("M46 178H274L306 292Q312 330 280 330H40Q8 330 14 292Z"), p("M78 2H242V160H78Z"),
                p("M34 138H286V184H34ZM10 146H34V176H10ZM286 146H310V176H286Z")),
        under = listOf(shade(p("M34 138H286V184H34Z"), 0.78), shade(p("M10 146H34V176H10ZM286 146H310V176H286Z"), 0.5),
                line(p("M102 28H190M102 50H218M102 72H206M102 94H218M102 116H176"), 6, 0.26),
                shade(p("M50 206H270L276 226H44Z"), 0.14),
                shade(p("E68 246 12 11 0E100 246 12 11 0E132 246 12 11 0E164 246 12 11 0E196 246 12 11 0E228 246 12 11 0E258 246 12 11 0E60 276 12 11 0E93 276 12 11 0E126 276 12 11 0E160 276 12 11 0E194 276 12 11 0E227 276 12 11 0E260 276 12 11 0"), 0.85),
                fill(p("E68 244 8 7 0E100 244 8 7 0E132 244 8 7 0E164 244 8 7 0E196 244 8 7 0E228 244 8 7 0E258 244 8 7 0E60 274 8 7 0E93 274 8 7 0E126 274 8 7 0E160 274 8 7 0E194 274 8 7 0E227 274 8 7 0E260 274 8 7 0"), 0xFFF1CC),
                shade(p("M92 300H228Q236 300 236 307Q236 314 228 314H92Q84 314 84 307Q84 300 92 300Z"), 0.85)),
        over = listOf())
    Picture.TEA -> art(
        parts = listOf(p("M20 282H300Q308 282 308 290V332Q308 340 300 340H20Q8 340 8 311Q8 282 20 282Z"),
                p("M46 232H284Q292 232 292 240V272Q292 280 284 280H46Q34 280 34 256Q34 232 46 232Z"),
                p("M30 186H262Q270 186 270 194V222Q270 230 262 230H30Q18 230 18 208Q18 186 30 186Z"),
                p("M78 78H206V146Q206 184 168 184H116Q78 184 78 146Z"), p("M204 92C268 76 270 168 200 160V142C240 148 240 100 204 110Z"),
                p("M104 64C86 44 118 34 102 8C132 30 104 42 118 64ZM140 64C122 44 154 34 138 2C168 30 140 42 154 64ZM176 64C158 44 190 34 174 8C204 30 176 42 190 64Z")),
        under = listOf(fill(p("M262 292H308V330H262ZM248 242H292V270H248ZM230 195H270V221H230Z"), 0xFFFFFF, 0.8),
                line(p("M264 304H308M264 317H308M250 256H292M232 208H270"), 3, 0.25),
                shade(p("M44 282H56V340H44ZM216 282H228V340H216ZM66 232H76V280H66ZM204 232H214V280H204ZM48 186H58V230H48ZM188 186H198V230H188Z"), 0.24),
                shade(p("M8 278H308V284H8ZM18 228H292V234H18Z"), 0.3),
                fill(p("M142 158C108 138 112 110 128 110Q138 110 142 120Q146 110 156 110C172 110 176 138 142 158Z"), 0xFFFFFF, 0.75),
                shade(p("M78 78H206V88H78Z"), 0.25), shade(p("M190 88H206V146Q206 184 168 184Q190 176 190 146Z"), 0.12)),
        over = listOf())
    else -> error("${picture.title} has no artwork")
}
