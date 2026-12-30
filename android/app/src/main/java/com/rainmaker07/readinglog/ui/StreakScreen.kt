package com.rainmaker07.readinglog.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Bedtime
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Shield
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Sun
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.Stats
import com.rainmaker07.readinglog.model.Streak
import com.rainmaker07.readinglog.model.of
import java.time.format.TextStyle
import java.util.Locale

/** The streak, the last week of it, and the savers that protect it. */
@Composable
fun StreakScreen(model: AppModel) {
    val run = model.stats.streakRun(model.today)
    Sheet("Your streak", model::back) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Surface(Modifier.fillMaxWidth(), RoundedCornerShape(28.dp), Sun, Ink) {
                Column(Modifier.padding(18.dp), Arrangement.spacedBy(14.dp)) {
                    Column {
                        Text("Streak", style = MaterialTheme.typography.titleMedium)
                        BigText(run.current.of("day"), 44)
                        Text("Best ${run.longest.of("day")}")
                    }
                    Week(model, run)
                }
            }
            Card {
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(50.dp).background(CoverColor.BLUE.color, RoundedCornerShape(14.dp)), Alignment.Center) {
                        Icon(Icons.Filled.Shield, null, tint = Color.White)
                    }
                    Column {
                        Text(if (run.savers == 0) "No streak saver yet" else "${run.savers.of("streak saver")} ready", style = MaterialTheme.typography.titleMedium)
                        Text("A saver is used by itself on a day you miss.", color = quiet, style = MaterialTheme.typography.bodyMedium)
                    }
                }
            }
            Card {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("Earn the next one", style = MaterialTheme.typography.titleMedium)
                    Text("Beat your daily goal on ${Stats.DAYS_TO_SAVER} days to earn a saver. You can hold ${Stats.MAX_SAVERS}.", color = quiet, style = MaterialTheme.typography.bodyMedium)
                    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(6.dp)) {
                        for (i in 0 until Stats.DAYS_TO_SAVER) {
                            Box(Modifier.weight(1f).height(10.dp).background(if (i < run.progress) CoverColor.BLUE.color else MaterialTheme.colorScheme.surfaceVariant, CircleShape))
                        }
                    }
                    Text("${run.progress} of ${Stats.DAYS_TO_SAVER} days", style = MaterialTheme.typography.labelLarge)
                }
            }
        }
    }
}

@Composable
private fun Week(model: AppModel, run: Streak) {
    Row(Modifier.fillMaxWidth()) {
        for (back in 6 downTo 0) {
            val day = model.today.minusDays(back.toLong())
            val saved = day in run.saved
            val read = day in model.stats.readDays
            val rest = model.stats.isRestDay(day)
            val state = if (saved) "saved" else if (read) "read" else if (rest) "rest day" else "not read"
            Column(
                Modifier.weight(1f).clearAndSetSemantics { contentDescription = "${day.text("EEEE")}, $state" },
                Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally,
            ) {
                Text(day.dayOfWeek.getDisplayName(TextStyle.NARROW, Locale.getDefault()), fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelMedium)
                Box(
                    Modifier.size(36.dp).background(if (saved) CoverColor.BLUE.color else if (read) CoverColor.TOMATO.color else Color.White.copy(alpha = 0.7f), CircleShape),
                    Alignment.Center,
                ) {
                    val icon = if (saved) Icons.Filled.Shield else if (read) Icons.Filled.Check else if (rest) Icons.Filled.Bedtime else null
                    if (icon != null) Icon(icon, null, Modifier.size(18.dp), tint = if (saved) Color.White else Ink)
                }
            }
        }
    }
}
