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
private fun mirror(outline: Outline): Outline = outline.map { x, y -> 300 - x to y }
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
    Picture.MEERKAT -> art(
        parts = listOf(p("E78 56 18 18 0"),
                    mirror(p("E78 56 18 18 0")),
                    p("M224 318C270 322 300 290 302 240C303 224 286 222 284 238C280 274 260 296 228 298Z")),
        under = listOf(shade(p("E78 56 9 9 0"), 0.55),
                    shade(mirror(p("E78 56 9 9 0")), 0.55),
                    shade(p("E114 98 38 34 22"), 0.42),
                    shade(mirror(p("E114 98 38 34 22")), 0.42),
                    shade(p("E294 238 12 20 8"), 0.75),
                    fill(p("E150 262 48 62 0"), 0xFFFFFF, 0.45),
                    line(p("M62 232Q84 236 96 250M58 262Q80 264 92 278"), 6, 0.3),
                    line(mirror(p("M62 232Q84 236 96 250M58 262Q80 264 92 278")), 6, 0.3)),
        over = listOf(fill(p("M140 122Q150 116 160 122Q157 133 150 133Q143 133 140 122Z"), 0x1D1D1F, 1),
                    line(p("M137 141Q144 148 150 139Q156 148 163 141"), 4, 1),
                    shade(p("E128 206 13 26 28"), 0.22),
                    shade(mirror(p("E128 206 13 26 28")), 0.22)))
    Picture.RED_PANDA -> art(
        parts = listOf(p("M74 82L58 20Q60 6 76 10L130 40Z"),
                    mirror(p("M74 82L58 20Q60 6 76 10L130 40Z")),
                    p("M220 328C300 344 334 266 296 196C284 180 262 190 268 208C288 256 270 290 224 292Z")),
        under = listOf(fill(p("M76 64L68 26L104 42Z"), 0xFFFFFF, 0.9),
                    fill(mirror(p("M76 64L68 26L104 42Z")), 0xFFFFFF, 0.9),
                    fill(p("E102 62 19 10 -20"), 0xFFFFFF, 0.95),
                    fill(mirror(p("E102 62 19 10 -20")), 0xFFFFFF, 0.95),
                    fill(p("E84 132 24 18 30"), 0xFFFFFF, 0.95),
                    fill(mirror(p("E84 132 24 18 30")), 0xFFFFFF, 0.95),
                    fill(p("E150 138 34 24 0"), 0xFFFFFF, 0.95),
                    Mark(p("M106 118Q96 142 100 160"), 0x7A2A14, 0.75f, 10f),
                    Mark(mirror(p("M106 118Q96 142 100 160")), 0x7A2A14, 0.75f, 10f),
                    shade(p("M270 214Q290 214 300 204L310 226Q294 236 278 236Z"), 0.3),
                    shade(p("M280 258Q298 260 314 250L312 274Q296 282 276 280Z"), 0.3),
                    shade(p("E104 322 36 16 0"), 0.7),
                    shade(mirror(p("E104 322 36 16 0")), 0.7)),
        over = listOf(fill(p("M143 126Q150 122 157 126Q155 134 150 134Q145 134 143 126Z"), 0x1D1D1F, 1),
                    line(p("M137 141Q144 148 150 139Q156 148 163 141"), 4, 1)))
    Picture.LEMUR -> art(
        parts = listOf(p("M76 72C50 40 56 14 74 14C92 14 110 34 120 40Z"),
                    mirror(p("M76 72C50 40 56 14 74 14C92 14 110 34 120 40Z")),
                    p("M220 326C318 330 330 200 296 120C282 92 244 100 250 128C254 148 276 144 280 154C300 214 286 290 224 294Z")),
        under = listOf(fill(p("E150 110 74 54 0"), 0xFFFFFF, 0.9),
                    shade(p("E114 98 35 37 35"), 0.85),
                    shade(mirror(p("E114 98 35 37 35")), 0.85),
                    shade(p("E150 136 20 16 0"), 0.85),
                    shade(p("M246 112Q262 96 292 106L296 122Q270 122 252 134Z"), 0.85),
                    shade(p("M280 156L308 146L314 170L288 180Z"), 0.85),
                    shade(p("M294 206L320 204L318 230L294 232Z"), 0.85),
                    shade(p("M284 256L316 262L304 286L272 274Z"), 0.85),
                    shade(p("M252 288L272 312L246 326L232 296Z"), 0.85)),
        over = listOf(fill(p("M141 125Q150 119 159 125Q156 134 150 134Q144 134 141 125Z"), 0x111111, 1),
                    Mark(p("M138 144Q144 150 150 143Q156 150 162 144"), 0x777777, 1f, 4f)))
    Picture.TOUCAN -> art(
        parts = listOf(p("M78 186C36 212 32 270 46 300L86 280Z"),
                    mirror(p("M78 186C36 212 32 270 46 300L86 280Z")),
                    p("M122 318L108 352Q150 362 192 352L178 318Z")),
        under = listOf(fill(p("E150 126 70 48 0"), 0xFFFFFF, 0.95),
                    fill(p("M92 150Q150 138 208 150Q206 232 150 240Q94 232 92 150Z"), 0xFFFFFF, 0.95),
                    fill(p("E115 98 36 36 0"), 0x3FB0D8, 0.95),
                    fill(mirror(p("E115 98 36 36 0")), 0x3FB0D8, 0.95),
                    shade(p("M46 270L60 262L56 298L46 300Z"), 0.3),
                    shade(mirror(p("M46 270L60 262L56 298L46 300Z")), 0.3)),
        over = listOf(fill(p("M122 120Q150 108 178 120Q200 170 162 210Q150 222 146 204Q150 180 122 140Z"), 0xFFB01F, 1),
                    fill(p("M122 120Q150 108 178 120L180 134Q152 122 122 136Z"), 0xF2553D, 1),
                    fill(p("M162 210Q150 222 146 204Q156 206 170 196Z"), 0x1D1D1F, 1),
                    line(p("M122 120Q150 108 178 120Q200 170 162 210Q150 222 146 204Q150 180 122 140Z"), 4, 1),
                    line(p("M126 138Q160 140 176 164"), 3, 1)))
    Picture.CHAMELEON -> art(
        parts = listOf(p("M100 50Q112 0 168 4Q196 14 204 50Z"),
                    p("M222 320C292 328 322 280 310 244C298 214 254 218 254 250C254 274 284 280 288 262C290 252 278 248 274 256C268 240 292 236 296 256C300 286 272 304 226 296Z")),
        under = listOf(shade(p("E115 98 39 39 0"), 0.18),
                    shade(mirror(p("E115 98 39 39 0")), 0.18),
                    fill(p("E112 44 9 9 0"), 0xFFC94A, 0.8),
                    fill(p("E150 26 11 11 0"), 0x2F6FDE, 0.8),
                    fill(p("E182 42 8 8 0"), 0xF58FB0, 0.8),
                    fill(p("E84 230 12 12 0"), 0xFFC94A, 0.8),
                    fill(p("E214 214 10 10 0"), 0x2F6FDE, 0.8),
                    fill(p("E222 268 14 14 0"), 0xF58FB0, 0.8),
                    fill(p("E76 286 10 10 0"), 0x2F6FDE, 0.8),
                    fill(p("E150 304 9 9 0"), 0xFFC94A, 0.8),
                    line(p("M66 214Q92 224 92 250"), 5, 0.2),
                    line(mirror(p("M66 214Q92 224 92 250")), 5, 0.2)),
        over = listOf(fill(p("E140 128 4 3 0"), 0x1D1D1F, 1),
                    fill(mirror(p("E140 128 4 3 0")), 0x1D1D1F, 1),
                    line(p("M96 140Q150 172 204 140"), 5, 1)))
    Picture.OKAPI -> art(
        parts = listOf(p("E62 56 26 46 -38"),
                    mirror(p("E62 56 26 46 -38")),
                    p("M112 40L104 6Q108 -4 118 0L132 34Z"),
                    mirror(p("M112 40L104 6Q108 -4 118 0L132 34Z"))),
        under = listOf(fill(p("E64 60 13 30 -38"), 0xF58FB0, 0.6),
                    fill(mirror(p("E64 60 13 30 -38")), 0xF58FB0, 0.6),
                    shade(p("E108 7 8 9 0"), 0.7),
                    shade(mirror(p("E108 7 8 9 0")), 0.7),
                    fill(p("E150 134 52 38 0"), 0xF3E3CF, 0.95),
                    fill(p("M50 230Q90 226 118 244L112 256Q86 242 46 244Z"), 0xFFFFFF, 0.92),
                    fill(mirror(p("M50 230Q90 226 118 244L112 256Q86 242 46 244Z")), 0xFFFFFF, 0.92),
                    fill(p("M50 264Q90 260 118 278L112 290Q86 276 46 278Z"), 0xFFFFFF, 0.92),
                    fill(mirror(p("M50 264Q90 260 118 278L112 290Q86 276 46 278Z")), 0xFFFFFF, 0.92),
                    fill(p("M50 298Q90 294 118 312L112 324Q86 310 46 312Z"), 0xFFFFFF, 0.92),
                    fill(mirror(p("M50 298Q90 294 118 312L112 324Q86 310 46 312Z")), 0xFFFFFF, 0.92)),
        over = listOf(fill(p("E150 128 22 13 0"), 0x1D1D1F, 1),
                    fill(p("E143 125 3 2 0"), 0xFFFFFF, 0.5),
                    fill(mirror(p("E143 125 3 2 0")), 0xFFFFFF, 0.5),
                    line(p("M138 152Q150 160 162 152"), 4, 1)))
    Picture.QUOKKA -> art(
        parts = listOf(p("E84 44 25 27 -20"),
                    mirror(p("E84 44 25 27 -20")),
                    p("M224 322C262 330 296 324 310 306C316 290 300 286 292 296C276 310 254 308 230 294Z")),
        under = listOf(fill(p("E86 48 13 15 -20"), 0xF58FB0, 0.55),
                    fill(mirror(p("E86 48 13 15 -20")), 0xF58FB0, 0.55),
                    fill(p("E150 134 44 32 0"), 0xFFFFFF, 0.55),
                    fill(p("E150 268 52 60 0"), 0xFFFFFF, 0.35)),
        over = listOf(fill(p("E150 124 11 8 0"), 0x1D1D1F, 1),
                    fill(p("M120 138Q150 144 180 138Q172 166 150 166Q128 166 120 138Z"), 0x5A1F1A, 1),
                    fill(p("E150 158 14 7 0"), 0xF58FB0, 1),
                    line(p("M120 138Q150 144 180 138Q172 166 150 166Q128 166 120 138Z"), 4, 1),
                    fill(p("E92 128 13 8 0"), 0xF58FB0, 0.6),
                    fill(mirror(p("E92 128 13 8 0")), 0xF58FB0, 0.6),
                    shade(p("E122 212 13 24 30"), 0.2),
                    shade(mirror(p("E122 212 13 24 30")), 0.2)))
    Picture.FENNEC -> art(
        parts = listOf(p("M98 104C40 92 6 40 8 -14Q10 -30 28 -24C80 -6 126 30 138 40Z"),
                    mirror(p("M98 104C40 92 6 40 8 -14Q10 -30 28 -24C80 -6 126 30 138 40Z")),
                    p("M216 330C300 342 330 280 302 222C292 248 254 252 236 292Z")),
        under = listOf(fill(p("M94 82C56 68 30 34 26 -4C64 10 98 30 116 50Z"), 0xF58FB0, 0.55),
                    fill(mirror(p("M94 82C56 68 30 34 26 -4C64 10 98 30 116 50Z")), 0xF58FB0, 0.55),
                    fill(p("E150 134 48 32 0"), 0xFFFFFF, 0.85),
                    shade(p("M306 228C318 250 320 268 312 286C298 274 290 262 288 246Z"), 0.7),
                    fill(p("E150 276 46 52 0"), 0xFFFFFF, 0.5)),
        over = listOf(fill(p("M143 126Q150 122 157 126Q155 134 150 134Q145 134 143 126Z"), 0x1D1D1F, 1),
                    line(p("M137 141Q144 148 150 139Q156 148 163 141"), 4, 1),
                    line(p("M92 128L56 124M94 140L60 148"), 3, 0.6),
                    line(mirror(p("M92 128L56 124M94 140L60 148")), 3, 0.6)))
    Picture.PANGOLIN -> art(
        parts = listOf(p("M76 78Q50 66 56 46Q78 40 96 58Z"),
                    mirror(p("M76 78Q50 66 56 46Q78 40 96 58Z")),
                    p("M214 330C300 346 340 270 312 204C300 182 278 196 280 214C290 260 264 292 222 288Z")),
        under = listOf(line(p("M36 178Q38 200 50 204Q62 200 64 178M64 178Q66 200 78 204Q90 200 92 178M92 178Q94 200 106 204Q118 200 120 178M204 178Q206 200 218 204Q230 200 232 178M232 178Q234 200 246 204Q258 200 260 178M50 202Q52 224 64 228Q76 224 78 202M78 202Q80 224 92 228Q104 224 106 202M190 202Q192 224 204 228Q216 224 218 202M218 202Q220 224 232 228Q244 224 246 202M246 202Q248 224 260 228Q272 224 274 202M36 226Q38 248 50 252Q62 248 64 226M64 226Q66 248 78 252Q90 248 92 226M92 226Q94 248 106 252Q118 248 120 226M204 226Q206 248 218 252Q230 248 232 226M232 226Q234 248 246 252Q258 248 260 226M50 250Q52 272 64 276Q76 272 78 250M78 250Q80 272 92 276Q104 272 106 250M190 250Q192 272 204 276Q216 272 218 250M218 250Q220 272 232 276Q244 272 246 250M246 250Q248 272 260 276Q272 272 274 250M36 274Q38 296 50 300Q62 296 64 274M64 274Q66 296 78 300Q90 296 92 274M92 274Q94 296 106 300Q118 296 120 274M204 274Q206 296 218 300Q230 296 232 274M232 274Q234 296 246 300Q258 296 260 274M50 298Q52 320 64 324Q76 320 78 298M78 298Q80 320 92 324Q104 320 106 298M190 298Q192 320 204 324Q216 320 218 298M218 298Q220 320 232 324Q244 320 246 298M246 298Q248 320 260 324Q272 320 274 298M36 322Q38 344 50 348Q62 344 64 322M64 322Q66 344 78 348Q90 344 92 322M92 322Q94 344 106 348Q118 344 120 322M204 322Q206 344 218 348Q230 344 232 322M232 322Q234 344 246 348Q258 344 260 322M83 44Q96 64 109 44M111 34Q124 54 137 34M137 30Q150 50 163 30M163 34Q176 54 189 34M191 44Q204 64 217 44M97 56Q110 76 123 56M125 50Q138 70 151 50M151 50Q164 70 177 50M177 56Q190 76 203 56M287 218Q300 238 313 218M291 242Q304 262 317 242M283 268Q296 288 309 268M263 290Q276 310 289 290M239 306Q252 326 265 306"), 4, 0.38),
                    fill(p("E150 266 44 70 0"), 0xFFFFFF, 0.3),
                    fill(p("E150 138 30 30 0"), 0xFFFFFF, 0.45)),
        over = listOf(fill(p("E150 146 11 8 0"), 0x1D1D1F, 1),
                    line(p("M140 160Q150 168 160 160"), 4, 1)))
    Picture.NARWHAL -> art(
        parts = listOf(p("M140 34L150 -40L160 34Z"),
                    p("M78 200C40 206 12 232 14 262Q40 274 84 246Z"),
                    mirror(p("M78 200C40 206 12 232 14 262Q40 274 84 246Z")),
                    p("M214 318Q262 320 274 290Q250 278 248 250Q276 256 286 274Q298 254 320 252Q322 290 292 300Q286 342 222 332Z")),
        under = listOf(fill(p("E150 276 58 66 0"), 0xFFFFFF, 0.6),
                    shade(p("E98 48 6 6 0"), 0.2),
                    shade(p("E116 38 4 4 0"), 0.2),
                    shade(p("E190 46 7 7 0"), 0.2),
                    shade(p("E206 62 4 4 0"), 0.2),
                    shade(p("E82 188 5 5 0"), 0.2),
                    shade(p("E220 196 7 7 0"), 0.2),
                    shade(p("E212 222 4 4 0"), 0.2)),
        over = listOf(Mark(p("M141 18L157 10M142 2L155 -5M144 -14L153 -19"), 0xA88B4A, 1f, 3f),
                    line(p("M140 34L150 -40L160 34"), 4, 1),
                    line(p("M126 138Q150 158 174 138"), 5, 1),
                    fill(p("E92 130 13 8 0"), 0xF58FB0, 0.6),
                    fill(mirror(p("E92 130 13 8 0")), 0xF58FB0, 0.6)))
    Picture.BAT -> art(
        parts = listOf(p("M78 74L62 0Q66 -10 76 -4L134 36Z"),
                    mirror(p("M78 74L62 0Q66 -10 76 -4L134 36Z")),
                    p("M74 190C30 150 -2 160 -8 176C6 196 4 214 -6 232C16 226 30 234 34 252C46 238 62 242 72 262Z"),
                    mirror(p("M74 190C30 150 -2 160 -8 176C6 196 4 214 -6 232C16 226 30 234 34 252C46 238 62 242 72 262Z"))),
        under = listOf(fill(p("M80 58L70 12L112 40Z"), 0xF58FB0, 0.6),
                    fill(mirror(p("M80 58L70 12L112 40Z")), 0xF58FB0, 0.6),
                    line(p("M70 196Q34 180 4 180M70 214Q40 210 10 226M72 232Q52 234 38 248"), 4, 0.3),
                    line(mirror(p("M70 196Q34 180 4 180M70 214Q40 210 10 226M72 232Q52 234 38 248")), 4, 0.3),
                    fill(p("E150 268 50 60 0"), 0xFFFFFF, 0.22),
                    fill(p("E150 136 40 28 0"), 0xFFFFFF, 0.3)),
        over = listOf(fill(p("M143 126Q150 122 157 126Q155 134 150 134Q145 134 143 126Z"), 0x1D1D1F, 1),
                    line(p("M136 142Q150 154 164 142"), 4, 1),
                    fill(p("M140 146L144 157L148 148Z"), 0xFFFFFF, 1),
                    fill(p("M152 148L156 157L160 146Z"), 0xFFFFFF, 1)))
    Picture.ROOSTER -> art(
        parts = listOf(p("M112 42C96 18 112 2 128 16C126 -12 158 -16 160 8C176 -8 198 8 186 28C196 30 200 40 190 48Z"),
                    p("M222 300C300 300 332 220 316 166C306 190 292 200 276 204C296 172 286 138 270 124C272 160 258 190 232 214C230 250 228 280 222 300Z"),
                    p("M110 322L96 350Q120 342 128 356Q136 340 152 350L140 322Z"),
                    p("M160 322L148 350Q170 340 178 356Q186 342 204 350L190 322Z")),
        under = listOf(fill(p("M112 42C96 18 112 2 128 16C126 -12 158 -16 160 8C176 -8 198 8 186 28C196 30 200 40 190 48Z"), 0xD62F2F, 1),
                    fill(p("M222 300C300 300 332 220 316 166C306 190 292 200 276 204C296 172 286 138 270 124C272 160 258 190 232 214C230 250 228 280 222 300Z"), 0x1F7A6D, 0.95),
                    line(p("M76 220Q86 268 128 272M80 244Q92 282 124 288"), 5, 0.22),
                    line(mirror(p("M76 220Q86 268 128 272M80 244Q92 282 124 288")), 5, 0.22),
                    fill(p("E150 262 46 60 0"), 0xFFFFFF, 0.3),
                    fill(p("M110 322L96 350Q120 342 128 356Q136 340 152 350L140 322Z"), 0xFFB01F, 1),
                    fill(p("M160 322L148 350Q170 340 178 356Q186 342 204 350L190 322Z"), 0xFFB01F, 1)),
        over = listOf(fill(p("M132 124Q150 112 168 124L150 150Z"), 0xFFB01F, 1),
                    line(p("M132 124Q150 112 168 124L150 150Z"), 4, 1),
                    line(p("M138 128Q150 132 162 128"), 3, 1),
                    fill(p("M140 152Q132 184 148 182Q152 170 150 154Q154 184 166 180Q170 160 158 150Z"), 0xD62F2F, 1)))
    Picture.WHALE -> art(
        parts = listOf(p("M76 214C34 214 4 244 6 282Q44 286 84 254Z"),
                    mirror(p("M76 214C34 214 4 244 6 282Q44 286 84 254Z")),
                    p("M218 318Q270 312 272 256C250 258 226 244 222 214C250 218 268 226 280 240C292 222 310 214 336 214C336 246 314 260 298 258C300 314 272 340 224 334Z"),
                    p("M142 34C142 16 130 2 110 4C100 -20 128 -34 142 -14C146 -36 180 -34 176 -12C196 -30 218 -6 198 8C178 0 160 14 158 34Z")),
        under = listOf(fill(p("M142 34C142 16 130 2 110 4C100 -20 128 -34 142 -14C146 -36 180 -34 176 -12C196 -30 218 -6 198 8C178 0 160 14 158 34Z"), 0xA9DCF2, 1),
                    fill(p("M66 250Q150 214 234 250Q250 330 205 330L95 330Q52 330 66 250Z"), 0xFFFFFF, 0.75),
                    Mark(p("M104 250Q102 290 108 328"), 0x2F63A8, 0.35f, 4f),
                    Mark(p("M127 250Q125 290 131 328"), 0x2F63A8, 0.35f, 4f),
                    Mark(p("M150 250Q148 290 154 328"), 0x2F63A8, 0.35f, 4f),
                    Mark(p("M173 250Q171 290 177 328"), 0x2F63A8, 0.35f, 4f),
                    Mark(p("M196 250Q194 290 200 328"), 0x2F63A8, 0.35f, 4f)),
        over = listOf(line(p("M92 136Q150 178 208 136"), 6, 1),
                    fill(p("E90 128 13 8 0"), 0xF58FB0, 0.6),
                    fill(mirror(p("E90 128 13 8 0")), 0xF58FB0, 0.6)))
    Picture.TORTOISE -> art(
        parts = listOf(p("M26 262C20 176 74 126 150 126C226 126 280 176 274 262Q272 316 226 318L74 318Q28 316 26 262Z"),
                    p("M62 296Q34 300 32 330Q36 348 66 346Q96 346 100 326Z"),
                    mirror(p("M62 296Q34 300 32 330Q36 348 66 346Q96 346 100 326Z"))),
        under = listOf(behind(p("M26 262C20 176 74 126 150 126C226 126 280 176 274 262Q272 316 226 318L74 318Q28 316 26 262Z"), 0x7A4F22, 0.9),
                    Mark(p("M44 214L66 196L88 210L88 240L64 254L40 240Z"), 0x5A3D1C, 0.7f, 5f, isBehind = true),
                    Mark(p("M256 214L234 196L212 210L212 240L236 254L260 240Z"), 0x5A3D1C, 0.7f, 5f, isBehind = true),
                    Mark(p("M40 268L64 256L90 270L86 300L56 306Z"), 0x5A3D1C, 0.7f, 5f, isBehind = true),
                    Mark(p("M260 268L236 256L210 270L214 300L244 306Z"), 0x5A3D1C, 0.7f, 5f, isBehind = true),
                    fill(p("E150 262 58 66 0"), 0xF3E3A8, 0.95),
                    Mark(p("M100 238Q150 252 200 238"), 0xA9924A, 0.7f, 4f),
                    Mark(p("M94 274Q150 288 206 274"), 0xA9924A, 0.7f, 4f),
                    Mark(p("M150 204L150 322"), 0xA9924A, 0.7f, 4f),
                    shade(p("E62 336 6 5 0"), 0.35),
                    shade(mirror(p("E62 336 6 5 0")), 0.35)),
        over = listOf(fill(p("E142 128 3 4 0"), 0x1D1D1F, 1),
                    fill(mirror(p("E142 128 3 4 0")), 0x1D1D1F, 1),
                    line(p("M122 142Q150 164 178 142"), 5, 1),
                    fill(p("E94 130 12 8 0"), 0xF58FB0, 0.55),
                    fill(mirror(p("E94 130 12 8 0")), 0xF58FB0, 0.55)))
    Picture.KANGAROO -> art(
        parts = listOf(p("M92 62C58 40 48 -4 62 -18C86 -14 122 18 130 40Z"),
                    mirror(p("M92 62C58 40 48 -4 62 -18C86 -14 122 18 130 40Z")),
                    p("M218 316C276 318 300 300 322 270C332 258 346 270 338 286C316 330 272 348 214 332Z"),
                    p("M108 316Q54 314 42 336Q46 352 78 350L126 342Z"),
                    mirror(p("M108 316Q54 314 42 336Q46 352 78 350L126 342Z"))),
        under = listOf(fill(p("M94 48C76 30 68 8 70 -4C88 4 106 22 114 38Z"), 0xF58FB0, 0.55),
                    fill(mirror(p("M94 48C76 30 68 8 70 -4C88 4 106 22 114 38Z")), 0xF58FB0, 0.55),
                    fill(p("E150 140 40 30 0"), 0xFFFFFF, 0.6),
                    fill(p("E150 250 50 70 0"), 0xFFFFFF, 0.4),
                    shade(p("E110 214 11 28 30"), 0.22),
                    shade(mirror(p("E110 214 11 28 30")), 0.22)),
        over = listOf(fill(p("M143 126Q150 122 157 126Q155 134 150 134Q145 134 143 126Z"), 0x1D1D1F, 1),
                    line(p("M137 141Q144 148 150 139Q156 148 163 141"), 4, 1),
                    fill(p("M126 254L118 220Q132 218 142 244Z"), 0xA86F3C, 1),
                    line(p("M126 254L118 220Q132 218 142 244Z"), 3, 1),
                    fill(p("M174 254L182 220Q168 218 158 244Z"), 0xA86F3C, 1),
                    line(p("M174 254L182 220Q168 218 158 244Z"), 3, 1),
                    fill(p("E150 262 26 23 0"), 0xA86F3C, 1),
                    line(p("M124 262C124 231 176 231 176 262C176 293 124 293 124 262Z"), 3, 1),
                    fill(p("E141 258 4 4 0"), 0x1D1D1F, 1),
                    fill(p("E159 258 4 4 0"), 0x1D1D1F, 1),
                    fill(p("E150 269 5 4 0"), 0x1D1D1F, 1),
                    fill(p("M96 272Q150 292 204 272Q200 318 150 318Q100 318 96 272Z"), 0xC58A52, 1),
                    line(p("M96 272Q150 292 204 272"), 6, 1),
                    line(p("M96 272Q100 318 150 318Q200 318 204 272"), 3, 0.35)))
    Picture.RAVEN -> art(
        parts = listOf(p("M78 184C34 204 20 262 30 318L52 296L62 322L90 272Z"),
                    mirror(p("M78 184C34 204 20 262 30 318L52 296L62 322L90 272Z")),
                    p("M134 38L128 6L148 24L160 0L166 24L186 14L172 40Z"),
                    p("M122 320L110 354Q150 366 190 354L178 320Z")),
        under = listOf(Mark(p("M70 208Q46 236 44 280M78 224Q62 248 62 282"), 0x6F7BD0, 0.7f, 5f),
                    Mark(mirror(p("M70 208Q46 236 44 280M78 224Q62 248 62 282")), 0x6F7BD0, 0.7f, 5f),
                    fill(p("E150 262 44 58 0"), 0x6F7BD0, 0.25),
                    Mark(p("M134 236Q150 246 166 236M128 260Q150 272 172 260M134 286Q150 296 166 286"), 0x8D97E0, 0.5f, 4f),
                    fill(p("E115 98 36 36 0"), 0xFFFFFF, 0.18),
                    fill(mirror(p("E115 98 36 36 0")), 0xFFFFFF, 0.18),
                    fill(p("E122 328 16 12 0"), 0xE0A030, 1),
                    fill(mirror(p("E122 328 16 12 0")), 0xE0A030, 1)),
        over = listOf(fill(p("M124 124Q150 110 176 124Q170 150 150 172Q130 150 124 124Z"), 0x565B6E, 1),
                    line(p("M124 124Q150 110 176 124Q170 150 150 172Q130 150 124 124Z"), 4, 1),
                    line(p("M128 134Q150 142 172 134"), 3, 1)))
    Picture.UNICORN -> art(
        parts = listOf(p("M80 66L70 10Q74 2 84 6L126 38Z"),
                    mirror(p("M80 66L70 10Q74 2 84 6L126 38Z")),
                    p("M134 36L150 -40L166 36Z"),
                    p("M190 34C250 30 270 84 244 118C282 130 280 184 240 192C264 214 252 250 220 246C232 200 214 160 206 140C236 122 234 70 190 34Z"),
                    p("M222 320C296 336 340 280 316 222C308 252 288 256 274 248C296 216 276 186 256 184C270 224 248 252 232 262Z")),
        under = listOf(fill(p("M134 36L150 -40L166 36Z"), 0xFFC23C, 1),
                    fill(p("M190 34C250 30 270 84 244 118C282 130 280 184 240 192C264 214 252 250 220 246C232 200 214 160 206 140C236 122 234 70 190 34Z"), 0xF77FB4, 1),
                    fill(p("M222 320C296 336 340 280 316 222C308 252 288 256 274 248C296 216 276 186 256 184C270 224 248 252 232 262Z"), 0xF77FB4, 1),
                    Mark(p("M206 60Q240 80 230 112M236 140Q262 160 240 184"), 0x7FD0F0, 0.9f, 6f),
                    Mark(p("M288 268Q308 252 306 232"), 0x7FD0F0, 0.9f, 6f),
                    fill(p("M84 54L80 20L108 40Z"), 0xF58FB0, 0.6),
                    fill(mirror(p("M84 54L80 20L108 40Z")), 0xF58FB0, 0.6),
                    fill(p("E150 140 44 30 0"), 0xFFFFFF, 0.8),
                    fill(p("E150 270 46 56 0"), 0xFFFFFF, 0.35)),
        over = listOf(Mark(p("M141 16L157 6M143 -2L155 -10M138 30L162 16"), 0xB07D18, 1f, 3f),
                    line(p("M134 36L150 -40L166 36"), 4, 1),
                    fill(p("M126 40C130 70 108 82 92 76C104 62 100 48 112 40Z"), 0xF77FB4, 1),
                    shade(p("E134 134 4 5 0"), 0.8),
                    shade(mirror(p("E134 134 4 5 0")), 0.8),
                    line(p("M138 150Q150 160 162 150"), 4, 1),
                    fill(p("E92 130 13 8 0"), 0xF58FB0, 0.6),
                    fill(mirror(p("E92 130 13 8 0")), 0xF58FB0, 0.6)))
    Picture.OCTOPUS -> art(
        parts = listOf(p("M80 260C40 262 10 282 14 314C18 344 60 346 66 320C68 306 50 302 46 314C34 300 52 292 92 296Z"),
                    mirror(p("M80 260C40 262 10 282 14 314C18 344 60 346 66 320C68 306 50 302 46 314C34 300 52 292 92 296Z")),
                    p("M96 300C82 340 62 356 44 352C44 372 100 374 128 322Z"),
                    p("M128 312C122 352 134 372 164 368C188 362 184 336 166 338C154 340 158 354 166 352C152 362 146 346 162 316Z"),
                    p("M204 300C218 340 238 356 256 352C256 372 200 374 172 322Z")),
        under = listOf(shade(p("E108 44 10 10 0"), 0.16),
                    shade(p("E134 34 6 6 0"), 0.16),
                    shade(p("E196 46 8 8 0"), 0.16),
                    fill(p("E150 262 48 52 0"), 0xFFFFFF, 0.25),
                    fill(p("E34 306 7 7 0"), 0xFFD3E8, 0.95),
                    fill(p("E32 328 6 6 0"), 0xFFD3E8, 0.95),
                    fill(p("E48 338 5 5 0"), 0xFFD3E8, 0.95),
                    fill(p("E266 306 7 7 0"), 0xFFD3E8, 0.95),
                    fill(p("E268 328 6 6 0"), 0xFFD3E8, 0.95),
                    fill(p("E252 338 5 5 0"), 0xFFD3E8, 0.95),
                    fill(p("E70 350 5 5 0"), 0xFFD3E8, 0.95),
                    fill(p("E92 344 6 6 0"), 0xFFD3E8, 0.95),
                    fill(p("E230 350 5 5 0"), 0xFFD3E8, 0.95),
                    fill(p("E208 344 6 6 0"), 0xFFD3E8, 0.95),
                    fill(p("E152 336 6 6 0"), 0xFFD3E8, 0.95),
                    fill(p("E160 358 5 5 0"), 0xFFD3E8, 0.95)),
        over = listOf(line(p("M130 136Q150 156 170 136"), 5, 1),
                    fill(p("E92 130 13 8 0"), 0xFF9AC4, 0.8),
                    fill(mirror(p("E92 130 13 8 0")), 0xFF9AC4, 0.8)))
    Picture.SQUIRREL -> art(
        parts = listOf(p("M78 76L68 14L62 -8L80 4L88 -10L94 12L128 40Z"),
                    mirror(p("M78 76L68 14L62 -8L80 4L88 -10L94 12L128 40Z")),
                    p("M214 326C300 340 356 272 338 184C326 120 262 100 240 132C220 160 240 194 266 186C282 180 278 160 264 164C292 140 314 188 300 230C286 268 254 282 222 284Z")),
        under = listOf(fill(p("M84 62L76 24L112 40Z"), 0xF58FB0, 0.5),
                    fill(mirror(p("M84 62L76 24L112 40Z")), 0xF58FB0, 0.5),
                    Mark(p("M252 140Q292 122 316 172Q336 240 282 292"), 0xF0A05A, 0.6f, 16f),
                    fill(p("E150 138 40 30 0"), 0xFFFFFF, 0.75),
                    fill(p("E150 268 50 62 0"), 0xFFFFFF, 0.6)),
        over = listOf(fill(p("M143 126Q150 122 157 126Q155 134 150 134Q145 134 143 126Z"), 0x1D1D1F, 1),
                    line(p("M137 141Q144 148 150 139Q156 148 163 141"), 4, 1),
                    fill(p("M146 148L154 148L154 158L146 158Z"), 0xFFFFFF, 1),
                    line(p("M150 148L150 158"), 2, 1),
                    fill(p("M128 238Q150 212 172 238Z"), 0x6E4020, 1),
                    fill(p("M132 238Q132 276 150 280Q168 276 168 238Z"), 0xD99A4E, 1),
                    Mark(p("M150 218Q152 206 160 204"), 0x6E4020, 1f, 5f),
                    fill(p("E124 252 14 11 -20"), 0xA24F20, 1),
                    fill(mirror(p("E124 252 14 11 -20")), 0xA24F20, 1)))
    Picture.POLAR_BEAR -> art(
        parts = listOf(p("E84 44 27 27 0"),
                    mirror(p("E84 44 27 27 0")),
                    p("E92 322 38 18 0"),
                    mirror(p("E92 322 38 18 0"))),
        under = listOf(fill(p("E86 46 13 13 0"), 0x8FB0D0, 0.6),
                    fill(mirror(p("E86 46 13 13 0")), 0x8FB0D0, 0.6),
                    fill(p("E150 136 46 34 0"), 0xFFFFFF, 0.95),
                    fill(p("E150 276 50 50 0"), 0xFFFFFF, 0.7),
                    fill(p("E92 326 16 9 0"), 0x8FB0D0, 0.5),
                    fill(mirror(p("E92 326 16 9 0")), 0x8FB0D0, 0.5),
                    fill(p("E124 240 12 30 28"), 0x8FB0D0, 0.4),
                    fill(mirror(p("E124 240 12 30 28")), 0x8FB0D0, 0.4)),
        over = listOf(fill(p("E150 126 14 10 0"), 0x1D1D1F, 1),
                    line(p("M150 136V146M136 148Q150 158 164 148"), 4, 1),
                    fill(p("M86 156Q150 190 214 156L220 184Q150 220 80 184Z"), 0xE0483C, 1),
                    fill(p("M180 188L212 180L226 250L194 256Z"), 0xE0483C, 1),
                    Mark(p("M100 176L108 196M128 185L132 206M164 188L162 208M198 206L220 201M202 228L224 223"), 0xFFFFFF, 0.85f, 6f)))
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
