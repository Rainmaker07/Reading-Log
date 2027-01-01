package com.rainmaker07.readinglog.ui

import androidx.compose.animation.core.AnimationState
import androidx.compose.animation.core.animateDecay
import androidx.compose.animation.core.exponentialDecay
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material3.Button
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SelectableDates
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.ProgressBarRangeInfo
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.progressBarRangeInfo
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.setProgress
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.art.onColor
import com.rainmaker07.readinglog.model.Percent
import com.rainmaker07.readinglog.model.hoursMinutes
import com.rainmaker07.readinglog.model.of
import com.rainmaker07.readinglog.model.short
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneOffset
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Asks what page you are on, with a ruler you can spin. */
@Composable
fun LogScreen(model: AppModel, screen: Screen.LogPlace) {
    // Kept from when the screen opened, as saving moves the book while this is still on screen.
    val book = remember { model.log.book(screen.bookId) } ?: return
    val seconds = screen.seconds
    var totalPages by remember { mutableIntStateOf(book.totalPages) }
    // A book without a page count or length can still be moved along.
    val lastPage = if (totalPages > 0) max(book.currentPage, totalPages) else book.currentPage + 2000
    // Remembered for each book. Books without a choice follow the one made before it was kept per book.
    val byPercent = (model.log.settings.percentBooks[book.id] ?: model.log.settings.logByPercent) && !book.isAudio
    val question = if (book.isAudio) "Where are you up to?" else if (byPercent) "How far are you?" else "What page are you on?"
    var isAskingPages by remember { mutableStateOf(false) }
    val lastPosition = if (book.audioLength > 0) max(book.audioPosition, book.audioLength) else book.audioPosition + 36_000
    val timed = ((seconds ?: 0) / 60.0).roundToInt()

    var page by remember { mutableIntStateOf(book.currentPage) }
    var position by remember { mutableIntStateOf(min(lastPosition, book.audioPosition + ((seconds ?: 0) * book.speed).toInt())) }
    var editedMinutes by remember { mutableStateOf<Int?>(null) }
    var note by remember { mutableStateOf("") }
    var isQuote by remember { mutableStateOf(false) }
    var quotePage by remember { mutableStateOf("") }
    var day by remember { mutableStateOf<LocalDate?>(null) }

    val added = page - book.currentPage
    val advance = position - book.audioPosition
    // Logging an audiobook by hand, the time follows how far you moved.
    val minutes = editedMinutes
        ?: if (seconds == null && book.isAudio) (advance / max(0.5, book.speed) / 60).roundToInt() else timed

    fun save() {
        // Keep the session's exact seconds unless the minutes were changed.
        val time = if (seconds != null && minutes == timed) seconds else minutes * 60
        val now = System.currentTimeMillis()
        val chosen = day?.takeIf { it != model.today }
        val date = chosen?.atTime(LocalTime.now())?.atZone(model.zone)?.toInstant()?.toEpochMilli() ?: now
        if (!model.logPlace(
                book.id, added, time, advance, note.trim(), date, endsSession = seconds != null, isDateChosen = chosen != null,
                isQuote = isQuote && note.isNotBlank(), quotePage = quotePage.toIntOrNull() ?: 0,
            )
        ) return
        model.back()
        // The session is over, so its screen goes too.
        if (seconds != null && model.screens.lastOrNull() == Screen.Reading) model.back()
    }

    Sheet(
        question, model::back,
        actionIcon = Icons.Filled.Check, actionLabel = "Save", onAction = ::save,
        isActionEnabled = added > 0 || advance > 0 || minutes > 0 || (seconds ?: 0) > 0 || note.isNotBlank(),
    ) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp), horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            if (!book.isAudio) Choice(listOf(false, true), byPercent, { if (it) "Percent" else "Page" }) { chosen ->
                model.updateSettings { it.copy(percentBooks = it.percentBooks + (book.id to chosen)) }
            }
            val percent = Percent.of(page, totalPages)
            fun move(to: Int) {
                page = Percent.page(to, totalPages).coerceIn(book.currentPage, lastPage)
            }
            if (byPercent && totalPages <= 0) {
                Text("This book has no page count yet.", color = quiet)
                Button({ isAskingPages = true }) { Text("Add its pages") }
            }
            val isReady = !byPercent || totalPages > 0
            if (isReady) BigText(if (book.isAudio) position.hoursMinutes else if (byPercent) "$percent%" else "$page", if (book.isAudio) 60 else 76)
            Text(
                if (book.isAudio) "+${advance.hoursMinutes} at ${book.speed.short}×" else "+" + added.of("page"),
                Modifier.background(book.color.color, CircleShape).padding(horizontal = 14.dp, vertical = 6.dp),
                color = book.color.onColor, style = MaterialTheme.typography.titleMedium,
            )
            if (book.isAudio) {
                if (lastPosition > book.audioPosition) Slider(
                    position.toFloat(), { position = it.toInt() },
                    Modifier.semantics { contentDescription = "Position" },
                    valueRange = book.audioPosition.toFloat()..lastPosition.toFloat(),
                    colors = SliderDefaults.colors(thumbColor = book.color.color, activeTrackColor = book.color.color),
                )
                Steps(if (book.audioLength > 0) "of ${book.audioLength.hoursMinutes}" else "Length unknown", "One minute earlier", "One minute later") {
                    position = (position + it * 60).coerceIn(book.audioPosition, lastPosition)
                }
            } else if (!byPercent) {
                PageRuler(page, book.currentPage..lastPage, book.color.color) { page = it }
                Steps(if (totalPages > 0) "of $totalPages" else "No page count", "One page less", "One page more") { page = (page + it).coerceIn(book.currentPage, lastPage) }
            } else if (totalPages > 0) {
                val from = Percent.of(book.currentPage, totalPages)
                if (from < 100) Slider(
                    percent.toFloat(), { move(it.roundToInt()) }, Modifier.semantics { contentDescription = "Percent" },
                    valueRange = from.toFloat()..100f,
                    colors = SliderDefaults.colors(thumbColor = book.color.color, activeTrackColor = book.color.color),
                )
                Steps("page $page of $totalPages", "One percent less", "One percent more") {
                    val before = page
                    move(Percent.of(page, totalPages) + it)
                    // A short book has less than one page in a percent.
                    if (page == before) page = (page + it).coerceIn(book.currentPage, lastPage)
                }
            }
            Card {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    // Bigger steps for a timer that was left running, so it is quick to correct.
                    val step = if (minutes > 180) 15 else if (seconds == null) 5 else 1
                    StepperRow("${if (book.isAudio) "Listened" else "Time"}: $minutes min", minutes, 0..1440, step) { editedMinutes = it }
                    if (minutes > 0 && added > 0) Text("Pace: ${(added * 60 / minutes).of("page")} an hour", color = quiet)
                    DayRow("Day", day ?: model.today, model.today, isPast = true) { day = it }
                    NoteFields(note, { note = it }, isQuote, { isQuote = it }, quotePage, { quotePage = it }, hasPages = !book.isAudio)
                }
            }
        }
    }
    if (isAskingPages) AskText("How many pages does it have?", "Pages", "Set", isNumber = true, onDismiss = { isAskingPages = false }) { text ->
        val pages = text.trim().toIntOrNull()?.takeIf { it > 0 }?.coerceAtMost(20_000) ?: return@AskText
        totalPages = max(pages, page)
        model.setPages(book.id, totalPages)
    }
}

@Composable
private fun Steps(text: String, less: String, more: String, onStep: (Int) -> Unit) {
    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
        FilledTonalIconButton({ onStep(-1) }) { Icon(Icons.Filled.Remove, less) }
        Text(text, color = quiet)
        FilledTonalIconButton({ onStep(1) }) { Icon(Icons.Filled.Add, more) }
    }
}

/** A day that opens a calendar, limited to the past or the future. */
@Composable
fun DayRow(title: String, day: LocalDate, today: LocalDate, isPast: Boolean, onPick: (LocalDate) -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f))
        TextButton({ isOpen = true }) { Text(if (day == today) "Today" else day.text("dMMMyyyy")) }
    }
    if (!isOpen) return
    // The picker counts days in UTC.
    fun millis(date: LocalDate) = date.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
    val limit = millis(today)
    val state = rememberDatePickerState(
        initialSelectedDateMillis = millis(day),
        selectableDates = object : SelectableDates {
            override fun isSelectableDate(utcTimeMillis: Long) = if (isPast) utcTimeMillis <= limit else utcTimeMillis >= limit
            override fun isSelectableYear(year: Int) = if (isPast) year <= today.year else year >= today.year
        },
    )
    DatePickerDialog(
        { isOpen = false },
        confirmButton = {
            TextButton({
                isOpen = false
                state.selectedDateMillis?.let { onPick(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()) }
            }) { Text("OK") }
        },
        dismissButton = { TextButton({ isOpen = false }) { Text("Cancel") } },
    ) { DatePicker(state) }
}

@Composable
private fun PageRuler(page: Int, range: IntRange, tint: Color, onPage: (Int) -> Unit) {
    val haptics = LocalHapticFeedback.current
    val measurer = rememberTextMeasurer(cacheSize = 32)
    val style = MaterialTheme.typography.labelLarge.copy(color = quiet)
    val needle = MaterialTheme.colorScheme.onBackground
    val tick = MaterialTheme.colorScheme.outlineVariant
    val gap = with(LocalDensity.current) { 11.dp.toPx() }
    var offset by remember { mutableFloatStateOf(page.toFloat()) }
    // The buttons moved the page, so the ruler follows.
    if (offset.roundToInt() != page) offset = page.toFloat()

    fun move(to: Float): Boolean {
        val place = to.coerceIn(range.first.toFloat(), range.last.toFloat())
        val before = offset.roundToInt()
        offset = place
        if (place.roundToInt() != before) {
            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
            onPage(place.roundToInt())
        }
        return place == to
    }

    Canvas(
        Modifier.fillMaxWidth().height(70.dp)
            .draggable(
                rememberDraggableState { move(offset - it / gap) }, Orientation.Horizontal,
                onDragStopped = { velocity ->
                    AnimationState(offset, -velocity / gap).animateDecay(exponentialDecay(frictionMultiplier = 1.5f)) {
                        if (!move(value)) cancelAnimation()
                    }
                },
            )
            .semantics {
                contentDescription = "Page"
                progressBarRangeInfo = ProgressBarRangeInfo(page.toFloat(), range.first.toFloat()..range.last.toFloat())
                setProgress { move(it); true }
            },
    ) {
        val middle = size.width / 2
        val visible = (middle / gap).toInt() + 3
        val tall = 40.dp.toPx()
        for (p in max(range.first, offset.toInt() - visible)..min(range.last, offset.toInt() + visible)) {
            val x = middle + (p - offset) * gap
            val isTen = p % 10 == 0
            val width = (if (isTen) 3.dp else 2.dp).toPx()
            val height = if (isTen) tall else 24.dp.toPx()
            drawRoundRect(if (p <= page) tint else tick, Offset(x - width / 2, tall - height), Size(width, height), CornerRadius(width))
            if (isTen && abs(x - middle) < middle) {
                val label = measurer.measure("$p", style)
                drawText(label, topLeft = Offset(x - label.size.width / 2, tall + 6.dp.toPx()))
            }
        }
        val width = 5.dp.toPx()
        drawRoundRect(needle, Offset(middle - width / 2, 0f), Size(width, 46.dp.toPx()), CornerRadius(width))
    }
}
