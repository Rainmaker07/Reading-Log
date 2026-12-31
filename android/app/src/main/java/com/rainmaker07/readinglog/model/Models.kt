package com.rainmaker07.readinglog.model

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.UUID
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

/** The colour a book adds to the day's picture. The order is saved, so only add at the end. */
enum class CoverColor(val title: String, val rgb: Int, val hasDarkText: Boolean) {
    TOMATO("Tomato", 0xF2553D, true),
    TEAL("Teal", 0x159A94, false),
    BLUE("Blue", 0x2F6FDE, false),
    PINK("Pink", 0xF58FB0, true),
    GREEN("Green", 0x4F9D4A, false),
    AMBER("Amber", 0xE88A12, true),
    INK("Ink", 0x34343A, false),
    PLUM("Plum", 0x84447E, false);

    companion object {
        fun of(index: Int) = entries.getOrElse(index) { TOMATO }

        /** Takes amounts from 0 to 1. */
        fun nearest(red: Double, green: Double, blue: Double): CoverColor = entries.minBy {
            val r = (it.rgb shr 16 and 0xff) / 255.0 - red
            val g = (it.rgb shr 8 and 0xff) / 255.0 - green
            val b = (it.rgb and 0xff) / 255.0 - blue
            r * r + g * g + b * b
        }

        /** The palette colour closest to the most vivid tones of an image. */
        fun of(pixels: IntArray): CoverColor {
            var red = 0.0
            var green = 0.0
            var blue = 0.0
            var weight = 0.0
            for (pixel in pixels) {
                val r = (pixel shr 16 and 0xff) / 255.0
                val g = (pixel shr 8 and 0xff) / 255.0
                val b = (pixel and 0xff) / 255.0
                val vivid = maxOf(r, g, b) - minOf(r, g, b)
                val w = vivid * vivid + 0.001
                red += r * w
                green += g * w
                blue += b * w
                weight += w
            }
            return if (weight == 0.0) TOMATO else nearest(red / weight, green / weight, blue / weight)
        }
    }
}

/** STOPPED is given up on, with the place kept. */
enum class BookStatus(val title: String) { READING("Reading now"), WANT_TO_READ("Up next"), FINISHED("Finished"), STOPPED("Didn't finish") }

enum class BookFormat(val title: String) { PRINT("Book"), AUDIO("Audiobook") }

data class Book(
    val id: String = UUID.randomUUID().toString(),
    val title: String,
    val author: String = "",
    val totalPages: Int = 0,
    val currentPage: Int = 0,
    val color: CoverColor = CoverColor.TOMATO,
    val status: BookStatus = BookStatus.READING,
    val addedAt: Long = System.currentTimeMillis(),
    val finishedAt: Long? = null,
    /** Earlier times this was finished. */
    val pastFinishes: List<Long> = emptyList(),
    /** When it was last started over. Entries from before that no longer move the bookmark. */
    val rereadFrom: Long? = null,
    val targetDate: LocalDate? = null,
    val format: BookFormat = BookFormat.PRINT,
    /** Audiobooks keep their place as time into the recording, in seconds. */
    val audioLength: Int = 0,
    val audioPosition: Int = 0,
    val speed: Double = 1.0,
    /** Name of the cover's image file. */
    val cover: String? = null,
    val genre: Genre? = null,
    val isbn: String? = null,
    /** Kept from an import. Out of 5, or 0 for none. */
    val rating: Double = 0.0,
    val review: String = "",
    /** Imported, and its cover and length have not been looked up yet. */
    val needsDetails: Boolean = false,
) {
    val isAudio: Boolean get() = format == BookFormat.AUDIO
    val progress: Double
        get() {
            val done = if (isAudio) audioPosition else currentPage
            val total = if (isAudio) audioLength else totalPages
            return if (total > 0) min(1.0, done.toDouble() / total) else 0.0
        }
    val pagesLeft: Int get() = max(0, totalPages - currentPage)
    val audioLeft: Int get() = max(0, audioLength - audioPosition)
    /** Minutes of listening still needed at the chosen speed. */
    val minutesLeft: Int get() = ceil(audioLeft / max(0.5, speed) / 60).toInt()
    /** Thickness in pages. An audiobook counts an hour as 30 pages. */
    val stackPages: Int get() = if (isAudio) audioLength / 120 else totalPages
    /** An imported book may not know how long it is yet. */
    val placeText: String
        get() = if (isAudio) audioPosition.hoursMinutes + (if (audioLength > 0) " of ${audioLength.hoursMinutes}" else "")
        else "Page $currentPage" + (if (totalPages > 0) " of $totalPages" else "")
    /** Every time it was finished, oldest first. */
    val finishes: List<Long>
        get() = (pastFinishes + listOfNotNull(finishedAt.takeIf { status == BookStatus.FINISHED })).sorted()

    /** Goes back to the start and keeps the date it was finished. */
    fun readAgain(now: Long = System.currentTimeMillis()) = copy(
        status = BookStatus.READING, pastFinishes = finishes, finishedAt = null, currentPage = 0, audioPosition = 0, rereadFrom = now,
    )

    /** Whether changing this entry should move the bookmark. */
    fun isAt(entry: Entry) = entry.movesBook && (rereadFrom == null || entry.addedAt >= rereadFrom)

    /** Gives up on it. The place is kept in case you come back. */
    fun stopped() = copy(status = BookStatus.STOPPED, finishedAt = null, targetDate = null)
}

data class Entry(
    val id: String = UUID.randomUUID().toString(),
    val date: Long,
    /** When it was logged, which is later than `date` for a backdated entry. */
    val addedAt: Long,
    val pages: Int = 0,
    val seconds: Int = 0,
    val note: String = "",
    val color: CoverColor = CoverColor.TOMATO,
    val finishedBook: Boolean = false,
    val isAudio: Boolean = false,
    /** How far this entry moved an audiobook, in seconds of the recording. */
    val audioAdvance: Int = 0,
    val bookId: String? = null,
    /** Whether the note is a quote from the book, and the page it is on. */
    val isQuote: Boolean = false,
    val quotePage: Int = 0,
    /** The day it counts for, kept so that a change of time zone doesn't move it. Older entries have none. */
    val day: LocalDate? = null,
    /** False for reading added to a day that has passed without moving the bookmark. */
    val movesBook: Boolean = true,
) {
    fun dayIn(zone: ZoneId): LocalDate = day ?: date.toDay(zone)

    /** The note, in quotation marks if it is from the book. */
    val noteText: String get() = if (!isQuote) note else "“$note”" + if (quotePage > 0) " (page $quotePage)" else ""
    /** False for a note or quote on its own. */
    val isReading: Boolean get() = pages > 0 || seconds > 0 || audioAdvance > 0
}

/** Everything the app remembers. It never changes in place: each action gives back a new one. */
data class Log(
    val books: List<Book> = emptyList(),
    val entries: List<Entry> = emptyList(),
    val settings: ReadingSettings = ReadingSettings(),
) {
    fun book(id: String?): Book? = if (id == null) null else books.firstOrNull { it.id == id }

    val reading: List<Book> get() = books.filter { it.status == BookStatus.READING }.sortedByDescending { it.addedAt }

    /** The book the quick buttons add to. */
    val currentBook: Book? get() = reading.let { all -> all.firstOrNull { it.id == settings.currentBookId } ?: all.firstOrNull() }

    fun stats(zone: ZoneId): Stats {
        val colors = books.associate { it.id to it.color }
        return Stats(entries.map { it.info(zone, colors[it.bookId]) }, settings)
    }
}

private fun Entry.info(zone: ZoneId, bookColor: CoverColor?) =
    EntryInfo(dayIn(zone), date, pages, seconds, bookId, bookColor ?: color, isAudio)

fun Long.toDay(zone: ZoneId): LocalDate = Instant.ofEpochMilli(this).atZone(zone).toLocalDate()

/** Books finished in a year, in the order they were finished. A book read twice in it is there twice. */
fun List<Book>.finishedIn(year: Int, zone: ZoneId): List<Book> =
    flatMap { book -> book.finishes.filter { it.toDay(zone).year == year }.map { it to book } }.sortedBy { it.first }.map { it.second }

/** Progress as e-readers give it, turned into pages and back. */
object Percent {
    /** The first page at which a book is that far along. */
    fun page(percent: Int, total: Int): Int = (percent.coerceIn(0, 100) * total + 99) / 100
    fun of(page: Int, total: Int): Int = if (total > 0) min(100, page * 100 / total) else 0
}

/** "1 page", "2 pages". */
fun Int.of(noun: String) = "$this $noun${if (this == 1) "" else "s"}"

/** Seconds as "3h 25m". */
val Int.hoursMinutes: String get() = if (this >= 3600) "${this / 3600}h ${this / 60 % 60}m" else "${this / 60}m"

/** Seconds as "1:02:05". */
val Int.clock: String
    get() {
        fun two(n: Int) = n.toString().padStart(2, '0')
        return if (this >= 3600) "${this / 3600}:${two(this / 60 % 60)}:${two(this % 60)}" else "${this / 60}:${two(this % 60)}"
    }

/** "1.25" or "1", for playback speeds. */
val Double.short: String get() = if (this % 1.0 == 0.0) toInt().toString() else toString()
