package com.rainmaker07.readinglog.ui

import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextField
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.data.BookSearch
import com.rainmaker07.readinglog.data.Covers
import com.rainmaker07.readinglog.model.BookDraft
import com.rainmaker07.readinglog.model.FoundBook

@Composable
fun SearchScreen(model: AppModel) {
    Column(Modifier.statusBarsPadding().padding(horizontal = 16.dp)) {
        TabTitle("Search")
        SearchPane(model, model.search, MaterialTheme.colorScheme.surfaceContainer, MaterialTheme.colorScheme.onSurface)
    }
}

/** Wears the colours of the Today screen. */
@Composable
fun AddBookScreen(model: AppModel) {
    val theme = model.log.settings.picture.theme
    Sheet("Add a book", model::back, rgb(theme.backdrop), theme.onLower) {
        Column(Modifier.padding(horizontal = 16.dp)) { SearchPane(model, remember { BookSearch() }, theme.panel, theme.onLower) }
    }
}

@Composable
private fun SearchPane(model: AppModel, search: BookSearch, panel: Color, onPanel: Color) {
    val quiet = onPanel.copy(alpha = 0.75f)
    val text = search.text
    LaunchedEffect(text) { search.run() }
    val mine = if (text.isBlank()) emptyList() else model.log.books.filter {
        it.title.contains(text.trim(), ignoreCase = true) || it.author.contains(text.trim(), ignoreCase = true)
    }
    fun type(title: String) = model.open(Screen.EditBook(BookDraft(title = title), null))

    TextField(
        text, { search.text = it }, Modifier.fillMaxWidth(),
        placeholder = { Text("Title, author or ISBN") },
        leadingIcon = { Icon(Icons.Filled.Search, null) },
        trailingIcon = if (text.isEmpty()) null else ({ IconButton({ search.text = "" }) { Icon(Icons.Filled.Close, "Clear") } }),
        singleLine = true, shape = CircleShape, keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
        colors = TextFieldDefaults.colors(
            focusedContainerColor = panel, unfocusedContainerColor = panel,
            focusedTextColor = onPanel, unfocusedTextColor = onPanel, cursorColor = onPanel,
            focusedPlaceholderColor = quiet, unfocusedPlaceholderColor = quiet,
            focusedLeadingIconColor = onPanel, unfocusedLeadingIconColor = onPanel,
            focusedTrailingIconColor = onPanel, unfocusedTrailingIconColor = onPanel,
            focusedIndicatorColor = Color.Transparent, unfocusedIndicatorColor = Color.Transparent,
        ),
    )
    LazyColumn(Modifier.padding(top = 16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        if (text.isEmpty()) item {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                TypeItIn(panel, onPanel) { type("") }
                Text("Book details come from Open Library.", Modifier.padding(horizontal = 16.dp), color = quiet, style = MaterialTheme.typography.bodySmall)
            }
        }
        if (mine.isNotEmpty()) item { Text("Your library", color = quiet, style = MaterialTheme.typography.titleSmall) }
        items(mine, { "mine${it.id}" }) { book ->
            Line(book.title, book.author, panel, onPanel, { model.open(Screen.EditBook(BookDraft.of(book), book.id)) }) {
                CoverView(book, model.covers, 40.dp)
            }
        }
        if (search.results.isNotEmpty()) item { Text("Add a book", color = quiet, style = MaterialTheme.typography.titleSmall) }
        items(search.results, { it.id }) { found ->
            val about = listOfNotNull(found.author.ifEmpty { null }, found.year?.toString()).joinToString(", ")
            Line(found.title, about, panel, onPanel, { model.open(Screen.EditBook(BookDraft.of(found), null)) }) { FoundCover(found, model.covers, panel) }
        }
        when (search.phase) {
            BookSearch.Phase.LOADING -> item { Box(Modifier.fillMaxWidth().padding(16.dp), Alignment.Center) { CircularProgressIndicator(color = onPanel) } }
            BookSearch.Phase.FAILED -> item {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Couldn't reach Open Library. Check your connection, or type the book in.", Modifier.padding(8.dp), color = quiet)
                    TypeItIn(panel, onPanel) { type(text.trim()) }
                }
            }
            BookSearch.Phase.DONE -> if (search.results.isEmpty()) item {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("No books found for “${text.trim()}”", Modifier.padding(8.dp), color = quiet)
                    TypeItIn(panel, onPanel) { type(text.trim()) }
                }
            }
            BookSearch.Phase.IDLE -> Unit
        }
    }
}

@Composable
private fun TypeItIn(panel: Color, onPanel: Color, onClick: () -> Unit) {
    Surface(onClick, Modifier.fillMaxWidth(), shape = CircleShape, color = panel, contentColor = onPanel) {
        Row(Modifier.heightIn(min = 56.dp).padding(horizontal = 16.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            Icon(Icons.Filled.Edit, null)
            Text("Type it in", style = MaterialTheme.typography.bodyLarge)
        }
    }
}

@Composable
private fun Line(title: String, about: String, panel: Color, onPanel: Color, onClick: () -> Unit, cover: @Composable () -> Unit) {
    Surface(onClick, Modifier.fillMaxWidth(), shape = RoundedCornerShape(18.dp), color = panel, contentColor = onPanel) {
        Row(Modifier.padding(12.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            cover()
            Column {
                Text(title, style = MaterialTheme.typography.titleMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text(about, color = onPanel.copy(alpha = 0.75f), style = MaterialTheme.typography.bodyMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

@Composable
private fun FoundCover(found: FoundBook, covers: Covers, panel: Color) {
    val image by produceState<Bitmap?>(null, found.coverId) { value = found.coverId?.let { covers.found(it, 120) } }
    Box(Modifier.size(40.dp, 60.dp).clip(RoundedCornerShape(3.dp)).background(panel)) {
        image?.let { Image(it.asImageBitmap(), null, Modifier.matchParentSize(), contentScale = ContentScale.Crop) }
    }
}
