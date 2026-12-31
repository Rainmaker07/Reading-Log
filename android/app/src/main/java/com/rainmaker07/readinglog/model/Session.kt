package com.rainmaker07.readinglog.model

import org.json.JSONException
import org.json.JSONObject
import java.time.LocalDate
import java.time.ZoneId
import kotlin.math.max

/** A reading session. It keeps moments rather than a count, so it goes on while the app is closed. */
data class Session(
    val bookId: String,
    val title: String,
    val isAudio: Boolean,
    val runningSince: Long?,
    /** Milliseconds from before the last pause. */
    val before: Long = 0,
    /** Time from before the last pause for each day, so reading past midnight counts for both. */
    val byDay: Map<LocalDate, Long> = emptyMap(),
    /** The last time you said that you were still reading. */
    val confirmedAt: Long? = null,
) {
    val isRunning: Boolean get() = runningSince != null

    /** Whole seconds. */
    fun elapsed(now: Long): Int = ((before + (runningSince?.let { max(0, now - it) } ?: 0)) / 1000).toInt()

    fun paused(now: Long, zone: ZoneId = ZoneId.systemDefault()): Session =
        if (runningSince == null) this else copy(runningSince = null, before = before + max(0, now - runningSince), byDay = millisByDay(now, zone))

    fun toggled(now: Long, zone: ZoneId = ZoneId.systemDefault()): Session = if (isRunning) paused(now, zone) else copy(runningSince = now)

    /** A timer that has run this long was probably forgotten. */
    fun isForgotten(now: Long): Boolean =
        runningSince != null && now - max(runningSince, confirmedAt ?: runningSince) >= LONG_TIME

    private fun millisByDay(now: Long, zone: ZoneId): Map<LocalDate, Long> {
        val sums = byDay.toMutableMap()
        // Time saved by an older version has no day of its own.
        if (byDay.isEmpty() && before > 0) sums[(runningSince ?: now).toDay(zone)] = before
        var start = runningSince ?: return sums
        while (start < now) {
            val day = start.toDay(zone)
            val end = minOf(now, day.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli())
            sums[day] = (sums[day] ?: 0) + (end - start)
            start = end
        }
        return sums
    }

    /**
     * The session as something to log: one part a day, each with a moment on that day.
     * Less than a minute on either side of midnight joins its neighbour.
     */
    fun parts(now: Long, zone: ZoneId): List<SessionPart> {
        val days = millisByDay(now, zone).toSortedMap().toList()
        val shares = split(elapsed(now), days.map { (it.second / 1000).toInt() })
        val parts = mutableListOf<SessionPart>()
        var spare = 0
        for ((i, pair) in days.withIndex()) {
            val day = pair.first
            val seconds = shares[i]
            val isLast = i == days.lastIndex
            if (seconds < 60 && !isLast) {
                spare += seconds
                continue
            }
            if (seconds < 60 && parts.isNotEmpty()) {
                parts[parts.lastIndex] = parts.last().copy(seconds = parts.last().seconds + seconds + spare)
                spare = 0
                continue
            }
            val end = day.plusDays(1).atStartOfDay(zone).toInstant().toEpochMilli() - 1000
            parts.add(SessionPart(if (day == now.toDay(zone)) now else end, seconds + spare))
            spare = 0
        }
        return parts
    }

    fun toJson(): String = JSONObject().put("bookId", bookId).put("title", title).put("isAudio", isAudio)
        .put("runningSince", runningSince).put("before", before).put("confirmedAt", confirmedAt)
        .put("byDay", JSONObject(byDay.entries.associate { it.key.toString() to it.value })).toString()

    companion object {
        fun start(book: Book, now: Long) = Session(book.id, book.title, book.isAudio, now)

        fun fromJson(text: String?): Session? {
            if (text == null) return null
            return try {
                val json = JSONObject(text)
                Session(
                    json.getString("bookId"), json.optString("title"), json.optBoolean("isAudio"),
                    if (json.has("runningSince")) json.getLong("runningSince") else null, json.optLong("before"),
                    json.optJSONObject("byDay")?.let { days -> days.keys().asSequence().associate { LocalDate.parse(it) to days.getLong(it) } }.orEmpty(),
                    if (json.has("confirmedAt")) json.getLong("confirmedAt") else null,
                )
            } catch (e: JSONException) {
                null
            }
        }
    }
}

/** A timer running this long was probably forgotten. */
const val LONG_TIME = 3 * 3600_000L

data class SessionPart(val date: Long, val seconds: Int)

/** Shares a total out in proportion to the weights, losing nothing to rounding. */
fun split(total: Int, weights: List<Int>): List<Int> {
    val sum = weights.sum()
    if (sum <= 0) return weights.indices.map { if (it == weights.lastIndex) total else 0 }
    var before = 0L
    var given = 0
    return weights.map { weight ->
        before += weight
        val upTo = (total.toLong() * before / sum).toInt()
        (upTo - given).also { given = upTo }
    }
}
