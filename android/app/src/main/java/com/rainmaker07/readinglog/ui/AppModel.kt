package com.rainmaker07.readinglog.ui

import android.app.Application
import android.database.SQLException
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.rainmaker07.readinglog.data.Audible
import com.rainmaker07.readinglog.data.BookSearch
import com.rainmaker07.readinglog.data.Covers
import com.rainmaker07.readinglog.data.Database
import com.rainmaker07.readinglog.data.OpenLibrary
import com.rainmaker07.readinglog.data.Web
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookFormat
import com.rainmaker07.readinglog.model.BookDraft
import com.rainmaker07.readinglog.model.Entry
import com.rainmaker07.readinglog.model.FoundBook
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.model.ReadingSettings
import com.rainmaker07.readinglog.model.Session
import com.rainmaker07.readinglog.model.Stats
import com.rainmaker07.readinglog.model.deleting
import com.rainmaker07.readinglog.model.keepEarned
import com.rainmaker07.readinglog.model.logging
import com.rainmaker07.readinglog.model.quickAdding
import com.rainmaker07.readinglog.model.saving
import com.rainmaker07.readinglog.model.undoingLast
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.ZoneId

enum class Tab { TODAY, GOALS, JOURNEY, LIBRARY, SEARCH }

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
    data class PickCover(val title: String, val author: String, val onPick: (ByteArray) -> Unit) : Screen
    data class DayDetail(val day: LocalDate) : Screen
}

class AppModel(app: Application) : AndroidViewModel(app) {
    private var database: Database? = Database(app)
    val covers = Covers(app)
    val search = BookSearch(listen = Audible::search)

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
    val screens = mutableStateListOf<Screen>()
    /** Title of the book that was just finished. */
    var finished by mutableStateOf<String?>(null)
    var problem by mutableStateOf<String?>(null)

    init {
        database?.load()?.let { (savedLog, savedSession) ->
            log = savedLog
            session = savedSession
        }
    }

    /** Off for samples, as tests wait until nothing moves. */
    var isWavy = true
        private set

    /** Shows sample data and saves nothing. Only for tests and screenshots. */
    fun showSample(sample: Log) {
        isWavy = false
        database = null
        log = sample
        session = null
        screens.clear()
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
    private fun change(next: Log = log, nextSession: Session? = session): Boolean {
        try {
            database?.save(log, next, nextSession)
        } catch (e: SQLException) {
            problem = "That couldn't be saved. Check that your phone has free space, then try again."
            return false
        }
        log = next
        session = nextSession
        return true
    }

    fun updateSettings(edit: (ReadingSettings) -> ReadingSettings) {
        change(log.copy(settings = edit(log.settings)))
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
    fun logPlace(bookId: String, pages: Int, seconds: Int, audioAdvance: Int, note: String, date: Long, endsSession: Boolean): Boolean {
        val result = log.logging(log.book(bookId), pages, seconds, audioAdvance, note, date, zone = zone)
        val isSaved = change(result?.first ?: log, if (endsSession) null else session)
        if (isSaved) result?.second?.let(::celebrate)
        return isSaved
    }

    private fun celebrate(entry: Entry) {
        if (entry.finishedBook) finished = log.book(entry.bookId)?.title
    }

    fun undoLast() {
        change(log.undoingLast(today, zone))
    }

    fun delete(entry: Entry) {
        change(log.deleting(entry))
    }

    fun delete(book: Book) {
        if (change(log.deleting(book), session?.takeIf { it.bookId != book.id })) covers.delete(book.cover)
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
