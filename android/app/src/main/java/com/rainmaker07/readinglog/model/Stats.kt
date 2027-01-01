package com.rainmaker07.readinglog.model

import com.rainmaker07.readinglog.art.Picture
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

data class EntryInfo(
    val day: LocalDate,
    /** The exact moment, for ordering within the day. */
    val time: Long,
    val pages: Int,
    val seconds: Int,
    val bookId: String?,
    val color: CoverColor,
    val isAudio: Boolean = false,
) {
    fun amount(settings: ReadingSettings): Double = when {
        settings.unit == GoalUnit.MINUTES -> seconds / 60.0
        !isAudio -> pages.toDouble()
        settings.countListening -> seconds / 60.0 / LISTENING_MINUTES_PER_PAGE
        else -> 0.0
    }

    companion object {
        /** Listening has no pages, so a page goal converts its minutes. */
        const val LISTENING_MINUTES_PER_PAGE = 2.0
    }
}

/** One book's share of a day. `top` is where its top edge sits, from 0 to 1. */
data class FillLayer(val id: String, val color: CoverColor, val top: Double)

data class Streak(
    val current: Int = 0,
    val longest: Int = 0,
    /** Missed days that a saver covered. */
    val saved: Set<LocalDate> = emptySet(),
    val savers: Int = 0,
    /** Days beaten towards the next saver. */
    val progress: Int = 0,
)

/** Pure calculations, the same as in the iPhone app's Stats.swift. */
class Stats(entries: List<EntryInfo>, val settings: ReadingSettings) {
    private val byDay: Map<LocalDate, List<EntryInfo>> = entries.sortedBy { it.time }.groupBy { it.day }
    val readDays: Set<LocalDate> = byDay.filterValues { day -> day.any { it.pages > 0 || it.seconds > 0 } }.keys

    fun entries(day: LocalDate): List<EntryInfo> = byDay[day].orEmpty()

    fun total(day: LocalDate): Int = entries(day).sumOf { it.amount(settings) }.toInt()

    /** `running` is a session still under way, which goes on top. */
    fun layers(day: LocalDate, running: EntryInfo? = null): List<FillLayer> {
        val sums = LinkedHashMap<String, Pair<Double, CoverColor>>()
        for (entry in entries(day) + listOfNotNull(running)) {
            val amount = entry.amount(settings)
            if (amount <= 0) continue
            // Entries of deleted books keep their own colours.
            val key = entry.bookId ?: "none${entry.color.name}"
            sums[key] = (sums[key]?.first ?: 0.0) + amount to entry.color
        }
        var sum = 0.0
        return sums.map { (key, value) ->
            sum += value.first
            FillLayer(key, value.second, min(1.0, sum / max(1, settings.dailyGoal)))
        }
    }

    fun isFull(day: LocalDate): Boolean = total(day) >= settings.dailyGoal

    fun isRestDay(day: LocalDate) = day.dayOfWeek in settings.restWeekdays || day in settings.restDays

    /** Days read in a row. Planned rest days neither count nor break it, today only counts once you have read, and a saver covers a missed day. */
    fun streakRun(today: LocalDate): Streak {
        var day = readDays.minOrNull() ?: return Streak()
        var current = 0
        var longest = 0
        val saved = HashSet<LocalDate>()
        var savers = 0
        var progress = 0
        while (day <= today) {
            if (day in readDays) {
                longest = max(longest, ++current)
                if (total(day) > settings.dailyGoal && ++progress == DAYS_TO_SAVER) {
                    progress = 0
                    savers = min(MAX_SAVERS, savers + 1)
                }
            } else if (day < today && !isRestDay(day) && current > 0) {
                // Savers are only spent if they can cover the whole gap.
                if (missedDays(day, today) <= savers) {
                    savers--
                    saved.add(day)
                } else {
                    current = 0
                }
            }
            day = day.plusDays(1)
        }
        return Streak(current, longest, saved, savers, progress)
    }

    private fun missedDays(from: LocalDate, until: LocalDate): Int {
        var day = from
        var count = 0
        while (day < until && day !in readDays && count <= MAX_SAVERS) {
            if (!isRestDay(day)) count++
            day = day.plusDays(1)
        }
        return count
    }

    fun streak(today: LocalDate): Int = streakRun(today).current

    fun longestStreak(today: LocalDate): Int = streakRun(today).longest

    fun fullDays(): Int = byDay.keys.count { total(it) >= settings.dailyGoal }

    /** The total for each month of a year. */
    fun monthTotals(year: Int): List<Int> {
        val sums = DoubleArray(12)
        for ((day, entries) in byDay) if (day.year == year) sums[day.monthValue - 1] += entries.sumOf { it.amount(settings) }
        return sums.map { it.toInt() }
    }

    /** Pages an hour, from sessions that recorded both. */
    fun pagesPerHour(): Double? {
        val both = byDay.values.flatten().filter { it.pages > 0 && it.seconds >= 60 }
        val seconds = both.sumOf { it.seconds.toLong() }
        return if (seconds > 0) both.sumOf { it.pages.toLong() } * 3600.0 / seconds else null
    }

    companion object {
        const val DAYS_TO_SAVER = 3
        const val MAX_SAVERS = 2

        fun perDay(left: Int, until: LocalDate, today: LocalDate): Int {
            val days = ChronoUnit.DAYS.between(today, until) + 1
            return ceil(left.toDouble() / max(1, days)).toInt()
        }

        /** Books ahead of (positive) or behind an even pace through the year. */
        fun pace(finished: Int, goal: Int, today: LocalDate): Int =
            finished - (goal.toDouble() * today.dayOfYear / today.lengthOfYear()).toInt()
    }
}

private const val DAY = 86_400_000L

/** Every picture that can be chosen. */
fun Log.earned(stats: Stats, today: LocalDate, feats: Map<Picture, Int> = emptyMap()): Set<Picture> {
    val full = stats.fullDays()
    val streak = stats.longestStreak(today)
    // Books finished before they were added belong on the shelf, but earn no pictures.
    val finished = books.count { book -> book.finishes.any { it >= book.addedAt - DAY } }
    return Picture.entries.filter { it in settings.unlocked || it.isUnlocked(full, streak, finished) }.toSet() + earnedFeats(feats)
}

/** Once earned, a picture stays earned even if goals change later. */
fun Log.keepEarned(stats: Stats, today: LocalDate, zone: ZoneId = ZoneId.systemDefault()): Log =
    copy(settings = settings.copy(unlocked = settings.unlocked + earned(stats, today, featProgress(zone))))

object StackMilestone {
    /** Rounded, everyday heights in centimetres. */
    private val all = listOf(
        "a robin" to 14, "a sitting cat" to 46, "a big dog" to 75, "an emperor penguin" to 110,
        "a grown-up" to 170, "an elephant" to 320, "a giraffe" to 500, "a house" to 900,
    )

    /** How tall a pile of these books is, more or less, in centimetres. */
    fun height(books: List<Book>): Double = books.sumOf { 0.3 + it.stackPages * 0.005 }

    /** What to say under a stack this many centimetres tall. */
    fun message(height: Double): String {
        if (height <= 0) return "Finish a book to start this year's stack."
        val (name, next) = all.firstOrNull { it.second > height }
            ?: return "of books this year, more or less. Your stack is taller than a house!"
        return "of books this year, more or less. ${max(1, ceil(next - height).toInt())} cm more and your stack is as tall as $name."
    }
}
