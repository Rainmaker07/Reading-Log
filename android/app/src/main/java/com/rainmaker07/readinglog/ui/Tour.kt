package com.rainmaker07.readinglog.ui

import androidx.activity.compose.BackHandler
import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.LibraryBooks
import androidx.compose.material.icons.automirrored.filled.MenuBook
import androidx.compose.material.icons.automirrored.filled.StarHalf
import androidx.compose.material.icons.filled.BookmarkRemove
import androidx.compose.material.icons.filled.Percent
import androidx.compose.material.icons.filled.Pets
import androidx.compose.material.icons.filled.Save
import androidx.compose.material.icons.filled.UnfoldMore
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.Headphones
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Photo
import androidx.compose.material.icons.filled.Celebration
import androidx.compose.material.icons.filled.MilitaryTech
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.rainmaker07.readinglog.art.Detail
import com.rainmaker07.readinglog.model.FillLayer
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.art.Kind
import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.art.PictureView
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.GoalUnit
import kotlinx.coroutines.launch

/**
 * Something big enough to tell people about after an update. A new feature of that
 * size gets a line here, with the number one higher than the last.
 */
data class WhatsNew(val version: Int, val icon: ImageVector, val color: CoverColor, val title: String, val text: String) {
    companion object {
        val all = listOf(
            WhatsNew(5, Icons.Filled.Percent, CoverColor.BLUE, "Page or percent, per book", "Each book remembers how you log it"),
            WhatsNew(4, Icons.Filled.Pets, CoverColor.TEAL, "Ten new animals", "Earned by how you read. See Pictures"),
            WhatsNew(3, Icons.Filled.BookmarkRemove, CoverColor.PLUM, "Didn't finish", "A shelf for books you gave up on"),
            WhatsNew(3, Icons.AutoMirrored.Filled.StarHalf, CoverColor.AMBER, "Half stars", "Tap a star twice for a half"),
            WhatsNew(3, Icons.AutoMirrored.Filled.LibraryBooks, CoverColor.TEAL, "A page for every book", "Ratings, reviews, quotes and history"),
            WhatsNew(3, Icons.Filled.Save, CoverColor.BLUE, "Backups", "Save your log to a file, from Library"),
            WhatsNew(2, Icons.Filled.UnfoldMore, CoverColor.PLUM, "Switch books by cover", "The arrows beside your book on Today"),
            WhatsNew(1, Icons.Filled.Celebration, CoverColor.TOMATO, "Cheer and nudge animations", "See your friend's animal jump"),
            WhatsNew(1, Icons.Filled.Headphones, CoverColor.INK, "Audiobook symbols", "See who is listening"),
            WhatsNew(1, Icons.Filled.Photo, CoverColor.TEAL, "Covers in Together", "Real covers in the feed"),
        )
        val latest = all.maxOf { it.version }
    }
}

private val grounds = listOf(
    0xFFC94A to 0xFFB82E, 0xF9BFD0 to 0xF4A6BD, 0xCFE6C4 to 0xBBD9AE, 0xBCD8F6 to 0xA6C9F0,
    0xC9B8F0 to 0xB5A0E6, 0xFFC94A to 0xFFB82E, 0xCFE6C4 to 0xBBD9AE,
)

/** Shown once: what the app can do, and the few things worth setting up at the start. */
@Composable
fun Tour(model: AppModel, isReplay: Boolean, onDone: (addBook: Boolean) -> Unit) = Bright {
    val pager = rememberPagerState { grounds.size }
    val scope = rememberCoroutineScope()
    val page = pager.currentPage
    val last = grounds.lastIndex
    val ground by animateColorAsState(rgb(grounds[page].first), label = "ground")
    val noBooks = model.log.books.isEmpty()
    fun go(to: Int) {
        scope.launch { pager.animateScrollToPage(to) }
    }
    BackHandler { if (page > 0) go(page - 1) else onDone(false) }

    Surface(Modifier.fillMaxSize(), color = ground, contentColor = Ink) {
        Column(Modifier.fillMaxSize().systemBarsPadding(), horizontalAlignment = Alignment.CenterHorizontally) {
            Row(Modifier.fillMaxWidth().height(48.dp).padding(horizontal = 14.dp), Arrangement.End) {
                if (page != last) TextButton({ onDone(false) }) { Text("Skip", fontWeight = FontWeight.Bold) }
            }
            HorizontalPager(pager, Modifier.weight(1f)) { TourPage(model, it) }
            Row(
                Modifier.padding(vertical = 12.dp).semantics { contentDescription = "Page ${page + 1} of ${grounds.size}" },
                Arrangement.spacedBy(6.dp),
            ) {
                for (i in grounds.indices) {
                    Box(Modifier.size(if (i == page) 20.dp else 7.dp, 7.dp).clip(CircleShape).background(if (i == page) Ink else Ink.copy(alpha = 0.25f)))
                }
            }
            Button(
                { if (page == last) onDone(noBooks && !isReplay) else go(page + 1) },
                Modifier.fillMaxWidth().padding(horizontal = 22.dp).padding(bottom = 12.dp).height(52.dp),
            ) {
                Text(
                    when {
                        page == 0 -> "Get started"
                        page < last -> "Next"
                        isReplay -> "Done"
                        noBooks -> "Add my first book"
                        else -> "Start reading"
                    },
                    fontWeight = FontWeight.Bold, fontSize = 16.sp,
                )
            }
        }
    }
}

@Composable
private fun TourPage(model: AppModel, page: Int) {
    val picture = model.log.settings.picture
    when (page) {
        0 -> Layout("Welcome to Reading Log", "Your buddy fills with colour as you read.") {
            Buddy(picture, listOf(CoverColor.TEAL to 0.26, CoverColor.TOMATO to 0.5), CoverColor.TOMATO, 250.dp)
        }
        1 -> SetUp(model)
        2 -> Layout("Build your library", "Search, import your history or add by hand.", listOf("Search by title or ISBN", "Your language", "Goodreads", "StoryGraph", "Audiobooks", "Pick a cover", "Target date")) {
            Panel { Small("Title, author or ISBN", rgb(0x5F5F66)) }
            Row(horizontalArrangement = Arrangement.spacedBy((-8).dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.rotate(-7f)) { CoverView("Emma", "Jane Austen", CoverColor.TOMATO, null, 92.dp) }
                CoverView("The Moonstone", "Wilkie Collins", CoverColor.TEAL, null, 104.dp)
                Box(Modifier.rotate(7f)) { CoverView("North and South", "Elizabeth Gaskell", CoverColor.PLUM, null, 92.dp) }
            }
        }
        3 -> Layout("Log it your way", "Every page or minute colours your buddy.", listOf("Timer", "Pages, minutes or %", "Quick Settings tiles", "Quick buttons and undo", "Half stars and quotes", "Didn't finish shelf", "Backups", "Daily reminder")) {
            Buddy(Picture.BEAR, listOf(CoverColor.BLUE to 0.28, CoverColor.AMBER to 0.55), CoverColor.PLUM, 150.dp)
            Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("32", fontSize = 48.sp, fontWeight = FontWeight.ExtraBold)
                Text("of 50 pages", Modifier.padding(bottom = 10.dp), fontSize = 13.sp, fontWeight = FontWeight.Bold)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) { for (amount in listOf("+1", "+5", "+10")) Tag(amount) }
        }
        4 -> Layout("Watch it grow", "Goals, streaks and a year on your shelf.", listOf("Streaks and savers", "Rest days", "Journey calendar", "Challenges", "Badges", "Wrapped", "New pictures to earn")) {
            Panel {
                Small("Books this year")
                Text("8 of 12", fontSize = 28.sp, fontWeight = FontWeight.ExtraBold)
                ShelfView(
                    listOf(
                        CoverColor.PLUM, CoverColor.AMBER, CoverColor.GREEN, CoverColor.PINK,
                        CoverColor.BLUE, CoverColor.INK, CoverColor.TOMATO, CoverColor.TEAL,
                    ),
                    12,
                )
            }
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                Badge(Icons.Filled.LocalFireDepartment, CoverColor.TOMATO)
                Badge(Icons.Filled.MilitaryTech, CoverColor.AMBER)
                Badge(Icons.AutoMirrored.Filled.MenuBook, CoverColor.TEAL)
                Badge(Icons.Filled.EmojiEvents, CoverColor.PLUM)
            }
        }
        5 -> Layout("Read together", "With your partner or friends, on Android or iPhone.", listOf("Private code", "Feed and reactions", "Covers", "Audiobook symbols", "Animated cheers and nudges", "Weekly goal", "Reading room", "Buddy reads", "Recommendations", "New animals")) {
            Row(horizontalArrangement = Arrangement.spacedBy(30.dp)) {
                TourReader("You", "32", picture, CoverColor.TOMATO)
                TourReader("Friend", "41", Picture.BEAR, CoverColor.TEAL)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) { Tag("👏 Cheer"); Tag("📚 Nudge") }
        }
        else -> Layout("You're ready!", "Your log stays on your phone.") {
            Buddy(picture, listOf(CoverColor.TEAL to 0.4, CoverColor.TOMATO to 1.0), null, 250.dp)
        }
    }
}

@Composable
private fun SetUp(model: AppModel) {
    val settings = model.log.settings
    val creatures = Picture.entries.filter { it.kind == Kind.CREATURE && (it in settings.unlocked || it.isUnlocked(0, 0, 0)) }
    // Raising a goal must not take away pictures already earned.
    fun setGoal(goal: Int) {
        model.keepEarned()
        model.updateSettings { if (it.unit == GoalUnit.PAGES) it.copy(pagesGoal = goal) else it.copy(minutesGoal = goal) }
    }
    Layout("Make it yours", "You can change all of this later.") {
        Row(Modifier.horizontalScroll(rememberScrollState()), Arrangement.spacedBy(8.dp)) {
            for (creature in creatures) {
                val isChosen = settings.picture == creature
                val shape = RoundedCornerShape(18.dp)
                Box(
                    Modifier.clip(shape).background(Color.White).border(3.dp, if (isChosen) Ink else Color.Transparent, shape)
                        .clickable(onClickLabel = "Choose ${creature.title}") {
                            model.updateSettings { it.copy(picture = creature, dayPictures = it.dayPictures + (model.today to creature)) }
                        }
                        .semantics { selected = isChosen }.padding(8.dp),
                ) { Buddy(creature, listOf(CoverColor.TOMATO to 1.0), null, 70.dp) }
            }
        }
        Panel {
            Small("Daily goal")
            Choice(GoalUnit.entries, settings.unit, { it.title }) { unit ->
                model.keepEarned()
                model.updateSettings { it.copy(unit = unit) }
            }
            if (settings.unit == GoalUnit.PAGES) StepperRow("${settings.pagesGoal} pages", settings.pagesGoal, 5..500, 5, ::setGoal)
            else StepperRow("${settings.minutesGoal} minutes", settings.minutesGoal, 5..600, 5, ::setGoal)
        }
        Panel { ReminderSwitch(model) }
    }
}

/** Title at the top, a picture in the middle and small labels underneath. Scrolls on a small phone. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Layout(title: String, text: String, tags: List<String> = emptyList(), art: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 22.dp), Arrangement.spacedBy(8.dp)) {
        Text(title, Modifier.semantics { heading() }, fontSize = 32.sp, lineHeight = 36.sp, fontWeight = FontWeight.ExtraBold)
        Text(text, fontSize = 15.sp, fontWeight = FontWeight.Medium)
        Spacer(Modifier.height(8.dp))
        Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally, art)
        Spacer(Modifier.height(8.dp))
        FlowRow(Modifier.fillMaxWidth(), Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally), Arrangement.spacedBy(6.dp)) {
            for (tag in tags) Tag(tag)
        }
    }
}

@Composable
private fun Tag(text: String) = Surface(shape = CircleShape, color = Color.White.copy(alpha = 0.6f), contentColor = Ink) {
    Text(text, Modifier.padding(horizontal = 14.dp, vertical = 8.dp), fontSize = 13.sp, fontWeight = FontWeight.Bold)
}

@Composable
private fun Buddy(picture: Picture, fill: List<Pair<CoverColor, Double>>, book: CoverColor?, height: Dp) {
    PictureView(
        picture, fill.mapIndexed { i, (color, top) -> FillLayer("$i", color, top) }, Modifier.size(height * 0.9f, height),
        detail = Detail.FULL, book = book, base = rgb(0xFFF6DD),
    )
}

@Composable
private fun Badge(icon: ImageVector, color: CoverColor) {
    Box(Modifier.size(56.dp).clip(CircleShape).background(color.color).border(3.dp, Color.White, CircleShape), Alignment.Center) {
        Icon(icon, null, Modifier.width(28.dp), Color.White)
    }
}

@Composable
private fun TourReader(name: String, total: String, picture: Picture, color: CoverColor) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Buddy(picture, listOf(color to 0.6), color, 120.dp)
        Text(total, fontSize = 34.sp, fontWeight = FontWeight.ExtraBold)
        Text(name, fontSize = 13.sp, fontWeight = FontWeight.Bold)
    }
}

/** What has arrived since this phone last looked. */
@Composable
fun NewsCard(model: AppModel) = Bright {
    BackHandler { model.finishWelcome() }
    Surface(Modifier.fillMaxSize(), color = SunGround, contentColor = Ink) {
        Column(Modifier.fillMaxSize().systemBarsPadding().padding(horizontal = 22.dp).padding(bottom = 12.dp), Arrangement.spacedBy(10.dp)) {
            Column(Modifier.weight(1f).verticalScroll(rememberScrollState()), Arrangement.spacedBy(10.dp)) {
                Text("New in Reading Log", Modifier.padding(top = 24.dp).semantics { heading() }, fontSize = 32.sp, fontWeight = FontWeight.ExtraBold)
                Box(Modifier.fillMaxWidth(), Alignment.Center) {
                    Buddy(model.log.settings.picture, listOf(CoverColor.TEAL to 1.0), null, 120.dp)
                }
                for (item in WhatsNew.all.filter { it.version > model.seenNews }.ifEmpty { WhatsNew.all }) {
                    Panel {
                        Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                            Badge(item.icon, item.color)
                            Column {
                                Text(item.title, fontWeight = FontWeight.Bold)
                                Small(item.text)
                            }
                        }
                    }
                }
            }
            Button({ model.finishWelcome() }, Modifier.fillMaxWidth().height(52.dp)) { Text("Got it", fontWeight = FontWeight.Bold) }
        }
    }
}
