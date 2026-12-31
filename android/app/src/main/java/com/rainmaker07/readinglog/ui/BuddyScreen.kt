package com.rainmaker07.readinglog.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Wood
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.model.Buddy
import com.rainmaker07.readinglog.model.BuddyRead
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.Profile
import com.rainmaker07.readinglog.model.clock
import com.rainmaker07.readinglog.model.of
import com.rainmaker07.readinglog.model.toDay
import kotlinx.coroutines.delay

private val FEELINGS = listOf("😴", "🙂", "😮", "😭", "🤬")

private fun percent(value: Double) = "${(value * 100).toInt()}%"

/** Everyone side by side, what they finished, and a way to read at the same time. */
@Composable
fun ReadingRoomScreen(model: AppModel) = Bright {
    val together = model.together
    KeepTogetherFresh(together)
    val me = together.mine()
    val everyone = listOf(me) + together.friends
    val shelf = everyone.flatMap { it.events.orEmpty() }.filter { it.kind == "finished" }.sortedBy { it.date }
    var recommending by remember { mutableStateOf<Profile?>(null) }
    var now by remember { mutableStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) {
        while (true) {
            delay(1000)
            now = System.currentTimeMillis()
        }
    }

    Sheet("Reading room", model::back, Rose, Ink) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), Arrangement.spacedBy(16.dp)) {
            Row(Modifier.horizontalScroll(rememberScrollState()), Arrangement.spacedBy(12.dp), Alignment.Bottom) {
                for (person in everyone) {
                    Column(Modifier.width(164.dp), Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally) {
                        // A timer running for hours was probably forgotten.
                        person.timerStart?.let { start -> if (now - start < 3 * 3600_000) Pill("⏱ ${(maxOf(0, now - start) / 1000).toInt().clock}") {} }
                        Portrait(person, model.today, 170.dp, book = true)
                        Text(if (person.member == me.member) "You" else person.name, fontWeight = FontWeight.Bold)
                        person.bookTitle?.let {
                            person.bookAudio?.let { isAudio -> FormatBadge(isAudio) }
                            Text(it, fontSize = 13.sp, textAlign = TextAlign.Center, maxLines = 2)
                            ProgressLine(person.bookPercent ?: 0.0)
                        }
                        if (person.member != me.member) Pill("Recommend a book") { recommending = person }
                    }
                }
            }
            Box(Modifier.fillMaxWidth().height(14.dp).background(Wood))
            Heading("Our shelf lately · ${shelf.size.of("book")}")
            ShelfView(shelf.map { CoverColor.of(it.color) }, maxOf(12, shelf.size))
            val current = model.log.currentBook
            Button(
                { if (model.session == null) current?.let { model.startSession(it) }; if (model.session != null) model.open(Screen.Reading) },
                Modifier.fillMaxWidth(), enabled = model.session != null || current != null,
            ) { Text(if (model.session == null) "Read along" else "Back to your timer") }
        }
    }
    recommending?.let { person ->
        AlertDialog(
            onDismissRequest = { recommending = null },
            title = { Text("Recommend which book?") },
            text = {
                Column(Modifier.verticalScroll(rememberScrollState())) {
                    for (book in model.log.books.filter { it.status == BookStatus.READING || it.status == BookStatus.FINISHED }.sortedByDescending { it.addedAt }.take(6)) {
                        TextButton({ together.recommend(book, person.member); recommending = null }) { Text(book.title) }
                    }
                }
            },
            confirmButton = { TextButton({ recommending = null }) { Text("Cancel") } },
        )
    }
}

/** One book read together: the plan, notes in the margin, and what you each made of it. */
@Composable
fun BuddyScreen(model: AppModel, id: String) = Bright {
    val together = model.together
    val buddy = together.buddies.firstOrNull { it.id == id }
    var page by remember { mutableStateOf("Plan") }
    LaunchedEffect(id) { together.updateReads() }
    KeepTogetherFresh(together)
    Sheet(buddy?.title ?: "Buddy read", model::back, Lilac, Ink) {
        if (buddy != null) Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), Arrangement.spacedBy(12.dp)) {
            Choice(listOf("Plan", "Margins", "Us"), page, { it }) { page = it }
            val mine = together.saved.reads[id] ?: BuddyRead()
            val readers = together.friends.mapNotNull { person -> person.reads[id]?.let { person to it } }
            when (page) {
                "Plan" -> Plan(model, buddy, mine, readers)
                "Margins" -> Margins(model, buddy, mine, readers)
                else -> Us(model, buddy, mine, readers)
            }
        }
    }
}

@Composable
private fun Reader(name: String, value: Double, color: Int) {
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
        Text(name, fontWeight = FontWeight.Bold)
        Text(percent(value), fontWeight = FontWeight.ExtraBold, fontSize = 20.sp)
    }
    ProgressLine(value, CoverColor.of(color).color)
}

@Composable
private fun Plan(model: AppModel, buddy: Buddy, mine: BuddyRead, readers: List<Pair<Profile, BuddyRead>>) {
    val together = model.together
    val week = maxOf(1, ((System.currentTimeMillis() - buddy.started) / (7 * 86_400_000L)).toInt() + 1)
    Panel {
        Reader("You", mine.percent, together.saved.color)
        for ((person, read) in readers) Reader(person.name, read.percent, person.color ?: 2)
        if (buddy.weeks > 0) {
            val mark = minOf(1.0, week.toDouble() / buddy.weeks)
            Small(if (mine.percent >= mark) "You're on track for week ${minOf(week, buddy.weeks)}." else "${percent(mark - mine.percent)} to this week's mark.")
        }
    }
    Panel {
        for (point in CHECKPOINTS) {
            val reached = mine.percent >= point / 100.0 - 0.005
            Column {
                Text("${if (reached) "✅" else "◯"}  ${if (point == 100) "The end" else "To $point%"}", fontWeight = FontWeight.Bold)
                if (buddy.weeks > 0) {
                    val due = buddy.started.toDay(model.zone).plusDays(Math.round(point / 100.0 * buddy.weeks * 7))
                    Small("By ${due.text("d MMM")}")
                }
            }
        }
    }
    Panel { ToggleRow("Tell them I'm waiting here", mine.isWaiting) { on -> together.edit(buddy.id) { it.copy(isWaiting = on) } } }
    for ((person, read) in readers) if (read.isWaiting) Panel { Text("⏸ ${person.name} is waiting for you at ${percent(read.percent)}.", fontWeight = FontWeight.Bold) }
    val book = together.bookFor(buddy)
    if (book != null) {
        Button({
            if (model.session == null) model.startSession(book)
            if (model.session != null) model.open(Screen.Reading)
        }, Modifier.fillMaxWidth()) { Text("Read now") }
    } else {
        Button({ together.joinBuddy(buddy) }, Modifier.fillMaxWidth()) { Text("Add it to my library") }
    }
}

private class Margin(val member: String, val name: String, val note: com.rainmaker07.readinglog.model.MarginNote)

@Composable
private fun Margins(model: AppModel, buddy: Buddy, mine: BuddyRead, readers: List<Pair<Profile, BuddyRead>>) {
    val together = model.together
    val me = together.saved.member
    var note by remember { mutableStateOf("") }
    var quote by remember { mutableStateOf("") }
    val all = (mine.notes.map { Margin(me, "You", it) } + readers.flatMap { (person, read) -> read.notes.map { Margin(person.member, person.name, it) } })
        .sortedBy { it.note.at }
    // Strict keeps what lies ahead of you out of sight.
    val (hidden, shown) = all.partition { buddy.strict && it.member != me && it.note.at > mine.percent + 0.005 }
    for (margin in shown) {
        val key = reactionKey(margin.member, margin.note.id)
        val hearts = (listOf(together.saved.reactions) + together.friends.map { it.reactions }).count { key in it }
        Panel {
            if (margin.note.quote.isNotEmpty()) Heading("“${margin.note.quote}”")
            Small("${margin.name} · ${percent(margin.note.at)}")
            Text(margin.note.text)
            Pill(if (hearts > 0) "❤️ $hearts" else "❤️") { together.react("❤️", margin.note.id, margin.member) }
        }
    }
    hidden.firstOrNull()?.let { Panel { Text("🔒 ${hidden.size.of("note")} ahead of you. The next opens at ${percent(it.note.at)}.", fontWeight = FontWeight.Bold) } }
    if (all.isEmpty()) Panel { Text("Nothing in the margins yet. What did you just read?") }
    Panel {
        OutlinedTextField(note, { note = it }, Modifier.fillMaxWidth(), label = { Text("Write at ${percent(mine.percent)}") })
        OutlinedTextField(quote, { quote = it }, Modifier.fillMaxWidth(), label = { Text("A line from the book (optional)") })
        Button({
            together.addNote(note.trim(), quote.trim(), buddy)
            note = ""
            quote = ""
        }, enabled = note.isNotBlank()) { Text("Add note") }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Us(model: AppModel, buddy: Buddy, mine: BuddyRead, readers: List<Pair<Profile, BuddyRead>>) {
    val together = model.together
    var guess by remember { mutableStateOf("") }
    val finished = mine.percent >= 0.995
    Panel {
        Heading("How will it end?")
        if (mine.guess.isEmpty()) {
            Small("Your guess is sealed until you each reach the last page.")
            OutlinedTextField(guess, { guess = it }, Modifier.fillMaxWidth(), label = { Text("I think…") })
            Button({ together.edit(buddy.id) { it.copy(guess = guess.trim().take(300)) } }, enabled = guess.isNotBlank()) { Text("Seal my guess") }
        } else {
            Text("You: ${mine.guess}")
            for ((person, read) in readers) if (read.guess.isNotEmpty()) {
                Text(if (finished) "${person.name}: ${read.guess}" else "🔒 ${person.name} has sealed a guess")
            }
        }
    }
    for (point in CHECKPOINTS.filter { mine.percent >= it / 100.0 - 0.005 }) {
        val at = "$point"
        val felt = mine.feelings[at]
        var favourite by remember(at) { mutableStateOf(mine.favourites[at].orEmpty()) }
        Panel {
            Heading(if (point == 100) "The end" else "At $point%")
            Small("How did this part feel?")
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (emoji in FEELINGS) Pill(emoji, felt == emoji) { together.edit(buddy.id) { it.copy(feelings = it.feelings + (at to emoji)) } }
            }
            OutlinedTextField(favourite, { favourite = it.take(60) }, Modifier.fillMaxWidth(), label = { Text("Favourite character so far") }, singleLine = true)
            // Kept without being asked, when you move on or leave.
            val typed by rememberUpdatedState(favourite)
            val stored by rememberUpdatedState(mine.favourites[at].orEmpty())
            fun keep() {
                if (typed != stored) together.edit(buddy.id) { it.copy(favourites = it.favourites + (at to typed)) }
            }
            DisposableEffect(at) { onDispose(::keep) }
            if (favourite != mine.favourites[at].orEmpty()) Pill("Save", onClick = ::keep)
            // Theirs show once you have answered, so neither of you follows the other.
            if (felt != null) for ((person, read) in readers) {
                read.feelings[at]?.let { Text("${person.name}: $it ${read.favourites[at].orEmpty()}") }
            }
        }
    }
    if (mine.percent < 0.245) Panel { Text("Questions open at 25%.", fontWeight = FontWeight.Bold) }
    if (finished) Panel {
        Heading("You finished")
        val book = together.bookFor(buddy)
        if (book != null) {
            Small("Your rating")
            StarRating(book.rating) { model.rate(book, it) }
        }
        for ((person, read) in readers) if (read.percent >= 0.995) {
            Text("${person.name}: ${if (read.rating > 0) "${read.rating} ★" else "not rated yet"}")
        }
    }
}

@Composable
fun NewBuddyScreen(model: AppModel) = Bright {
    var chosen by remember { mutableStateOf<String?>(null) }
    var weeks by remember { mutableIntStateOf(4) }
    var strict by remember { mutableStateOf(true) }
    val books = model.log.books.filter { it.status != BookStatus.FINISHED }.sortedByDescending { it.addedAt }
    Sheet("New buddy read", model::back, Lilac, Ink) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), Arrangement.spacedBy(12.dp)) {
            Panel {
                Heading("What shall we read?")
                if (books.isEmpty()) Small("Add the book to your Library first, as Up next.")
                for (book in books) Pill(book.title, chosen == book.id) { chosen = book.id }
            }
            Panel {
                Heading("How fast?")
                Choice(listOf(2, 4, 0), weeks, { if (it == 0) "No rush" else "$it weeks" }) { weeks = it }
                ToggleRow("Hide notes until you get there", strict) { strict = it }
            }
            Button({
                books.firstOrNull { it.id == chosen }?.let { model.together.startBuddy(it, weeks, strict) }
                model.back()
            }, Modifier.fillMaxWidth(), enabled = chosen != null) { Text("Invite") }
        }
    }
}
