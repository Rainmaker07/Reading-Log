package com.rainmaker07.readinglog.ui

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookImport
import com.rainmaker07.readinglog.model.of
import com.rainmaker07.readinglog.model.BookStatus

@Composable
fun LibraryScreen(model: AppModel) {
    val books = model.log.books
    var looking by remember { mutableStateOf<Int?>(null) }
    looking?.let { count ->
        AlertDialog(
            onDismissRequest = { looking = null },
            title = { Text("Looking for ${count.of("cover")}") },
            text = { Text("They appear over the next few minutes while the app is open.") },
            confirmButton = { TextButton({ looking = null }) { Text("OK") } },
        )
    }
    LaunchedEffect(Unit) { model.keepEarned() }
    val pickExport = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { it?.let(model::openExport) }
    model.found?.let { ImportDialog(model, it) }
    val saveBackup = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { it?.let(model::backUp) }
    val pickBackup = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { it?.let(model::openBackup) }
    LazyColumn(
        Modifier.statusBarsPadding(), contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item("title") {
            TabTitle("Library") { IconButton({ model.open(Screen.AddBook) }) { Icon(Icons.Filled.Add, "Add a book") } }
        }
        if (books.isEmpty()) item("empty") {
            Column(Modifier.fillMaxWidth().padding(vertical = 40.dp), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally) {
                Text("No books yet", style = MaterialTheme.typography.titleLarge)
                Text("Search for one or type it in.", color = quiet)
                Button({ model.open(Screen.AddBook) }) { Text("Add a book") }
            }
        }
        for (status in BookStatus.entries) {
            val shelf = books.filter { it.status == status }
                .sortedByDescending { if (status == BookStatus.FINISHED) it.finishedAt ?: 0 else it.addedAt }
            if (shelf.isNotEmpty()) item(status.name) { Shelf(model, status.title, shelf) }
        }
        item("import") {
            // Files downloaded from a website don't always say they are CSV.
            Column {
                TextButton({ pickExport.launch(arrayOf("*/*")) }) { Text("Import from Goodreads or StoryGraph") }
                TextButton({ saveBackup.launch("Reading Log ${model.today}.json") }) { Text("Back up to a file") }
                TextButton({ pickBackup.launch(arrayOf("*/*")) }) { Text("Restore a backup") }
                if (books.any { it.cover == null }) TextButton({ looking = model.findCovers() }) { Text("Find missing covers") }
            }
        }
        gallery(model) {}
    }
}

@Composable
private fun ImportDialog(model: AppModel, books: BookImport) {
    val new = books.new(model.log.books)
    val known = books.items.size - new.size
    fun count(status: BookStatus) = new.count { it.status == status }
    val lines = listOfNotNull(
        ("From ${books.source}: ${count(BookStatus.FINISHED)} finished, ${count(BookStatus.READING)} reading now, ${count(BookStatus.WANT_TO_READ)} up next" +
            (if (count(BookStatus.STOPPED) > 0) ", ${count(BookStatus.STOPPED)} you didn't finish." else ".")).takeIf { new.isNotEmpty() },
        "${known.of("book")} already in your library.".takeIf { known > 0 },
    )
    AlertDialog(
        onDismissRequest = { model.found = null },
        title = { Text(if (new.isEmpty()) "Nothing new to add" else "Add ${new.size.of("book")}?") },
        text = { Text(lines.joinToString("\n").ifEmpty { "The file has no books in it." }) },
        confirmButton = {
            if (new.isEmpty()) TextButton({ model.found = null }) { Text("OK") }
            else TextButton({ model.addImported(new) }) { Text("Add") }
        },
        dismissButton = { if (new.isNotEmpty()) TextButton({ model.found = null }) { Text("Cancel") } },
    )
}

@Composable
private fun Shelf(model: AppModel, title: String, books: List<Book>) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(title, Modifier.padding(start = 4.dp), style = MaterialTheme.typography.titleLarge)
        LazyRow(contentPadding = PaddingValues(horizontal = 4.dp), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            // No keys: with them the row stays at the old first book and hides a newly added one.
            items(books) { book ->
                Column(
                    Modifier.width(112.dp).clickable { model.open(Screen.BookPage(book.id)) }
                        .semantics(mergeDescendants = true) { contentDescription = "${book.title}, ${book.author}" },
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    // Square and tall covers stand on the same line.
                    Box(Modifier.height(168.dp), Alignment.BottomCenter) { CoverView(book, model.covers, 112.dp) }
                    Text(
                        if (book.status == BookStatus.READING) "${(book.progress * 100).toInt()}%" else book.title,
                        Modifier.padding(bottom = 8.dp).clearAndSetSemantics {}, style = MaterialTheme.typography.labelLarge,
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }
    }
}
