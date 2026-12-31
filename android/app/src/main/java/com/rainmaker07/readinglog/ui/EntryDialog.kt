package com.rainmaker07.readinglog.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.Entry
import java.time.LocalDate
import java.time.LocalTime

/** Changes an entry, or adds one to the day shown. */
@Composable
fun EntryDialog(model: AppModel, day: LocalDate, entry: Entry?, onDismiss: () -> Unit) {
    var bookId by remember { mutableStateOf(entry?.bookId ?: model.log.currentBook?.id) }
    var pages by remember { mutableStateOf(entry?.pages?.takeIf { it > 0 }?.toString().orEmpty()) }
    val startMinutes = entry?.seconds?.takeIf { it >= 60 }?.let { "${it / 60}" }.orEmpty()
    var minutes by remember { mutableStateOf(startMinutes) }
    var note by remember { mutableStateOf(entry?.note.orEmpty()) }
    var isQuote by remember { mutableStateOf(entry?.isQuote == true) }
    var quotePage by remember { mutableStateOf(entry?.quotePage?.takeIf { it > 0 }?.toString().orEmpty()) }
    var movesBook by remember { mutableStateOf(true) }
    var isPicking by remember { mutableStateOf(false) }

    val book = model.log.book(bookId)
    val isAudio = entry?.isAudio ?: (book?.isAudio == true)
    /** Notes on their own have no pages or time to change. */
    val isNote = entry != null && !entry.isReading
    val canMove = entry == null && book?.status == BookStatus.READING
    val read = if (isAudio) 0 else (pages.toIntOrNull() ?: 0).coerceAtMost(20_000)
    val time = (minutes.toIntOrNull() ?: 0).coerceAtMost(1440)
    val canSave = if (isNote) note.isNotBlank() else read > 0 || time > 0

    fun save() {
        val clean = note.trim()
        val page = quotePage.toIntOrNull() ?: 0
        val isSaved = if (entry != null) {
            // The exact seconds stay unless the minutes were changed.
            val seconds = if (minutes == startMinutes) entry.seconds else time * 60
            model.edit(entry, read, seconds, entry.date, clean, isQuote, page)
        } else {
            // In the evening of that day, or now if that is still to come.
            val evening = day.atTime(LocalTime.of(20, 0)).atZone(model.zone).toInstant().toEpochMilli()
            model.addEntry(bookId, read, time * 60, minOf(evening, System.currentTimeMillis()), clean, isQuote, page, movesBook)
        }
        if (isSaved) onDismiss()
    }

    AlertDialog(
        // A tap outside shouldn't lose what was typed.
        onDismissRequest = {},
        title = { Text(if (entry == null) "Add reading" else if (isNote) "Edit note" else "Edit entry") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState()), Arrangement.spacedBy(8.dp)) {
                if (entry == null) Box {
                    TextButton({ isPicking = true }) { Text(book?.title ?: "No book") }
                    DropdownMenu(isPicking, { isPicking = false }) {
                        DropdownMenuItem({ Text("No book") }, { bookId = null; isPicking = false })
                        for (option in model.log.books.filter { it.status != BookStatus.WANT_TO_READ }.sortedByDescending { it.addedAt }) {
                            DropdownMenuItem({ Text(option.title) }, { bookId = option.id; isPicking = false })
                        }
                    }
                } else if (book != null) Text(book.title)
                if (!isNote) {
                    if (!isAudio) Number("Pages", pages) { pages = it }
                    Number(if (isAudio) "Minutes listened" else "Minutes", minutes) { minutes = it }
                    if (canMove) ToggleRow("Move my bookmark", movesBook) { movesBook = it }
                }
                NoteFields(note, { note = it }, isQuote, { isQuote = it }, quotePage, { quotePage = it }, hasPages = !isAudio)
            }
        },
        confirmButton = { TextButton(::save, enabled = canSave) { Text("Save") } },
        dismissButton = { TextButton(onDismiss) { Text("Cancel") } },
    )
}

@Composable
private fun Number(label: String, value: String, onChange: (String) -> Unit) = OutlinedTextField(
    value, { text -> onChange(text.filter { it in '0'..'9' }.take(5)) }, Modifier.fillMaxWidth(), label = { Text(label) }, singleLine = true,
    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
)
