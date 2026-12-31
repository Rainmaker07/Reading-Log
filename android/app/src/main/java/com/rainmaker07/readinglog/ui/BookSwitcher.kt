package com.rainmaker07.readinglog.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.UnfoldMore
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.model.Book

/** The arrows beside the current book, and the sheet of books they open. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SwitchBook(model: AppModel) {
    var isOpen by remember { mutableStateOf(false) }
    IconButton({ isOpen = true }) { Icon(Icons.Filled.UnfoldMore, "Switch book") }
    if (!isOpen) return
    val current = model.log.currentBook
    // The sheet wears the colours of the Today screen.
    val theme = model.log.settings.picture.theme
    ModalBottomSheet({ isOpen = false }, containerColor = rgb(theme.backdrop), contentColor = theme.onLower) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(start = 20.dp, end = 20.dp, bottom = 24.dp),
            Arrangement.spacedBy(10.dp),
        ) {
            Text("Reading now", style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold)
            for (book in model.log.reading) SwitcherRow(model, book, book.id == current?.id) {
                isOpen = false
                model.updateSettings { it.copy(currentBookId = book.id) }
            }
            OutlinedButton(
                { isOpen = false; model.open(Screen.AddBook) }, Modifier.fillMaxWidth().heightIn(min = 52.dp),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = theme.onLower),
            ) {
                Icon(Icons.Filled.Add, null)
                Text("  Add a book", fontWeight = FontWeight.Bold)
            }
        }
    }
}

/** A book, with a cover large enough to know it by. */
@Composable
private fun SwitcherRow(model: AppModel, book: Book, isCurrent: Boolean, onPick: () -> Unit) {
    Surface(
        onPick, Modifier.fillMaxWidth().semantics { selected = isCurrent },
        shape = RoundedCornerShape(24.dp), color = model.log.settings.picture.theme.panel, contentColor = model.log.settings.picture.theme.onLower,
        border = if (isCurrent) BorderStroke(2.5.dp, model.log.settings.picture.theme.onLower) else null,
    ) {
        Row(Modifier.padding(14.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
            Box {
                CoverView(book, model.covers, 76.dp)
                FormatBadge(book.isAudio, Modifier.align(Alignment.BottomEnd).offset(6.dp, 6.dp))
            }
            Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) {
                Text(book.title, style = MaterialTheme.typography.titleMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                if (book.author.isNotEmpty()) Text(book.author, style = MaterialTheme.typography.bodyMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(book.placeText, style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.SemiBold)
                ProgressLine(book.progress)
            }
        }
    }
}
