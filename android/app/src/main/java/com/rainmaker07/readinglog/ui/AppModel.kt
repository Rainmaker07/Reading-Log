package com.rainmaker07.readinglog.ui

import android.content.Context
import android.app.Application
import android.database.SQLException
import android.net.Uri
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.rainmaker07.readinglog.data.Reminders
import com.rainmaker07.readinglog.data.Audible
import com.rainmaker07.readinglog.data.BookSearch
import com.rainmaker07.readinglog.data.CoverSearch
import com.rainmaker07.readinglog.data.Covers
import com.rainmaker07.readinglog.data.Database
import com.rainmaker07.readinglog.data.OpenLibrary
import com.rainmaker07.readinglog.data.Web
import com.rainmaker07.readinglog.model.Backup
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookFormat
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.BookDraft
import com.rainmaker07.readinglog.model.BookImport
import com.rainmaker07.readinglog.model.Entry
import com.rainmaker07.readinglog.model.FoundBook
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.model.ReadingSettings
import com.rainmaker07.readinglog.model.Session
import com.rainmaker07.readinglog.model.Stats
import com.rainmaker07.readinglog.model.deleting
import com.rainmaker07.readinglog.model.editing
import com.rainmaker07.readinglog.model.importing
import com.rainmaker07.readinglog.model.keepEarned
import com.rainmaker07.readinglog.model.logging
import com.rainmaker07.readinglog.model.noting
import com.rainmaker07.readinglog.model.notingFeats
import com.rainmaker07.readinglog.model.quickAdding
import com.rainmaker07.readinglog.model.saving
import com.rainmaker07.readinglog.model.undoingLast
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.roundToInt
import org.json.JSONException
import java.io.IOException
import java.time.LocalDate
import java.time.ZoneId

enum class Tab { TODAY, GOALS, JOURNEY, LIBRARY, TOGETHER }

/** What can open on top of the tabs. */
sealed interface Screen {
    data object Reading : Screen
    /** `seconds` is the time from a session, or null when logging by hand. */
    data class LogPlace(val bookId: String, val seconds: Int?) : Screen
    data object Gallery : Screen
    data object AddBook : Screen
    data class EditBook(val draft: BookDraft, val bookId: String?) : Screen
    data object EditGoals : Screen
    data object Streak : Screen
    data object Challenges : Screen
    data object NewChallenge : Screen
    data object Badges : Screen
    data object Invite : Screen
    data object ReadingRoom : Screen
    data class BuddyPage(val id: String) : Screen
    data object NewBuddy : Screen
    data class BookPage(val id: String) : Screen
    data class PickCover(val title: String, val author: String, val onPick: (ByteArray) -> Unit) : Screen
    data class DayDetail(val day: LocalDate) : Screen
    /** From `from` up to, but not including, `until`. */
    data class Wrapped(val from: LocalDate, val until: LocalDate, val title: String) : Screen
}

class AppModel(app: Application) : AndroidViewModel(app) {
    private var database: Database? = Database(app)
    val covers = Covers(app)

    var log by mutableStateOf(Log())
        private set
    var session by mutableStateOf<Session?>(null)
        private set
    var zone: ZoneId by mutableStateOf(ZoneId.systemDefault())
        private set
    var today: LocalDate by mutableStateOf(LocalDate.now())
        private set
    val stats: Stats by derivedStateOf { log.stats(zone) }

    var tab by mutableStateOf(Tab.TODAY)
    /** Whether the app is in front of someone. */
    var isInFront by mutableStateOf(false)
    private val seen = app.getSharedPreferences("app", Context.MODE_PRIVATE)
    var seenNews by mutableStateOf(seen.getInt("seenNews", 0))
        private set
    var showTour by mutableStateOf(!seen.getBoolean("fullTourSeen", false))
    var showNews by mutableStateOf(seen.getBoolean("fullTourSeen", false) && seenNews < WhatsNew.latest)
    val screens = mutableStateListOf<Screen>()
    /** The book that was just finished. */
    var finishedId by mutableStateOf<String?>(null)
    /** A backup that has been read and waits for a yes. */
    var restoring by mutableStateOf<Backup?>(null)
    /** Something worth saying that isn't a failure to save. */
    var notice by mutableStateOf<String?>(null)
    var problem by mutableStateOf<String?>(null)
    /** A file that has been read and waits for a yes. */
    var found by mutableStateOf<BookImport?>(null)
    private var isFilling = false
    val together = TogetherModel(app, this)

    init {
        database?.load()?.let { (savedLog, savedSession) ->
            log = savedLog
            session = savedSession
        }
        // Marks when the challenges began, the first time.
        change()
        Reminders.schedule(app, log.settings.reminder)
        fillDetails()
    }

    private suspend fun text(file: Uri): String? = withContext(Dispatchers.IO) {
        try {
            getApplication<Application>().contentResolver.openInputStream(file)?.use { it.readBytes().decodeToString() }
        } catch (e: IOException) {
            null
        } catch (e: SecurityException) {
            null
        }
    }

    /** Writes everything, covers included, to the chosen file. */
    fun backUp(file: Uri) = viewModelScope.launch {
        val now = log
        val isSaved = withContext(Dispatchers.IO) {
            try {
                val data = Backup.text(now, covers::read).toByteArray()
                getApplication<Application>().contentResolver.openOutputStream(file, "wt")?.use { it.write(data) } != null
            } catch (e: IOException) {
                false
            } catch (e: SecurityException) {
                false
            }
        }
        notice = if (isSaved) "Your backup is saved." else "The backup couldn't be written there."
    }

    /** Reads the chosen backup. Nothing changes until it is confirmed. */
    fun openBackup(file: Uri) = viewModelScope.launch {
        val backup = text(file)?.let { withContext(Dispatchers.Default) { Backup.of(it) } }
        if (backup == null) notice = "This file is not a Reading Log backup from an Android phone." else restoring = backup
    }

    /** Puts the backup in place of everything, or changes nothing if that fails. */
    fun restore(backup: Backup) {
        restoring = null
        val old = log.books.mapNotNull { it.cover }.toSet()
        try {
            for ((name, data) in backup.covers) covers.write(name, data)
        } catch (e: IOException) {
            problem = "That couldn't be saved. Check that your phone has free space, then try again."
            return
        }
        if (!change(backup.log, null)) return
        for (name in old - backup.covers.keys) covers.delete(name)
        fillDetails()
    }

    /** Reads the chosen export. Nothing is added until it is confirmed. */
    fun openExport(file: Uri) = viewModelScope.launch {
        val text = text(file)
        val books = text?.let(BookImport::of)
        if (books == null) problem = "This doesn't look like an export from Goodreads or StoryGraph." else found = books
    }

    fun addImported(items: List<BookImport.Item>) {
        found = null
        if (change(log.importing(items, zone = zone))) fillDetails()
    }

    /** Finds covers and page counts for imported books, one a second. Carries on next time if interrupted. */
    fun fillDetails() {
        if (isFilling || database == null) return
        isFilling = true
        viewModelScope.launch {
            // Books that couldn't be looked up wait until the app opens again.
            var failed = 0
            val later = HashSet<String>()
            while (failed < 3) {
                val book = log.books.filter { it.needsDetails && it.id !in later }.maxByOrNull { it.addedAt } ?: break
                try {
                    // Google turns requests away when it has had too many, so ask again another time.
                    if (fill(book)) later.add(book.id)
                } catch (e: IOException) {
                    failed++
                    later.add(book.id)
                } catch (e: JSONException) {
                    failed++
                    later.add(book.id)
                }
                delay(1000)
            }
            isFilling = false
        }
    }

    /** Looks for every book without a cover again, and says how many there are. */
    fun findCovers(): Int {
        val count = log.books.count { it.cover == null }
        if (count > 0 && change(log.copy(books = log.books.map { if (it.cover == null) it.copy(needsDetails = true) else it }))) fillDetails()
        return count
    }

    /** True if the book is still without a cover because Google could not be asked. */
    private suspend fun fill(book: Book): Boolean {
        val answer = CoverSearch.search(book)
        val found = answer.books
        // The recording of an audiobook, only if the title agrees.
        val recording = if (book.isAudio) Audible.search("${book.title} ${book.author}")
            .firstOrNull { it.title.substringBefore(':').equals(book.title.substringBefore(':'), ignoreCase = true) } else null
        var data: ByteArray? = if (book.cover != null) null else recording?.largeCover()
        // Another edition's cover may work where the first doesn't.
        if (book.cover == null) for (address in answer.covers.take(4)) {
            if (data != null) break
            data = Web.picture(address)?.takeIf { Covers.decode(it, 100) != null }
        }
        val name = data?.takeIf { Covers.decode(it, 100) != null }?.let { covers.save(it) }
        // The book may have changed or gone in the meantime.
        val now = log.book(book.id)
        if (now == null) {
            covers.delete(name)
            return false
        }
        val pages = if (now.isAudio || now.totalPages > 0) now.totalPages else found.firstOrNull { it.pages > 0 }?.pages ?: 0
        val length = if (now.isAudio && now.audioLength == 0) (recording?.audioMinutes ?: 0) * 60 else now.audioLength
        val isFinished = now.status == BookStatus.FINISHED
        val isWaiting = name == null && now.cover == null && answer.wasRefused
        val filled = now.copy(
            needsDetails = isWaiting, cover = now.cover ?: name, genre = now.genre ?: found.firstNotNullOfOrNull { it.genre },
            totalPages = pages, currentPage = if (isFinished) pages else now.currentPage,
            audioLength = length, audioPosition = if (isFinished) length else now.audioPosition,
        )
        if (!change(log.copy(books = log.books.map { if (it.id == now.id) filled else it }))) covers.delete(name)
        return isWaiting
    }

    /** Off for samples, as tests wait until nothing moves. */
    var isWavy = true
        private set

    /** Shows sample data and saves nothing. Only for tests and screenshots. */
    fun showSample(sample: Log) {
        isWavy = false
        showTour = false
        showNews = false
        database = null
        log = sample
        session = null
        screens.clear()
    }

    /** The tour or the news has been seen. */
    fun finishWelcome() {
        showTour = false
        showNews = false
        rememberWelcome()
    }

    /** Not remembered for sample data. */
    fun rememberWelcome() {
        if (database == null) return
        seenNews = WhatsNew.latest
        seen.edit().putBoolean("fullTourSeen", true).putInt("seenNews", WhatsNew.latest).apply()
    }

    /** Called when the app opens and at midnight. */
    fun refreshDay() {
        zone = ZoneId.systemDefault()
        today = LocalDate.now(zone)
    }

    fun open(screen: Screen) {
        if (screens.lastOrNull() != screen) screens.add(screen)
    }

    fun back() {
        screens.removeLastOrNull()
    }

    /** Saves first, so the screen never shows something that was not kept. */
    private fun change(new: Log = log, nextSession: Session? = session): Boolean {
        val next = new.notingFeats()
        try {
            database?.save(log, next, nextSession)
        } catch (e: SQLException) {
            problem = "That couldn't be saved. Check that your phone has free space, then try again."
            return false
        }
        if (database != null && next.settings.reminder != log.settings.reminder) {
            Reminders.schedule(getApplication(), next.settings.reminder)
        }
        log = next
        session = nextSession
        together.publishSoon()
        return true
    }

    fun updateSettings(edit: (ReadingSettings) -> ReadingSettings) {
        change(log.copy(settings = edit(log.settings)))
    }

    /** A book from someone in your group. */
    fun add(book: Book): Boolean = change(log.copy(books = log.books + book)).also { if (it) fillDetails() }

    fun setPages(bookId: String, pages: Int) {
        edit(bookId) { it.copy(totalPages = pages) }
    }

    private fun edit(bookId: String, edit: (Book) -> Book) =
        change(log.copy(books = log.books.map { if (it.id == bookId) edit(it) else it }))

    fun rate(book: Book, stars: Double) {
        edit(book.id) { it.copy(rating = stars) }
        together.updateReads()
    }

    fun review(book: Book, text: String) {
        edit(book.id) { it.copy(review = text.trim()) }
    }

    /** Also makes it the book the quick buttons add to. */
    private fun begin(bookId: String, edit: (Book) -> Book) {
        change(log.copy(books = log.books.map { if (it.id == bookId) edit(it) else it }, settings = log.settings.copy(currentBookId = bookId)))
    }

    fun startReading(book: Book) = begin(book.id) { it.copy(status = BookStatus.READING) }

    fun readAgain(book: Book) = begin(book.id) { it.readAgain() }

    fun showOnToday(book: Book) = begin(book.id) { it }

    fun stopReading(book: Book) {
        edit(book.id) { it.stopped() }
    }

    fun addNote(book: Book, note: String, isQuote: Boolean, page: Int) {
        if (note.isNotBlank()) change(log.noting(book, note.trim(), isQuote, page))
    }

    /** Call before goals change, so that a higher goal takes no picture away. */
    fun keepEarned() {
        val next = log.keepEarned(stats, today)
        if (next != log) change(next)
    }

    fun quickAdd(amount: Int) {
        val (next, entry) = log.quickAdding(amount, zone = zone) ?: return
        if (change(next)) celebrate(entry)
    }

    /** Logging and ending the session are saved together, so a session can never be logged twice. */
    fun logPlace(
        bookId: String, pages: Int, seconds: Int, audioAdvance: Int, note: String, date: Long, endsSession: Boolean, isDateChosen: Boolean,
        isQuote: Boolean, quotePage: Int,
    ): Boolean {
        // An untouched session that ran past midnight counts for both days.
        val running = session.takeIf { endsSession && !isDateChosen }
        val now = System.currentTimeMillis()
        val parts = running?.takeIf { it.elapsed(now) == seconds }?.parts(now, zone).orEmpty()
        val result = if (parts.size > 1) log.logging(parts, bookId, pages, audioAdvance, note, zone, isQuote, quotePage)
        else log.logging(
            log.book(bookId), pages, seconds, audioAdvance, note, parts.firstOrNull()?.date ?: date, zone = zone,
            isQuote = isQuote, quotePage = quotePage,
        )
        val isSaved = change(result?.first ?: log, if (endsSession) null else session)
        if (isSaved) result?.second?.let(::celebrate)
        return isSaved
    }

    private fun celebrate(entry: Entry) {
        if (entry.finishedBook) finishedId = entry.bookId
    }

    fun undoLast() {
        change(log.undoingLast(today, zone))
    }

    fun delete(entry: Entry) {
        change(log.deleting(entry, zone))
    }

    fun edit(entry: Entry, pages: Int, seconds: Int, date: Long, note: String, isQuote: Boolean, quotePage: Int): Boolean =
        change(log.editing(entry, pages, seconds, date, note, isQuote, quotePage, zone))

    /** Reading added to a day that has passed. */
    fun addEntry(bookId: String?, pages: Int, seconds: Int, date: Long, note: String, isQuote: Boolean, quotePage: Int, movesBook: Boolean): Boolean {
        val book = log.book(bookId)
        val moves = book != null && book.status == BookStatus.READING && movesBook
        val advance = if (moves && book?.isAudio == true) (seconds * book.speed).roundToInt() else 0
        val result = log.logging(
            book, pages, seconds, advance, note, date, zone = zone, movesBook = moves, isQuote = isQuote, quotePage = quotePage,
        ) ?: return false
        val isSaved = change(result.first)
        if (isSaved) celebrate(result.second)
        return isSaved
    }

    fun delete(book: Book) {
        if (change(log.deleting(book), session?.takeIf { it.bookId != book.id })) {
            covers.delete(book.cover)
            screens.remove(Screen.BookPage(book.id))
        }
    }

    fun startSession(book: Book): Boolean =
        session != null || change(nextSession = Session.start(book, System.currentTimeMillis()))

    /** For the Quick Settings tiles: starts the timer on a book you are listening to or reading. */
    fun quickStart(isAudio: Boolean) {
        val format = if (isAudio) BookFormat.AUDIO else BookFormat.PRINT
        val book = log.currentBook?.takeIf { it.format == format } ?: log.reading.firstOrNull { it.format == format }
        if (session == null && (book == null || !startSession(book))) return
        screens.clear()
        open(Screen.Reading)
    }

    fun toggleSession() {
        change(nextSession = session?.toggled(System.currentTimeMillis()))
    }

    fun pauseSession() {
        change(nextSession = session?.paused(System.currentTimeMillis()))
    }

    /** Yes, still reading. */
    fun confirmSession() {
        change(nextSession = session?.copy(confirmedAt = System.currentTimeMillis()))
    }

    fun discardSession() {
        change(nextSession = null)
    }

    fun save(draft: BookDraft, bookId: String?, cover: ByteArray?): Boolean {
        val (next, book) = log.saving(draft, bookId)
        if (!change(next)) return false
        val found = draft.found
        if (cover != null || bookId == null && found?.hasCover == true) viewModelScope.launch {
            // Saved before the cover arrived, so let it follow.
            val data = cover ?: found?.largeCover() ?: return@launch
            if (Covers.decode(data, 100) == null) return@launch
            val name = covers.save(data) ?: return@launch
            // The book may have changed or gone in the meantime.
            val isKept = log.book(book.id) != null &&
                change(log.copy(books = log.books.map { if (it.id == book.id) it.copy(cover = name) else it }))
            if (!isKept) covers.delete(name)
        }
        return true
    }
}

/** The full-size picture of a found book's cover. */
suspend fun FoundBook.largeCover(): ByteArray? = coverId?.let { OpenLibrary.cover(it, isLarge = true) } ?: coverUrl?.let { Web.picture(it) }
