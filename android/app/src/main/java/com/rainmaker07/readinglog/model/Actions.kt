package com.rainmaker07.readinglog.model

import java.time.LocalDate
import java.time.ZoneId
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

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
    movesBook: Boolean = true,
    isQuote: Boolean = false,
    quotePage: Int = 0,
): Pair<Log, Entry>? {
    val isAudio = book?.isAudio == true
    var read = if (isAudio) 0 else max(0, pages)
    if (book != null && movesBook && book.totalPages > 0) read = min(read, book.pagesLeft)
    var advance = if (isAudio && movesBook) max(0, audioAdvance) else 0
    if (book != null && book.audioLength > 0) advance = min(advance, book.audioLeft)
    if (read <= 0 && seconds <= 0 && advance <= 0 && note.isEmpty()) return null

    val moved = book?.takeIf { movesBook }?.let { it.copy(currentPage = it.currentPage + read, audioPosition = it.audioPosition + advance) }
    val isFinished = moved != null &&
        (read > 0 && moved.totalPages > 0 && moved.currentPage >= moved.totalPages ||
            advance > 0 && moved.audioLength > 0 && moved.audioPosition >= moved.audioLength)
    val entry = Entry(
        date = date, addedAt = now, pages = read, seconds = max(0, seconds), note = note,
        color = book?.color ?: CoverColor.TOMATO, finishedBook = isFinished, isAudio = isAudio,
        audioAdvance = advance, bookId = book?.id, day = date.toDay(zone), movesBook = movesBook,
        isQuote = isQuote && note.isNotEmpty(), quotePage = if (isQuote) quotePage.coerceIn(0, 20_000) else 0,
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

fun Log.deleting(entry: Entry, zone: ZoneId = ZoneId.systemDefault()): Log {
    val next = copy(entries = entries.filter { it.id != entry.id })
    val book = book(entry.bookId) ?: return next
    if (!book.isAt(entry)) {
        // From an earlier read: only that finish goes with it.
        if (!entry.finishedBook) return next
        return next.replacing(book.copy(pastFinishes = book.pastFinishes.filter { it.toDay(zone) != entry.dayIn(zone) }))
    }
    val back = book.copy(
        currentPage = max(0, book.currentPage - entry.pages),
        audioPosition = max(0, book.audioPosition - entry.audioAdvance),
    )
    val wasFinish = entry.finishedBook && book.status == BookStatus.FINISHED
    return next.replacing(if (wasFinish) back.copy(status = BookStatus.READING, finishedAt = null) else back)
}

/** Corrects an entry. The bookmark moves by the difference, if this entry moved it. */
fun Log.editing(
    entry: Entry,
    pages: Int,
    seconds: Int,
    date: Long,
    note: String,
    isQuote: Boolean,
    quotePage: Int,
    zone: ZoneId = ZoneId.systemDefault(),
): Log {
    var read = if (entry.isAudio) 0 else max(0, pages)
    val time = max(0, seconds)
    var advance = entry.audioAdvance
    var isFinish = entry.finishedBook
    var log = this
    val book = book(entry.bookId)
    if (book != null && book.isAt(entry)) {
        if (book.totalPages > 0) read = min(read, entry.pages + book.pagesLeft)
        if (entry.isAudio && time != entry.seconds) {
            advance = (time * book.speed).roundToInt()
            if (book.audioLength > 0) advance = min(advance, entry.audioAdvance + book.audioLeft)
        }
        var moved = book.copy(
            currentPage = max(0, book.currentPage + read - entry.pages),
            audioPosition = max(0, book.audioPosition + advance - entry.audioAdvance),
        )
        val reachedEnd = (read > entry.pages && moved.totalPages > 0 && moved.currentPage >= moved.totalPages) ||
            (advance > entry.audioAdvance && moved.audioLength > 0 && moved.audioPosition >= moved.audioLength)
        if (reachedEnd) {
            moved = moved.copy(status = BookStatus.FINISHED, finishedAt = date)
            isFinish = true
        } else if (isFinish && moved.status == BookStatus.FINISHED) {
            if (moved.progress < 1 && (read < entry.pages || advance < entry.audioAdvance)) {
                moved = moved.copy(status = BookStatus.READING, finishedAt = null)
                isFinish = false
            } else if (date != entry.date) moved = moved.copy(finishedAt = date)
        }
        log = replacing(moved)
    }
    val changed = entry.copy(
        date = date, day = if (date != entry.date) date.toDay(zone) else entry.day, pages = read, seconds = time, note = note,
        isQuote = isQuote && note.isNotEmpty(), quotePage = if (isQuote) quotePage.coerceIn(0, 20_000) else 0,
        audioAdvance = advance, finishedBook = isFinish,
    )
    return log.copy(entries = log.entries.map { if (it.id == entry.id) changed else it })
}

/** Removes a book but keeps what was logged for it, in the book's colour. */
fun Log.deleting(book: Book): Log = copy(
    books = books.filter { it.id != book.id },
    entries = entries.map { if (it.bookId == book.id) it.copy(bookId = null, color = book.color) else it },
)

/** Takes back whatever was logged last for today. */
fun Log.undoingLast(today: LocalDate, zone: ZoneId = ZoneId.systemDefault()): Log {
    val last = entries.filter { it.dayIn(zone) >= today }.maxWithOrNull(compareBy<Entry>({ it.addedAt }, { it.date })) ?: return this
    return deleting(last)
}

/**
 * Logs a session, with an entry for each day it ran on. The note goes with the last one.
 * Gives back the new log and the entry that finished the book, or else the last one.
 */
fun Log.logging(
    parts: List<SessionPart>,
    bookId: String?,
    pages: Int,
    audioAdvance: Int,
    note: String,
    zone: ZoneId = ZoneId.systemDefault(),
    isQuote: Boolean = false,
    quotePage: Int = 0,
): Pair<Log, Entry>? {
    val shares = parts.map { it.seconds }
    val read = split(pages, shares)
    val heard = split(audioAdvance, shares)
    var log = this
    val added = mutableListOf<Entry>()
    for ((i, part) in parts.withIndex()) {
        val isLast = i == parts.lastIndex
        val result = log.logging(
            log.book(bookId), read[i], part.seconds, heard[i], if (isLast) note else "", part.date, zone = zone,
            isQuote = isLast && isQuote, quotePage = if (isLast) quotePage else 0,
        ) ?: continue
        log = result.first
        added.add(result.second)
    }
    val last = added.lastOrNull { it.finishedBook } ?: added.lastOrNull() ?: return null
    return log to last
}

/** A quote or note on its own, without any reading. */
fun Log.noting(book: Book, note: String, isQuote: Boolean, page: Int, now: Long = System.currentTimeMillis()): Log = copy(
    entries = entries + Entry(
        date = now, addedAt = now, note = note, color = book.color, isAudio = book.isAudio, bookId = book.id,
        isQuote = isQuote, quotePage = if (isQuote) page.coerceIn(0, 20_000) else 0, day = now.toDay(ZoneId.systemDefault()),
    ),
)
