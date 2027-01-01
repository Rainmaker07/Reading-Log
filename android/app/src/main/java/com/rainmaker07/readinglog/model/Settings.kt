package com.rainmaker07.readinglog.model

import com.rainmaker07.readinglog.art.Picture
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.time.DayOfWeek
import java.time.LocalDate

enum class GoalUnit(val title: String, val quickAmounts: List<Int>) {
    PAGES("Pages", listOf(1, 5, 10)),
    MINUTES("Minutes", listOf(5, 10, 15)),
}

data class ReadingSettings(
    val unit: GoalUnit = GoalUnit.PAGES,
    val pagesGoal: Int = 30,
    val minutesGoal: Int = 30,
    val yearGoal: Int = 12,
    val restWeekdays: Set<DayOfWeek> = emptySet(),
    val restDays: Set<LocalDate> = emptySet(),
    val picture: Picture = Picture.CAT,
    /** Which picture each past day was filled with. */
    val dayPictures: Map<LocalDate, Picture> = emptyMap(),
    val unlocked: Set<Picture> = emptySet(),
    val currentBookId: String? = null,
    /** Whether listening fills a page goal. */
    val countListening: Boolean = true,
    val challenges: List<Challenge> = emptyList(),
    /** Print books can be logged as a percentage, as e-readers show it. */
    val logByPercent: Boolean = false,
    /** Which books are logged by percentage, once chosen on the logging screen. */
    val percentBooks: Map<String, Boolean> = emptyMap(),
    /** A two-letter code, or empty for any language. */
    val searchLanguage: String = "en",
    /** Minutes after midnight, or null for no reminder. */
    val reminder: Int? = null,
    /** When the challenges that start from nothing began counting. */
    val featsSince: Long? = null,
    /** Books that have been given up on, by when. */
    val stoppedBooks: Map<String, Long> = emptyMap(),
) {
    val dailyGoal: Int get() = if (unit == GoalUnit.PAGES) pagesGoal else minutesGoal

    /** Audiobooks are always added to by the minute. */
    fun quickAmounts(isAudio: Boolean): List<Int> = (if (isAudio) GoalUnit.MINUTES else unit).quickAmounts

    fun picture(day: LocalDate): Picture = dayPictures[day] ?: picture

    fun toJson(): String = JSONObject()
        .put("unit", unit.name)
        .put("pagesGoal", pagesGoal)
        .put("minutesGoal", minutesGoal)
        .put("yearGoal", yearGoal)
        .put("restWeekdays", JSONArray(restWeekdays.map { it.value }))
        .put("restDays", JSONArray(restDays.map { it.toString() }))
        .put("picture", picture.key)
        .put("dayPictures", JSONObject(dayPictures.entries.associate { it.key.toString() to it.value.key }))
        .put("unlocked", JSONArray(unlocked.map { it.key }))
        .put("featsSince", featsSince)
        .put("stoppedBooks", JSONObject(stoppedBooks))
        .put("currentBookId", currentBookId)
        .put("countListening", countListening)
        .put("challenges", JSONArray(challenges.map { it.toJson() }))
        .put("logByPercent", logByPercent)
        .put("percentBooks", JSONObject(percentBooks))
        .put("searchLanguage", searchLanguage)
        .put("reminder", reminder)
        .toString()

    companion object {
        /** Anything missing or unknown falls back to its default, so an update never loses the rest. */
        fun fromJson(text: String?): ReadingSettings {
            val json = try { JSONObject(text ?: return ReadingSettings()) } catch (e: JSONException) { return ReadingSettings() }
            val usual = ReadingSettings()
            fun day(value: String) = runCatching { LocalDate.parse(value) }.getOrNull()
            val pictures = json.optJSONObject("dayPictures")
            return ReadingSettings(
                unit = GoalUnit.entries.firstOrNull { it.name == json.optString("unit") } ?: usual.unit,
                pagesGoal = json.optInt("pagesGoal", usual.pagesGoal),
                minutesGoal = json.optInt("minutesGoal", usual.minutesGoal),
                yearGoal = json.optInt("yearGoal", usual.yearGoal),
                restWeekdays = json.strings("restWeekdays").mapNotNull { v -> DayOfWeek.entries.firstOrNull { it.value.toString() == v } }.toSet(),
                restDays = json.strings("restDays").mapNotNull(::day).toSet(),
                picture = Picture.of(json.optString("picture")) ?: usual.picture,
                dayPictures = buildMap {
                    pictures?.keys()?.forEach { key ->
                        val on = day(key)
                        val picture = Picture.of(pictures.optString(key))
                        if (on != null && picture != null) put(on, picture)
                    }
                },
                unlocked = json.strings("unlocked").mapNotNull { Picture.of(it) }.toSet(),
                featsSince = if (json.isNull("featsSince")) null else json.optLong("featsSince"),
                stoppedBooks = json.optJSONObject("stoppedBooks")?.let { all -> all.keys().asSequence().associateWith { all.optLong(it) } }.orEmpty(),
                currentBookId = if (json.isNull("currentBookId")) null else json.optString("currentBookId"),
                countListening = json.optBoolean("countListening", usual.countListening),
                logByPercent = json.optBoolean("logByPercent", usual.logByPercent),
                percentBooks = json.optJSONObject("percentBooks")?.let { all -> all.keys().asSequence().associateWith { all.optBoolean(it) } }.orEmpty(),
                searchLanguage = json.optString("searchLanguage", usual.searchLanguage),
                reminder = if (json.isNull("reminder")) null else json.optInt("reminder"),
                challenges = json.optJSONArray("challenges")?.let { all -> List(all.length()) { challenge(all.optJSONObject(it)) }.filterNotNull() }.orEmpty(),
            )
        }

        private fun Challenge.toJson() = JSONObject()
            .put("id", id).put("name", name).put("kind", kind.name).put("amount", amount).put("genre", genre?.name)
            .put("from", from.toString()).put("to", to.toString())

        private fun challenge(json: JSONObject?): Challenge? {
            if (json == null) return null
            fun day(key: String) = runCatching { LocalDate.parse(json.optString(key)) }.getOrNull()
            return Challenge(
                name = json.optString("name"), kind = Challenge.Kind.entries.firstOrNull { it.name == json.optString("kind") } ?: return null,
                amount = json.optInt("amount"), genre = Genre.named(json.optString("genre")),
                from = day("from") ?: return null, to = day("to") ?: return null, id = json.optString("id"),
            )
        }

        private fun JSONObject.strings(key: String): List<String> =
            optJSONArray(key)?.let { all -> List(all.length()) { all.optString(it) } }.orEmpty()
    }
}
