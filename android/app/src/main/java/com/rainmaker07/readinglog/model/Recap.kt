package com.rainmaker07.readinglog.model

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit

/** What a month or a year of reading came to. */
data class Recap(
    val pages: Int,
    val readingSeconds: Int,
    val listeningSeconds: Int,
    val daysRead: Int,
    val daysInTime: Int,
    val fullDays: Int,
    val longestStreak: Int,
    val bestDay: Day?,
    val favouriteTime: TimeOfDay?,
    /** The books read, the one that took the most reading first. */
    val books: List<BookTime>,
) {
    val topBookId: String? get() = books.firstOrNull()?.id

    /** How much of one book was read in this time. */
    data class BookTime(val id: String, val pages: Int, val seconds: Int)

    data class Day(val date: LocalDate, val pages: Int, val seconds: Int)

    enum class TimeOfDay(val words: String) {
        MORNING("in the morning"), AFTERNOON("in the afternoon"), EVENING("in the evening"), NIGHT("at night");

        companion object {
            fun of(hour: Int) = when (hour) {
                in 5..11 -> MORNING
                in 12..16 -> AFTERNOON
                in 17..21 -> EVENING
                else -> NIGHT
            }
        }
    }

    val isEmpty: Boolean get() = daysRead == 0

    companion object {
        /** From `from` up to, but not including, `until`. A time that is still going only counts the days so far. */
        fun of(stats: Stats, zone: ZoneId, from: LocalDate, until: LocalDate, today: LocalDate): Recap {
            val end = minOf(until, today.plusDays(1))
            val days = stats.readDays.filter { it >= from && it < until }.sorted()
            val entries = days.flatMap { stats.entries(it) }

            var run = 0
            var best = 0
            val saved = stats.streakRun(today).saved
            var day = from
            while (day < end) {
                if (day in stats.readDays) best = maxOf(best, ++run) else if (!stats.isRestDay(day) && day !in saved) run = 0
                day = day.plusDays(1)
            }

            // Pages, with time counted as pages at two minutes each, so every kind of reading compares.
            fun weight(e: EntryInfo) = if (e.pages > 0) e.pages.toDouble() else e.seconds / 120.0
            val bestDay = days.maxByOrNull { d -> stats.entries(d).sumOf(::weight) }
                ?.let { d -> Day(d, stats.entries(d).sumOf { it.pages }, stats.entries(d).sumOf { it.seconds }) }
            val byTime = entries.groupBy { TimeOfDay.of(Instant.ofEpochMilli(it.time).atZone(zone).hour) }.mapValues { it.value.sumOf(::weight) }
            val books = entries.filter { it.bookId != null }.groupBy { it.bookId!! }.entries
                .map { (id, read) -> BookTime(id, read.sumOf { it.pages }, read.sumOf { it.seconds }) to read.sumOf(::weight) }
                .sortedWith(compareByDescending<Pair<BookTime, Double>> { it.second }.thenByDescending { it.first.id })
                .map { it.first }

            return Recap(
                pages = entries.sumOf { it.pages },
                readingSeconds = entries.filter { !it.isAudio }.sumOf { it.seconds },
                listeningSeconds = entries.filter { it.isAudio }.sumOf { it.seconds },
                daysRead = days.size,
                daysInTime = maxOf(0, ChronoUnit.DAYS.between(from, end).toInt()),
                fullDays = days.count { stats.isFull(it) },
                longestStreak = best,
                bestDay = bestDay,
                favouriteTime = TimeOfDay.entries.filter { it in byTime }.maxByOrNull { byTime.getValue(it) },
                books = books,
            )
        }
    }
}

/** Books finished from `from` up to `until`, in the order they were finished. */
fun List<Book>.finishedBetween(from: LocalDate, until: LocalDate, zone: ZoneId): List<Book> =
    flatMap { book -> book.finishes.filter { val day = it.toDay(zone); day >= from && day < until }.map { it to book } }
        .sortedBy { it.first }.map { it.second }
