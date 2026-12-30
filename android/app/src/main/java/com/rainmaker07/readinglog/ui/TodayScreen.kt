package com.rainmaker07.readinglog.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.MenuBook
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Headphones
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Timer
import androidx.compose.material.icons.filled.UnfoldMore
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Kind
import com.rainmaker07.readinglog.art.PictureView
import com.rainmaker07.readinglog.art.Sun
import com.rainmaker07.readinglog.art.Theme
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.GoalUnit

/** Soft panels that suit every ground: lighter on a light one, darker on a dark or a white one. */
val Theme.panel: Color
    get() = when {
        isLowerDark -> Color.Black.copy(alpha = 0.25f)
        lower == 0xFFFFFF -> Color.Black.copy(alpha = 0.07f)
        else -> Color.White.copy(alpha = 0.5f)
    }
val Theme.onLower: Color get() = if (isLowerDark) Color.White else Ink

@Composable
fun TodayScreen(model: AppModel) {
    val density = LocalDensity.current
    // The picture needs its room, so very large text stops growing here.
    CompositionLocalProvider(LocalDensity provides Density(density.density, density.fontScale.coerceAtMost(1.3f))) {
        val settings = model.log.settings
        val theme = settings.picture.theme
        val total = model.stats.total(model.today)
        Column(Modifier.fillMaxSize().background(rgb(theme.ground))) {
            Box(Modifier.weight(1f)) {
                Hero(model)
                Header(model)
            }
            Column(
                Modifier.fillMaxWidth().background(rgb(theme.lower)).padding(horizontal = 20.dp).padding(bottom = 12.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                CompositionLocalProvider(LocalContentColor provides theme.onLower) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        AnimatedContent(total, label = "total") { BigText("%,d".format(it), 56, Modifier.testTag("total")) }
                        Text(
                            if (total >= settings.dailyGoal) settings.picture.fullMessage
                            else "of ${settings.dailyGoal} ${settings.unit.title.lowercase()}",
                            style = MaterialTheme.typography.titleMedium,
                        )
                    }
                    QuickButtons(model, theme)
                    BookRow(model, theme)
                }
            }
        }
    }
}

@Composable
private fun Header(model: AppModel) {
    val streak = model.stats.streak(model.today)
    val isOnWhite = model.log.settings.picture.theme.ground == 0xFFFFFF
    val glass = if (isOnWhite) Color.Black.copy(alpha = 0.07f) else Color.White.copy(alpha = 0.6f)
    Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 20.dp, vertical = 8.dp), Arrangement.spacedBy(10.dp)) {
        Column(Modifier.weight(1f)) {
            Text("Today", style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold, color = Ink)
            Text(model.today.text("EEEEdMMMM"), style = MaterialTheme.typography.bodyLarge, color = Ink)
        }
        Surface({ model.open(Screen.Streak) }, Modifier.semantics(mergeDescendants = true) { contentDescription = "$streak day streak" }, shape = CircleShape, color = glass, contentColor = Ink) {
            Row(Modifier.height(48.dp).padding(horizontal = 14.dp), Arrangement.spacedBy(4.dp), Alignment.CenterVertically) {
                Icon(Icons.Filled.LocalFireDepartment, null, Modifier.size(20.dp))
                Text("$streak", style = MaterialTheme.typography.titleMedium)
            }
        }
        Surface({ model.open(Screen.Gallery) }, shape = CircleShape, color = glass, contentColor = Ink) {
            Box(Modifier.size(48.dp), Alignment.Center) { Icon(Icons.Filled.Palette, "Choose a picture", Modifier.size(22.dp)) }
        }
    }
}

@Composable
private fun Hero(model: AppModel) {
    val picture = model.log.settings.picture
    val lower = rgb(picture.theme.lower)
    val isScene = picture.kind == Kind.SCENE
    Box(
        Modifier.fillMaxSize()
            .drawBehind {
                // The hill the creature sits on.
                if (picture.kind == Kind.CREATURE) {
                    val side = 60.dp.toPx()
                    drawOval(lower, Offset(-side, size.height - side), Size(size.width + 2 * side, 2 * side))
                }
            }
            .clickable(remember { MutableInteractionSource() }, indication = null, onClickLabel = "Choose a picture") { model.open(Screen.Gallery) },
    ) {
        PictureView(
            picture, model.stats.layers(model.today),
            if (isScene) Modifier.fillMaxSize() else Modifier.fillMaxSize().statusBarsPadding().padding(start = 36.dp, top = 84.dp, end = 36.dp),
            book = if (picture.kind == Kind.CREATURE) model.log.currentBook?.color else null,
            isWavy = model.isWavy && model.screens.isEmpty(), isAnimated = true,
        )
    }
}

@Composable
private fun QuickButtons(model: AppModel, theme: Theme) {
    val haptics = LocalHapticFeedback.current
    val current = model.log.currentBook
    val settings = model.log.settings
    val session = model.session
    val isAudio = current?.isAudio == true
    val unit = if (isAudio) "minutes of listening" else settings.unit.title.lowercase()
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        RoundButton(theme, "Undo last entry", isEnabled = model.stats.entries(model.today).isNotEmpty(), onClick = model::undoLast) {
            Icon(Icons.AutoMirrored.Filled.Undo, null)
        }
        for (amount in settings.quickAmounts(isAudio)) {
            RoundButton(theme, "Add $amount $unit", isEnabled = current != null || settings.unit == GoalUnit.MINUTES, onClick = {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                model.quickAdd(amount)
            }) { Text("+$amount", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, maxLines = 1) }
        }
        val label = when {
            session != null -> "Return to your session"
            isAudio -> "Start a listening session"
            else -> "Start a reading session"
        }
        RoundButton(theme, label, isStrong = true, onClick = {
            if (session == null && current == null) model.open(Screen.AddBook)
            else if (session != null || model.startSession(current!!)) model.open(Screen.Reading)
        }) {
            Icon(
                when {
                    session == null -> Icons.Filled.Timer
                    session.isAudio -> Icons.Filled.Headphones
                    else -> Icons.AutoMirrored.Filled.MenuBook
                }, null,
            )
        }
    }
}

@Composable
private fun RowScope.RoundButton(
    theme: Theme, label: String, isEnabled: Boolean = true, isStrong: Boolean = false, onClick: () -> Unit, content: @Composable () -> Unit,
) {
    val color = if (!isStrong) theme.panel else if (theme.isLowerDark) Sun else Ink
    val onColor = if (!isStrong) theme.onLower else if (theme.isLowerDark) Ink else Color.White
    Surface(
        onClick, Modifier.weight(1f).semantics { contentDescription = label }, isEnabled, CircleShape, color,
        if (isEnabled) onColor else onColor.copy(alpha = 0.4f),
    ) { Box(Modifier.height(52.dp), Alignment.Center) { content() } }
}

@Composable
private fun BookRow(model: AppModel, theme: Theme) {
    val shape = RoundedCornerShape(28.dp)
    val current = model.log.currentBook
    if (current == null) {
        Surface({ model.open(Screen.AddBook) }, Modifier.fillMaxWidth(), shape = shape, color = theme.panel, contentColor = theme.onLower) {
            Row(Modifier.heightIn(min = 84.dp), Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically) {
                Icon(Icons.Filled.Add, null)
                Text("Add a book to start", style = MaterialTheme.typography.titleMedium)
            }
        }
        return
    }
    Surface(
        { model.open(Screen.LogPlace(current.id, null)) }, Modifier.fillMaxWidth().testTag("currentBook"),
        shape = shape, color = theme.panel, contentColor = theme.onLower,
    ) {
        Row(Modifier.padding(12.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
            CoverView(current, model.covers, 42.dp)
            Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
                Text(current.title, style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(current.placeText, style = MaterialTheme.typography.bodyMedium)
                ProgressLine(current.progress)
            }
            if (model.log.reading.size > 1) SwitchBook(model.log.reading) { id -> model.updateSettings { it.copy(currentBookId = id) } }
        }
    }
}

@Composable
private fun SwitchBook(books: List<Book>, onPick: (String) -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    Box {
        IconButton({ isOpen = true }) { Icon(Icons.Filled.UnfoldMore, "Switch book") }
        DropdownMenu(isOpen, { isOpen = false }) {
            for (book in books) DropdownMenuItem({ Text(book.title) }, { isOpen = false; onPick(book.id) })
        }
    }
}
