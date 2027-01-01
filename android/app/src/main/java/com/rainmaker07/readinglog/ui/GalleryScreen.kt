package com.rainmaker07.readinglog.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.Detail
import com.rainmaker07.readinglog.art.Kind
import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.art.Unlock
import com.rainmaker07.readinglog.art.PictureView
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.FillLayer
import com.rainmaker07.readinglog.model.earned
import com.rainmaker07.readinglog.model.featProgress
import com.rainmaker07.readinglog.model.of

@Composable
fun GalleryScreen(model: AppModel) = Sheet("Pictures", model::back) {
    LaunchedEffect(Unit) { model.keepEarned() }
    LazyColumn(contentPadding = PaddingValues(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        gallery(model) { model.back() }
    }
}

/** Every picture in rows of three, for use inside a list. */
fun LazyListScope.gallery(model: AppModel, onPick: () -> Unit) {
    val feats = model.log.featProgress(model.zone)
    val open = model.log.earned(model.stats, model.today, feats)
    val creatures = Picture.entries.filter { it.kind == Kind.CREATURE }
    val sections = listOf(
        "Creatures" to creatures.filter { !it.isForTogether && !it.isFeat },
        "From challenges" to creatures.filter { it.isFeat },
        "From reading together" to creatures.filter { it.isForTogether },
        "Books" to Picture.entries.filter { it.kind == Kind.STACK || it.kind == Kind.OBJECT },
        "Scenes" to Picture.entries.filter { it.kind == Kind.SCENE },
    )
    for ((title, pictures) in sections) {
        item(title) { Text(title, Modifier.padding(top = 8.dp), style = MaterialTheme.typography.titleLarge) }
        for (row in pictures.chunked(3)) item(row.first().key) {
            Row(Modifier.height(IntrinsicSize.Min), Arrangement.spacedBy(12.dp)) {
                for (picture in row) {
                    val soFar = (picture.unlock as? Unlock.Feat)?.let { "${minOf(feats[picture] ?: 0, it.goal)} of ${it.goal.of(it.noun)}" }
                    Tile(picture, picture in open, picture == model.log.settings.picture, soFar, Modifier.weight(1f).fillMaxHeight()) {
                        model.updateSettings { it.copy(picture = picture, dayPictures = it.dayPictures + (model.today to picture)) }
                        onPick()
                    }
                }
                repeat(3 - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

private fun sample(picture: Picture): List<FillLayer> {
    val colors = CoverColor.entries
    return listOf(
        FillLayer("a", colors[(picture.ordinal + 1) % colors.size], 0.48),
        FillLayer("b", colors[picture.ordinal % colors.size], 1.0),
    )
}

@Composable
private fun Tile(picture: Picture, isOpen: Boolean, isChosen: Boolean, soFar: String?, modifier: Modifier, onClick: () -> Unit) {
    val state = if (!isOpen) picture.unlockHint else if (isChosen) "Chosen" else "Ready"
    Surface(
        onClick, modifier.testTag("picture-${picture.key}").semantics { selected = isChosen }, isOpen, RoundedCornerShape(22.dp),
        MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.6f), MaterialTheme.colorScheme.onSurface,
        border = if (isChosen) BorderStroke(3.dp, MaterialTheme.colorScheme.primary) else null,
    ) {
        Column(
            Modifier.fillMaxWidth().padding(10.dp).clearAndSetSemantics { contentDescription = "${picture.title}, $state" },
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            PictureView(
                // The Together animals are shown off in their own colours.
                picture, if (isOpen && picture.coat == null) sample(picture) else emptyList(),
                Modifier.fillMaxWidth().height(104.dp).clip(RoundedCornerShape(if (picture.kind == Kind.SCENE) 16.dp else 0.dp)),
                detail = if (isOpen) Detail.FULL else Detail.NONE,
                base = if (isOpen) picture.coat?.let(::rgb) else MaterialTheme.colorScheme.outlineVariant,
            )
            Text(picture.title, Modifier.padding(top = 6.dp), style = MaterialTheme.typography.bodyMedium, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center, minLines = 2, maxLines = 2, overflow = TextOverflow.Ellipsis)
            // Room for the longest hint in every tile, so that all are the same size.
            Text(state, style = MaterialTheme.typography.bodySmall, color = quiet, textAlign = TextAlign.Center, minLines = 3)
            if (!isOpen && soFar != null) Text(soFar, style = MaterialTheme.typography.labelSmall, color = quiet)
        }
    }
}
