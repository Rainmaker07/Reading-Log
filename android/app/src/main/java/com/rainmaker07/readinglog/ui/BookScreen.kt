package com.rainmaker07.readinglog.ui

import android.text.format.DateFormat
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookDraft
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.Entry
import com.rainmaker07.readinglog.model.of
import com.rainmaker07.readinglog.model.toDay
import java.util.Date

/** Everything about one book: how far you are, what you thought of it and when you read it. */
@Composable
fun BookScreen(model: AppModel, id: String) {
    val book = model.log.book(id) ?: return
    var isReviewing by remember { mutableStateOf(false) }
    var isNoting by remember { mutableStateOf(false) }
    var isShowingAll by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf<Entry?>(null) }
    val entries = model.log.entries.filter { it.bookId == id }.sortedByDescending { it.date }
    val notes = entries.filter { it.note.isNotEmpty() }
    val history = entries.filter { it.isReading }

    Sheet(
        book.title, model::back, actionIcon = Icons.Filled.Edit, actionLabel = "Edit",
        onAction = { model.open(Screen.EditBook(BookDraft.of(book), book.id)) },
    ) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(16.dp),
            Arrangement.spacedBy(14.dp), Alignment.CenterHorizontally,
        ) {
            CoverView(book, model.covers, 130.dp)
            Text(book.title, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
            Text(book.author, color = quiet)
            Status(model, book)

            SectionCard("Your thoughts") {
                Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
                    StarRating(book.rating) { model.rate(book, it) }
                    Text("Tap a star again for a half.", color = quiet, style = MaterialTheme.typography.bodySmall)
                }
                TextButton({ isReviewing = true }) { Text(book.review.ifEmpty { "Write a review" }) }
            }
            SectionCard("Quotes and notes") {
                for (entry in notes) Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(entry.noteText, Modifier.weight(1f), fontStyle = if (entry.isQuote) FontStyle.Italic else FontStyle.Normal)
                    // A note on a day you read goes with that entry, in History.
                    if (!entry.isReading) IconButton({ deleting = entry }) { Icon(Icons.Filled.Delete, "Delete note") }
                }
                TextButton({ isNoting = true }) { Text("Add a quote or note") }
            }
            if (book.finishes.isNotEmpty()) SectionCard("Finished") {
                for (date in book.finishes.reversed()) Text(date.toDay(model.zone).text("dMMMMyyyy"))
            }
            if (history.isNotEmpty()) SectionCard("History") {
                val context = LocalContext.current
                for (entry in if (isShowingAll) history else history.take(5)) Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(entry.dayIn(model.zone).text("EEEdMMMyyyy"), style = MaterialTheme.typography.titleMedium)
                        Text(summary(entry, DateFormat.getTimeFormat(context).format(Date(entry.date))), color = quiet)
                    }
                    IconButton({ deleting = entry }) { Icon(Icons.Filled.Delete, "Delete entry") }
                }
                if (history.size > 5 && !isShowingAll) TextButton({ isShowingAll = true }) { Text("Show all ${history.size}") }
            }
        }
    }
    if (isReviewing) ReviewDialog(book.review, { isReviewing = false }) { model.review(book, it) }
    if (isNoting) NoteDialog(!book.isAudio, { isNoting = false }) { note, isQuote, page -> model.addNote(book, note, isQuote, page) }
    deleting?.let { entry ->
        if (entry.isReading) Confirm("Delete this entry?", "Your book goes back by the same amount.", "Delete", { deleting = null }) { model.delete(entry) }
        else Confirm("Delete this note?", entry.noteText, "Delete", { deleting = null }) { model.delete(entry) }
    }
}

@Composable
private fun Status(model: AppModel, book: Book) {
    when (book.status) {
        BookStatus.READING -> {
            ProgressLine(book.progress, book.color.color)
            Text(book.placeText, fontWeight = FontWeight.SemiBold)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Button({ model.open(Screen.LogPlace(book.id, null)) }) { Text("Log reading") }
                if (model.log.settings.currentBookId != book.id) OutlinedButton({ model.showOnToday(book) }) { Text("Show on Today") }
            }
            TextButton({ model.stopReading(book) }) { Text("Stop reading it", color = quiet) }
        }
        BookStatus.WANT_TO_READ -> Button({ model.startReading(book) }) { Text("Start reading") }
        BookStatus.FINISHED -> OutlinedButton({ model.readAgain(book) }) { Text("Read again") }
        BookStatus.STOPPED -> {
            Text("Didn't finish · ${book.placeText}", color = quiet)
            OutlinedButton({ model.startReading(book) }) { Text("Pick it up again") }
        }
    }
}

@Composable
private fun SectionCard(title: String, content: @Composable () -> Unit) {
    Card {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(title, style = MaterialTheme.typography.titleSmall, color = quiet)
            content()
        }
    }
}

@Composable
private fun ReviewDialog(start: String, onDismiss: () -> Unit, onSave: (String) -> Unit) {
    var text by remember { mutableStateOf(start) }
    AlertDialog(
        // A tap outside shouldn't lose what was written.
        onDismissRequest = { if (text == start) onDismiss() },
        title = { Text("Review") },
        text = { OutlinedTextField(text, { text = it }, Modifier.fillMaxWidth(), minLines = 4, maxLines = 10) },
        confirmButton = { TextButton({ onSave(text); onDismiss() }) { Text("Save") } },
        dismissButton = { TextButton(onDismiss) { Text("Cancel") } },
    )
}

@Composable
private fun NoteDialog(hasPages: Boolean, onDismiss: () -> Unit, onSave: (String, Boolean, Int) -> Unit) {
    var note by remember { mutableStateOf("") }
    var isQuote by remember { mutableStateOf(false) }
    var page by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = { if (note.isEmpty()) onDismiss() },
        title = { Text("New quote or note") },
        text = { NoteFields(note, { note = it }, isQuote, { isQuote = it }, page, { page = it }, hasPages) },
        confirmButton = {
            TextButton({ onSave(note, isQuote, page.toIntOrNull() ?: 0); onDismiss() }, enabled = note.isNotBlank()) { Text("Save") }
        },
        dismissButton = { TextButton(onDismiss) { Text("Cancel") } },
    )
}
