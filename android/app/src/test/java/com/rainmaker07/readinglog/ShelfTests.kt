package com.rainmaker07.readinglog

import com.rainmaker07.readinglog.model.Backup
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.Entry
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.model.Session
import com.rainmaker07.readinglog.model.finishedIn
import com.rainmaker07.readinglog.model.split
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.LocalDateTime
import java.time.ZoneOffset

class ShelfTests {
    private fun at(month: Int, day: Int, hour: Int = 12, minute: Int = 0) =
        LocalDateTime.of(2026, month, day, hour, minute).toInstant(ZoneOffset.UTC).toEpochMilli()

    @Test fun readingAgainKeepsTheEarlierFinish() {
        val book = Book(title = "Emma", totalPages = 400, currentPage = 400, status = BookStatus.FINISHED, finishedAt = at(2, 1))
        val again = book.readAgain()
        assertEquals(0, again.currentPage)
        assertEquals(listOf(at(2, 1)), again.finishes)
        val twice = again.copy(status = BookStatus.FINISHED, finishedAt = at(5, 1))
        assertEquals(2, listOf(twice).finishedIn(2026, ZoneOffset.UTC).size)
    }

    @Test fun stoppingKeepsThePlace() {
        val book = Book(title = "Ulysses", totalPages = 700, currentPage = 90).stopped()
        assertEquals(BookStatus.STOPPED, book.status)
        assertEquals(90, book.currentPage)
        assertEquals(emptyList<Long>(), book.finishes)
    }

    @Test fun aSessionPastMidnightCountsForBothDays() {
        val parts = Session("a", "Emma", false, runningSince = at(6, 9, 23, 20)).parts(at(6, 10, 0, 20), ZoneOffset.UTC)
        assertEquals(listOf(2400, 1200), parts.map { it.seconds })
        assertEquals(listOf(20, 11), split(31, parts.map { it.seconds }))
    }

    @Test fun aBackupHoldsEverything() {
        val book = Book(
            title = "Emma", author = "Jane Austen", totalPages = 400, status = BookStatus.STOPPED, rating = 3.5,
            pastFinishes = listOf(at(1, 1)), cover = "abc.jpg",
        )
        val log = Log(listOf(book), listOf(Entry(date = at(3, 1), addedAt = at(3, 1), note = "Hm", bookId = book.id, isQuote = true, quotePage = 7)))
        val back = Backup.of(Backup.text(log) { byteArrayOf(1, 2, 3) })!!
        assertEquals(log.books, back.log.books)
        assertEquals(log.entries, back.log.entries)
        assertEquals(listOf<Byte>(1, 2, 3), back.covers.getValue("abc.jpg").toList())
        assertNull(Backup.of("{}"))
        assertNull(Backup.of("nonsense"))
    }
}
