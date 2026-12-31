package com.rainmaker07.readinglog.ui

import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.art.onColor
import com.rainmaker07.readinglog.data.Covers
import com.rainmaker07.readinglog.model.BookFormat
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.Genre
import com.rainmaker07.readinglog.model.short
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private val SPEEDS = listOf(0.8, 1.0, 1.1, 1.2, 1.25, 1.3, 1.4, 1.5, 1.75, 2.0, 2.5, 3.0)

@Composable
fun BookEditor(model: AppModel, screen: Screen.EditBook) {
    val book = model.log.book(screen.bookId)
    var draft by remember { mutableStateOf(screen.draft) }
    var cover by remember { mutableStateOf<ByteArray?>(null) }
    var image by remember { mutableStateOf<Bitmap?>(null) }
    var hasPickedColor by remember { mutableStateOf(false) }
    var isAsking by remember { mutableStateOf(false) }

    val savedImage by produceState<Bitmap?>(null, book?.cover) { value = book?.cover?.let { model.covers.saved(it, 360) } }
    LaunchedEffect(Unit) {
        // A cover picked by hand in the meantime is kept.
        val data = draft.found?.largeCover()?.takeIf { cover == null } ?: return@LaunchedEffect
        val found = withContext(Dispatchers.Default) { Covers.decode(data, 360)?.let { it to Covers.color(it) } } ?: return@LaunchedEffect
        cover = data
        image = found.first
        if (!hasPickedColor) draft = draft.copy(color = found.second)
    }

    Sheet(
        if (screen.bookId == null) "New book" else "Edit book", model::back,
        actionIcon = Icons.Filled.Check, actionLabel = "Save", isActionEnabled = draft.isValid,
        onAction = {
            if (model.save(draft, screen.bookId, cover)) {
                model.back()
                // The book has been added, so the search behind this is done too.
                if (screen.bookId == null && model.screens.lastOrNull() == Screen.AddBook) model.back()
            }
        },
    ) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp), horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            CoverView(draft.title, draft.author, draft.color, image ?: savedImage, 120.dp, draft.format == BookFormat.AUDIO)
            TextButton({
                model.open(Screen.PickCover(draft.title, draft.author) { data ->
                    cover = data
                    image = Covers.decode(data, 360)
                    if (!hasPickedColor) image?.let { draft = draft.copy(color = Covers.color(it)) }
                })
            }, enabled = draft.title.isNotBlank()) { Text("Change cover") }
            Card {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Field("Title", draft.title) { draft = draft.copy(title = it) }
                    Field("Author", draft.author) { draft = draft.copy(author = it) }
                    Choice(BookFormat.entries, draft.format, { it.title }) { draft = draft.copy(format = it) }
                    if (draft.format == BookFormat.AUDIO) {
                        Duration("Length", draft.hours, draft.minutes) { h, m -> draft = draft.copy(hours = h, minutes = m) }
                        SpeedRow(draft.speed) { draft = draft.copy(speed = it) }
                    } else {
                        NumberField("Pages", draft.totalPages, Modifier.fillMaxWidth()) { draft = draft.copy(totalPages = it) }
                    }
                    GenreRow(draft.genre) { draft = draft.copy(genre = it) }
                }
            }
            Card {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    StatusRow(draft.status) { status ->
                        // Taking a finished book off the shelf starts it again from the beginning.
                        val isStartingAgain = book?.status == BookStatus.FINISHED && draft.status == BookStatus.FINISHED && status != draft.status
                        draft = (if (isStartingAgain) draft.fromTheStart() else draft).copy(status = status)
                    }
                    if (draft.status == BookStatus.READING || draft.status == BookStatus.STOPPED) {
                        if (draft.format == BookFormat.AUDIO) {
                            Duration("Listened so far", draft.placeHours, draft.placeMinutes) { h, m -> draft = draft.copy(placeHours = h, placeMinutes = m) }
                        } else {
                            NumberField("Current page", draft.currentPage, Modifier.fillMaxWidth()) { draft = draft.copy(currentPage = it) }
                        }
                        if (draft.status == BookStatus.READING) ToggleRow("Finish by a date", draft.hasTarget) { draft = draft.copy(hasTarget = it) }
                        if (draft.status == BookStatus.READING && draft.hasTarget) {
                            DayRow("Date", draft.target, model.today, isPast = false) { draft = draft.copy(target = it) }
                            Text(draft.dailyNeed(model.today), color = quiet)
                        }
                    }
                }
            }
            Card {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("Colour in your pictures", style = MaterialTheme.typography.titleSmall)
                    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
                        for (color in CoverColor.entries) ColorButton(color, draft.color == color) {
                            draft = draft.copy(color = color)
                            hasPickedColor = true
                        }
                    }
                }
            }
            if (book != null) TextButton({ isAsking = true }) { Text("Delete book", color = MaterialTheme.colorScheme.error) }
        }
    }
    if (isAsking && book != null) Confirm("Delete this book?", "What you logged stays in your journey.", "Delete", { isAsking = false }) {
        model.back()
        model.delete(book)
    }
}

@Composable
private fun Field(label: String, value: String, onChange: (String) -> Unit) = OutlinedTextField(
    value, onChange, Modifier.fillMaxWidth(), label = { Text(label) }, singleLine = true,
    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Words),
)

@Composable
private fun NumberField(label: String, value: Int?, modifier: Modifier = Modifier, onChange: (Int?) -> Unit) = OutlinedTextField(
    value?.toString().orEmpty(), { text -> onChange(text.filter { it in '0'..'9' }.take(6).toIntOrNull()) }, modifier,
    label = { Text(label, maxLines = 1) }, singleLine = true, keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
)

@Composable
private fun Duration(label: String, hours: Int?, minutes: Int?, onChange: (Int?, Int?) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(label)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            NumberField("Hours", hours, Modifier.weight(1f)) { onChange(it, minutes) }
            NumberField("Minutes", minutes, Modifier.weight(1f)) { onChange(hours, it) }
        }
    }
}

/** Four shelves don't fit side by side, so they open as a list. */
@Composable
private fun StatusRow(status: BookStatus, onPick: (BookStatus) -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text("Shelf", Modifier.weight(1f))
        Box {
            TextButton({ isOpen = true }) { Text(status.title) }
            DropdownMenu(isOpen, { isOpen = false }) {
                for (option in BookStatus.entries) DropdownMenuItem({ Text(option.title) }, { isOpen = false; onPick(option) })
            }
        }
    }
}

@Composable
private fun SpeedRow(speed: Double, onPick: (Double) -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text("Playback speed", Modifier.weight(1f))
        Box {
            TextButton({ isOpen = true }) { Text("${speed.short}×") }
            DropdownMenu(isOpen, { isOpen = false }) {
                for (option in SPEEDS) DropdownMenuItem({ Text("${option.short}×") }, { isOpen = false; onPick(option) })
            }
        }
    }
}

@Composable
private fun GenreRow(genre: Genre?, onPick: (Genre?) -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text("Genre", Modifier.weight(1f))
        Box {
            TextButton({ isOpen = true }) { Text(genre?.title ?: "None") }
            DropdownMenu(isOpen, { isOpen = false }) {
                DropdownMenuItem({ Text("None") }, { isOpen = false; onPick(null) })
                for (option in Genre.entries) DropdownMenuItem({ Text(option.title) }, { isOpen = false; onPick(option) })
            }
        }
    }
}

@Composable
private fun ColorButton(color: CoverColor, isChosen: Boolean, onClick: () -> Unit) {
    Box(
        Modifier.size(34.dp).clip(CircleShape).background(color.color)
            .selectable(isChosen, role = Role.RadioButton, onClick = onClick).semantics { contentDescription = color.title },
        Alignment.Center,
    ) { if (isChosen) Icon(Icons.Filled.Check, null, Modifier.size(20.dp), tint = color.onColor) }
}
