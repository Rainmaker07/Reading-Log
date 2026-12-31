package com.rainmaker07.readinglog.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.filled.MoreHoriz
import androidx.compose.material3.Button
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.IconArt
import com.rainmaker07.readinglog.art.Medal
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.model.Badge
import com.rainmaker07.readinglog.model.Challenge
import com.rainmaker07.readinglog.model.Genre
import com.rainmaker07.readinglog.model.bookInfos
import com.rainmaker07.readinglog.model.of

private val Challenge.ends: String get() = "Ends ${to.text("EEEEdMMMM")}"

@Composable
private fun ChallengeRow(challenge: Challenge, progress: Challenge.Progress, onGiveUp: () -> Unit) {
    var isOpen by remember { mutableStateOf(false) }
    var isAsking by remember { mutableStateOf(false) }
    if (isAsking) Confirm("Give up ${challenge.name}?", "Your reading stays. The challenge is taken off the list.", "Give up", { isAsking = false }, onGiveUp)
    Box(Modifier.fillMaxWidth().background(challenge.color.color.copy(alpha = 0.16f), RoundedCornerShape(24.dp))) {
        Row(Modifier.padding(14.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
            IconArt(challenge.picture, Modifier.size(84.dp), progress.fraction, challenge.color.color)
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(challenge.name, Modifier.padding(end = 40.dp), style = MaterialTheme.typography.titleMedium)
                Text(challenge.summary, style = MaterialTheme.typography.bodySmall)
                Text(challenge.count(progress), style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.ExtraBold)
                ProgressLine(progress.fraction, challenge.color.color)
            }
        }
        Box(Modifier.align(Alignment.TopEnd)) {
            IconButton({ isOpen = true }) { Icon(Icons.Filled.MoreHoriz, "About ${challenge.name}") }
            DropdownMenu(isOpen, { isOpen = false }) {
                DropdownMenuItem({ Text(challenge.ends) }, {}, enabled = false)
                DropdownMenuItem({ Text("Give up") }, { isOpen = false; isAsking = true })
            }
        }
    }
}

@Composable
fun ChallengesScreen(model: AppModel) {
    val infos = model.log.bookInfos(model.zone)
    val open = model.log.settings.challenges.map { it to it.progress(model.stats, infos) }.filter { it.first.isOpen(it.second, model.today) }
    val ready = Challenge.presets(model.today).filter { preset -> open.none { it.first.name == preset.name } }
    Sheet("Challenges", model::back) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp), horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            for ((challenge, progress) in open) ChallengeRow(challenge, progress) {
                model.updateSettings { s -> s.copy(challenges = s.challenges.filter { it.id != challenge.id }) }
            }
            if (ready.isNotEmpty()) Box(Modifier.fillMaxWidth()) { SectionTitle("Start one") }
            for (preset in ready) Card(Modifier.testTag("preset-${preset.name}"), onClick = {
                model.updateSettings { it.copy(challenges = it.challenges + preset) }
            }) {
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                    IconArt(preset.picture, Modifier.size(52.dp), 0.0, preset.color.color)
                    Column(Modifier.weight(1f)) {
                        Text(preset.name, style = MaterialTheme.typography.titleMedium)
                        Text("${preset.summary}. ${preset.ends}.", color = quiet, style = MaterialTheme.typography.bodySmall)
                    }
                    Icon(Icons.Filled.AddCircle, null, tint = MaterialTheme.colorScheme.primary)
                }
            }
            Button({ model.open(Screen.NewChallenge) }) { Text("Make your own") }
            OutlinedButton({ model.open(Screen.Badges) }) { Text("Badge shelf") }
        }
    }
}

private val KINDS = listOf(Challenge.Kind.PAGES, Challenge.Kind.MINUTES, Challenge.Kind.BOOKS, Challenge.Kind.GENRE)

@Composable
fun NewChallengeScreen(model: AppModel) {
    var kind by remember { mutableStateOf(Challenge.Kind.PAGES) }
    var genre by remember { mutableStateOf(Genre.MYSTERY) }
    val amounts = remember {
        mutableStateMapOf(Challenge.Kind.PAGES to 250, Challenge.Kind.MINUTES to 300, Challenge.Kind.BOOKS to 3, Challenge.Kind.GENRE to 2)
    }
    var until by remember { mutableStateOf(model.today.plusDays(14)) }
    val amount = amounts[kind] ?: 1
    val step = when (kind) { Challenge.Kind.PAGES -> 25; Challenge.Kind.MINUTES -> 30; else -> 1 }
    val label = when (kind) {
        Challenge.Kind.PAGES -> amount.of("page")
        Challenge.Kind.MINUTES -> amount.of("minute")
        Challenge.Kind.BOOKS -> amount.of("book")
        else -> amount.of("${genre.title.lowercase()} book")
    }
    Sheet("New challenge", model::back) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp), horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Choice(KINDS, kind, { it.name.lowercase().replaceFirstChar(Char::uppercase) }) { kind = it }
            if (kind == Challenge.Kind.GENRE) Card {
                for (row in Genre.entries.chunked(3)) Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
                    for (option in row) {
                        val shape = RoundedCornerShape(16.dp)
                        val colors = MaterialTheme.colorScheme
                        Column(
                            Modifier.weight(1f).clip(shape).selectable(genre == option, role = Role.RadioButton) { genre = option }
                                .background(if (genre == option) colors.primary.copy(alpha = 0.15f) else colors.surfaceContainer)
                                .border(2.5.dp, if (genre == option) colors.primary else colors.surfaceContainer, shape)
                                .padding(vertical = 8.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            IconArt(option.picture, Modifier.size(54.dp))
                            Text(option.title, style = MaterialTheme.typography.labelLarge)
                        }
                    }
                }
            }
            Card {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    StepperRow(label, amount, step..2000 * step, step) { amounts[kind] = it }
                    DayRow("Finish by", until, model.today, isPast = false) { until = it }
                }
            }
            Button({
                val name = if (kind == Challenge.Kind.GENRE) "${genre.title} month" else label
                val challenge = Challenge(name, kind, amount, genre.takeIf { kind == Challenge.Kind.GENRE }, model.today, until)
                model.updateSettings { it.copy(challenges = it.challenges + challenge) }
                model.back()
            }) { Text("Start challenge") }
            if (kind == Challenge.Kind.GENRE) {
                Text("Books count by their genre. It is suggested when you add a book, and you can change it.", color = quiet, textAlign = TextAlign.Center, style = MaterialTheme.typography.bodySmall)
            }
        }
    }
}

@Composable
fun BadgeScreen(model: AppModel) {
    val infos = model.log.bookInfos(model.zone)
    val badges = Badge.all(model.stats, infos)
    val won = model.log.settings.challenges.map { it to it.progress(model.stats, infos) }.filter { it.second.completed != null }
        .sortedByDescending { it.second.completed }
    Sheet("Badges", model::back) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp), horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Grid(badges) { badge, modifier ->
                Tile(modifier, badge.kind.title, if (badge.isEarned) "Earned" else "${badge.done} of ${badge.total}") {
                    Medal(badge.picture, badge.kind.color.color, badge.isEarned, Modifier.size(84.dp))
                }
            }
            if (won.isNotEmpty()) {
                Box(Modifier.fillMaxWidth()) { SectionTitle("Challenges you finished") }
                Grid(won) { (challenge, progress), modifier ->
                    Tile(modifier, challenge.name, progress.completed?.text("dMMM").orEmpty()) {
                        Medal(challenge.picture, challenge.color.color, true, Modifier.size(84.dp))
                    }
                }
            }
            Text("Genre explorer: finish books from five different genres.", color = quiet, textAlign = TextAlign.Center, style = MaterialTheme.typography.bodySmall)
        }
    }
}

/** Three to a row, on a card. */
@Composable
private fun <T> Grid(items: List<T>, tile: @Composable (T, Modifier) -> Unit) = Card {
    Column(verticalArrangement = Arrangement.spacedBy(18.dp)) {
        for (row in items.chunked(3)) Row(Modifier.fillMaxWidth()) {
            for (item in row) tile(item, Modifier.weight(1f))
            repeat(3 - row.size) { Box(Modifier.weight(1f)) }
        }
    }
}

@Composable
private fun Tile(modifier: Modifier, name: String, detail: String, medal: @Composable () -> Unit) {
    Column(modifier.semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally) {
        medal()
        Text(name, textAlign = TextAlign.Center, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold)
        Text(detail, color = quiet, style = MaterialTheme.typography.labelSmall)
    }
}
