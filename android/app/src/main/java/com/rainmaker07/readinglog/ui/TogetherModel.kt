package com.rainmaker07.readinglog.ui

import android.app.Application
import android.content.Context
import android.graphics.Bitmap
import android.util.Base64
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.viewModelScope
import com.rainmaker07.readinglog.data.Cloud
import com.rainmaker07.readinglog.data.PushService
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookShelf
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.Buddy
import com.rainmaker07.readinglog.model.BuddyRead
import com.rainmaker07.readinglog.model.Comment
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.GroupCode
import com.rainmaker07.readinglog.model.GroupGoal
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.model.Layer
import com.rainmaker07.readinglog.model.MarginNote
import com.rainmaker07.readinglog.model.News
import com.rainmaker07.readinglog.model.Profile
import com.rainmaker07.readinglog.model.Session
import com.rainmaker07.readinglog.model.SharedGoal
import com.rainmaker07.readinglog.model.array
import com.rainmaker07.readinglog.model.bookInfos
import com.rainmaker07.readinglog.model.buddy
import com.rainmaker07.readinglog.model.comment
import com.rainmaker07.readinglog.model.groupGoal
import com.rainmaker07.readinglog.model.news
import com.rainmaker07.readinglog.model.newsOf
import com.rainmaker07.readinglog.model.objects
import com.rainmaker07.readinglog.model.read
import com.rainmaker07.readinglog.model.string
import com.rainmaker07.readinglog.model.strings
import com.rainmaker07.readinglog.model.map
import com.rainmaker07.readinglog.model.milestones
import com.rainmaker07.readinglog.model.toDay
import com.rainmaker07.readinglog.model.toJson
import com.rainmaker07.readinglog.model.weekKey
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import java.io.IOException
import java.time.LocalDate
import java.time.temporal.WeekFields
import java.util.Locale
import java.util.UUID

/** Your group and what you write to it. Kept as text, so an update never loses it. */
data class TogetherSaved(
    val code: String? = null,
    val member: String = UUID.randomUUID().toString(),
    val name: String = "",
    val sharesPicture: Boolean = true,
    val sharesStreak: Boolean = true,
    val sharesBook: Boolean = true,
    val sharesChallenges: Boolean = true,
    val sharesFinished: Boolean = true,
    val shared: GroupGoal? = null,
    val cheers: Map<String, String> = emptyMap(),
    val friends: List<Profile> = emptyList(),
    /** Empty means the same picture as on Today. */
    val picture: String = "",
    val color: Int = 0,
    val reactions: Map<String, String> = emptyMap(),
    val comments: List<Comment> = emptyList(),
    val nudges: Map<String, Long> = emptyMap(),
    /** The day each cheer or nudge from a friend was last played. */
    val played: Map<String, String> = emptyMap(),
    val recommendations: List<News> = emptyList(),
    val buddies: List<Buddy> = emptyList(),
    val reads: Map<String, BuddyRead> = emptyMap(),
    /** News the group has been notified of. */
    val told: Set<String> = emptySet(),
    /** Weeks in which the group reached its page goal. */
    val goalWeeks: Set<String> = emptySet(),
) {
    fun toJson(): String = JSONObject()
        .put("code", code).put("member", member).put("name", name).put("sharesPicture", sharesPicture)
        .put("sharesStreak", sharesStreak).put("sharesBook", sharesBook).put("sharesChallenges", sharesChallenges)
        .put("sharesFinished", sharesFinished).put("shared", shared?.toJson()).put("cheers", JSONObject(cheers))
        .put("friends", array(friends) { it.toJson() }).put("picture", picture).put("color", color)
        .put("reactions", JSONObject(reactions)).put("comments", array(comments) { it.toJson() })
        .put("nudges", JSONObject(nudges)).put("played", JSONObject(played)).put("recommendations", array(recommendations) { it.toJson() })
        .put("buddies", array(buddies) { it.toJson() }).put("reads", JSONObject(reads.mapValues { it.value.toJson() }))
        .put("told", JSONArray(told.toList())).put("goalWeeks", JSONArray(goalWeeks.toList())).toString()

    companion object {
        fun of(text: String?): TogetherSaved {
            if (text == null) return TogetherSaved()
            return try {
                val json = JSONObject(text)
                TogetherSaved(
                    json.string("code"), json.getString("member"), json.optString("name"), json.optBoolean("sharesPicture", true),
                    json.optBoolean("sharesStreak", true), json.optBoolean("sharesBook", true), json.optBoolean("sharesChallenges", true),
                    json.optBoolean("sharesFinished", true), json.optJSONObject("shared")?.let(::groupGoal), json.strings("cheers"),
                    json.optJSONArray("friends")?.objects { Profile.of(it) }.orEmpty(), json.optString("picture"), json.optInt("color"),
                    json.strings("reactions"), json.optJSONArray("comments")?.objects(::comment).orEmpty(),
                    json.map("nudges") { o, k -> o.getLong(k) }, json.strings("played"), json.optJSONArray("recommendations")?.objects(::news).orEmpty(),
                    json.optJSONArray("buddies")?.objects(::buddy).orEmpty(), json.map("reads") { o, k -> read(o.getJSONObject(k)) },
                    json.optJSONArray("told")?.let { all -> List(all.length()) { all.getString(it) } }.orEmpty().toSet(),
                    json.optJSONArray("goalWeeks")?.let { all -> List(all.length()) { all.getString(it) } }.orEmpty().toSet(),
                )
            } catch (e: JSONException) {
                TogetherSaved()
            }
        }
    }
}

val CHECKPOINTS = listOf(25, 50, 75, 100)

fun reactionKey(member: String, on: String) = "$member/$on"

class TogetherModel(private val app: Application, private val model: AppModel) {
    private val kept = app.getSharedPreferences("together", Context.MODE_PRIVATE)
    private val cloud = Cloud(app)
    private var push: String? = null
    private var waiting: Job? = null
    private var running: Job? = null
    /** Something changed while a round was being sent, so another one follows. */
    private var isStale = false
    /** What the server has from this phone, so that the same thing isn't sent again. */
    private var sent: Triple<Profile, String?, String>? = null

    var saved by mutableStateOf(TogetherSaved.of(kept.getString("saved", null)))
        private set
    var problem by mutableStateOf<String?>(null)
        private set

    init {
        model.viewModelScope.launch { PushService.arrivals.collect { refresh() } }
    }

    val code: GroupCode? get() = GroupCode.of(saved.code)
    val friends: List<Profile> get() = saved.friends.sortedBy { it.name }

    private fun keep(next: TogetherSaved) {
        if (next == saved) return
        saved = next
        kept.edit().putString("saved", next.toJson()).apply()
    }

    fun change(edit: (TogetherSaved) -> TogetherSaved) {
        keep(edit(saved))
        publishSoon()
    }

    // Joining and leaving

    fun start(name: String) = enter(GroupCode.new(), name)

    /** False if the text holds no code. */
    fun join(pasted: String, name: String): Boolean {
        enter(GroupCode.of(pasted) ?: return false, name)
        return true
    }

    private fun enter(code: GroupCode, name: String) {
        sent = null
        change { it.copy(name = name, code = code.text, friends = emptyList()) }
    }

    /** Takes your record away with you. */
    fun leave(done: () -> Unit) {
        val code = code ?: return
        waiting?.cancel()
        model.viewModelScope.launch {
            try {
                cloud.delete(code.room)
            } catch (e: IOException) {
                problem = "You couldn't be removed from the group. Check your connection, then try again."
                return@launch
            }
            sent = null
            keep(TogetherSaved(member = saved.member, name = saved.name, picture = saved.picture, color = saved.color))
            problem = null
            done()
        }
    }

    // Telling and asking

    fun publishSoon() {
        if (code == null || !Cloud.isAvailable) return
        waiting?.cancel()
        waiting = model.viewModelScope.launch {
            delay(2000)
            // On its own, so that the next change only cancels the wait.
            model.viewModelScope.launch { refresh() }
        }
    }

    /** Returns once everything changed before the call has been sent. */
    suspend fun refresh() {
        if (!Cloud.isAvailable) return
        running?.let {
            isStale = true
            it.join()
            return
        }
        val job = model.viewModelScope.launch(start = CoroutineStart.LAZY) {
            try {
                do {
                    isStale = false
                    exchange()
                } while (isStale)
            } finally {
                running = null
            }
        }
        running = job
        job.join()
    }

    /** Sends what is yours, then reads what is theirs. */
    private suspend fun exchange() {
        val code = code ?: return
        try {
            val member = cloud.member()
            if (saved.member != member) keep(saved.copy(member = member))
            updateReads()
            if (push == null) push = Cloud.pushAddress(app)
            val mine = mine()
            val next = Triple(mine.copy(updated = 0), push, code.room)
            if (sent != next) {
                cloud.save(code.seal(mine), code.room, push)
                sent = next
            }
            // Who wrote it is what the server says, not what the text says.
            val others = cloud.fetch(code.room).mapNotNull { (id, data) -> if (id == member) null else code.open(data)?.copy(member = id) }
            if (code.text != saved.code) return
            keep(saved.copy(friends = others))
            problem = null
            unlockAnimals(mine)
            tell(code, mine)
        } catch (e: IOException) {
            problem = "Couldn't reach your group. It will try again."
        }
    }

    /** Animals that reading together has earned stay earned. */
    private fun unlockAnimals(mine: Profile) {
        if (saved.friends.isEmpty()) return
        val today = model.today
        val zone = model.zone
        val week = weekKey(today)
        val goal = (friends.mapNotNull { it.shared } + listOfNotNull(saved.shared)).filter { it.week == week }.maxByOrNull { it.setAt }
        if (goal != null) {
            val theirs = friends.filter { weekKey(it.updated.toDay(zone)) == week }.sumOf { it.weekPages ?: 0 }
            if ((mine.weekPages ?: 0) + theirs >= goal.pages) keep(saved.copy(goalWeeks = saved.goalWeeks + week))
        }
        val finished = newsOf(model.log.books, 0, System.currentTimeMillis(), today, zone).filter { it.kind == "finished" }.map { it.title }
        val earned = milestones(
            saved.member, friends, saved.reactions, buddies, saved.reads,
            model.log.entries.map { it.dayIn(zone).toString() }.distinct(), finished, saved.goalWeeks.size, today,
        )
        if (!model.log.settings.unlocked.containsAll(earned)) model.updateSettings { it.copy(unlocked = it.unlocked + earned) }
    }

    /** Notifies the others once of a book that was just finished or started. */
    private suspend fun tell(code: GroupCode, mine: Profile) {
        for (item in mine.events.orEmpty()) {
            if (item.id in saved.told || System.currentTimeMillis() - item.date >= 36 * 3600_000L) continue
            keep(saved.copy(told = saved.told + item.id))
            if (item.kind == "finished" || item.kind == "started") cloud.notify(code.room, item.kind, null, saved.name)
        }
    }

    private fun send(kind: String, to: String? = null) {
        val code = code ?: return
        model.viewModelScope.launch {
            // What the notification is about has to be there before it arrives.
            refresh()
            if (problem == null) cloud.notify(code.room, kind, to, saved.name)
        }
    }

    // Reacting

    fun react(emoji: String, on: String, member: String) {
        val key = reactionKey(member, on)
        if (saved.reactions[key] == emoji) {
            change { it.copy(reactions = it.reactions - key) }
        } else {
            change { it.copy(reactions = it.reactions + (key to emoji)) }
            if (member != saved.member) send("reaction", member)
        }
    }

    fun comment(text: String, key: String, member: String) {
        val clean = text.trim().take(300)
        if (clean.isEmpty()) return
        change { it.copy(comments = (it.comments + Comment(key, clean, System.currentTimeMillis())).takeLast(60)) }
        if (member != saved.member) send("reaction", member)
    }

    fun isNudged(member: String) = saved.nudges[member]?.toDay(model.zone) == model.today

    /** Once a day for each person. */
    fun nudge(member: String) {
        if (isNudged(member)) return
        change { it.copy(nudges = it.nudges + (member to System.currentTimeMillis())) }
        send("nudge", member)
    }

    fun cheer(member: String) {
        change { it.copy(cheers = it.cheers + (member to model.today.toString())) }
        send("reaction", member)
    }

    /** A cheer or nudge a friend sent you today that has not been played yet: who, and whether it is a nudge. */
    fun arrival(): Pair<Profile, Boolean>? {
        val day = model.today.toString()
        for (friend in friends) {
            if (friend.cheers[saved.member] == day && saved.played["cheer/${friend.member}"] != day) return friend to false
            if (friend.nudges[saved.member]?.toDay(model.zone) == model.today && saved.played["nudge/${friend.member}"] != day) return friend to true
        }
        return null
    }

    fun markPlayed(member: String, isNudge: Boolean) =
        keep(saved.copy(played = saved.played + ("${if (isNudge) "nudge" else "cheer"}/$member" to model.today.toString())))

    fun recommend(book: Book, member: String) {
        val item = News("r-${UUID.randomUUID()}", "recommends", System.currentTimeMillis(), book.title, book.author, book.color.ordinal, to = member)
        change { it.copy(recommendations = (it.recommendations + item).takeLast(10)) }
        send("reaction", member)
    }

    // Buddy reads

    /** Every buddy read anyone in the group has started, newest first. */
    val buddies: List<Buddy>
        get() = (saved.buddies + friends.flatMap { it.buddies }).distinctBy { it.id }.sortedByDescending { it.started }
    val current: Buddy? get() = buddies.firstOrNull { it.id in saved.reads }
    val invitation: Buddy?
        get() = buddies.firstOrNull { it.id !in saved.reads && System.currentTimeMillis() - it.started < 60 * 86_400_000L }

    fun startBuddy(book: Book, weeks: Int, strict: Boolean) {
        val buddy = Buddy(book.title, book.author, book.totalPages, book.color.ordinal, System.currentTimeMillis(), weeks, strict, cover = thumbnail(book, 120), audio = book.isAudio)
        change { it.copy(buddies = (it.buddies + buddy).takeLast(10), reads = it.reads + (buddy.id to BuddyRead())) }
        updateReads()
        send("buddy")
    }

    /** Adds the book to your library if it isn't there. */
    fun joinBuddy(buddy: Buddy) {
        if (bookFor(buddy) == null) {
            val book = Book(title = buddy.title, author = buddy.author, totalPages = buddy.pages, color = CoverColor.of(buddy.color), needsDetails = true)
            if (!model.add(book)) return
        }
        change { it.copy(reads = it.reads + (buddy.id to BuddyRead())) }
        updateReads()
    }

    fun bookFor(buddy: Buddy): Book? = model.log.books.firstOrNull { book ->
        !BookShelf().apply { add(buddy.title, buddy.author, null) }.add(book.title, book.author, null)
    }

    /** How far you are comes from your own log. */
    fun updateReads() {
        var reads = saved.reads
        for (buddy in buddies) {
            val mine = reads[buddy.id] ?: continue
            val book = bookFor(buddy) ?: continue
            reads = reads + (buddy.id to mine.copy(percent = if (book.status == BookStatus.FINISHED) 1.0 else book.progress, rating = book.rating))
        }
        keep(saved.copy(reads = reads))
    }

    fun edit(id: String, edit: (BuddyRead) -> BuddyRead) {
        val mine = saved.reads[id] ?: return
        change { it.copy(reads = it.reads + (id to edit(mine))) }
    }

    fun addNote(text: String, quote: String, buddy: Buddy) {
        updateReads()
        val at = saved.reads[buddy.id]?.percent ?: return
        edit(buddy.id) { it.copy(notes = (it.notes + MarginNote(at, text.take(500), System.currentTimeMillis(), quote.take(300))).takeLast(100)) }
        send("note")
    }

    // What is shared: only what the switches allow goes in.

    private class Kept(val log: Log, val saved: TogetherSaved, val session: Session?, val day: LocalDate, val minute: Long, val profile: Profile)
    private var cache: Kept? = null

    /** Asked for on every redraw, so it is kept until something changes. */
    fun mine(): Profile {
        // Read first, so that a screen redraws when any of them changes.
        val log = model.log
        val saved = saved
        val session = model.session
        val today = model.today
        val minute = System.currentTimeMillis() / 60_000
        cache?.let {
            if (it.log === log && it.saved === saved && it.session == session && it.day == today && it.minute == minute) return it.profile
        }
        return profile().also { cache = Kept(log, saved, session, today, minute, it) }
    }

    private fun profile(): Profile {
        val log = model.log
        val stats = model.stats
        val today = model.today
        val zone = model.zone
        val now = System.currentTimeMillis()
        val book = log.currentBook?.takeIf { saved.sharesBook }
        val infos = log.bookInfos(zone)
        val week = weekKey(today)
        val first = today.with(java.time.temporal.TemporalAdjusters.previousOrSame(WeekFields.of(Locale.getDefault()).firstDayOfWeek))
        val session = model.session
        val since = session?.runningSince
        val news = if (saved.sharesFinished) {
            withBookDetails(newsOf(log.books, if (saved.sharesStreak) stats.streak(today) else 0, now, today, zone) + saved.recommendations)
        } else null
        // Only reactions to things that are still shown, and only reads of buddy reads that still exist,
        // so that what is shared doesn't grow for ever.
        val others = saved.friends
        val shown = buildSet {
            for (person in others) {
                for (item in person.events.orEmpty()) add(reactionKey(person.member, item.id))
                for (read in person.reads.values) for (note in read.notes) add(reactionKey(person.member, note.id))
            }
            for (item in news.orEmpty()) add(reactionKey(saved.member, item.id))
            for (read in saved.reads.values) for (note in read.notes) add(reactionKey(saved.member, note.id))
        }
        val ids = (saved.buddies + others.flatMap { it.buddies }).map { it.id }.toSet()
        return Profile(
            member = saved.member, name = saved.name, updated = now, day = today.toString(), cheers = saved.cheers, color = saved.color,
            companion = if (saved.sharesPicture) saved.picture.ifEmpty { log.settings.picture.key } else null,
            layers = if (saved.sharesPicture) stats.layers(today).map { Layer(it.color.ordinal, it.top) } else null,
            total = if (saved.sharesPicture) stats.total(today) else null,
            goal = if (saved.sharesPicture) log.settings.dailyGoal else null,
            unit = if (saved.sharesPicture) log.settings.unit.name.lowercase() else null,
            streak = if (saved.sharesStreak) stats.streak(today) else null,
            days = if (saved.sharesStreak) (0L until 60).map { today.minusDays(it) }.filter { it in stats.readDays }.map { it.toString() } else null,
            bookTitle = book?.title, bookAuthor = book?.author, bookAudio = book?.isAudio, bookPercent = book?.progress,
            bookCover = book?.let { thumbnail(it) },
            timerStart = if (book != null && session != null && since != null) since - session.before else null,
            challenges = if (saved.sharesChallenges) log.settings.challenges.map { it to it.progress(stats, infos) }
                .filter { it.first.isOpen(it.second, today) }
                .map { SharedGoal(it.first.name, it.second.done, it.second.total, it.first.color.ordinal) } else null,
            events = news,
            shared = saved.shared?.takeIf { it.week == week },
            weekPages = (0L until 7).sumOf { d -> stats.entries(first.plusDays(d)).sumOf { it.pages } },
            monthPages = log.entries.filter { val d = it.dayIn(zone); d.year == today.year && d.month == today.month }.sumOf { it.pages },
            reactions = if (others.isEmpty()) saved.reactions else saved.reactions.filterKeys { it in shown },
            comments = saved.comments, nudges = saved.nudges, buddies = saved.buddies,
            reads = if (others.isEmpty()) saved.reads else saved.reads.filterKeys { it in ids },
        )
    }

    /**
     * News says whether the book is listened to. The newest also carries its cover,
     * so that the others see it too. Only the newest, as everything shared has to stay small.
     */
    private fun withBookDetails(news: List<News>): List<News> {
        val newest = news.sortedByDescending { it.date }.take(12).map { it.id }.toSet()
        return news.map { item ->
            val same = model.log.books.filter { it.title == item.title && it.author == item.author }
            val book = same.firstOrNull { it.cover != null } ?: same.firstOrNull()
            if (book == null) item else item.copy(audio = book.isAudio, cover = if (item.id in newest) thumbnail(book, 120) else null)
        }
    }

    /** Made once for each cover and size, as this is asked for often. */
    private val thumbnails = mutableMapOf<String, String>()

    /** A very small copy of a book's cover. */
    private fun thumbnail(book: Book, width: Int = 60): String? {
        val name = book.cover ?: return null
        thumbnails["$width/$name"]?.let { return it }
        val image = model.covers.small(name) ?: return null
        val small = Bitmap.createScaledBitmap(image, width, maxOf(1, width * image.height / image.width), true)
        val bytes = ByteArrayOutputStream().also { small.compress(Bitmap.CompressFormat.JPEG, 60, it) }.toByteArray()
        return Base64.encodeToString(bytes, Base64.NO_WRAP).also { thumbnails["$width/$name"] = it }
    }
}

/** Keeps the group up to date while a screen that shows it is open. */
@Composable
fun KeepTogetherFresh(together: TogetherModel) {
    LaunchedEffect(together.saved.code) {
        while (true) {
            together.refresh()
            delay(20_000)
        }
    }
}
