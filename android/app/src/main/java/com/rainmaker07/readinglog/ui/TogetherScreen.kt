package com.rainmaker07.readinglog.ui

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.util.Base64
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.geometry.Offset
import androidx.compose.foundation.Canvas
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.layout.offset
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.DropdownMenu
import androidx.compose.foundation.background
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
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.PersonAdd
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.rainmaker07.readinglog.art.Outline
import com.rainmaker07.readinglog.art.Detail
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Kind
import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.art.PictureView
import com.rainmaker07.readinglog.art.Wood
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.art.onColor
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.data.Cloud
import com.rainmaker07.readinglog.model.BookShelf
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.FillLayer
import com.rainmaker07.readinglog.model.GroupGoal
import com.rainmaker07.readinglog.model.News
import com.rainmaker07.readinglog.model.Profile
import com.rainmaker07.readinglog.model.of
import com.rainmaker07.readinglog.model.pairStreak
import com.rainmaker07.readinglog.model.toDay
import com.rainmaker07.readinglog.model.weekKey
import kotlinx.coroutines.delay
import java.time.LocalDate

/** The colours of Together, which stay bright whatever the phone's appearance, as Today's do. */
val SunGround = rgb(0xFFC94A)
val SunLow = rgb(0xFFB82E)
val Lilac = rgb(0xC9B8F0)
val Rose = rgb(0xF9BFD0)
val Soft = rgb(0xF4EEE0)

/** Dark text on a bright ground. */
@Composable
fun Bright(content: @Composable () -> Unit) = MaterialTheme(
    lightColorScheme(
        primary = Ink, onPrimary = Color.White, background = SunGround, onBackground = Ink, surface = Color.White, onSurface = Ink,
        onSurfaceVariant = rgb(0x5F5F66), surfaceContainer = Color.White, surfaceContainerHigh = Color.White, secondaryContainer = Soft,
        onSecondaryContainer = Ink,
    ),
    content = { CompositionLocalProvider(LocalContentColor provides Ink, content = content) },
)

@Composable
fun Panel(modifier: Modifier = Modifier, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    val body: @Composable () -> Unit = { Column(Modifier.padding(16.dp), Arrangement.spacedBy(8.dp), content = content) }
    val shape = RoundedCornerShape(24.dp)
    if (onClick == null) Surface(modifier.fillMaxWidth(), shape, Color.White, contentColor = Ink, content = body)
    else Surface(onClick, modifier.fillMaxWidth(), shape = shape, color = Color.White, contentColor = Ink, content = body)
}

@Composable
fun Heading(text: String) = Text(text, fontWeight = FontWeight.Bold, fontSize = 16.sp)

@Composable
fun Small(text: String, color: Color = Ink) = Text(text, color = color, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)

@Composable
fun Pill(text: String, isOn: Boolean = false, isEnabled: Boolean = true, onClick: () -> Unit) {
    Surface(onClick, enabled = isEnabled, shape = CircleShape, color = if (isOn) SunGround else Soft, contentColor = Ink) {
        Text(text, Modifier.padding(horizontal = 14.dp, vertical = 8.dp), fontWeight = FontWeight.Bold, fontSize = 14.sp)
    }
}

/** A round letter in someone's colour. */
@Composable
private fun Avatar(person: Profile) {
    val color = CoverColor.of(person.color ?: 0)
    Box(Modifier.size(34.dp).background(color.color, CircleShape), Alignment.Center) {
        Text(person.name.take(1).uppercase(), color = color.onColor, fontWeight = FontWeight.ExtraBold)
    }
}

@Composable
private fun Wide(text: String, isEnabled: Boolean, modifier: Modifier, onClick: () -> Unit) {
    Surface(onClick, modifier, enabled = isEnabled, shape = CircleShape, color = Soft, contentColor = Ink) {
        Text(text, Modifier.fillMaxWidth().padding(vertical = 14.dp), fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
    }
}

/** A button that asks which of the group it is for. */
@Composable
private fun WhoButton(text: String, done: String, friends: List<Profile>, isOpen: (Profile) -> Boolean, onPick: (Profile) -> Unit) {
    var isAsking by remember { mutableStateOf(false) }
    val isAnyOpen = friends.any(isOpen)
    Box(Modifier.fillMaxWidth()) {
        Wide(if (isAnyOpen) text else done, isAnyOpen, Modifier.fillMaxWidth()) { isAsking = true }
        DropdownMenu(isAsking, { isAsking = false }) {
            for (friend in friends) {
                DropdownMenuItem({ Text(friend.name) }, { isAsking = false; onPick(friend) }, enabled = isOpen(friend))
            }
        }
    }
}

/** Headphones for an audiobook, a book for one that is read. */
@Composable
fun FormatBadge(isAudio: Boolean, modifier: Modifier = Modifier) {
    Canvas(modifier.size(20.dp).semantics { contentDescription = if (isAudio) "Audiobook" else "Book" }) {
        drawCircle(Ink)
        // Drawn on a grid of 24, in the middle of the circle.
        val unit = size.width * 0.6f / 24
        translate(size.width * 0.2f, size.height * 0.2f) {
            scale(unit, unit, Offset.Zero) {
                if (isAudio) {
                    drawPath(Outline.parse("M4 15L4 12C4 7 8 4 12 4C16 4 20 7 20 12L20 15").path, Color.White, style = Stroke(2.6f, cap = StrokeCap.Round))
                    for (x in listOf(3f, 16.5f)) drawRoundRect(Color.White, Offset(x, 14f), Size(4.5f, 7f), CornerRadius(2f))
                } else {
                    drawPath(Outline.parse("M11 6C8.5 4 5 4 2 5L2 19C5 18 8.5 18 11 20Z").path, Color.White)
                    drawPath(Outline.parse("M13 6C15.5 4 19 4 22 5L22 19C19 18 15.5 18 13 20Z").path, Color.White)
                }
            }
        }
    }
}

/** Marks a cover with the book's format, where it is known. */
@Composable
private fun Formatted(isAudio: Boolean?, cover: @Composable () -> Unit) {
    Box {
        cover()
        if (isAudio != null) FormatBadge(isAudio, Modifier.align(Alignment.BottomEnd).offset(6.dp, 6.dp))
    }
}

/** Someone's picture, filled with today's reading. */
@Composable
fun Portrait(person: Profile, today: LocalDate, height: Dp, book: Boolean = false) {
    val picture = Picture.of(person.companion.orEmpty()) ?: Picture.CAT
    val layers = if (person.day != today.toString()) emptyList() else person.layers.orEmpty().mapIndexed { i, layer ->
        FillLayer("$i", CoverColor.of(layer.color), layer.top)
    }
    PictureView(
        picture, layers, Modifier.size(height * 0.9f, height).clip(RoundedCornerShape(if (picture.kind == Kind.SCENE) 16.dp else 0.dp)),
        detail = Detail.FULL, book = if (book) CoverColor.of(person.color ?: 0) else null, base = rgb(0xFFF6DD),
    )
}

private fun cover(text: String?): Bitmap? = text?.let {
    runCatching { Base64.decode(it, Base64.DEFAULT).let { data -> BitmapFactory.decodeByteArray(data, 0, data.size) } }.getOrNull()
}

/** Asks for one line of text. */
@Composable
fun AskText(title: String, label: String, action: String, start: String = "", isNumber: Boolean = false, onDismiss: () -> Unit, onDone: (String) -> Unit) {
    var text by remember { mutableStateOf(start) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            OutlinedTextField(
                text, { text = it }, label = { Text(label) },
                keyboardOptions = KeyboardOptions(keyboardType = if (isNumber) KeyboardType.Number else KeyboardType.Text),
            )
        },
        confirmButton = { TextButton({ onDismiss(); onDone(text) }) { Text(action) } },
        dismissButton = { TextButton(onDismiss) { Text("Cancel") } },
    )
}

@Composable
fun TogetherScreen(model: AppModel) = Bright {
    val together = model.together
    var isAskingCode by remember { mutableStateOf(false) }
    var isBadCode by remember { mutableStateOf(false) }
    var name by remember { mutableStateOf("") }
    fun clean() = name.trim().take(30).ifEmpty { "A reader" }

    // Looks again every so often while you are here.
    LaunchedEffect(together.saved.code) {
        while (true) {
            together.refresh()
            delay(20_000)
        }
    }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {}
    LaunchedEffect(together.saved.code) {
        if (together.saved.code != null && Build.VERSION.SDK_INT >= 33) ask.launch("android.permission.POST_NOTIFICATIONS")
    }

    Column(
        Modifier.fillMaxSize().background(SunGround).statusBarsPadding().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp),
        Arrangement.spacedBy(14.dp),
    ) {
        TabTitle("Together") {
            if (together.code != null) IconButton({ model.open(Screen.Invite) }) { Icon(Icons.Filled.PersonAdd, "Invite and privacy") }
        }
        when {
            !Cloud.isAvailable -> Panel { Heading("Not switched on yet"); Small("This build was made without the sharing keys.") }
            together.code == null -> Panel {
                Row(Modifier.fillMaxWidth(), Arrangement.Center) {
                    for (color in listOf(CoverColor.TOMATO, CoverColor.BLUE)) {
                        PictureView(
                            model.log.settings.picture, listOf(FillLayer("a", color, 0.6)), Modifier.size(90.dp, 96.dp),
                            detail = Detail.FULL, base = rgb(0xFFF6DD),
                        )
                    }
                }
                Heading("Read with your partner or friends")
                Small("Send them a private invite code. No account to make.")
                OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), label = { Text("Your name") }, singleLine = true)
                Button({ together.start(clean()); model.open(Screen.Invite) }, Modifier.fillMaxWidth()) { Text("Start a group") }
                OutlinedButton({ isAskingCode = true }, Modifier.fillMaxWidth()) { Text("Join with a code") }
            }
            else -> Group(model)
        }
        Spacer(Modifier.height(10.dp))
    }
    if (isAskingCode) AskText("Join a group", "Paste the invite code", "Join", onDismiss = { isAskingCode = false }) {
        isBadCode = !together.join(it, clean())
    }
    if (isBadCode) AlertDialog(
        onDismissRequest = { isBadCode = false }, title = { Text("That isn't an invite code") },
        text = { Text("Copy the whole invite message and paste it.") },
        confirmButton = { TextButton({ isBadCode = false }) { Text("OK") } },
    )
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Group(model: AppModel) {
    val together = model.together
    val me = together.mine()
    val friends = together.friends
    val today = model.today
    var isSettingGoal by remember { mutableStateOf(false) }
    var moment by remember { mutableStateOf<Moment?>(null) }
    fun cheer(friend: Profile) {
        together.cheer(friend.member)
        moment = Moment(false, me, friend)
    }
    fun nudge(friend: Profile) {
        together.nudge(friend.member)
        moment = Moment(true, me, friend)
    }
    moment?.let { MomentDialog(it, today) { moment = null } }
    // Plays what friends have sent you, one after the other, while you are looking.
    val isLooking = model.isInFront && model.screens.isEmpty()
    LaunchedEffect(together.friends, isLooking, moment) {
        if (moment != null || !isLooking) return@LaunchedEffect
        val (friend, isNudge) = together.arrival() ?: return@LaunchedEffect
        together.markPlayed(friend.member, isNudge)
        moment = Moment(isNudge, friend, together.mine(), isIncoming = true)
    }

    together.problem?.let { Panel { Small(it) } }
    for (friend in friends) if (friend.nudges[me.member]?.toDay(model.zone) == today) {
        Panel { Heading("📚 ${friend.name} is nudging you to read") }
    }
    val pair = friends.maxOfOrNull { pairStreak(me.days.orEmpty(), it.days.orEmpty(), today) } ?: 0
    if (pair > 0) Text("Pair streak: ${pair.of("day")} 🔥", fontWeight = FontWeight.Bold, color = Ink)

    // Two of you stand side by side, and a bigger group in rows of three.
    val everyone = listOf(me) + friends
    Column(
        Modifier.fillMaxWidth().clickable(onClickLabel = "Open the reading room") { model.open(Screen.ReadingRoom) },
        Arrangement.spacedBy(16.dp),
    ) {
        val across = if (everyone.size > 2) 3 else 2
        for (row in everyone.chunked(across)) Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
            for (person in row) {
                Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    Portrait(person, today, if (everyone.size > 2) 120.dp else 170.dp)
                    val total = if (person.day == today.toString()) person.total ?: 0 else 0
                    Text(if (person.goal == null) "–" else "$total", fontSize = 38.sp, fontWeight = FontWeight.ExtraBold, color = Ink)
                    Text(if (person.member == me.member) "You" else person.name, fontWeight = FontWeight.Bold, maxLines = 1, color = Ink)
                    person.goal?.let { Small(if (total >= it) "full!" else "of $it ${person.unit ?: "pages"}") }
                    person.streak?.let { Small("🔥 ${it.of("day")}") }
                }
            }
            if (row.size < across && everyone.size > 2) repeat(across - row.size) { Spacer(Modifier.weight(1f)) }
        }
    }

    if (friends.isEmpty()) Panel {
        Heading("Nobody else is here yet")
        Small("Send your invite code. They show up here once they've joined.")
        Button({ model.open(Screen.Invite) }) { Text("Invite someone") }
    }
    // Cheering and nudging: one even row for a friend, or two buttons that ask who.
    fun cheered(friend: Profile) = together.saved.cheers[friend.member] == today.toString()
    val only = friends.singleOrNull()
    if (only != null) {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp)) {
            val isNudged = together.isNudged(only.member)
            Wide(if (cheered(only)) "Cheered" else "👏 Cheer", !cheered(only), Modifier.weight(1f)) { cheer(only) }
            Wide(if (isNudged) "Nudged" else "📚 Nudge", !isNudged, Modifier.weight(1f)) { nudge(only) }
        }
    } else if (friends.isNotEmpty()) {
        WhoButton("👏 Cheer someone", "Everyone cheered", friends, { !cheered(it) }) { cheer(it) }
        WhoButton("📚 Nudge someone", "Everyone nudged", friends, { !together.isNudged(it.member) }) { nudge(it) }
    }
    for (friend in friends) if (friend.cheers[me.member] == today.toString()) Small("${friend.name} cheered you 👏")

    // The group's page goal for this week, from whoever set it last.
    val week = weekKey(today)
    val goal = (friends.mapNotNull { it.shared } + listOfNotNull(together.saved.shared)).filter { it.week == week }.maxByOrNull { it.setAt }
    if (goal == null) {
        OutlinedButton({ isSettingGoal = true }) { Text("Set a page goal for this week") }
    } else {
        val people = listOf(Triple("You", me.weekPages ?: 0, me.color ?: 0)) + friends.map {
            // Numbers from an earlier week don't count towards this one.
            val isCurrent = runCatching { weekKey(LocalDate.parse(it.day)) }.getOrNull() == week
            Triple(it.name, if (isCurrent) it.weekPages ?: 0 else 0, it.color ?: 2)
        }
        val sum = people.sumOf { it.second }
        Panel {
            Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
                Small("This week, together")
                Small("$sum of ${goal.pages}")
            }
            Row(Modifier.fillMaxWidth().height(16.dp).clip(CircleShape).background(Soft)) {
                val whole = maxOf(sum, goal.pages)
                for ((_, pages, color) in people) if (pages > 0) {
                    Box(Modifier.weight(pages.toFloat()).fillMaxHeight().background(CoverColor.of(color).color))
                }
                if (whole > sum) Spacer(Modifier.weight((whole - sum).toFloat()))
            }
            Small(people.joinToString(" · ") { "${it.first} ${it.second}" })
            Small(if (sum >= goal.pages) "Done, together!" else "${goal.pages - sum} to go")
            Pill("Change the goal") { isSettingGoal = true }
        }
    }
    if (isSettingGoal) AskText("Pages this week, together", "Pages", "Set", "${goal?.pages ?: 500}", true, { isSettingGoal = false }) { text ->
        val pages = text.trim().toIntOrNull()?.coerceIn(1, 100_000) ?: return@AskText
        together.change { it.copy(shared = GroupGoal(pages, week, System.currentTimeMillis())) }
    }

    together.current?.let { buddy ->
        Panel(onClick = { model.open(Screen.BuddyPage(buddy.id)) }) {
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                val book = together.bookFor(buddy)
                Formatted(book?.isAudio ?: buddy.audio) {
                    if (book != null) CoverView(book, model.covers, 44.dp)
                    else CoverView(buddy.title, buddy.author, CoverColor.of(buddy.color), cover(buddy.cover), 44.dp, buddy.audio == true)
                }
                Column {
                    Small("Buddy read", CoverColor.PLUM.color)
                    Heading(buddy.title)
                    Small("You are at ${((together.saved.reads[buddy.id]?.percent ?: 0.0) * 100).toInt()}%")
                }
            }
        }
    }
    together.invitation?.let { invite ->
        Panel {
            Small("Buddy read invitation", CoverColor.PLUM.color)
            Heading("${invite.title} by ${invite.author}")
            Button({ together.joinBuddy(invite) }) { Text("Read it too") }
        }
    }
    OutlinedButton({ model.open(Screen.NewBuddy) }) { Text("Start a buddy read") }

    Feed(model, me)
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Feed(model: AppModel, me: Profile) {
    val together = model.together
    val everyone = listOf(me) + together.friends
    var replying by remember { mutableStateOf<Pair<String, String>?>(null) }

    val month = model.today
    val finished = everyone.flatMap { it.events.orEmpty() }.count {
        val day = it.date.toDay(model.zone)
        it.kind == "finished" && day.year == month.year && day.month == month.month
    }
    Panel {
        Small("${month.text("MMMM")} together", CoverColor.PLUM.color)
        Row(horizontalArrangement = Arrangement.spacedBy(28.dp)) {
            for ((value, label) in listOf(finished to if (finished == 1) "book" else "books", everyone.sumOf { it.monthPages ?: 0 } to "pages")) {
                Column {
                    Text("$value", fontSize = 28.sp, fontWeight = FontWeight.ExtraBold)
                    Small(label)
                }
            }
        }
    }

    // A recommendation is between two people.
    val posts = everyone.flatMap { person -> person.events.orEmpty().map { person to it } }
        .filter { (person, item) -> item.kind != "recommends" || person.member == me.member || item.to == me.member }
        .sortedByDescending { it.second.date }.take(25)
    for ((person, item) in posts) {
        val key = reactionKey(person.member, item.id)
        val isMine = person.member == me.member
        Panel {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                Avatar(person)
                Column {
                    Text(if (isMine) "You" else person.name, fontWeight = FontWeight.Bold)
                    Small(item.date.toDay(model.zone).text("d MMM"))
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                if (item.kind != "streak") NewsCover(model, item)
                Column {
                    Text(words(item, isMine), fontWeight = FontWeight.Bold)
                    item.rating?.let { Text("★".repeat(it.toInt()) + if (it % 1 >= 0.5) "½" else "", color = CoverColor.AMBER.color) }
                    if (item.kind == "recommends" && !isMine) Button({ addUpNext(model, item) }) { Text("Add to Up next") }
                }
            }
            for (writer in everyone) for (comment in writer.comments.filter { it.on == key }.sortedBy { it.date }) {
                Text("${if (writer.member == me.member) "You" else writer.name}: ${comment.text}", fontSize = 14.sp)
            }
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                for (emoji in listOf("❤️", "👏", "🔥")) {
                    val count = everyone.count { it.reactions[key] == emoji }
                    Pill(if (count > 0) "$emoji $count" else emoji, me.reactions[key] == emoji) { together.react(emoji, item.id, person.member) }
                }
                Pill("💬 Reply") { replying = key to person.member }
            }
        }
    }
    replying?.let { (key, member) ->
        AskText("Reply", "Say something", "Send", onDismiss = { replying = null }) { together.comment(it, key, member) }
    }
}

@Composable
private fun NewsCover(model: AppModel, item: News) {
    // The cover that came with the news, or your own copy's if you have the book.
    val sent = remember(item.cover) { cover(item.cover) }
    val own = model.log.books.firstOrNull { it.cover != null && it.title.equals(item.title, ignoreCase = true) }
    val isAudio = item.audio ?: model.log.books.firstOrNull { it.title.equals(item.title, ignoreCase = true) }?.isAudio
    Formatted(isAudio) {
        if (sent == null && own != null) CoverView(own, model.covers, 42.dp)
        else CoverView(item.title, item.author, CoverColor.of(item.color), sent, 42.dp, isAudio == true)
    }
}

private fun words(item: News, isMine: Boolean) = when (item.kind) {
    "finished" -> "Finished ${item.title} 🎉"
    "started" -> "Started ${item.title}"
    "streak" -> "${(item.days ?: 0).of("day")} in a row 🔥"
    else -> if (isMine) "You recommended ${item.title}" else "Recommends ${item.title} for you"
}

private fun addUpNext(model: AppModel, item: News) {
    val shelf = BookShelf()
    for (book in model.log.books) shelf.add(book.title, book.author, null)
    if (!shelf.add(item.title, item.author, null)) return
    model.add(
        com.rainmaker07.readinglog.model.Book(
            title = item.title, author = item.author, color = CoverColor.of(item.color), status = BookStatus.WANT_TO_READ, needsDetails = true,
        ),
    )
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun InviteScreen(model: AppModel) = Bright {
    val together = model.together
    val saved = together.saved
    val context = LocalContext.current
    var isLeaving by remember { mutableStateOf(false) }
    var isCopied by remember { mutableStateOf(false) }
    val message = "Read with me in Reading Log. Open Together, tap “Join with a code” and paste this: ${saved.code.orEmpty()}"

    Sheet("Invite and privacy", model::back, SunGround, Ink) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), Arrangement.spacedBy(12.dp)) {
            Panel {
                Button({
                    val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, message)
                    context.startActivity(Intent.createChooser(send, "Send the invite"))
                }, Modifier.fillMaxWidth()) { Text("Send the invite") }
                // Lights up for a moment, so you can see the tap worked.
                LaunchedEffect(isCopied) {
                    if (isCopied) {
                        delay(2000)
                        isCopied = false
                    }
                }
                OutlinedButton(
                    {
                        context.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("Invite code", saved.code.orEmpty()))
                        isCopied = true
                    },
                    Modifier.fillMaxWidth(),
                    colors = if (isCopied) ButtonDefaults.outlinedButtonColors(containerColor = MaterialTheme.colorScheme.primaryContainer)
                    else ButtonDefaults.outlinedButtonColors(),
                ) { Text(if (isCopied) "Code copied ✓" else "Copy the invite code") }
                Small("Anyone with this code can join and see what you share, so only send it to people you trust.")
            }
            Panel {
                Heading("You")
                OutlinedTextField(
                    saved.name, { new -> together.change { it.copy(name = new.take(30)) } }, Modifier.fillMaxWidth(),
                    label = { Text("Your name") }, singleLine = true,
                )
                Small("Your picture")
                Row(Modifier.horizontalScroll(rememberScrollState()), Arrangement.spacedBy(6.dp)) {
                    Pill("Same as Today", saved.picture.isEmpty()) { together.change { it.copy(picture = "") } }
                    for (picture in Picture.entries.filter { it.kind == Kind.CREATURE && (!it.isForTogether || it in model.log.settings.unlocked) }) {
                        Pill(picture.title, saved.picture == picture.key) { together.change { it.copy(picture = picture.key) } }
                    }
                }
                Small("Your colour")
                FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (color in CoverColor.entries) {
                        Surface(
                            { together.change { it.copy(color = color.ordinal) } }, Modifier.size(40.dp), shape = CircleShape,
                            color = color.color, contentColor = color.onColor,
                        ) {
                            Box(contentAlignment = Alignment.Center) { if (saved.color == color.ordinal) Text("✓") }
                        }
                    }
                }
            }
            Panel {
                Heading("What they can see")
                ToggleRow("Today's picture", saved.sharesPicture) { on -> together.change { it.copy(sharesPicture = on) } }
                ToggleRow("Streak and reading days", saved.sharesStreak) { on -> together.change { it.copy(sharesStreak = on) } }
                ToggleRow("Current book", saved.sharesBook) { on -> together.change { it.copy(sharesBook = on) } }
                ToggleRow("Finished books and ratings", saved.sharesFinished) { on -> together.change { it.copy(sharesFinished = on) } }
                ToggleRow("Challenge progress", saved.sharesChallenges) { on -> together.change { it.copy(sharesChallenges = on) } }
                Small("Your log, reading notes and reviews are never shared. Your pages this week and month are, and what you write here in Together.")
            }
            TextButton({ isLeaving = true }, colors = ButtonDefaults.textButtonColors(contentColor = rgb(0x8F2413))) { Text("Leave the group") }
        }
    }
    if (isLeaving) Confirm("Leave this group?", "What you shared is removed. You can join again with the code.", "Leave", { isLeaving = false }) {
        together.leave(model::back)
    }
}
