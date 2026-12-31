package com.rainmaker07.readinglog.model

import com.rainmaker07.readinglog.data.OpenLibrary
import java.text.Normalizer
import java.time.LocalDate
import java.time.ZoneId

/** A table with a header row, as spreadsheets and book sites export it. */
class Csv(text: String) {
    val columns: List<String>
    /** Each row by column name, in small letters. */
    val rows: List<Map<String, String>>

    init {
        val lines = split(text)
        columns = lines.firstOrNull()?.map { it.trim().lowercase() }.orEmpty()
        rows = lines.drop(1).filter { line -> line.any { it.isNotEmpty() } }.map { columns.zip(it).toMap() }
    }

    companion object {
        /** Quoted fields may hold commas, line breaks and doubled quotes. */
        fun split(text: String): List<List<String>> {
            val lines = mutableListOf<List<String>>()
            var line = mutableListOf<String>()
            val field = StringBuilder()
            var isQuoted = false
            var i = if (text.startsWith('\uFEFF')) 1 else 0
            fun endField() {
                line.add(field.toString())
                field.clear()
            }
            while (i < text.length) {
                val c = text[i++]
                if (isQuoted) {
                    if (c != '"') field.append(c)
                    else if (text.getOrNull(i) == '"') field.append(text[i++])
                    else isQuoted = false
                    continue
                }
                when {
                    c == '"' && field.isEmpty() -> isQuoted = true
                    c == ',' -> endField()
                    c == '\r' -> {}
                    c == '\n' -> {
                        endField()
                        lines.add(line)
                        line = mutableListOf()
                    }
                    else -> field.append(c)
                }
            }
            if (field.isNotEmpty() || line.isNotEmpty()) {
                endField()
                lines.add(line)
            }
            return lines
        }
    }
}

/**
 * Knows the books it has been given, so that no book is taken twice. The two sites write
 * series, subtitles, initials and editions differently.
 */
class BookShelf {
    private val isbns = HashSet<String>()
    private val titles = HashSet<String>()
    /** The titles of books with a subtitle, without it. */
    private val short = HashSet<String>()

    /** False if the book was there already. */
    fun add(title: String, author: String, isbn: String?): Boolean {
        // Goodreads adds the series, as in "Dune (Dune, #1)".
        val name = title.replace(SERIES, "")
        val main = name.substringBefore(':')
        val by = plain(author)
        val full = "${plain(name)}|$by"
        val start = "${plain(main)}|$by"
        // A subtitle may be missing on one side, but two different ones are two books.
        val hasSubtitle = main != name
        val isKnown = isbn != null && isbn in isbns || full in titles || full in short || hasSubtitle && start in titles
        if (isbn != null) isbns.add(isbn)
        titles.add(full)
        if (hasSubtitle) short.add(start)
        return !isKnown
    }

    private companion object {
        val SERIES = Regex("""\s*\([^()]*#[^()]*\)\s*$""")
        val ACCENTS = Regex("""\p{Mn}+""")

        /** Only the letters and numbers, so spacing, punctuation and accents don't count. */
        fun plain(text: String) = Normalizer.normalize(text.replace("&", "and"), Normalizer.Form.NFD)
            .replace(ACCENTS, "").lowercase().filter { it.isLetterOrDigit() }
    }
}

/** Books from a Goodreads or StoryGraph export. */
data class BookImport(
    val source: String,
    val items: List<Item>,
) {
    data class Item(
        val title: String,
        val author: String,
        val isbn: String? = null,
        val pages: Int = 0,
        val isAudio: Boolean = false,
        val status: BookStatus = BookStatus.FINISHED,
        /** The last time it was finished, or null when the file doesn't say. */
        val finished: LocalDate? = null,
        /** The times it was finished before that. */
        val earlier: List<LocalDate> = emptyList(),
        val added: LocalDate? = null,
        val rating: Double = 0.0,
        val review: String = "",
    )

    /** The books that are not in the library yet. */
    fun new(books: List<Book>): List<Item> {
        val mine = BookShelf()
        for (book in books) mine.add(book.title, book.author, book.isbn)
        return items.filter { mine.add(it.title, it.author, it.isbn) }
    }

    companion object {
        /** Null if this is not an export from either site. */
        fun of(text: String): BookImport? {
            val table = Csv(text)
            val (source, read) = when {
                "exclusive shelf" in table.columns -> "Goodreads" to ::goodreads
                "read status" in table.columns -> "StoryGraph" to ::storyGraph
                else -> return null
            }
            val seen = BookShelf()
            val items = mutableListOf<Item>()
            for (row in table.rows) {
                if (row["title"].isNullOrEmpty()) continue
                var item = read(row)
                // A date on a book that was given up on is not a finish.
                if (item.status == BookStatus.STOPPED) item = item.copy(finished = null, earlier = emptyList())
                if (seen.add(item.title, item.author, item.isbn)) items.add(item)
            }
            return BookImport(source, items)
        }

        private fun goodreads(row: Map<String, String>): Item {
            val finished = date(row["date read"])
            val shelf = row["exclusive shelf"].orEmpty()
            val status = when {
                shelf == "read" -> BookStatus.FINISHED
                shelf == "currently-reading" -> BookStatus.READING
                shelf == "to-read" -> BookStatus.WANT_TO_READ
                // People name their own shelves on Goodreads.
                listOf("not-finish", "unfinished", "dnf", "abandon", "gave-up").any { it in shelf } -> BookStatus.STOPPED
                finished == null -> BookStatus.WANT_TO_READ
                else -> BookStatus.FINISHED
            }
            return Item(
                title = clean(row["title"]), author = clean(row["author"]), isbn = isbn(row["isbn13"]) ?: isbn(row["isbn"]),
                pages = row["number of pages"]?.toIntOrNull() ?: 0, isAudio = "audi" in row["binding"].orEmpty().lowercase(),
                status = status, finished = finished, added = date(row["date added"]),
                rating = rating(row["my rating"]), review = plain(row["my review"]),
            )
        }

        private fun storyGraph(row: Map<String, String>): Item {
            val status = when (row["read status"]) {
                "read" -> BookStatus.FINISHED
                "currently-reading" -> BookStatus.READING
                "did-not-finish" -> BookStatus.STOPPED
                else -> BookStatus.WANT_TO_READ
            }
            // Each read is "start-end" or just the end, with commas between reads.
            val dates = row["dates read"].orEmpty().split(',').mapNotNull { date(it.substringAfterLast('-')) }.distinct().sorted()
            val finished = dates.lastOrNull() ?: date(row["last date read"])
            return Item(
                title = clean(row["title"]), author = clean(row["authors"]?.substringBefore(',')), isbn = isbn(row["isbn/uid"]),
                isAudio = "audio" in row["format"].orEmpty().lowercase(), status = status, finished = finished,
                earlier = dates.dropLast(1), added = date(row["date added"]), rating = rating(row["star rating"]), review = plain(row["review"]),
            )
        }

        private fun clean(text: String?) = text.orEmpty().replace(Regex("""\s+"""), " ").trim()

        /** Goodreads writes numbers as ="0141439580" so spreadsheets leave them alone. */
        private fun isbn(text: String?) = OpenLibrary.isbn(text.orEmpty().filter { it != '=' && it != '"' })

        private fun rating(text: String?) = (text?.toDoubleOrNull() ?: 0.0).coerceIn(0.0, 5.0)

        /** Reviews come with a little HTML. */
        private fun plain(text: String?): String {
            var plain = text.orEmpty().replace(Regex("""<br\s*/?>|</(p|div)>"""), "\n").replace(Regex("<[^>]+>"), "")
            for ((code, letter) in listOf("&nbsp;" to " ", "&quot;" to "\"", "&#39;" to "'", "&lt;" to "<", "&gt;" to ">", "&amp;" to "&")) {
                plain = plain.replace(code, letter)
            }
            return plain.trim()
        }

        /** Reads 2024/03/09 and 2024-03-09. A date may stop after the year or month. */
        fun date(text: String?): LocalDate? {
            val parts = text.orEmpty().trim().split('/', '-').map { it.toIntOrNull() ?: return null }
            val year = parts[0]
            val month = parts.getOrElse(1) { 1 }
            val day = parts.getOrElse(2) { 1 }
            if (parts.size > 3 || year !in 1000..9999 || month !in 1..12 || day !in 1..31) return null
            // A day past the end of the month becomes its last day.
            val first = LocalDate.of(year, month, 1)
            return first.withDayOfMonth(minOf(day, first.lengthOfMonth()))
        }
    }
}

/** Adds them, newest first in the file's own order. Covers and missing page counts follow later. */
fun Log.importing(items: List<BookImport.Item>, now: Long = System.currentTimeMillis(), zone: ZoneId = ZoneId.systemDefault()): Log {
    val added = items.sortedByDescending { it.added ?: LocalDate.MIN }.mapIndexed { i, item ->
        val pages = if (item.isAudio) 0 else item.pages.coerceIn(0, 20_000)
        val isFinished = item.status == BookStatus.FINISHED
        fun noon(day: LocalDate) = day.atTime(12, 0).atZone(zone).toInstant().toEpochMilli()
        Book(
            title = item.title, author = item.author, totalPages = pages, currentPage = if (isFinished) pages else 0,
            color = CoverColor.of(i % CoverColor.entries.size), status = item.status,
            format = if (item.isAudio) BookFormat.AUDIO else BookFormat.PRINT,
            // Added now, so older reads don't earn pictures.
            addedAt = now - i,
            finishedAt = if (isFinished) item.finished?.let(::noon) else null,
            // A book that is being read again keeps every earlier finish.
            pastFinishes = (item.earlier + listOfNotNull(item.finished.takeUnless { isFinished })).map(::noon),
            isbn = item.isbn, rating = item.rating, review = item.review, needsDetails = true,
        )
    }
    return copy(books = books + added)
}
