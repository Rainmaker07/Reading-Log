package com.rainmaker07.readinglog

import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.Entry
import com.rainmaker07.readinglog.model.Genre
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.model.ReadingSettings
import com.rainmaker07.readinglog.model.earnedFeats
import com.rainmaker07.readinglog.model.featProgress
import com.rainmaker07.readinglog.model.notingFeats
import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.LocalDateTime
import java.time.ZoneOffset

class FeatsTests {
    private fun at(year: Int, month: Int, day: Int, hour: Int = 12) =
        LocalDateTime.of(year, month, day, hour, 0).toInstant(ZoneOffset.UTC).toEpochMilli()

    private fun reading(date: Long, book: String? = null, seconds: Int = 60, isAudio: Boolean = false) =
        Entry(date = date, addedAt = date, seconds = seconds, bookId = book, isAudio = isAudio)

    @Test fun nightsCountFromTheStartAndLifetimeOnesFromBefore() {
        val book = Book(title = "Emma", genre = Genre.MYSTERY, status = BookStatus.FINISHED, finishedAt = at(2026, 4, 1))
        val log = Log(
            listOf(book),
            listOf(
                reading(at(2026, 1, 1), book.id, 26 * 3600, true), reading(at(2026, 3, 1, 23)),
                reading(at(2027, 3, 1, 23)), reading(at(2027, 3, 2, 1)), reading(at(2027, 3, 3, 6)),
            ),
            ReadingSettings(featsSince = at(2027, 1, 1)),
        )
        val done = log.featProgress(ZoneOffset.UTC)
        assertEquals(1, done[Picture.BAT])
        assertEquals(1, done[Picture.ROOSTER])
        assertEquals(26, done[Picture.WHALE])
        assertEquals(1, done[Picture.TORTOISE])
        assertEquals(1, done[Picture.RAVEN])
        assertEquals(setOf(Picture.WHALE, Picture.TORTOISE), earnedFeats(done))
    }

    @Test fun finishingABookYouHadGivenUpOn() {
        val book = Book(title = "Ulysses", totalPages = 700, currentPage = 90).stopped()
        val noted = Log(listOf(book)).notingFeats(at(2027, 5, 1))
        val finished = noted.copy(books = listOf(book.copy(status = BookStatus.FINISHED, finishedAt = at(2027, 5, 9))))
        assertEquals(1, finished.featProgress(ZoneOffset.UTC)[Picture.KANGAROO])
        assertEquals(noted.settings, ReadingSettings.fromJson(noted.settings.toJson()))
    }
}
