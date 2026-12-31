package com.rainmaker07.readinglog.ui

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.slideInVertically
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.LibraryBooks
import androidx.compose.material.icons.automirrored.filled.MenuBook
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.TrackChanges
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.core.view.WindowCompat
import com.rainmaker07.readinglog.BuildConfig
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.data.SampleLog
import kotlinx.coroutines.delay
import com.rainmaker07.readinglog.model.of
import java.time.Duration
import java.time.ZonedDateTime

class MainActivity : ComponentActivity() {
    private val model: AppModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        // Test builds can open with sample data: the extra names a picture.
        if (BuildConfig.DEBUG) intent.getStringExtra("sample")?.let { model.showSample(SampleLog.make(it, intent.getBooleanExtra("audio", false))) }
        if (BuildConfig.DEBUG) {
            if (intent.getBooleanExtra("tour", false)) model.showTour = true
            if (intent.getBooleanExtra("news", false)) model.showNews = true
        }
        // Only on a fresh start, or coming back to the app would start the timer again.
        if (savedInstanceState == null) start(intent)
        setContent {
            ReadingLogTheme {
                val hasDarkIcons = hasDarkStatusIcons(model)
                SideEffect { WindowCompat.getInsetsController(window, window.decorView).isAppearanceLightStatusBars = hasDarkIcons }
                Root(model)
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        start(intent)
    }

    /** The Quick Settings tiles open the app with what to start. */
    private fun start(intent: Intent) {
        // A tap on one of the group's notifications opens Together, where it plays.
        if (intent.hasExtra("together")) {
            model.screens.clear()
            model.tab = Tab.TOGETHER
        }
        when (intent.getStringExtra("start")) {
            "read" -> model.quickStart(isAudio = false)
            "listen" -> model.quickStart(isAudio = true)
        }
    }

    override fun onResume() {
        super.onResume()
        model.refreshDay()
        model.together.publishSoon()
        model.isInFront = true
    }

    override fun onPause() {
        super.onPause()
        model.isInFront = false
    }
}

/** The clock and battery have to be readable on whatever is at the top of the screen. */
@Composable
private fun hasDarkStatusIcons(model: AppModel): Boolean {
    val top = model.screens.lastOrNull()
    return when {
        top == Screen.Reading -> false
        top == Screen.AddBook -> !model.log.settings.picture.theme.isLowerDark
        top == null && (model.tab == Tab.TODAY || model.tab == Tab.TOGETHER) -> true
        top == Screen.ReadingRoom || top is Screen.BuddyPage -> true
        else -> !isSystemInDarkTheme()
    }
}

@Composable
private fun Root(model: AppModel) {
    LaunchedEffect(model.today, model.zone) {
        // The day changes even if the app is left open.
        val now = ZonedDateTime.now(model.zone)
        val midnight = now.toLocalDate().plusDays(1).atStartOfDay(model.zone)
        delay(Duration.between(now, midnight).toMillis() + 500)
        model.refreshDay()
    }
    BackHandler(enabled = model.screens.isNotEmpty() || model.tab != Tab.TODAY) {
        if (model.screens.isNotEmpty()) model.back() else model.tab = Tab.TODAY
    }
    Box(Modifier.fillMaxSize()) {
        Surface(Modifier.fillMaxSize().hiddenIf(model.screens.isNotEmpty()), color = MaterialTheme.colorScheme.background) {
            Column {
                Box(Modifier.weight(1f)) {
                    when (model.tab) {
                        Tab.TODAY -> TodayScreen(model)
                        Tab.GOALS -> GoalsScreen(model)
                        Tab.JOURNEY -> JourneyScreen(model)
                        Tab.LIBRARY -> LibraryScreen(model)
                        Tab.TOGETHER -> TogetherScreen(model)
                    }
                }
                Tabs(model)
            }
        }
        // Everything stays in place underneath, so going back finds it as it was.
        model.screens.forEachIndexed { i, screen ->
            key(i, screen) {
                val isShown = remember { MutableTransitionState(false).apply { targetState = true } }
                AnimatedVisibility(isShown, Modifier.hiddenIf(i < model.screens.lastIndex), enter = slideInVertically { it / 6 } + fadeIn()) {
                    when (screen) {
                        Screen.Reading -> SessionScreen(model)
                        is Screen.LogPlace -> LogScreen(model, screen)
                        Screen.Gallery -> GalleryScreen(model)
                        Screen.AddBook -> AddBookScreen(model)
                        is Screen.EditBook -> BookEditor(model, screen)
                        Screen.EditGoals -> GoalEditor(model)
                        is Screen.DayDetail -> DayScreen(model, screen.day)
                        is Screen.Wrapped -> WrappedScreen(model, screen)
                        Screen.Streak -> StreakScreen(model)
                        Screen.Challenges -> ChallengesScreen(model)
                        Screen.NewChallenge -> NewChallengeScreen(model)
                        Screen.Badges -> BadgeScreen(model)
                        Screen.Invite -> InviteScreen(model)
                        Screen.ReadingRoom -> ReadingRoomScreen(model)
                        is Screen.BookPage -> BookScreen(model, screen.id)
                        is Screen.BuddyPage -> BuddyScreen(model, screen.id)
                        Screen.NewBuddy -> NewBuddyScreen(model)
                        is Screen.PickCover -> CoverPickerScreen(model, screen)
                    }
                }
            }
        }
    }
    if (model.showTour && model.session == null) {
        // Counts as seen once shown, so closing the app halfway doesn't bring it back.
        LaunchedEffect(Unit) { model.rememberWelcome() }
        Tour(model, isReplay = false) { addBook ->
            model.finishWelcome()
            if (addBook) model.open(Screen.AddBook)
        }
    } else if (model.showNews) NewsCard(model)
    model.log.book(model.finishedId)?.let { book ->
        AlertDialog(
            onDismissRequest = { model.finishedId = null },
            title = { Text("You finished ${book.title}!") },
            text = { Text("It now has its own spine on this year's shelf.") },
            confirmButton = { TextButton({ model.finishedId = null }) { Text("Put it on the shelf") } },
            dismissButton = {
                // Its page already has the stars.
                if (model.screens.lastOrNull() != Screen.BookPage(book.id)) TextButton({
                    model.finishedId = null
                    model.open(Screen.BookPage(book.id))
                }) { Text("Rate it") }
            },
        )
    }
    model.restoring?.let { backup ->
        Confirm(
            "Replace everything with this backup?",
            "It holds ${backup.log.books.size.of("book")}. What is in the app now is removed.",
            "Replace everything", { model.restoring = null },
        ) { model.restore(backup) }
    }
    model.notice?.let { text -> Notice("Backup", text, "OK") { model.notice = null } }
    model.problem?.let { problem -> Notice("Not saved", problem, "OK") { model.problem = null } }
}

/** Covered screens are not read out by TalkBack. */
private fun Modifier.hiddenIf(isCovered: Boolean) = if (isCovered) clearAndSetSemantics {} else this

@Composable
private fun Notice(title: String, text: String, button: String, onDismiss: () -> Unit) = AlertDialog(
    onDismissRequest = onDismiss,
    title = { Text(title) },
    text = { Text(text) },
    confirmButton = { TextButton(onDismiss) { Text(button) } },
)

@Composable
private fun Tabs(model: AppModel) {
    // On Today the bar carries on the colour of the picture's ground.
    val theme = model.log.settings.picture.theme.takeIf { model.tab == Tab.TODAY }
    val onBar = when {
        model.tab == Tab.TOGETHER -> Ink
        theme == null -> MaterialTheme.colorScheme.onSurface
        theme.isLowerDark -> Color.White
        else -> Ink
    }
    val colors = if (theme == null && model.tab != Tab.TOGETHER) NavigationBarItemDefaults.colors() else NavigationBarItemDefaults.colors(
        selectedIconColor = onBar, selectedTextColor = onBar, unselectedIconColor = onBar.copy(alpha = 0.8f),
        unselectedTextColor = onBar.copy(alpha = 0.8f), indicatorColor = if (theme?.isLowerDark == true) Color.White.copy(alpha = 0.22f) else Color.White.copy(alpha = 0.55f),
    )
    val together = model.tab == Tab.TOGETHER
    NavigationBar(containerColor = theme?.let { rgb(it.lower) } ?: if (together) SunLow else MaterialTheme.colorScheme.surfaceContainer) {
        for (tab in Tab.entries) {
            val (title, icon) = when (tab) {
                Tab.TODAY -> "Today" to Icons.AutoMirrored.Filled.MenuBook
                Tab.GOALS -> "Goals" to Icons.Filled.TrackChanges
                Tab.JOURNEY -> "Journey" to Icons.Filled.CalendarMonth
                Tab.LIBRARY -> "Library" to Icons.AutoMirrored.Filled.LibraryBooks
                Tab.TOGETHER -> "Together" to Icons.Filled.People
            }
            NavigationBarItem(
                selected = model.tab == tab, onClick = { model.tab = tab },
                icon = { Icon(icon, null) }, label = { Text(title, maxLines = 1) }, colors = colors,
            )
        }
    }
}
