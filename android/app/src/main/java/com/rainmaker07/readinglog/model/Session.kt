package com.rainmaker07.readinglog.model

import org.json.JSONException
import org.json.JSONObject
import kotlin.math.max

/** A reading session. It keeps moments rather than a count, so it goes on while the app is closed. */
data class Session(
    val bookId: String,
    val title: String,
    val isAudio: Boolean,
    val runningSince: Long?,
    /** Milliseconds from before the last pause. */
    val before: Long = 0,
) {
    val isRunning: Boolean get() = runningSince != null

    /** Whole seconds. */
    fun elapsed(now: Long): Int = ((before + (runningSince?.let { max(0, now - it) } ?: 0)) / 1000).toInt()

    fun paused(now: Long): Session =
        if (runningSince == null) this else copy(runningSince = null, before = before + max(0, now - runningSince))

    fun toggled(now: Long): Session = if (isRunning) paused(now) else copy(runningSince = now)

    fun toJson(): String = JSONObject().put("bookId", bookId).put("title", title).put("isAudio", isAudio)
        .put("runningSince", runningSince).put("before", before).toString()

    companion object {
        fun start(book: Book, now: Long) = Session(book.id, book.title, book.isAudio, now)

        fun fromJson(text: String?): Session? {
            if (text == null) return null
            return try {
                val json = JSONObject(text)
                Session(
                    json.getString("bookId"), json.optString("title"), json.optBoolean("isAudio"),
                    if (json.has("runningSince")) json.getLong("runningSince") else null, json.optLong("before"),
                )
            } catch (e: JSONException) {
                null
            }
        }
    }
}
