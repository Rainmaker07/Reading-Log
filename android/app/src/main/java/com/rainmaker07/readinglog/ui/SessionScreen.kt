package com.rainmaker07.readinglog.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.ExpandMore
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.TextButton
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.font.FontWeight
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Kind
import com.rainmaker07.readinglog.art.PictureView
import com.rainmaker07.readinglog.art.Sun
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.EntryInfo
import com.rainmaker07.readinglog.model.Session
import com.rainmaker07.readinglog.model.clock
import com.rainmaker07.readinglog.model.hoursMinutes
import com.rainmaker07.readinglog.model.of
import com.rainmaker07.readinglog.model.short
import kotlinx.coroutines.delay
import kotlin.math.min

@Composable
fun SessionScreen(model: AppModel) {
    val session = model.session
    val book = model.log.book(session?.bookId)
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    var isAsking by remember { mutableStateOf(false) }
    // Working out the usual speed reads the whole log, so not every second.
    val speed = remember(model.stats) { model.stats.pagesPerHour() }

    LaunchedEffect(session?.isRunning) {
        now = System.currentTimeMillis()
        while (session?.isRunning == true) {
            delay(1000 - now % 1000)
            now = System.currentTimeMillis()
        }
    }
    val elapsed = session?.elapsed(now) ?: 0
    fun finish() {
        if (session == null || book == null) {
            model.discardSession()
            model.back()
        } else {
            val time = session.elapsed(System.currentTimeMillis())
            model.pauseSession()
            model.open(Screen.LogPlace(book.id, time))
        }
    }

    Surface(Modifier.fillMaxSize(), color = rgb(0x0B3B3E), contentColor = Color.White) {
        Column(
            Modifier.statusBarsPadding().navigationBarsPadding().padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp), horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                IconButton(model::back) { Icon(Icons.Filled.ExpandMore, "Back to Today") }
                Text(
                    session?.title.orEmpty(), Modifier.weight(1f), textAlign = TextAlign.Center,
                    style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
                IconButton({ isAsking = true }) { Icon(Icons.Filled.Delete, "Discard session") }
            }
            val running = if (book == null) null else EntryInfo(
                model.today, now, if (book.isAudio) 0 else (elapsed / 3600.0 * (speed ?: 40.0)).toInt(), elapsed, book.id, book.color, book.isAudio,
            )
            val picture = model.log.settings.picture
            Box(Modifier.weight(1f).fillMaxWidth(), Alignment.Center) {
                Box(Modifier.widthIn(max = 380.dp).aspectRatio(1f, matchHeightConstraintsFirst = false).background(rgb(0x1F7472), CircleShape), Alignment.Center) {
                    PictureView(
                        picture, model.stats.layers(model.today, running),
                        Modifier.fillMaxSize(0.76f).clip(RoundedCornerShape(if (picture.kind == Kind.SCENE) 40.dp else 0.dp)),
                        book = if (picture.kind == Kind.CREATURE) book?.color else null,
                        isWavy = model.isWavy && session?.isRunning == true && model.screens.lastOrNull() == Screen.Reading, isAnimated = true,
                    )
                }
            }
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(elapsed.clock, maxLines = 1, style = TextStyle(fontSize = 68.sp, fontWeight = FontWeight.Bold, fontFeatureSettings = "tnum"))
                Text(hint(session, book, elapsed, speed), color = Color.White.copy(alpha = 0.85f), textAlign = TextAlign.Center)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                val isRunning = session?.isRunning == true
                Button(
                    model::toggleSession, Modifier.weight(1f).height(60.dp),
                    colors = ButtonDefaults.buttonColors(Color.Black.copy(alpha = 0.3f), Color.White),
                ) {
                    Icon(if (isRunning) Icons.Filled.Pause else Icons.Filled.PlayArrow, null, Modifier.size(20.dp))
                    Text(if (isRunning) " Pause" else " Resume", style = MaterialTheme.typography.titleMedium)
                }
                Button(
                    ::finish,
                    Modifier.weight(1f).height(60.dp), colors = ButtonDefaults.buttonColors(Sun, Ink),
                ) {
                    Icon(Icons.Filled.Check, null, Modifier.size(20.dp))
                    Text(" Finish", style = MaterialTheme.typography.titleMedium)
                }
            }
        }
    }
    // A timer that has run for hours was probably forgotten.
    if (session?.isForgotten(now) == true && model.screens.lastOrNull() == Screen.Reading) AlertDialog(
        onDismissRequest = model::confirmSession,
        title = { Text("Still reading?") },
        text = { Text("The timer has been running for ${elapsed.hoursMinutes}. You can correct the time when you log it.") },
        confirmButton = { TextButton(model::confirmSession) { Text("Yes, keep going") } },
        dismissButton = { TextButton(::finish) { Text("No, I stopped") } },
    )
    if (isAsking) Confirm("Discard this session?", "The time won't be added to your log.", "Discard", { isAsking = false }) {
        model.discardSession()
        model.back()
    }
}

private fun hint(session: Session?, book: Book?, elapsed: Int, speed: Double?): String = when {
    session?.isRunning != true -> "Paused"
    book?.isAudio == true -> {
        val place = min(book.audioLength, book.audioPosition + (elapsed * book.speed).toInt())
        "About ${place.hoursMinutes} of ${book.audioLength.hoursMinutes} at ${book.speed.short}×"
    }
    speed == null || elapsed < 60 -> "Enjoy your book"
    else -> "About ${(elapsed / 3600.0 * speed).toInt().of("page")} at your usual speed"
}
