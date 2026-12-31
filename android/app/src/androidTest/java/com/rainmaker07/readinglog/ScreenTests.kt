package com.rainmaker07.readinglog

import android.content.Intent
import android.graphics.Bitmap
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.rainmaker07.readinglog.data.Database
import com.rainmaker07.readinglog.data.SampleLog
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.model.Session
import com.rainmaker07.readinglog.model.logging
import com.rainmaker07.readinglog.ui.MainActivity
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File

/** Walks through the app with sample data and keeps a picture of each screen. */
@RunWith(AndroidJUnit4::class)
class ScreenTests {
    @get:Rule val screen = createEmptyComposeRule()
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    private fun withApp(picture: String = "cat", isAudio: Boolean = false, test: () -> Unit) {
        val intent = Intent(instrumentation.targetContext, MainActivity::class.java).putExtra("sample", picture).putExtra("audio", isAudio)
        ActivityScenario.launch<MainActivity>(intent).use { test() }
    }

    private fun snap(name: String) {
        screen.waitForIdle()
        // The opening screen fades out over the app, which the test rule doesn't know about.
        Thread.sleep(1000)
        val folder = InstrumentationRegistry.getArguments().getString("additionalTestOutputDir") ?: return
        val image = instrumentation.uiAutomation.takeScreenshot() ?: return
        File(folder).mkdirs()
        File(folder, "$name.png").outputStream().use { image.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    private fun tap(label: String) = screen.onNodeWithContentDescription(label).performClick()

    private fun waitForTotal(total: String) {
        screen.waitUntil(5_000) { screen.onAllNodes(hasTestTag("total") and hasText(total)).fetchSemanticsNodes().isNotEmpty() }
    }

    @Test fun tourAndNews() {
        val context = instrumentation.targetContext
        fun open(extra: String) = ActivityScenario.launch<MainActivity>(
            Intent(context, MainActivity::class.java).putExtra("sample", "cat").putExtra(extra, true))
        open("tour").use {
            screen.onNodeWithText("Get started").assertIsDisplayed()
            snap("40-tour-1")
            screen.onNodeWithText("Get started").performClick()
            for (page in 2..6) {
                screen.waitForIdle()
                snap("40-tour-$page")
                screen.onNodeWithText("Next").performClick()
            }
            snap("40-tour-7")
            screen.onNodeWithText("Start reading").performClick()
            waitForTotal("32")
        }
        open("news").use {
            snap("41-news")
            screen.onNodeWithText("Got it").performClick()
            waitForTotal("32")
        }
    }

    @Test fun loggingAndTabs() = withApp {
        waitForTotal("32")
        snap("01-today")
        tap("Add 10 pages")
        waitForTotal("42")
        tap("Undo last entry")
        waitForTotal("32")
        for ((i, tab) in listOf("Goals", "Journey", "Library", "Together").withIndex()) {
            screen.onNodeWithText(tab).performClick()
            snap("0${i + 2}-${tab.lowercase()}")
        }
    }

    @Test fun sessionToLog() = withApp {
        tap("Start a reading session")
        screen.onNodeWithText("Finish", substring = true).assertIsDisplayed()
        snap("06-session")
        screen.onNodeWithText("Finish", substring = true).performClick()
        repeat(2) { tap("One page more") }
        screen.onNodeWithText("+2 pages").assertIsDisplayed()
        snap("07-log")
        tap("Save")
        waitForTotal("34")
        screen.onNodeWithContentDescription("Start a reading session").assertIsDisplayed()
    }

    @Test fun addingABook() {
        for (picture in listOf("cat", "reef")) withApp(picture) {
            screen.onNodeWithText("Library").performClick()
            tap("Add a book")
            snap("08-add-book-$picture")
            screen.onNodeWithText("Type it in").performClick()
            screen.onNodeWithText("Title").performTextInput("Villette")
            screen.onNodeWithText("Pages").performTextInput("573")
            snap("09-new-book-$picture")
            tap("Save")
            screen.onNodeWithContentDescription("Villette, ").assertIsDisplayed()
        }
    }

    @Test fun picturesAndGoals() = withApp {
        tap("Choose a picture")
        snap("10-pictures")
        screen.onNodeWithTag("picture-owl").performClick()
        snap("11-today-owl")
        screen.onNodeWithText("Goals").performClick()
        tap("Edit goals")
        screen.onNodeWithText("Minutes").performClick()
        snap("12-edit-goals")
        tap("Done")
        screen.onNodeWithText("Today").performClick()
        screen.onNodeWithContentDescription("Add 15 minutes").assertIsDisplayed()
    }

    @Test fun listening() = withApp(isAudio = true) {
        tap("Add 10 minutes of listening")
        // Ten minutes of listening count as five pages.
        waitForTotal("37")
        screen.onNodeWithTag("currentBook").performClick()
        snap("13-log-audiobook")
    }

    @Test fun streakChallengesAndBadges() = withApp {
        screen.onNodeWithContentDescription("day streak", substring = true).performClick()
        snap("14-streak")
        tap("Close")
        screen.onNodeWithText("Goals").performClick()
        screen.onNodeWithText("Challenges and badges").performScrollTo()
        snap("15-goals-challenges")
        screen.onNodeWithText("Challenges and badges").performClick()
        snap("16-challenges")
        screen.onNodeWithText("Badge shelf").performScrollTo().performClick()
        snap("17-badges")
        // The screens underneath are hidden from the test, so this is the top one's.
        tap("Close")
        screen.onNodeWithText("Make your own").performScrollTo().performClick()
        screen.onNodeWithText("Genre").performClick()
        snap("18-new-genre-challenge")
    }

    @Test fun otherPictures() {
        for (picture in listOf("stack", "hills", "space", "dragon", "tea", "sheep", "penguin")) withApp(picture) { snap("20-today-$picture") }
    }

    /** What was saved has to come back exactly, and a logged session must not. */
    @Test fun savingAndLoading() {
        val context = instrumentation.targetContext
        val name = "test.db"
        context.deleteDatabase(name)
        val sample = SampleLog.make("sea", isAudio = true)
        val session = Session("main", "Middlemarch", false, 1000, 5)
        Database(context, name).use { it.save(Log(), sample, session) }
        val next = Database(context, name).use { database ->
            val (log, saved) = database.load()
            assertEquals(sample.books.toSet(), log.books.toSet())
            assertEquals(sample.entries.toSet(), log.entries.toSet())
            assertEquals(sample.settings, log.settings)
            assertEquals(session, saved)
            val next = log.logging(log.book("main"), 5)!!.first.let { all -> all.copy(books = all.books.filter { it.id != "next" }) }
            database.save(log, next, null)
            next
        }
        Database(context, name).use { database ->
            val (log, saved) = database.load()
            assertEquals(next.books.toSet(), log.books.toSet())
            assertEquals(next.entries.toSet(), log.entries.toSet())
            assertNull(saved)
        }
        context.deleteDatabase(name)
    }
}
