package com.rainmaker07.readinglog.model

import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.time.LocalDate
import java.util.Base64

/** Everything in the log as one file, covers included. Fields can be added later, as missing ones get their usual value. */
data class Backup(val log: Log, val covers: Map<String, ByteArray>) {
    companion object {
        private const val APP = "Reading Log Android"
        private const val VERSION = 1

        /** Names that are safe to use as a file in the covers folder. */
        private val COVER_NAME = Regex("[A-Za-z0-9-]+\\.jpg")

        fun text(log: Log, cover: (String) -> ByteArray?): String {
            val covers = JSONObject()
            for (name in log.books.mapNotNull { it.cover }) cover(name)?.let { covers.put(name, Base64.getEncoder().encodeToString(it)) }
            return JSONObject().put("app", APP).put("version", VERSION).put("settings", log.settings.toJson())
                .put("books", array(log.books) { it.toJson() }).put("entries", array(log.entries) { it.toJson() })
                .put("covers", covers).toString()
        }

        /** Null if the file isn't a backup this version can read. */
        fun of(text: String): Backup? = try {
            val json = JSONObject(text)
            if (json.optString("app") != APP || json.optInt("version") > VERSION) null else {
                val pictures = json.optJSONObject("covers") ?: JSONObject()
                val covers = pictures.keys().asSequence().filter { COVER_NAME.matches(it) }
                    .associateWith { Base64.getDecoder().decode(pictures.getString(it)) }
                val books = json.getJSONArray("books").objects(::book).map { if (it.cover in covers) it else it.copy(cover = null) }
                Backup(Log(books, json.getJSONArray("entries").objects(::entry), ReadingSettings.fromJson(json.optString("settings"))), covers)
            }
        } catch (e: JSONException) {
            null
        } catch (e: IllegalArgumentException) {
            null
        }

        private fun Book.toJson() = JSONObject()
            .put("id", id).put("title", title).put("author", author).put("totalPages", totalPages).put("currentPage", currentPage)
            .put("color", color.ordinal).put("status", status.name).put("addedAt", addedAt).put("finishedAt", finishedAt)
            .put("pastFinishes", JSONArray(pastFinishes)).put("rereadFrom", rereadFrom).put("targetDate", targetDate?.toString()).put("format", format.name)
            .put("audioLength", audioLength).put("audioPosition", audioPosition).put("speed", speed).put("cover", cover)
            .put("genre", genre?.name).put("isbn", isbn).put("rating", rating).put("review", review).put("needsDetails", needsDetails)

        private fun book(json: JSONObject) = Book(
            id = json.getString("id"), title = json.getString("title"), author = json.optString("author"),
            totalPages = json.optInt("totalPages"), currentPage = json.optInt("currentPage"), color = CoverColor.of(json.optInt("color")),
            status = BookStatus.entries.firstOrNull { it.name == json.optString("status") } ?: BookStatus.READING,
            addedAt = json.optLong("addedAt"), finishedAt = if (json.isNull("finishedAt")) null else json.getLong("finishedAt"),
            pastFinishes = json.optJSONArray("pastFinishes")?.let { all -> List(all.length()) { all.getLong(it) } }.orEmpty(),
            rereadFrom = if (json.isNull("rereadFrom")) null else json.getLong("rereadFrom"),
            targetDate = json.string("targetDate")?.let { runCatching { LocalDate.parse(it) }.getOrNull() },
            format = BookFormat.entries.firstOrNull { it.name == json.optString("format") } ?: BookFormat.PRINT,
            audioLength = json.optInt("audioLength"), audioPosition = json.optInt("audioPosition"), speed = json.optDouble("speed", 1.0),
            cover = json.string("cover"), genre = Genre.named(json.string("genre")), isbn = json.string("isbn"),
            rating = json.optDouble("rating", 0.0), review = json.optString("review"), needsDetails = json.optBoolean("needsDetails"),
        )

        private fun Entry.toJson() = JSONObject()
            .put("id", id).put("date", date).put("addedAt", addedAt).put("pages", pages).put("seconds", seconds).put("note", note)
            .put("color", color.ordinal).put("finishedBook", finishedBook).put("isAudio", isAudio).put("audioAdvance", audioAdvance)
            .put("bookId", bookId).put("isQuote", isQuote).put("quotePage", quotePage)
            .put("day", day?.toString()).put("movesBook", movesBook)

        private fun entry(json: JSONObject) = Entry(
            id = json.getString("id"), date = json.getLong("date"), addedAt = json.optLong("addedAt"), pages = json.optInt("pages"),
            seconds = json.optInt("seconds"), note = json.optString("note"), color = CoverColor.of(json.optInt("color")),
            finishedBook = json.optBoolean("finishedBook"), isAudio = json.optBoolean("isAudio"), audioAdvance = json.optInt("audioAdvance"),
            bookId = json.string("bookId"), isQuote = json.optBoolean("isQuote"), quotePage = json.optInt("quotePage"),
            day = json.string("day")?.let { runCatching { LocalDate.parse(it) }.getOrNull() }, movesBook = json.optBoolean("movesBook", true),
        )
    }
}
