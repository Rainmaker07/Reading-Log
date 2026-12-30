package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookFormat
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.Challenge
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.Entry
import com.rainmaker07.readinglog.model.Genre
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.model.ReadingSettings
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId

/** The same made-up log as the iPhone app's DemoData.swift, for tests and screenshots. */
object SampleLog {
    fun make(picture: String, isAudio: Boolean): Log {
        val zone = ZoneId.systemDefault()
        val today = LocalDate.now(zone)
        val now = System.currentTimeMillis()
        val midnight = today.atStartOfDay(zone).toInstant().toEpochMilli()
        fun moment(daysAgo: Int, minute: Int): Long =
            if (daysAgo == 0) maxOf(midnight + minute, now - (60 - minute) * 1000L)
            else today.minusDays(daysAgo.toLong()).atTime(LocalTime.of(20, minute)).atZone(zone).toInstant().toEpochMilli()

        val main = Book("main", "Middlemarch", "George Eliot", 904, 392, CoverColor.TOMATO, targetDate = today.plusDays(20), addedAt = now, genre = Genre.CLASSICS)
        val moon = Book("moon", "The Moonstone", "Wilkie Collins", 528, 375, CoverColor.TEAL, addedAt = now - 1_000_000, genre = Genre.MYSTERY)
        val next = Book("next", "Persuasion", "Jane Austen", 249, color = CoverColor.BLUE, status = BookStatus.WANT_TO_READ)
        val audio = Book(
            "audio", "North and South", "Elizabeth Gaskell", color = CoverColor.PLUM, format = BookFormat.AUDIO,
            audioLength = 18 * 3600 + 25 * 60, audioPosition = 6 * 3600 + 40 * 60, speed = 1.25, addedAt = now - 2_000_000,
        )
        val finished = listOf(
            Triple("Emma", "Jane Austen", 474), Triple("Dracula", "Bram Stoker", 418), Triple("Walden", "H. D. Thoreau", 352),
            Triple("Villette", "Charlotte Brontë", 573), Triple("Cranford", "Elizabeth Gaskell", 257), Triple("Kim", "Rudyard Kipling", 366),
            Triple("Silas Marner", "George Eliot", 221), Triple("Jane Eyre", "Charlotte Brontë", 532),
        ).mapIndexed { i, (title, author, pages) ->
            Book(
                "done$i", title, author, pages, pages, CoverColor.entries[(i + 1) % CoverColor.entries.size],
                BookStatus.FINISHED, addedAt = moment(i * 3 + 14, 0), finishedAt = moment(i * 3, 0),
            )
        }
        val amounts = listOf(14 to 18, 20 to 12, 30 to 25, 0 to 0, 26 to 30, 35 to 20, 12 to 18, 22 to 28, 50 to 0, 8 to 30, 24 to 26)
        val entries = amounts.flatMapIndexed { back, (first, second) ->
            listOf(Triple(moon, first, 0), Triple(main, second, 30)).filter { it.second > 0 }.map { (book, pages, minute) ->
                val date = moment(back, minute)
                Entry(date = date, addedAt = date, pages = pages, seconds = pages * 85, color = book.color, bookId = book.id)
            }
        }
        return Log(
            listOf(main, moon, next, audio) + finished, entries,
            ReadingSettings(
                pagesGoal = 50, yearGoal = 24, picture = Picture.of(picture) ?: Picture.CAT, restDays = setOf(today.minusDays(3)),
                currentBookId = if (isAudio) audio.id else main.id, unlocked = Picture.entries.toSet(), challenges = Challenge.presets(today),
            ),
        )
    }
}
