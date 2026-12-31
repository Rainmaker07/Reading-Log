package com.rainmaker07.readinglog.model

import java.time.LocalDate
import kotlin.math.max
import kotlin.math.min

/** A book found in one of the catalogues. */
data class FoundBook(
    val id: String,
    val title: String,
    val author: String,
    val pages: Int,
    val year: Int? = null,
    /** An Open Library cover. */
    val coverId: Long? = null,
    /** A cover kept anywhere else. */
    val coverUrl: String? = null,
    val audioMinutes: Int = 0,
    val genre: Genre? = null,
    val source: String = "Open Library",
    /** The language's English name, where the catalogue says. */
    val language: String? = null,
) {
    val isAudio: Boolean get() = audioMinutes > 0
    val hasCover: Boolean get() = coverId != null || coverUrl != null
}

/** What is typed into the book form. Empty number fields are null. */
data class BookDraft(
    val title: String = "",
    val author: String = "",
    val totalPages: Int? = null,
    val currentPage: Int? = null,
    val color: CoverColor = CoverColor.entries.random(),
    val format: BookFormat = BookFormat.PRINT,
    val hours: Int? = null,
    val minutes: Int? = null,
    val placeHours: Int? = null,
    val placeMinutes: Int? = null,
    val speed: Double = 1.0,
    val status: BookStatus = BookStatus.READING,
    val hasTarget: Boolean = false,
    val target: LocalDate = LocalDate.now().plusDays(30),
    val found: FoundBook? = null,
    val genre: Genre? = null,
) {
    // Typed numbers are kept to a sensible size, since huge ones would overflow.
    val pageCount: Int get() = (totalPages ?: 0).coerceIn(0, 20_000)
    val page: Int get() = (currentPage ?: 0).coerceIn(0, pageCount)
    val audioLength: Int get() = seconds(hours, minutes)
    val audioPosition: Int get() = min(audioLength, seconds(placeHours, placeMinutes))
    /** The length only has to be known while you are reading. */
    val isValid: Boolean
        get() = title.isNotBlank() && (status != BookStatus.READING || if (format == BookFormat.AUDIO) audioLength > 0 else pageCount > 0)

    /** Pages or minutes a day to finish by the chosen date. */
    fun dailyNeed(today: LocalDate): String {
        val isAudio = format == BookFormat.AUDIO
        val left = if (isAudio) kotlin.math.ceil((audioLength - audioPosition) / speed / 60).toInt() else pageCount - page
        return Stats.perDay(left, target, today).of(if (isAudio) "minute" else "page") + " a day"
    }

    /** Taking a finished book off the shelf means reading it again. */
    fun fromTheStart() = copy(currentPage = 0, placeHours = 0, placeMinutes = 0)

    companion object {
        private fun seconds(hours: Int?, minutes: Int?) =
            max(0, hours ?: 0).coerceAtMost(999) * 3600 + max(0, minutes ?: 0).coerceAtMost(999) * 60

        fun of(found: FoundBook) = BookDraft(
            title = found.title, author = found.author, totalPages = found.pages.takeIf { it > 0 }, found = found, genre = found.genre,
            format = if (found.isAudio) BookFormat.AUDIO else BookFormat.PRINT,
            hours = if (found.isAudio) found.audioMinutes / 60 else null,
            minutes = if (found.isAudio) found.audioMinutes % 60 else null,
        )

        fun of(book: Book) = BookDraft(
            title = book.title,
            author = book.author,
            totalPages = book.totalPages.takeIf { it > 0 },
            currentPage = book.currentPage,
            color = book.color,
            format = book.format,
            hours = if (book.audioLength > 0) book.audioLength / 3600 else null,
            minutes = if (book.audioLength > 0) book.audioLength / 60 % 60 else null,
            placeHours = book.audioPosition / 3600,
            placeMinutes = book.audioPosition / 60 % 60,
            speed = book.speed,
            status = book.status,
            hasTarget = book.targetDate != null,
            target = book.targetDate ?: LocalDate.now().plusDays(30),
            genre = book.genre,
        )
    }
}

/** Writes a draft to the book with this id, or to a new one. */
fun Log.saving(draft: BookDraft, bookId: String?, cover: String? = null, now: Long = System.currentTimeMillis()): Pair<Log, Book> {
    val old = book(bookId)
    val start = old ?: Book(title = "", addedAt = now)
    var book = start.copy(
        title = draft.title.trim(),
        author = draft.author.trim(),
        totalPages = draft.pageCount,
        color = draft.color,
        format = draft.format,
        audioLength = if (draft.format == BookFormat.AUDIO) draft.audioLength else 0,
        speed = draft.speed,
        status = draft.status,
        cover = cover ?: start.cover,
        genre = draft.genre,
    )
    // Taking it off the shelf keeps the date it was finished.
    if (old?.status == BookStatus.FINISHED && draft.status != BookStatus.FINISHED) book = book.copy(pastFinishes = old.finishes)
    book = when (draft.status) {
        BookStatus.FINISHED -> book.copy(
            currentPage = book.totalPages,
            audioPosition = book.audioLength,
            finishedAt = if (old?.status == BookStatus.FINISHED) old.finishedAt else now,
        )
        BookStatus.READING -> book.copy(
            rereadFrom = if (old?.status == BookStatus.FINISHED) now else book.rereadFrom,
            currentPage = draft.page,
            // The fields only hold whole minutes, so leave the exact place alone unless they changed.
            audioPosition = if (book.audioPosition / 60 != draft.audioPosition / 60) draft.audioPosition else book.audioPosition,
            finishedAt = null,
        )
        BookStatus.STOPPED -> book.copy(
            currentPage = draft.page,
            audioPosition = if (book.audioPosition / 60 != draft.audioPosition / 60) draft.audioPosition else book.audioPosition,
            finishedAt = null,
        )
        BookStatus.WANT_TO_READ -> book.copy(finishedAt = null)
    }
    // Nothing is left to log at the end, so it belongs on the shelf.
    if (book.status == BookStatus.READING && book.progress >= 1) book = book.copy(status = BookStatus.FINISHED, finishedAt = now)
    val isReading = book.status == BookStatus.READING
    book = book.copy(targetDate = if (draft.hasTarget && isReading) draft.target else null)
    // Starting a book makes it the one the quick buttons add to.
    val isStarting = isReading && old?.status != BookStatus.READING
    return copy(
        books = if (old == null) books + book else books.map { if (it.id == book.id) book else it },
        settings = if (isStarting) settings.copy(currentBookId = book.id) else settings,
    ) to book
}
