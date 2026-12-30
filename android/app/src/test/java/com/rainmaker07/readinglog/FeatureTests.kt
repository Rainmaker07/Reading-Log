package com.rainmaker07.readinglog

import com.rainmaker07.readinglog.art.IconData
import com.rainmaker07.readinglog.data.Audible
import com.rainmaker07.readinglog.data.BookSearch
import com.rainmaker07.readinglog.data.GoogleBooks
import com.rainmaker07.readinglog.data.OpenLibrary
import com.rainmaker07.readinglog.model.*
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId

private val utc: ZoneId = ZoneId.of("UTC")
private fun day(d: Int) = LocalDate.of(2026, 6, d)

private fun stats(pages: Map<Int, Int>, rest: Set<LocalDate> = emptySet()) = Stats(
    pages.map { (d, n) -> EntryInfo(day(d), d.toLong(), n, n * 60, null, CoverColor.TEAL) },
    ReadingSettings(pagesGoal = 10, restDays = rest),
)

class SaverTest {
    @Test fun beatingTheGoalThreeTimesEarnsASaver() {
        val run = stats(mapOf(1 to 11, 2 to 11, 3 to 11, 5 to 5)).streakRun(day(5))
        assertEquals(4, run.current)
        assertEquals(setOf(day(4)), run.saved)
        assertEquals(0, run.savers)
    }

    @Test fun meetingItExactlyEarnsNothing() {
        val run = stats(mapOf(1 to 10, 2 to 10, 3 to 10, 5 to 5)).streakRun(day(5))
        assertEquals(1, run.current)
        assertEquals(3, run.longest)
    }

    @Test fun aSaverIsKeptWhenItCannotCoverTheGap() {
        val run = stats(mapOf(1 to 11, 2 to 11, 3 to 11, 7 to 5)).streakRun(day(7))
        assertEquals(1, run.current)
        assertEquals(1, run.savers)
    }

    @Test fun noMoreThanTwoAreHeld() {
        assertEquals(2, stats((1..12).associateWith { 11 }).streakRun(day(12)).savers)
        assertEquals(4, stats(mapOf(1 to 11, 2 to 11, 3 to 11, 6 to 1), setOf(day(4))).streak(day(6)))
    }
}

class ChallengeTest {
    private fun challenge(kind: Challenge.Kind, amount: Int, genre: Genre? = null, from: Int = 1, to: Int = 20) =
        Challenge("c", kind, amount, genre, day(from), day(to))

    @Test fun countsOnlyInsideTheDates() {
        val stats = stats(mapOf(1 to 50, 2 to 30, 3 to 30))
        val pages = challenge(Challenge.Kind.PAGES, 60, from = 2, to = 3).progress(stats, emptyList())
        assertEquals(60, pages.done)
        assertEquals(day(3), pages.completed)
        assertNull(challenge(Challenge.Kind.MINUTES, 100, from = 2, to = 3).progress(stats, emptyList()).completed)
    }

    @Test fun genresAndLongBooks() {
        val books = listOf(
            BookInfo(200, genre = Genre.MYSTERY, finishes = listOf(day(3))),
            BookInfo(800, page = 300, isReading = true, genre = Genre.MYSTERY),
        )
        assertEquals(1, challenge(Challenge.Kind.GENRE, 2, Genre.MYSTERY).progress(stats(emptyMap()), books).done)
        val long = challenge(Challenge.Kind.CHUNK, 1).progress(stats(emptyMap()), books)
        assertEquals(300 to 800, long.done to long.total)
    }

    @Test fun badges() {
        val books = listOf(
            BookInfo(600, genre = Genre.MYSTERY, finishes = listOf(day(2))),
            BookInfo(genre = Genre.MYSTERY, finishes = listOf(day(5))),
        )
        val earned = Badge.all(stats((1..7).associateWith { 60 }), books).filter { it.isEarned }.map { it.kind }.toSet()
        assertEquals(
            setOf(Badge.Kind.FIRST_FINISH, Badge.Kind.SEVEN_DAYS, Badge.Kind.WEEKEND, Badge.Kind.MYSTERY_MONTH, Badge.Kind.CHUNKSTER),
            earned,
        )
    }

    @Test fun savedWithTheSettings() {
        val settings = ReadingSettings(challenges = Challenge.presets(day(3)))
        assertEquals(settings, ReadingSettings.fromJson(settings.toJson()))
        // 3 June 2026 is a Wednesday.
        assertEquals(day(7), settings.challenges[0].to)
    }

    @Test fun everyIconCanBeRead() {
        val icons = Genre.entries.map { it.picture } + Badge.all(stats(emptyMap()), emptyList()).map { it.picture } +
            listOf(IconData.mug, IconData.flame, IconData.tome, IconData.glass, IconData.medal, IconData.lockedMedal, IconData.sparkle)
        assertTrue(icons.all { it.isNotEmpty() })
    }
}

class CatalogueTest {
    @Test fun readsAudible() {
        val books = Audible.decode(
            """{"products":[{"asin":"A","title":"Middlemarch","authors":[{"name":"George Eliot"}],"runtime_length_min":2138,
            "product_images":{"500":"https://x/a.jpg"},"release_date":"2011-03-17","category_ladders":[{"ladder":[{"name":"Classics"}]}]},
            {"asin":"B","title":"Podcast"}]}""",
        )
        assertEquals(1, books.size)
        assertEquals(Genre.CLASSICS, books[0].genre)
        assertEquals(2011, books[0].year)
        val draft = BookDraft.of(books[0])
        assertEquals(BookFormat.AUDIO, draft.format)
        assertEquals(2138 * 60, draft.audioLength)
    }

    @Test fun readsAudnexusWithTheLengthAsText() {
        assertEquals(885, Audible.decodeNexus("""[{"asin":"A","title":"Emma","runtimeLengthMin":"885"}]""")[0].audioMinutes)
    }

    @Test fun searchShowsAudiobooksAndSearchesAnIsbnByItsTitle() = runTest {
        val asked = mutableListOf<String>()
        val heard = FoundBook("a", "Emma", "Jane Austen", 0, audioMinutes = 885)
        val search = BookSearch(0, { asked += it; listOf(heard) }) { listOf(FoundBook("p", "Emma", "Jane Austen", 400)) }
        search.text = "9780141439587"
        search.run()
        assertEquals(listOf("Emma Jane Austen"), asked)
        assertEquals(listOf(heard), search.audiobooks)
        assertEquals(1, search.results.size)
    }

    @Test fun readsCovers() {
        assertEquals(listOf(5L, 7L), OpenLibrary.decodeEditions("""{"entries":[{"covers":[5]},{"covers":[-1]},{},{"covers":[7]},{"covers":[5]}]}"""))
        assertEquals(
            listOf("https://x/a?zoom=1"),
            GoogleBooks.decode("""{"items":[{"volumeInfo":{"imageLinks":{"thumbnail":"http://x/a?zoom=1&edge=curl"}}},{"volumeInfo":{}}]}"""),
        )
    }

    @Test fun genreGuess() {
        assertEquals(Genre.SCIFI, Genre.guess(listOf("Fiction", "Science fiction")))
        assertNull(Genre.guess(listOf("Fiction")))
    }
}
