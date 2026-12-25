package com.rainmaker07.readinglog.model

import java.time.LocalDate
import java.time.ZoneId
import kotlin.math.max
import kotlin.math.min

// Every change to the log goes through here, so pages, book progress and pictures always agree.

private fun Log.replacing(book: Book) = copy(books = books.map { if (it.id == book.id) book else it })

/** Gives back the new log and what was added, or null when there is nothing to log. */
fun Log.logging(
    book: Book?,
    pages: Int = 0,
    seconds: Int = 0,
    audioAdvance: Int = 0,
    note: String = "",
    date: Long = System.currentTimeMillis(),
    now: Long = System.currentTimeMillis(),
    zone: ZoneId = ZoneId.systemDefault(),
): Pair<Log, Entry>? {
    val isAudio = book?.isAudio == true
    var read = if (isAudio) 0 else max(0, pages)
    if (book != null && book.totalPages > 0) read = min(read, book.pagesLeft)
    var advance = if (isAudio) max(0, audioAdvance) else 0
    if (book != null && book.audioLength > 0) advance = min(advance, book.audioLeft)
    if (read <= 0 && seconds <= 0 && advance <= 0 && note.isEmpty()) return null

    val moved = book?.let { it.copy(currentPage = it.currentPage + read, audioPosition = it.audioPosition + advance) }
    val isFinished = moved != null &&
        (read > 0 && moved.totalPages > 0 && moved.currentPage >= moved.totalPages ||
            advance > 0 && moved.audioLength > 0 && moved.audioPosition >= moved.audioLength)
    val entry = Entry(
        date = date, addedAt = now, pages = read, seconds = max(0, seconds), note = note,
        color = book?.color ?: CoverColor.TOMATO, finishedBook = isFinished, isAudio = isAudio,
        audioAdvance = advance, bookId = book?.id,
    )
    // A day keeps the picture it was first filled with, even if more is added later.
    val day = date.toDay(zone)
    val kept = if (day in settings.dayPictures) settings
        else settings.copy(dayPictures = settings.dayPictures + (day to settings.picture))
    val next = copy(entries = entries + entry, settings = kept)
    return when {
        moved == null -> next
        isFinished -> next.replacing(moved.copy(status = BookStatus.FINISHED, finishedAt = date))
        else -> next.replacing(moved)
    } to entry
}

/** The quick buttons: minutes for an audiobook, otherwise whatever the goal counts. */
fun Log.quickAdding(amount: Int, now: Long = System.currentTimeMillis(), zone: ZoneId = ZoneId.systemDefault()): Pair<Log, Entry>? {
    val book = currentBook
    if (book?.isAudio == true) {
        return logging(book, seconds = amount * 60, audioAdvance = Math.round(amount * 60 * book.speed).toInt(), date = now, now = now, zone = zone)
    }
    // Pages need a book to belong to; minutes can stand alone.
    if (settings.unit == GoalUnit.PAGES) return if (book == null) null else logging(book, pages = amount, date = now, now = now, zone = zone)
    return logging(book, seconds = amount * 60, date = now, now = now, zone = zone)
}

fun Log.deleting(entry: Entry): Log {
    val next = copy(entries = entries.filter { it.id != entry.id })
    val book = book(entry.bookId) ?: return next
    val back = book.copy(
        currentPage = max(0, book.currentPage - entry.pages),
        audioPosition = max(0, book.audioPosition - entry.audioAdvance),
    )
    return next.replacing(if (entry.finishedBook) back.copy(status = BookStatus.READING, finishedAt = null) else back)
}

/** Removes a book but keeps what was logged for it, in the book's colour. */
fun Log.deleting(book: Book): Log = copy(
    books = books.filter { it.id != book.id },
    entries = entries.map { if (it.bookId == book.id) it.copy(bookId = null, color = book.color) else it },
)

/** Takes back whatever was logged last for today. */
fun Log.undoingLast(today: LocalDate, zone: ZoneId = ZoneId.systemDefault()): Log {
    val last = entries.filter { it.date.toDay(zone) >= today }.maxWithOrNull(compareBy<Entry>({ it.addedAt }, { it.date })) ?: return this
    return deleting(last)
}
