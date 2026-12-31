package com.rainmaker07.readinglog

import com.rainmaker07.readinglog.data.Reminders
import com.rainmaker07.readinglog.model.*
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime

private val utc: ZoneId = ZoneId.of("UTC")
private fun june(d: Int) = LocalDate.of(2026, 6, d)
private fun at(d: Int, hour: Int) = june(d).atTime(hour, 0).atZone(utc).toInstant().toEpochMilli()
private fun info(d: Int, hour: Int, pages: Int, book: String) = EntryInfo(june(d), at(d, hour), pages, 0, book, CoverColor.TEAL)

class RecapTest {
    @Test fun addsUpAMonth() {
        val stats = Stats(listOf(info(1, 20, 12, "a"), info(2, 20, 30, "b"), info(4, 8, 5, "a")), ReadingSettings(pagesGoal = 10))
        val recap = Recap.of(stats, utc, june(1), june(1).plusMonths(1), june(5))
        assertEquals(47, recap.pages)
        assertEquals(3, recap.daysRead)
        assertEquals(5, recap.daysInTime)
        assertEquals(2, recap.fullDays)
        assertEquals(june(2), recap.bestDay?.date)
        assertEquals(Recap.TimeOfDay.EVENING, recap.favouriteTime)
        assertEquals("b", recap.topBookId)
        assertEquals(listOf(Recap.BookTime("b", 30, 0), Recap.BookTime("a", 17, 0)), recap.books)
    }
}

class ReminderTest {
    @Test fun ringsTodayIfTheTimeIsStillToCome() {
        val noon = ZonedDateTime.of(2026, 6, 3, 12, 0, 0, 0, utc)
        assertEquals(june(3).atTime(20, 30).atZone(utc), Reminders.next(noon, 20 * 60 + 30))
        assertEquals(june(4).atTime(9, 0).atZone(utc), Reminders.next(noon, 9 * 60))
    }

    @Test fun quietOnceYouHaveReadAndOnRestDays() {
        val evening = ZonedDateTime.of(2026, 6, 3, 20, 30, 0, 0, utc)
        val log = Log(settings = ReadingSettings(reminder = 20 * 60 + 30))
        assertTrue(Reminders.isWanted(log, utc, evening))
        assertFalse(Reminders.isWanted(log.copy(entries = listOf(Entry(date = at(3, 9), addedAt = at(3, 9), pages = 3))), utc, evening))
        assertFalse(Reminders.isWanted(log.copy(settings = log.settings.copy(restDays = setOf(june(3)))), utc, evening))
    }
}
