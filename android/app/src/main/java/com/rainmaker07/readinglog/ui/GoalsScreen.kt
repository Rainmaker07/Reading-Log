package com.rainmaker07.readinglog.ui

import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.Dialog
import androidx.compose.runtime.remember
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.getValue
import androidx.compose.material.icons.filled.QuestionMark
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.art.Detail
import com.rainmaker07.readinglog.art.IconArt
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Kind
import com.rainmaker07.readinglog.art.Outline
import com.rainmaker07.readinglog.art.PictureView
import com.rainmaker07.readinglog.art.Sun
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookDraft
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.GoalUnit
import com.rainmaker07.readinglog.model.Stats
import com.rainmaker07.readinglog.model.bookInfos
import com.rainmaker07.readinglog.model.finishedIn
import com.rainmaker07.readinglog.model.of
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.format.TextStyle
import java.time.temporal.WeekFields
import java.util.Locale

@Composable
fun GoalsScreen(model: AppModel) {
    var isShowingTour by remember { mutableStateOf(false) }
    if (isShowingTour) Dialog({ isShowingTour = false }, DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        Tour(model, isReplay = true) { isShowingTour = false }
    }
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).statusBarsPadding().padding(horizontal = 16.dp).padding(bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        TabTitle("Goals") {
            IconButton({ isShowingTour = true }) { Icon(Icons.Filled.QuestionMark, "How it works") }
            IconButton({
                model.keepEarned()
                model.open(Screen.EditGoals)
            }) { Icon(Icons.Filled.Tune, "Edit goals") }
        }
        YearCard(model.log.books.finishedIn(model.today.year, model.zone), model.log.settings.yearGoal, model.today)
        for (book in model.log.books) if (book.status == BookStatus.READING && book.targetDate != null) {
            TargetCard(book, book.targetDate, model.today) { model.open(Screen.EditBook(BookDraft.of(book), book.id)) }
        }
        DailyCard(model)
        ChallengesCard(model)
    }
}

@Composable
private fun YearCard(finished: List<Book>, goal: Int, today: LocalDate) {
    val pace = Stats.pace(finished.size, goal, today)
    val state = when {
        finished.size >= goal -> "Goal met"
        pace > 0 -> "$pace ahead"
        pace == 0 -> "On pace"
        else -> "${-pace} behind"
    }
    Surface(Modifier.fillMaxWidth(), RoundedCornerShape(30.dp), Sun, Ink) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(Modifier.padding(start = 20.dp, top = 18.dp, end = 20.dp)) {
                Column(Modifier.weight(1f)) {
                    Text("Books in ${today.year}", style = MaterialTheme.typography.titleMedium)
                    BigText("${finished.size} of $goal", 42)
                }
                Text(
                    state, Modifier.background(Color.White.copy(alpha = 0.55f), CircleShape).padding(horizontal = 13.dp, vertical = 8.dp),
                    style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold,
                )
            }
            ShelfView(finished.map { it.color }, goal)
        }
    }
}

@Composable
private fun TargetCard(book: Book, target: LocalDate, today: LocalDate, onClick: () -> Unit) {
    val need = Stats.perDay(if (book.isAudio) book.minutesLeft else book.pagesLeft, target, today)
    val daily = if (book.isAudio) need.of("minute") + " of listening a day" else need.of("page") + " a day"
    Card(onClick = onClick) {
        Text("Finish ${book.title} by ${target.text("dMMMM")}", style = MaterialTheme.typography.titleMedium)
        Text(if (target < today) "The date has passed. Tap to pick a new one." else "$daily gets you there", color = quiet)
        Trail(book.progress.toFloat(), book.color.color, Modifier.padding(top = 10.dp).semantics { contentDescription = book.placeText })
    }
}

/** A winding path to the last page. */
@Composable
private fun Trail(progress: Float, color: Color, modifier: Modifier) {
    val empty = MaterialTheme.colorScheme.surfaceVariant
    Box(modifier.fillMaxWidth().height(58.dp)) {
        Canvas(Modifier.fillMaxSize().padding(end = 14.dp)) {
            val path = TRAIL.map { x, y -> x * size.width / 304 to y * size.height / 60 }.path
            val measure = PathMeasure().apply { setPath(path, false) }
            val end = measure.length * progress.coerceIn(0f, 1f)
            val walked = Path().also { measure.getSegment(0f, end, it, true) }
            val line = Stroke(9.dp.toPx(), cap = StrokeCap.Round)
            drawPath(path, empty, style = line)
            drawPath(walked, color, style = line)
            val place: Offset = measure.getPosition(end)
            drawCircle(color, 12.5.dp.toPx(), place)
            drawCircle(Color.White, 7.5.dp.toPx(), place)
        }
        Icon(Icons.Filled.Flag, null, Modifier.align(Alignment.TopEnd).size(24.dp))
    }
}

private val TRAIL = Outline.parse("M10 48C60 48 60 14 112 16S180 52 226 44S270 14 300 14")

@Composable
private fun DailyCard(model: AppModel) {
    val settings = model.log.settings
    Card {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) {
                Text("Every day", style = MaterialTheme.typography.titleMedium)
                BigText("${settings.dailyGoal} ${settings.unit.title.lowercase()}", 28)
                Text("${model.stats.streak(model.today).of("day")} in a row, best ${model.stats.longestStreak(model.today)}", color = quiet)
            }
            PictureView(
                settings.picture, model.stats.layers(model.today),
                Modifier.size(90.dp, 96.dp).clip(RoundedCornerShape(if (settings.picture.kind == Kind.SCENE) 14.dp else 0.dp)),
                detail = Detail.GLASSES, base = MaterialTheme.colorScheme.surfaceVariant,
            )
        }
    }
}

@Composable
private fun ChallengesCard(model: AppModel) {
    val infos = model.log.bookInfos(model.zone)
    val open = model.log.settings.challenges.map { it to it.progress(model.stats, infos) }.filter { it.first.isOpen(it.second, model.today) }
    Card(onClick = { model.open(Screen.Challenges) }) {
        Text("Challenges and badges", style = MaterialTheme.typography.titleMedium)
        if (open.isEmpty()) Text("Start a short goal and watch its picture fill.", color = quiet)
        for ((challenge, progress) in open.take(3)) {
            Row(Modifier.padding(top = 10.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                IconArt(challenge.picture, Modifier.size(44.dp), progress.fraction, challenge.color.color)
                Column {
                    Text(challenge.name, style = MaterialTheme.typography.titleSmall)
                    Text(challenge.count(progress), color = quiet, style = MaterialTheme.typography.bodySmall)
                }
            }
        }
    }
}

@Composable
fun GoalEditor(model: AppModel) {
    val settings = model.log.settings
    Sheet("Edit goals", model::back, actionIcon = Icons.Filled.Check, actionLabel = "Done", onAction = model::back) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            SectionTitle("Every day")
            Card {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Choice(GoalUnit.entries, settings.unit, { it.title }) { unit -> model.updateSettings { it.copy(unit = unit) } }
                    if (settings.unit == GoalUnit.PAGES) {
                        StepperRow("${settings.pagesGoal} pages", settings.pagesGoal, 5..500, 5) { goal -> model.updateSettings { it.copy(pagesGoal = goal) } }
                        ToggleRow("Count listening (2 min = 1 page)", settings.countListening) { on -> model.updateSettings { it.copy(countListening = on) } }
                    } else {
                        StepperRow("${settings.minutesGoal} minutes", settings.minutesGoal, 5..600, 5) { goal -> model.updateSettings { it.copy(minutesGoal = goal) } }
                    }
                }
            }
            Card { Column { ReminderSwitch(model) } }
            Small("Only on days you haven't read yet, and never on a rest day.", quiet)
            SectionTitle("This year")
            Card {
                StepperRow(settings.yearGoal.of("book"), settings.yearGoal, 1..200, 1) { goal -> model.updateSettings { it.copy(yearGoal = goal) } }
            }
            SectionTitle("Rest days")
            Card {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween) {
                        for (day in weekdays()) WeekdayButton(day, day in settings.restWeekdays) { on ->
                            model.updateSettings { it.copy(restWeekdays = if (on) it.restWeekdays + day else it.restWeekdays - day) }
                        }
                    }
                    ToggleRow("Rest today", model.today in settings.restDays) { on ->
                        model.updateSettings { it.copy(restDays = if (on) it.restDays + model.today else it.restDays - model.today) }
                    }
                }
            }
            Text("Skipping a rest day never breaks your streak.", Modifier.padding(horizontal = 4.dp), color = quiet, style = MaterialTheme.typography.bodySmall)
        }
    }
}

/** The days of the week, starting where the phone's calendar does. */
fun weekdays(): List<DayOfWeek> = WeekFields.of(Locale.getDefault()).firstDayOfWeek.let { first -> List(7) { first.plus(it.toLong()) } }

@Composable
private fun WeekdayButton(day: DayOfWeek, isOn: Boolean, onChange: (Boolean) -> Unit) {
    val colors = MaterialTheme.colorScheme
    val name = day.getDisplayName(TextStyle.FULL_STANDALONE, Locale.getDefault())
    Box(
        Modifier.size(40.dp).clip(CircleShape).background(if (isOn) colors.primary else colors.surfaceVariant)
            .toggleable(isOn, role = Role.Checkbox, onValueChange = onChange).semantics { contentDescription = name },
        Alignment.Center,
    ) {
        Text(day.getDisplayName(TextStyle.NARROW, Locale.getDefault()), color = if (isOn) colors.onPrimary else colors.onSurface, fontWeight = FontWeight.Bold)
    }
}
