package com.rainmaker07.readinglog.ui

import android.text.format.DateFormat
import com.rainmaker07.readinglog.model.finishedBetween
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.TextButton
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.rainmaker07.readinglog.art.Detail
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Kind
import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.art.PictureView
import com.rainmaker07.readinglog.art.Sun
import com.rainmaker07.readinglog.art.Wood
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.Entry
import com.rainmaker07.readinglog.model.StackMilestone
import com.rainmaker07.readinglog.model.finishedIn
import com.rainmaker07.readinglog.model.hoursMinutes
import com.rainmaker07.readinglog.model.of
import java.time.LocalDate
import java.time.Month
import java.time.format.TextStyle
import java.time.temporal.ChronoUnit
import java.util.Date
import java.util.Locale

private enum class Span(val title: String) { WEEK("Week"), MONTH("Month"), YEAR("Year") }

@Composable
fun JourneyScreen(model: AppModel) {
    var span by remember { mutableStateOf(Span.MONTH) }
    var anchor by remember { mutableStateOf(model.today) }
    val start = when (span) {
        Span.WEEK -> anchor.minusDays(weekdays().indexOf(anchor.dayOfWeek).toLong())
        Span.MONTH -> anchor.withDayOfMonth(1)
        Span.YEAR -> anchor.withDayOfYear(1)
    }
    fun moved(from: LocalDate, by: Long) = when (span) {
        Span.WEEK -> from.plusWeeks(by)
        Span.MONTH -> from.plusMonths(by)
        Span.YEAR -> from.plusYears(by)
    }
    val end = moved(start, 1)
    val title = when (span) {
        Span.WEEK -> "${start.text("dMMM")} to ${end.minusDays(1).text("dMMM")}"
        Span.MONTH -> start.text("MMMMyyyy")
        Span.YEAR -> "${start.year}"
    }
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).statusBarsPadding().padding(horizontal = 16.dp).padding(bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        TabTitle("Journey")
        Choice(Span.entries, span, { it.title }) { span = it }
        Card {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(title, Modifier.weight(1f), style = MaterialTheme.typography.titleLarge)
                IconButton({ anchor = moved(anchor, -1) }) { Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, "Earlier") }
                IconButton({ anchor = moved(anchor, 1) }, enabled = end <= model.today) { Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, "Later") }
            }
            if (span == Span.YEAR) YearBars(model, start.year) else DayGrid(model, start, end)
            Totals(model, start, end)
        }
        if (span != Span.WEEK) {
            val hasSomething = model.stats.readDays.any { it >= start && it < end } || model.log.books.finishedBetween(start, end, model.zone).isNotEmpty()
            if (hasSomething) WrappedButton(title, end > model.today) { model.open(Screen.Wrapped(start, end, title)) }
        }
        StackCard(model)
    }
}

/** The way into the month or year in review, as the iPhone has it. */
@Composable
private fun WrappedButton(title: String, isGoing: Boolean, onClick: () -> Unit) {
    Surface(onClick, Modifier.fillMaxWidth(), shape = RoundedCornerShape(26.dp), color = CoverColor.PLUM.color, contentColor = Color.White) {
        Row(Modifier.padding(18.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            Icon(Icons.Filled.AutoAwesome, null)
            Column(Modifier.weight(1f)) {
                Text("$title wrapped", fontWeight = FontWeight.Bold, fontSize = 17.sp)
                Text(if (isGoing) "Your reading so far, to look back on and share" else "Look back on it, and share it", fontSize = 14.sp)
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null)
        }
    }
}

@Composable
private fun DayGrid(model: AppModel, start: LocalDate, end: LocalDate) {
    val week = weekdays()
    val blanks = week.indexOf(start.dayOfWeek)
    val days = List(blanks) { null } + List(ChronoUnit.DAYS.between(start, end).toInt()) { start.plusDays(it.toLong()) }
    Column(Modifier.padding(vertical = 8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(Modifier.clearAndSetSemantics {}) {
            for (day in week) Text(
                day.getDisplayName(TextStyle.NARROW, Locale.getDefault()), Modifier.weight(1f),
                textAlign = TextAlign.Center, style = MaterialTheme.typography.labelMedium, color = quiet,
            )
        }
        for (row in days.chunked(7)) Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            for (day in row) if (day == null) Spacer(Modifier.weight(1f)) else DayCell(model, day, Modifier.weight(1f))
            repeat(7 - row.size) { Spacer(Modifier.weight(1f)) }
        }
    }
}

@Composable
private fun DayCell(model: AppModel, day: LocalDate, modifier: Modifier) {
    val colors = MaterialTheme.colorScheme
    val picture = model.log.settings.picture(day)
    val isToday = day == model.today
    val isFuture = day > model.today
    val label = "${day.text("dMMMM")}, ${model.stats.total(day)} ${model.log.settings.unit.title.lowercase()}"
    Column(
        modifier.clip(RoundedCornerShape(9.dp)).clickable(enabled = !isFuture) { model.open(Screen.DayDetail(day)) }
            .semantics(mergeDescendants = true) { contentDescription = label },
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        PictureView(
            picture, model.stats.layers(day),
            Modifier.fillMaxWidth().height(42.dp).clip(RoundedCornerShape(if (picture.kind == Kind.SCENE) 9.dp else 0.dp)).clearAndSetSemantics {},
            detail = Detail.NONE, base = colors.surfaceVariant.copy(alpha = if (isFuture) 0.45f else 1f),
        )
        Text(
            "${day.dayOfMonth}", Modifier.clearAndSetSemantics {}, style = MaterialTheme.typography.labelMedium,
            fontWeight = if (isToday) FontWeight.ExtraBold else FontWeight.Medium,
            color = if (isToday) colors.primary else if (isFuture) colors.onSurfaceVariant else colors.onSurface,
        )
    }
}

@Composable
private fun YearBars(model: AppModel, year: Int) {
    val sums = remember(model.stats, year) { model.stats.monthTotals(year) }
    val top = maxOf(1, sums.max())
    val unit = model.log.settings.unit.title.lowercase()
    Row(Modifier.fillMaxWidth().height(190.dp).padding(vertical = 8.dp), Arrangement.spacedBy(5.dp), Alignment.Bottom) {
        sums.forEachIndexed { i, sum ->
            val month = Month.of(i + 1)
            val label = "${month.getDisplayName(TextStyle.FULL_STANDALONE, Locale.getDefault())}, $sum $unit"
            Column(Modifier.weight(1f).clearAndSetSemantics { contentDescription = label }, horizontalAlignment = Alignment.CenterHorizontally) {
                if (sum > 0) Text(if (sum < 1000) "$sum" else "${sum / 1000}k", style = MaterialTheme.typography.labelSmall, maxLines = 1, softWrap = false)
                Box(
                    Modifier.fillMaxWidth().height(maxOf(4.dp, 125.dp * (sum.toFloat() / top)))
                        .background(if (sum > 0) CoverColor.TOMATO.color else MaterialTheme.colorScheme.surfaceVariant, RoundedCornerShape(5.dp)),
                )
                Text(month.getDisplayName(TextStyle.NARROW, Locale.getDefault()), style = MaterialTheme.typography.labelMedium)
            }
        }
    }
}

@Composable
private fun Totals(model: AppModel, start: LocalDate, end: LocalDate) {
    val inside = remember(model.log.entries, model.zone, start, end) {
        val from = start.atStartOfDay(model.zone).toInstant().toEpochMilli()
        val to = end.atStartOfDay(model.zone).toInstant().toEpochMilli()
        model.log.entries.filter { it.date in from until to }
    }
    val (listened, read) = inside.partition { it.isAudio }
    val days = inside.map { it.dayIn(model.zone) }.toSet().size
    Row {
        Figure("${inside.sumOf { it.pages }}", "pages")
        Figure(read.sumOf { it.seconds }.hoursMinutes, "reading")
        if (listened.isNotEmpty()) Figure(listened.sumOf { it.seconds }.hoursMinutes, "listening")
        Figure("$days", if (days == 1) "day" else "days")
    }
}

@Composable
private fun RowScope.Figure(value: String, label: String) {
    Column(Modifier.weight(1f).semantics(mergeDescendants = true) {}) {
        BigText(value, 20)
        Text(label, style = MaterialTheme.typography.bodyMedium, color = quiet, maxLines = 1)
    }
}

@Composable
private fun StackCard(model: AppModel) {
    val books = model.log.books.finishedIn(model.today.year, model.zone).reversed()
    val height = StackMilestone.height(books)
    Surface(Modifier.fillMaxWidth(), RoundedCornerShape(26.dp), Sun, Ink) {
        Column {
            Row(Modifier.padding(horizontal = 18.dp), Arrangement.spacedBy(12.dp), Alignment.Bottom) {
                Column(Modifier.weight(1f).padding(vertical = 18.dp).align(Alignment.Top), Arrangement.spacedBy(6.dp)) {
                    BigText("${height.toInt()} cm", 32)
                    Text(StackMilestone.message(height), style = MaterialTheme.typography.bodyMedium)
                }
                Column(Modifier.padding(top = 18.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    books.take(16).forEachIndexed { i, book ->
                        Box(
                            Modifier.offset(x = ((i * 7) % 13 - 6).dp)
                                .size((80 + (i * 13) % 5 * 6).dp, (book.stackPages / 45f).coerceIn(6f, 16f).dp)
                                .background(book.color.color, RoundedCornerShape(2.dp)),
                        )
                    }
                }
                PictureView(Picture.CAT, emptyList(), Modifier.size(70.dp, 75.dp).clearAndSetSemantics {}, detail = Detail.GLASSES, base = Ink)
            }
            Box(Modifier.fillMaxWidth().height(12.dp).background(Wood))
        }
    }
}

/** What was logged on one day. */
@Composable
fun DayScreen(model: AppModel, day: LocalDate) = Sheet(day.text("EEEEdMMMM"), model::back) {
    val entries = model.log.entries.filter { it.dayIn(model.zone) == day }.sortedBy { it.date }
    var deleting by remember { mutableStateOf<Entry?>(null) }
    var editing by remember { mutableStateOf<Entry?>(null) }
    var isAdding by remember { mutableStateOf(false) }
    val settings = model.log.settings
    Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        PictureView(
            model.log.settings.picture(day), model.stats.layers(day),
            Modifier.fillMaxWidth().height(180.dp).clip(RoundedCornerShape(20.dp)), base = MaterialTheme.colorScheme.surfaceVariant,
        )
        Card {
            if (entries.isEmpty()) Text("Nothing logged", color = quiet)
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                for (entry in entries) Row(
                    Modifier.clickable(onClickLabel = "Change entry") { editing = entry }, horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                    val book = model.log.book(entry.bookId)
                    Box(Modifier.size(14.dp).background((book?.color ?: entry.color).color, CircleShape))
                    Column(Modifier.weight(1f)) {
                        Text(book?.title ?: "No book", style = MaterialTheme.typography.titleMedium)
                        Text(entrySummary(entry), color = quiet, style = MaterialTheme.typography.bodyMedium)
                        if (entry.note.isNotEmpty()) Text(entry.noteText, fontStyle = if (entry.isQuote) FontStyle.Italic else FontStyle.Normal)
                    }
                    IconButton({ deleting = entry }) { Icon(Icons.Filled.Delete, "Delete entry") }
                }
                TextButton({ isAdding = true }) { Text("Add reading") }
            }
        }
        Card {
            if (day.dayOfWeek in settings.restWeekdays) Text("Every ${day.text("EEEE")} is a rest day", color = quiet)
            else ToggleRow("Rest day", day in settings.restDays) { on ->
                model.updateSettings { it.copy(restDays = if (on) it.restDays + day else it.restDays - day) }
            }
            Text("A rest day never breaks your streak.", color = quiet, style = MaterialTheme.typography.bodySmall)
        }
    }
    editing?.let { entry -> EntryDialog(model, day, entry) { editing = null } }
    if (isAdding) EntryDialog(model, day, null) { isAdding = false }
    deleting?.let { entry ->
        Confirm("Delete this entry?", "Your book goes back by the same amount.", "Delete", { deleting = null }) { model.delete(entry) }
    }
}

@Composable
private fun entrySummary(entry: Entry): String {
    val time = DateFormat.getTimeFormat(LocalContext.current).format(Date(entry.date))
    return summary(entry, time)
}

fun summary(entry: Entry, time: String): String = buildList {
    add(time)
    if (entry.pages > 0) add(entry.pages.of("page"))
    if (entry.seconds >= 60) add("${entry.seconds / 60} min" + if (entry.isAudio) " listened" else "")
}.joinToString(", ")
