package com.rainmaker07.readinglog

import com.rainmaker07.readinglog.art.Artwork
import com.rainmaker07.readinglog.art.Kind
import com.rainmaker07.readinglog.art.Outline
import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.art.Scenes
import com.rainmaker07.readinglog.data.BookSearch
import com.rainmaker07.readinglog.data.OpenLibrary
import com.rainmaker07.readinglog.data.SampleLog
import com.rainmaker07.readinglog.model.*
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.IOException
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.ZoneId

private val utc: ZoneId = ZoneId.of("UTC")
private fun day(d: Int) = LocalDate.of(2026, 6, d)
private fun at(day: LocalDate, hour: Int = 12, zone: ZoneId = utc) = day.atTime(hour, 0).atZone(zone).toInstant().toEpochMilli()

class StatsTest {
    private fun entry(d: Int, pages: Int, seconds: Int = 0, book: String? = null, hour: Int = 12, isAudio: Boolean = false) =
        EntryInfo(day(d), at(day(d), hour), pages, seconds, book, CoverColor.TEAL, isAudio)

    private fun stats(vararg entries: EntryInfo, change: (ReadingSettings) -> ReadingSettings = { it }) =
        Stats(entries.toList(), change(ReadingSettings(pagesGoal = 50)))

    @Test fun streakIgnoresUnreadToday() {
        assertEquals(2, stats(entry(7, 5), entry(8, 5)).streak(day(9)))
        assertEquals(3, stats(entry(7, 5), entry(8, 5), entry(9, 1)).streak(day(9)))
        assertEquals(0, stats().streak(day(9)))
    }

    @Test fun missedDayBreaksStreakButRestDayDoesNot() {
        val entries = arrayOf(entry(5, 5), entry(7, 5), entry(8, 5))
        assertEquals(2, stats(*entries).streak(day(8)))
        assertEquals(3, stats(*entries) { it.copy(restDays = setOf(day(6))) }.streak(day(8)))
        assertEquals(3, stats(*entries) { it.copy(restWeekdays = setOf(DayOfWeek.SATURDAY)) }.streak(day(8)))
        assertEquals(1, stats(entry(1, 5)) { it.copy(restWeekdays = DayOfWeek.entries.toSet()) }.streak(day(9)))
    }

    @Test fun longestStreak() = assertEquals(3, stats(entry(1, 1), entry(2, 1), entry(3, 1), entry(6, 1)).longestStreak(day(9)))

    @Test fun layersStackByBookAndStopAtFull() {
        val layers = stats(entry(9, 10, book = "a", hour = 8), entry(9, 20, book = "b", hour = 9), entry(9, 5, book = "a", hour = 10)).layers(day(9))
        assertEquals(listOf("a", "b"), layers.map { it.id })
        assertEquals(0.3, layers[0].top, 0.001)
        assertEquals(0.7, layers[1].top, 0.001)
        assertEquals(1.0, stats(entry(9, 500)).layers(day(9)).last().top, 0.0)
    }

    @Test fun runningSessionGoesOnTopWithoutCounting() {
        val stats = stats(entry(9, 10))
        assertEquals("b", stats.layers(day(9), entry(9, 5, book = "b")).last().id)
        assertEquals(10, stats.total(day(9)))
    }

    @Test fun listeningFillsEitherGoal() {
        val both = arrayOf(entry(9, 10), entry(9, 0, seconds = 1200, isAudio = true))
        assertEquals(20, stats(*both).total(day(9)))
        assertEquals(10, stats(*both) { it.copy(countListening = false) }.total(day(9)))
        assertEquals(20, stats(*both) { it.copy(unit = GoalUnit.MINUTES) }.total(day(9)))
    }

    @Test fun pagesPerDayAndPace() {
        assertEquals(24, Stats.perDay(512, day(30), day(9)))
        assertEquals(40, Stats.perDay(40, day(1), day(9)))
        assertEquals(3, Stats.pace(13, 24, day(9)))
    }

    @Test fun monthTotals() {
        val may = EntryInfo(LocalDate.of(2026, 5, 31), 0, 7, 0, null, CoverColor.TEAL)
        val lastYear = EntryInfo(LocalDate.of(2025, 6, 9), 0, 90, 0, null, CoverColor.TEAL)
        val totals = stats(may, lastYear, entry(1, 10), entry(30, 5)).monthTotals(2026)
        assertEquals(7, totals[4])
        assertEquals(15, totals[5])
        assertEquals(22, totals.sum())
    }

    @Test fun readingSpeed() {
        assertEquals(40.0, stats(entry(9, 20, seconds = 1800), entry(9, 99)).pagesPerHour()!!, 0.01)
        assertNull(stats(entry(9, 99)).pagesPerHour())
    }

    @Test fun stackMessages() {
        assertTrue(StackMilestone.message(0.0).startsWith("Finish a book"))
        assertTrue(StackMilestone.message(18.0).endsWith("28 cm more and your stack is as tall as a sitting cat."))
        assertTrue(StackMilestone.message(2000.0).endsWith("taller than a house!"))
    }
}

class ActionTest {
    private val now = at(day(9))
    private val book = Book("emma", "Emma", "", 100, 10, CoverColor.TEAL, addedAt = 1)
    private val audio = book.copy(id = "audio", format = BookFormat.AUDIO, totalPages = 0, currentPage = 0, audioLength = 3600, audioPosition = 600, speed = 1.5)
    private val log = Log(listOf(book, audio), settings = ReadingSettings(currentBookId = "emma"))

    private fun Log.add(id: String?, pages: Int = 0, seconds: Int = 0, advance: Int = 0, date: Long = now, now: Long = this@ActionTest.now) =
        logging(book(id), pages, seconds, advance, date = date, now = now, zone = utc)

    @Test fun loggingMovesTheBookAndUndoRestoresIt() {
        val (next, _) = log.add("emma", 5)!!
        assertEquals(15, next.book("emma")!!.currentPage)
        val undone = next.undoingLast(day(9), utc)
        assertEquals(log.books, undone.books)
        assertTrue(undone.entries.isEmpty())
    }

    @Test fun finishingCapsPagesAndCanBeUndone() {
        val (next, entry) = log.add("emma", 200)!!
        assertEquals(90, entry.pages)
        assertTrue(entry.finishedBook)
        assertEquals(BookStatus.FINISHED, next.book("emma")!!.status)
        assertEquals(book, next.undoingLast(day(9), utc).book("emma"))
    }

    @Test fun listeningMovesTheAudiobook() {
        val quick = log.copy(settings = log.settings.copy(currentBookId = "audio")).quickAdding(10, now, utc)!!
        assertEquals(1500, quick.first.book("audio")!!.audioPosition)
        assertEquals(600, quick.second.seconds)
        val (done, entry) = log.add("audio", seconds = 60, advance = 9999)!!
        assertEquals(3000, entry.audioAdvance)
        assertEquals(BookStatus.FINISHED, done.book("audio")!!.status)
    }

    @Test fun nothingToLog() {
        assertNull(log.add("emma"))
        assertNull(Log().quickAdding(5, now, utc))
        assertEquals(300, Log(settings = ReadingSettings(unit = GoalUnit.MINUTES)).quickAdding(5, now, utc)!!.second.seconds)
    }

    @Test fun undoTakesBackWhatWasLoggedLastEvenIfItIsForEarlier() {
        val first = log.add("emma", 5, date = at(day(9), 11), now = now)!!.first
        val second = first.add("emma", 7, date = at(day(9), 8), now = now + 1000)!!.first
        assertEquals(listOf(5), second.undoingLast(day(9), utc).entries.map { it.pages })
        assertEquals(second, second.undoingLast(day(10), utc))
    }

    @Test fun aDayKeepsItsFirstPicture() {
        val started = log.add("emma", 1)!!.first
        val changed = started.copy(settings = started.settings.copy(picture = Picture.OWL))
        assertEquals(Picture.CAT, changed.add("emma", 1)!!.first.settings.picture(day(9)))
    }

    @Test fun deletingABookKeepsItsEntriesAndColour() {
        val next = log.add("emma", 5)!!.first.let { it.deleting(it.book("emma")!!) }
        assertNull(next.book("emma"))
        assertEquals(CoverColor.TEAL, next.stats(utc).entries(day(9)).single().color)
    }

    @Test fun startingABookFromUpNextMakesItCurrent() {
        val waiting = log.copy(books = log.books + book.copy(id = "next", status = BookStatus.WANT_TO_READ, currentPage = 0))
        val draft = BookDraft.of(waiting.book("next")!!)
        assertEquals("emma", waiting.saving(draft, "next").first.settings.currentBookId)
        val started = waiting.saving(draft.copy(status = BookStatus.READING), "next").first
        assertEquals("next", started.currentBook!!.id)
        // Correcting a detail of another book you are reading must not switch to it.
        assertEquals("next", started.saving(BookDraft.of(started.book("emma")!!), "emma").first.settings.currentBookId)
    }

    @Test fun savingAnAudiobookKeepsTheExactSeconds() {
        val exact = log.copy(books = listOf(audio.copy(audioPosition = 634)))
        assertEquals(634, exact.saving(BookDraft.of(exact.books[0]), "audio").first.books[0].audioPosition)
    }

    @Test fun hugeTypedNumbersAreKeptSensible() {
        val draft = BookDraft("Emma", totalPages = 999_999, currentPage = -5, hours = 999_999, placeHours = 999_999)
        assertEquals(20_000, draft.pageCount)
        assertEquals(0, draft.page)
        assertEquals(999 * 3600, draft.audioPosition)
        assertFalse(BookDraft("Emma").isValid)
    }

    @Test fun raisingAGoalKeepsEarnedPictures() {
        val easy = Log(
            entries = listOf(Entry(date = at(day(8)), addedAt = 0, pages = 5), Entry(date = at(day(9)), addedAt = 0, pages = 5)),
            settings = ReadingSettings(pagesGoal = 5),
        )
        val kept = easy.keepEarned(easy.stats(utc), day(9))
        val harder = kept.copy(settings = kept.settings.copy(pagesGoal = 100))
        assertTrue(Picture.HEDGEHOG in harder.earned(harder.stats(utc), day(9)))
    }

    @Test fun finishedBooksOfAYearComeInOrder() {
        fun done(id: String, date: LocalDate) = book.copy(id = id, status = BookStatus.FINISHED, finishedAt = at(date))
        val books = listOf(done("b", day(9)), done("a", day(1)), done("old", LocalDate.of(2025, 12, 31)), book)
        assertEquals(listOf("a", "b"), books.finishedIn(2026, utc).map { it.id })
    }

    @Test fun streakSurvivesAClockChange() {
        val york = ZoneId.of("America/New_York")
        val days = (6..10).map { LocalDate.of(2026, 3, it) }
        val stats = Log(entries = days.map { Entry(date = at(it, 21, york), addedAt = 0, pages = 5) }).stats(york)
        assertEquals(5, stats.streak(days.last()))
    }
}

class SavedTextTest {
    @Test fun settingsRoundTrip() {
        val settings = ReadingSettings(
            GoalUnit.MINUTES, 45, 20, 30, setOf(DayOfWeek.SUNDAY), setOf(day(3)), Picture.SEA, mapOf(day(2) to Picture.OWL),
            setOf(Picture.DRAGON), "book", false,
        )
        assertEquals(settings, ReadingSettings.fromJson(settings.toJson()))
        assertEquals(ReadingSettings(), ReadingSettings.fromJson(ReadingSettings().toJson()))
    }

    @Test fun unknownSettingsFallBack() {
        assertEquals(ReadingSettings(unit = GoalUnit.MINUTES), ReadingSettings.fromJson("""{"unit":"MINUTES","picture":"gone"}"""))
        assertEquals(ReadingSettings(), ReadingSettings.fromJson("nonsense"))
        assertEquals(ReadingSettings(), ReadingSettings.fromJson(null))
    }

    @Test fun sessionPausesResumesAndSurvivesClosingTheApp() {
        val start = Session("emma", "Emma", false, 1_000_000)
        val paused = start.toggled(1_060_000)
        assertEquals(60, paused.elapsed(1_500_000))
        assertEquals(paused, paused.paused(1_500_000))
        val resumed = paused.toggled(1_500_000)
        assertEquals(90, resumed.elapsed(1_530_000))
        for (session in listOf(start, paused, resumed)) assertEquals(session, Session.fromJson(session.toJson()))
        assertNull(Session.fromJson(null))
        assertEquals("1:02:05", 3725.clock)
    }
}

class SearchTest {
    private val asked = mutableListOf<String>()
    private var isOffline = false
    private val search = BookSearch(pause = 0) { query ->
        asked += query
        if (isOffline) throw IOException()
        listOf(FoundBook(query, query, "", 100))
    }

    private suspend fun type(text: String) {
        search.text = text
        search.run()
    }

    @Test fun comingBackKeepsTheResults() = runTest {
        type("emma")
        type("emma")
        assertEquals(listOf("emma"), asked)
        type("")
        assertTrue(search.results.isEmpty())
        type("emma")
        assertEquals(2, asked.size)
        assertEquals(1, search.results.size)
    }

    @Test fun aFailedSearchIsTriedAgain() = runTest {
        isOffline = true
        type("emma")
        assertEquals(BookSearch.Phase.FAILED, search.phase)
        isOffline = false
        type("emma")
        assertEquals(BookSearch.Phase.DONE, search.phase)
    }

    @Test fun recognisesIsbns() {
        assertEquals("9780141439587", OpenLibrary.isbn("978-0-14-143958-7"))
        assertEquals("080442957X", OpenLibrary.isbn("0-8044-2957-x"))
        for (text in listOf("5012345678900", "Emma", "1984")) assertNull(OpenLibrary.isbn(text))
    }

    @Test fun readsOpenLibrary() {
        val books = OpenLibrary.decode(
            """{"docs":[{"key":"/works/1","title":"Emma","author_name":["Jane Austen"],"number_of_pages_median":474,"cover_i":7},{"key":"/works/2"}]}""",
        )
        assertEquals(FoundBook("/works/1", "Emma", "Jane Austen", 474, null, 7), books[0])
        assertEquals("Untitled", books[1].title)
    }
}

class ArtTest {
    @Test fun everyPictureCanBeDrawn() {
        assertEquals(37, Picture.entries.size)
        for (picture in Picture.entries) when (picture.kind) {
            Kind.SCENE -> assertTrue(picture.title, Scenes.of(picture).all { !it.outline.isEmpty })
            Kind.STACK -> assertNull(Artwork.of(picture))
            else -> {
                val art = Artwork.of(picture)!!
                assertTrue(picture.title, art.parts.isNotEmpty())
                assertTrue(picture.title, (art.under + art.over).none { it.outline.isEmpty })
                assertEquals(picture.title, picture.kind == Kind.OBJECT, art.over.isEmpty())
            }
        }
        // Each scene must have its own drawing rather than falling back to the hills.
        val scenes = Picture.entries.filter { it.kind == Kind.SCENE }.map { picture -> Scenes.of(picture).map { it.color } }
        assertEquals(scenes.size, scenes.toSet().size)
    }

    @Test fun readsPaths() {
        assertEquals(listOf(-10f, -5.5f, 30f, 20f), Outline.parse("M-10 20H30V-5.5L0 0Z").bounds)
        val turned = Outline.parse("E50 40 20 10 90").bounds
        for ((expected, found) in listOf(40f, 20f, 60f, 60f).zip(turned)) assertEquals(expected, found, 0.01f)
    }

    @Test fun sampleLogMakesSense() {
        val log = SampleLog.make("owl", isAudio = false)
        assertEquals(Picture.OWL, log.settings.picture)
        assertEquals("Middlemarch", log.currentBook!!.title)
        assertNotEquals(0, log.stats(ZoneId.systemDefault()).streak(LocalDate.now()))
    }
}
