package com.rainmaker07.readinglog.model

import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.security.GeneralSecurityException
import java.security.MessageDigest
import java.security.SecureRandom
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.TemporalAdjusters
import java.time.temporal.WeekFields
import java.util.Base64
import java.util.Locale
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

// What is shared has to read the same on an iPhone, so the names and the way
// dates are written follow the iOS app. See App/Together/TogetherData.swift.

/** Swift counts seconds from 2001. */
private const val SWIFT_EPOCH = 978_307_200.0
private fun swiftDate(millis: Long) = millis / 1000.0 - SWIFT_EPOCH
private fun millis(swift: Double) = ((swift + SWIFT_EPOCH) * 1000).toLong()

data class Layer(val color: Int, val top: Double)
data class SharedGoal(val name: String, val done: Int, val total: Int, val color: Int)
data class GroupGoal(val pages: Int, val week: String, val setAt: Long)

data class News(
    val id: String, val kind: String, val date: Long, val title: String = "", val author: String = "", val color: Int = 0,
    val rating: Double? = null, val days: Int? = null, val to: String? = null,
    /** A small copy of the book's cover. */
    val cover: String? = null,
    val audio: Boolean? = null,
)

data class Comment(val on: String, val text: String, val date: Long, val id: String = UUID.randomUUID().toString())

data class Buddy(
    val title: String, val author: String, val pages: Int, val color: Int, val started: Long,
    val weeks: Int, val strict: Boolean, val id: String = UUID.randomUUID().toString(),
    val cover: String? = null,
    val audio: Boolean? = null,
)

data class MarginNote(val at: Double, val text: String, val date: Long, val quote: String = "", val id: String = UUID.randomUUID().toString())

data class BuddyRead(
    val percent: Double = 0.0,
    val notes: List<MarginNote> = emptyList(),
    val guess: String = "",
    val feelings: Map<String, String> = emptyMap(),
    val favourites: Map<String, String> = emptyMap(),
    val rating: Double = 0.0,
    val isWaiting: Boolean = false,
)

data class Profile(
    val member: String,
    val name: String,
    val updated: Long,
    val day: String,
    val companion: String? = null,
    val layers: List<Layer>? = null,
    val total: Int? = null,
    val goal: Int? = null,
    val unit: String? = null,
    val streak: Int? = null,
    val bookTitle: String? = null,
    val bookAuthor: String? = null,
    val bookAudio: Boolean? = null,
    val challenges: List<SharedGoal>? = null,
    val shared: GroupGoal? = null,
    val weekPages: Int? = null,
    val cheers: Map<String, String> = emptyMap(),
    val color: Int? = null,
    val bookPercent: Double? = null,
    val bookCover: String? = null,
    val events: List<News>? = null,
    val reactions: Map<String, String> = emptyMap(),
    val comments: List<Comment> = emptyList(),
    val nudges: Map<String, Long> = emptyMap(),
    val buddies: List<Buddy> = emptyList(),
    val reads: Map<String, BuddyRead> = emptyMap(),
    val days: List<String>? = null,
    val monthPages: Int? = null,
    val timerStart: Long? = null,
) {
    fun toJson(): JSONObject = JSONObject()
        .put("member", member).put("name", name).put("updated", swiftDate(updated)).put("day", day)
        .put("companion", companion)
        .put("layers", layers?.let { all -> array(all) { JSONObject().put("color", it.color).put("top", it.top) } })
        .put("total", total).put("goal", goal).put("unit", unit).put("streak", streak)
        .put("bookTitle", bookTitle).put("bookAuthor", bookAuthor).put("bookAudio", bookAudio)
        .put("challenges", challenges?.let { all -> array(all) { JSONObject().put("name", it.name).put("done", it.done).put("total", it.total).put("color", it.color) } })
        .put("shared", shared?.toJson()).put("weekPages", weekPages).put("cheers", JSONObject(cheers))
        .put("color", color).put("bookPercent", bookPercent).put("bookCover", bookCover)
        .put("events", events?.let { all -> array(all) { it.toJson() } })
        .put("reactions", JSONObject(reactions))
        .put("comments", array(comments) { it.toJson() })
        .put("nudges", JSONObject(nudges.mapValues { swiftDate(it.value) }))
        .put("buddies", array(buddies) { it.toJson() })
        .put("reads", JSONObject(reads.mapValues { it.value.toJson() }))
        .put("days", days?.let { JSONArray(it) })
        .put("monthPages", monthPages)
        .put("timerStart", timerStart?.let(::swiftDate))

    companion object {
        fun of(json: JSONObject): Profile = Profile(
            member = json.getString("member"), name = json.getString("name"), updated = millis(json.getDouble("updated")),
            day = json.getString("day"), companion = json.string("companion"),
            layers = json.optJSONArray("layers")?.objects { Layer(it.getInt("color"), it.getDouble("top")) },
            total = json.int("total"), goal = json.int("goal"), unit = json.string("unit"), streak = json.int("streak"),
            bookTitle = json.string("bookTitle"), bookAuthor = json.string("bookAuthor"), bookAudio = json.bool("bookAudio"),
            challenges = json.optJSONArray("challenges")?.objects { SharedGoal(it.getString("name"), it.getInt("done"), it.getInt("total"), it.getInt("color")) },
            shared = json.optJSONObject("shared")?.let(::groupGoal), weekPages = json.int("weekPages"),
            cheers = json.strings("cheers"), color = json.int("color"), bookPercent = json.double("bookPercent"),
            bookCover = json.string("bookCover"), events = json.optJSONArray("events")?.objects(::news),
            reactions = json.strings("reactions"),
            comments = json.optJSONArray("comments")?.objects(::comment).orEmpty(),
            nudges = json.map("nudges") { o, key -> millis(o.getDouble(key)) },
            buddies = json.optJSONArray("buddies")?.objects(::buddy).orEmpty(),
            reads = json.map("reads") { o, key -> read(o.getJSONObject(key)) },
            days = json.optJSONArray("days")?.let { all -> List(all.length()) { all.getString(it) } },
            monthPages = json.int("monthPages"), timerStart = json.double("timerStart")?.let(::millis),
        )
    }
}

fun GroupGoal.toJson(): JSONObject = JSONObject().put("pages", pages).put("week", week).put("setAt", swiftDate(setAt))
fun groupGoal(it: JSONObject) = GroupGoal(it.getInt("pages"), it.getString("week"), millis(it.getDouble("setAt")))

fun News.toJson(): JSONObject = JSONObject().put("id", id).put("kind", kind).put("date", swiftDate(date)).put("title", title)
    .put("author", author).put("color", color).put("rating", rating).put("days", days).put("to", to).put("cover", cover).put("audio", audio)
fun news(it: JSONObject) = News(
    it.getString("id"), it.getString("kind"), millis(it.getDouble("date")), it.optString("title"), it.optString("author"),
    it.optInt("color"), it.double("rating"), it.int("days"), it.string("to"), it.string("cover"), it.bool("audio"),
)

fun Comment.toJson(): JSONObject = JSONObject().put("id", id).put("on", on).put("text", text).put("date", swiftDate(date))
fun comment(it: JSONObject) = Comment(it.getString("on"), it.getString("text"), millis(it.getDouble("date")), it.getString("id"))

fun Buddy.toJson(): JSONObject = JSONObject().put("id", id).put("title", title).put("author", author).put("pages", pages)
    .put("color", color).put("started", swiftDate(started)).put("weeks", weeks).put("strict", strict).put("cover", cover).put("audio", audio)
fun buddy(it: JSONObject) = Buddy(
    it.getString("title"), it.getString("author"), it.getInt("pages"), it.getInt("color"), millis(it.getDouble("started")),
    it.getInt("weeks"), it.getBoolean("strict"), it.getString("id"), it.string("cover"), it.bool("audio"),
)

fun BuddyRead.toJson(): JSONObject = JSONObject().put("percent", percent)
    .put("notes", array(notes) { JSONObject().put("id", it.id).put("at", it.at).put("text", it.text).put("quote", it.quote).put("date", swiftDate(it.date)) })
    .put("guess", guess).put("feelings", JSONObject(feelings)).put("favourites", JSONObject(favourites))
    .put("rating", rating).put("isWaiting", isWaiting)

fun read(it: JSONObject) = BuddyRead(
    it.optDouble("percent", 0.0),
    it.optJSONArray("notes")?.objects { n ->
        MarginNote(n.getDouble("at"), n.getString("text"), millis(n.getDouble("date")), n.optString("quote"), n.getString("id"))
    }.orEmpty(),
    it.optString("guess"), it.strings("feelings"), it.strings("favourites"), it.optDouble("rating", 0.0), it.optBoolean("isWaiting"),
)

fun <T> array(all: Iterable<T>, make: (T) -> Any): JSONArray = JSONArray().also { list -> all.forEach { list.put(make(it)) } }
fun <T> JSONArray.objects(make: (JSONObject) -> T): List<T> = List(length()) { make(getJSONObject(it)) }
fun <T> JSONObject.map(key: String, make: (JSONObject, String) -> T): Map<String, T> {
    val inner = optJSONObject(key) ?: return emptyMap()
    return inner.keys().asSequence().associateWith { make(inner, it) }
}
fun JSONObject.strings(key: String): Map<String, String> = map(key) { o, k -> o.getString(k) }
fun JSONObject.bool(key: String): Boolean? = if (isNull(key)) null else getBoolean(key)
fun JSONObject.string(key: String): String? = if (isNull(key)) null else getString(key)
fun JSONObject.int(key: String): Int? = if (isNull(key)) null else getInt(key)
fun JSONObject.double(key: String): Double? = if (isNull(key)) null else getDouble(key)

/** A group is nothing but a secret code. It names the group and locks what is written to it. */
class GroupCode private constructor(val text: String) {
    private val key get() = SecretKeySpec(Base64.getUrlDecoder().decode(text), "AES")

    /** What the group is filed under, which gives nothing of the code away. */
    val room: String
        get() = MessageDigest.getInstance("SHA-256").digest("room $text".toByteArray()).take(16)
            .joinToString("") { "%02x".format(it.toInt() and 0xff) }

    /** Twelve bytes of nonce, then what is locked and its tag, as the iPhone writes it. */
    fun seal(profile: Profile): ByteArray {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        return cipher.iv + cipher.doFinal(profile.toJson().toString().toByteArray())
    }

    fun open(data: ByteArray): Profile? = try {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, data, 0, 12))
        Profile.of(JSONObject(String(cipher.doFinal(data, 12, data.size - 12))))
    } catch (e: GeneralSecurityException) {
        null
    } catch (e: JSONException) {
        null
    } catch (e: IllegalArgumentException) {
        null
    }

    companion object {
        fun new(): GroupCode {
            val bytes = ByteArray(32).also { SecureRandom().nextBytes(it) }
            return GroupCode(Base64.getUrlEncoder().withoutPadding().encodeToString(bytes))
        }

        /** Takes the code however it was pasted, alone or inside the invite message. */
        fun of(pasted: String?): GroupCode? = pasted?.split(Regex("[^A-Za-z0-9_-]+"))
            ?.firstOrNull { it.length == 43 && runCatching { Base64.getUrlDecoder().decode(it).size == 32 }.getOrDefault(false) }
            ?.let(::GroupCode)
    }
}

/** Days in a row that you and someone else both read. */
fun pairStreak(mine: List<String>, theirs: List<String>, today: LocalDate): Int {
    val both = mine.toSet() intersect theirs.toSet()
    // Today may still happen.
    var day = if (today.toString() in both) today else today.minusDays(1)
    var count = 0
    while (day.toString() in both) {
        count++
        day = day.minusDays(1)
    }
    return count
}

/** The first day of the week that `day` is in. */
fun weekKey(day: LocalDate): String =
    day.with(TemporalAdjusters.previousOrSame(WeekFields.of(Locale.getDefault()).firstDayOfWeek)).toString()

/** Books finished or started lately. Reads from before a book was added are history, not news. */
fun newsOf(books: List<Book>, streak: Int, now: Long, today: LocalDate, zone: ZoneId): List<News> {
    val day = 86_400_000L
    val news = mutableListOf<News>()
    for (book in books) {
        val done = book.finishedAt
        if (book.status == BookStatus.FINISHED && done != null && now - done < 60 * day && done.toDay(zone) >= book.addedAt.toDay(zone)) {
            news.add(News("f-${book.id}-${done.toDay(zone)}", "finished", done, book.title, book.author, book.color.ordinal, book.rating.takeIf { it > 0 }))
        }
        if (book.status == BookStatus.READING && !book.needsDetails && now - book.addedAt < 30 * day) {
            news.add(News("s-${book.id}", "started", book.addedAt, book.title, book.author, book.color.ordinal))
        }
    }
    if (streak in setOf(7, 14, 30, 50, 100, 200, 365)) {
        news.add(News("k-$streak-$today", "streak", today.atStartOfDay(zone).toInstant().toEpochMilli(), days = streak))
    }
    return news.sortedByDescending { it.date }.take(30)
}
