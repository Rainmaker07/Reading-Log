package com.rainmaker07.readinglog.model

import com.rainmaker07.readinglog.art.IconData
import com.rainmaker07.readinglog.art.IconLayer
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.YearMonth
import java.time.ZoneId
import java.time.temporal.TemporalAdjusters
import java.util.UUID

/** A short goal with a start and an end. */
data class Challenge(
    val name: String,
    val kind: Kind,
    val amount: Int,
    val genre: Genre? = null,
    /** The first and last day that count. */
    val from: LocalDate,
    val to: LocalDate,
    val id: String = UUID.randomUUID().toString(),
) {
    /** RUN is days in a row with the daily goal met, CHUNK one long book. */
    enum class Kind { PAGES, MINUTES, BOOKS, GENRE, RUN, CHUNK }

    data class Progress(val done: Int, val total: Int, val completed: LocalDate? = null) {
        val fraction: Double get() = if (completed != null) 1.0 else minOf(1.0, done.toDouble() / maxOf(1, total))
    }

    val picture: List<IconLayer>
        get() = when (kind) {
            Kind.PAGES -> IconData.mug
            Kind.MINUTES, Kind.RUN -> IconData.flame
            Kind.CHUNK, Kind.BOOKS -> IconData.tome
            Kind.GENRE -> if (genre == null || genre == Genre.MYSTERY) IconData.glass else genre.picture
        }
    val color: CoverColor
        get() = when (kind) {
            Kind.PAGES -> CoverColor.BLUE
            Kind.MINUTES -> CoverColor.AMBER
            Kind.RUN -> CoverColor.TOMATO
            Kind.BOOKS -> CoverColor.TEAL
            Kind.CHUNK -> CoverColor.GREEN
            Kind.GENRE -> CoverColor.PLUM
        }
    val summary: String
        get() = when (kind) {
            Kind.PAGES -> "Read ${amount.of("page")}"
            Kind.MINUTES -> "Read or listen for ${amount.of("minute")}"
            Kind.BOOKS -> "Finish ${amount.of("book")}"
            Kind.GENRE -> "Finish ${amount.of("${genre?.title?.lowercase() ?: "genre"} book")}"
            Kind.RUN -> "Meet your goal ${amount.of("day")} in a row"
            Kind.CHUNK -> "Finish a book over $CHUNK_PAGES pages"
        }

    fun count(progress: Progress): String {
        val noun = when (kind) {
            Kind.PAGES, Kind.CHUNK -> "page"
            Kind.MINUTES -> "minute"
            Kind.RUN -> "day"
            Kind.BOOKS, Kind.GENRE -> "book"
        }
        return "${progress.done} of ${progress.total.of(noun)}"
    }

    fun isOpen(progress: Progress, today: LocalDate) = progress.completed == null && today <= to

    fun progress(stats: Stats, books: List<BookInfo>): Progress {
        if (from > to) return Progress(0, amount)
        val days = generateSequence(from) { it.plusDays(1) }.takeWhile { it <= to }
        return when (kind) {
            Kind.PAGES, Kind.MINUTES -> {
                var sum = 0
                var completed: LocalDate? = null
                for (day in days) {
                    sum += stats.entries(day).sumOf { if (kind == Kind.PAGES) it.pages else it.seconds }
                    if (completed == null && (if (kind == Kind.PAGES) sum else sum / 60) >= amount) completed = day
                }
                Progress(if (kind == Kind.PAGES) sum else sum / 60, amount, completed)
            }
            Kind.RUN -> {
                var run = 0
                var best = 0
                var completed: LocalDate? = null
                for (day in days) {
                    if (stats.isFull(day)) run++ else if (!stats.isRestDay(day)) run = 0
                    best = maxOf(best, run)
                    if (completed == null && run >= amount) completed = day
                }
                Progress(if (completed == null) run else best, amount, completed)
            }
            Kind.BOOKS, Kind.GENRE -> {
                val finishes = books.filter { kind == Kind.BOOKS || it.genre == genre }
                    .flatMap { it.finishes }.filter { it in from..to }.sorted()
                Progress(finishes.size, amount, if (finishes.size >= amount) finishes[maxOf(0, amount - 1)] else null)
            }
            Kind.CHUNK -> {
                val long = books.filter { it.pages >= CHUNK_PAGES }
                val finished = long.flatMap { book -> book.finishes.map { it to book.pages } }
                    .filter { it.first in from..to }.minByOrNull { it.first }
                val furthest = long.filter { it.isReading }.maxByOrNull { it.page }
                if (finished != null) Progress(finished.second, finished.second, finished.first)
                else Progress(furthest?.page ?: 0, furthest?.pages ?: CHUNK_PAGES)
            }
        }
    }

    companion object {
        const val CHUNK_PAGES = 500

        fun presets(today: LocalDate): List<Challenge> = listOf(
            // Only the weekend counts, whenever it is started.
            Challenge(
                "Weekend binge", Kind.PAGES, 100,
                from = if (today.dayOfWeek == DayOfWeek.SUNDAY) today else today.with(TemporalAdjusters.nextOrSame(DayOfWeek.SATURDAY)),
                to = today.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY)),
            ),
            Challenge("Seven-day run", Kind.RUN, 7, from = today, to = today.plusDays(13)),
            Challenge("Chunkster", Kind.CHUNK, 1, from = today, to = today.plusDays(60)),
            Challenge("Mystery month", Kind.GENRE, 2, Genre.MYSTERY, from = today, to = today.plusDays(30)),
        )
    }
}

/** What challenges and badges need to know about a book. */
data class BookInfo(
    val pages: Int = 0,
    val page: Int = 0,
    val isReading: Boolean = false,
    val genre: Genre? = null,
    /** Finishes since it was added, so older history earns nothing. */
    val finishes: List<LocalDate> = emptyList(),
)

fun Log.bookInfos(zone: ZoneId): List<BookInfo> {
    val logged = entries.filter { it.finishedBook }.groupBy({ it.bookId }, { it.dayIn(zone) })
    return books.map { book ->
        val added = book.addedAt.toDay(zone)
        val finishes = (logged[book.id].orEmpty() + book.finishes.map { it.toDay(zone) }).distinct().filter { it >= added }
        BookInfo(if (book.isAudio) 0 else book.totalPages, book.currentPage, book.status == BookStatus.READING, book.genre, finishes)
    }
}

/** The lasting awards on the badge shelf, worked out from the log. */
data class Badge(val kind: Kind, val done: Int, val total: Int) {
    enum class Kind(val title: String, val how: String, val color: CoverColor) {
        FIRST_FINISH("First finish", "Finish a book.", CoverColor.AMBER),
        SEVEN_DAYS("Seven-day run", "Meet your daily goal seven days in a row.", CoverColor.TOMATO),
        TEN_HOURS("10 hours", "Read or listen for ten hours.", CoverColor.TEAL),
        WEEKEND("Weekend binge", "Read 100 pages over one weekend.", CoverColor.BLUE),
        THREE_BOOKS("3 books", "Finish three books.", CoverColor.PINK),
        MYSTERY_MONTH("Mystery month", "Finish two mysteries in one month.", CoverColor.PLUM),
        CHUNKSTER("Chunkster", "Finish a book over ${Challenge.CHUNK_PAGES} pages.", CoverColor.GREEN),
        EXPLORER("Genre explorer", "Finish books from five different genres.", CoverColor.AMBER),
    }

    val isEarned: Boolean get() = done >= total
    val picture: List<IconLayer>
        get() = when (kind) {
            Kind.FIRST_FINISH -> IconData.book
            Kind.SEVEN_DAYS -> IconData.fire
            Kind.TEN_HOURS -> IconData.phones
            Kind.WEEKEND -> IconData.cup
            Kind.THREE_BOOKS -> IconData.stack
            Kind.MYSTERY_MONTH -> IconData.lens
            Kind.CHUNKSTER -> IconData.thick
            Kind.EXPLORER -> IconData.compass
        }

    companion object {
        fun all(stats: Stats, books: List<BookInfo>): List<Badge> {
            val finishes = books.flatMap { it.finishes }
            var run = 0
            var best = 0
            var seconds = 0
            val weekends = HashMap<LocalDate, Int>()
            var previous: LocalDate? = null
            for (day in stats.readDays.sorted()) {
                val entries = stats.entries(day)
                seconds += entries.sumOf { it.seconds }
                // Rest days between two full days keep a run going.
                var gap = previous?.plusDays(1)
                while (gap != null && gap < day) {
                    if (!stats.isRestDay(gap)) run = 0
                    gap = gap.plusDays(1)
                }
                previous = day
                run = if (stats.isFull(day)) run + 1 else if (stats.isRestDay(day)) run else 0
                best = maxOf(best, run)
                if (day.dayOfWeek == DayOfWeek.SATURDAY || day.dayOfWeek == DayOfWeek.SUNDAY) {
                    val saturday = if (day.dayOfWeek == DayOfWeek.SATURDAY) day else day.minusDays(1)
                    weekends[saturday] = (weekends[saturday] ?: 0) + entries.sumOf { it.pages }
                }
            }
            val mysteries = books.filter { it.genre == Genre.MYSTERY }.flatMap { it.finishes }.groupBy { YearMonth.from(it) }
            val genres = books.filter { it.finishes.isNotEmpty() }.mapNotNull { it.genre }.toSet()
            val long = books.filter { it.pages >= Challenge.CHUNK_PAGES }
            val furthest = long.filter { it.isReading }.maxByOrNull { it.page }
            val chunk = when {
                long.any { it.finishes.isNotEmpty() } -> 1 to 1
                furthest != null -> furthest.page to furthest.pages
                else -> 0 to Challenge.CHUNK_PAGES
            }
            return Kind.entries.map { kind ->
                val (done, total) = when (kind) {
                    Kind.FIRST_FINISH -> minOf(1, finishes.size) to 1
                    Kind.SEVEN_DAYS -> minOf(7, best) to 7
                    Kind.TEN_HOURS -> minOf(10, seconds / 3600) to 10
                    Kind.WEEKEND -> minOf(100, weekends.values.maxOrNull() ?: 0) to 100
                    Kind.THREE_BOOKS -> minOf(3, finishes.size) to 3
                    Kind.MYSTERY_MONTH -> minOf(2, mysteries.values.maxOfOrNull { it.size } ?: 0) to 2
                    Kind.CHUNKSTER -> chunk
                    Kind.EXPLORER -> minOf(5, genres.size) to 5
                }
                Badge(kind, done, total)
            }
        }
    }
}
