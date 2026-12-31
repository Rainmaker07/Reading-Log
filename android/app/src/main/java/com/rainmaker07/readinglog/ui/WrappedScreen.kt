package com.rainmaker07.readinglog.ui

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Share
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.art.PictureView
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.art.onColor
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.FillLayer
import com.rainmaker07.readinglog.model.Recap
import com.rainmaker07.readinglog.model.finishedBetween
import com.rainmaker07.readinglog.model.hoursMinutes
import com.rainmaker07.readinglog.model.of
import java.io.File
import kotlinx.coroutines.launch

private enum class WrappedCard(val color: CoverColor) {
    INTRO(CoverColor.PLUM), AMOUNT(CoverColor.AMBER), BEST_DAY(CoverColor.BLUE), TOP_BOOK(CoverColor.TEAL), READ(CoverColor.GREEN),
    BOOKS(CoverColor.PINK), HABIT(CoverColor.INK), SUMMARY(CoverColor.TOMATO),
}

/** A month or a year as a few cards to swipe through, ending with one to share. */
@Composable
fun WrappedScreen(model: AppModel, screen: Screen.Wrapped) {
    val recap = remember(model.stats, screen, model.today) { Recap.of(model.stats, model.zone, screen.from, screen.until, model.today) }
    val finished = model.log.books.finishedBetween(screen.from, screen.until, model.zone)
    // The books read, the one read most first.
    val read = recap.books.mapNotNull { time -> model.log.book(time.id)?.let { it to time } }
    val topBook = read.firstOrNull()?.first
    val cards = buildList {
        add(WrappedCard.INTRO)
        if (!recap.isEmpty) add(WrappedCard.AMOUNT)
        if (recap.daysRead > 1 && recap.bestDay != null) add(WrappedCard.BEST_DAY)
        if (topBook != null) add(WrappedCard.TOP_BOOK)
        if (read.size > 1) add(WrappedCard.READ)
        if (finished.isNotEmpty()) add(WrappedCard.BOOKS)
        if (recap.daysRead > 1) add(WrappedCard.HABIT)
        add(WrappedCard.SUMMARY)
    }
    val pager = rememberPagerState { cards.size }
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    val picture = model.log.settings.picture
    val card = cards[pager.currentPage.coerceIn(cards.indices)]
    val text = card.color.onColor
    val drawing = rememberGraphicsLayer()

    Surface(Modifier.fillMaxSize(), color = card.color.color, contentColor = text) {
        Column(Modifier.fillMaxSize().systemBarsPadding()) {
            Row(Modifier.padding(horizontal = 20.dp, vertical = 8.dp), Arrangement.spacedBy(5.dp)) {
                for (i in cards.indices) {
                    Box(Modifier.weight(1f).height(4.dp).clip(CircleShape).background(text.copy(alpha = if (i <= pager.currentPage) 1f else 0.3f)))
                }
            }
            Row(Modifier.padding(start = 20.dp, end = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(screen.title, Modifier.weight(1f), fontWeight = FontWeight.Bold, fontSize = 17.sp)
                IconButton(model::back) { Icon(Icons.Filled.Close, "Close") }
            }
            HorizontalPager(pager, Modifier.weight(1f)) { page ->
                val shown = cards[page]
                Column(
                    Modifier.fillMaxSize()
                        .clickable(remember { MutableInteractionSource() }, indication = null, onClickLabel = "Next card") {
                            scope.launch { pager.animateScrollToPage((page + 1).coerceAtMost(cards.lastIndex)) }
                        }
                        .verticalScroll(rememberScrollState()).padding(horizontal = 28.dp, vertical = 20.dp),
                    Arrangement.spacedBy(16.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
                ) {
                    when (shown) {
                        WrappedCard.INTRO -> {
                            WrappedFigure(picture, finished, 240.dp)
                            Headline("${screen.title}, wrapped", 38)
                            Sentence(if (recap.isEmpty) "The books you finished" else "You read on ${recap.daysRead} of ${recap.daysInTime.of("day")}.")
                        }
                        WrappedCard.AMOUNT -> {
                            val seconds = recap.readingSeconds + recap.listeningSeconds
                            if (recap.pages > 0) {
                                Statement("You turned", "${recap.pages}", if (recap.pages == 1) "page" else "pages")
                                if (seconds >= 60) Sentence("In ${seconds.hoursMinutes}.")
                            } else {
                                Statement("You spent", seconds.hoursMinutes, "with your books")
                            }
                        }
                        WrappedCard.BEST_DAY -> recap.bestDay?.let { best ->
                            val amounts = listOfNotNull(
                                if (best.pages > 0) best.pages.of("page") else null,
                                if (best.seconds >= 60) best.seconds.hoursMinutes else null,
                            )
                            Statement("Your best day was", best.date.text("dMMMM"), amounts.joinToString(" in "))
                            Sentence("A ${best.date.text("EEEE")} well spent.")
                        }
                        WrappedCard.TOP_BOOK -> topBook?.let { book ->
                            Headline("The book you read the most", 22)
                            CoverView(book, model.covers, 170.dp)
                            Headline(book.title, 26)
                            Sentence(book.author)
                            if (book.rating > 0) Surface(shape = CircleShape, color = Color.White, contentColor = Ink) {
                                Stars(book.rating, 26.dp, Modifier.padding(horizontal = 14.dp, vertical = 8.dp))
                            }
                        }
                        WrappedCard.READ -> {
                            Headline("What you read", 34)
                            ReadList(model, read, 5, 52.dp)
                        }
                        WrappedCard.BOOKS -> {
                            Headline("You finished ${finished.size.of("book")}", 34)
                            FinishedCovers(model, finished.takeLast(16), if (finished.size <= 4) 110.dp else if (finished.size <= 9) 82.dp else 62.dp)
                            if (finished.size > 16) Sentence("and ${finished.size - 16} more")
                        }
                        WrappedCard.HABIT -> {
                            Statement("Your longest streak", recap.longestStreak.of("day"), "in a row")
                            recap.favouriteTime?.let { Statement("You read most", it.words, "") }
                        }
                        WrappedCard.SUMMARY -> {
                            Box(
                                Modifier.clip(RoundedCornerShape(30.dp)).drawWithContent {
                                    drawing.record { this@drawWithContent.drawContent() }
                                    drawLayer(drawing)
                                },
                            ) { SummaryCard(model, screen.title, recap, finished, read) }
                            Button({
                                scope.launch { share(context, drawing.toImageBitmap().asAndroidBitmap(), screen.title) }
                            }) {
                                Icon(Icons.Filled.Share, null)
                                Text("  Share", fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun share(context: Context, image: Bitmap, title: String) {
    val folder = File(context.cacheDir, "shared").apply { mkdirs() }
    val file = File(folder, "wrapped.png")
    file.outputStream().use { image.compress(Bitmap.CompressFormat.PNG, 100, it) }
    val address = FileProvider.getUriForFile(context, "${context.packageName}.files", file)
    val send = Intent(Intent.ACTION_SEND).setType("image/png").putExtra(Intent.EXTRA_STREAM, address)
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    send.clipData = android.content.ClipData.newRawUri(title, address)
    context.startActivity(Intent.createChooser(send, "$title in books").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
}

@Composable
private fun Headline(text: String, size: Int) =
    Text(text, fontSize = size.sp, lineHeight = (size + 6).sp, fontWeight = FontWeight.ExtraBold, textAlign = TextAlign.Center)

@Composable
private fun Sentence(text: String) = Text(text, fontSize = 18.sp, fontWeight = FontWeight.Medium, textAlign = TextAlign.Center)

@Composable
private fun Statement(before: String, number: String, after: String) {
    Sentence(before)
    // Shorter words can be larger.
    Headline(number, if (number.length <= 6) 68 else 42)
    if (after.isNotEmpty()) Sentence(after)
}

@Composable
private fun WrappedFigure(picture: Picture, finished: List<Book>, width: Dp) {
    val colors = finished.takeLast(3).map { it.color } + listOf(CoverColor.AMBER, CoverColor.TEAL, CoverColor.TOMATO)
    PictureView(
        picture, List(3) { FillLayer("$it", colors[it], (it + 1) / 3.0) },
        Modifier.width(width).aspectRatio(picture.box.width.toFloat() / picture.box.height),
    )
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun FinishedCovers(model: AppModel, books: List<Book>, width: Dp) {
    FlowRow(horizontalArrangement = Arrangement.spacedBy(10.dp, Alignment.CenterHorizontally), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        for (book in books) CoverView(book, model.covers, width)
    }
}

@Composable
private fun ReadList(model: AppModel, read: List<Pair<Book, Recap.BookTime>>, limit: Int, width: Dp) {
    Column(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp)) {
        for ((book, time) in read.take(limit)) {
            Row(Modifier.semantics(mergeDescendants = true) {}, Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
                // Square and tall covers take the same room.
                Box(Modifier.size(width, width * 1.5f), Alignment.Center) { CoverView(book, model.covers, width) }
                Column(Modifier.weight(1f)) {
                    Text(book.title, fontSize = 17.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    val amounts = listOfNotNull(
                        if (time.pages > 0) time.pages.of("page") else null,
                        if (time.seconds >= 60) time.seconds.hoursMinutes else null,
                    )
                    Text(amounts.joinToString(" · "), fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                }
            }
        }
        if (read.size > limit) Text("and ${read.size - limit} more", fontSize = 14.sp, fontWeight = FontWeight.Bold)
    }
}

/** Also drawn into the picture that is shared. */
@Composable
private fun SummaryCard(model: AppModel, title: String, recap: Recap, finished: List<Book>, read: List<Pair<Book, Recap.BookTime>>) {
    val seconds = recap.readingSeconds + recap.listeningSeconds
    Surface(Modifier.fillMaxWidth(), color = SunGround, contentColor = Ink) {
        Column(Modifier.padding(22.dp), Arrangement.spacedBy(16.dp)) {
            Row(verticalAlignment = Alignment.Bottom) {
                Column(Modifier.weight(1f)) {
                    // Month and year on a line each.
                    Text(title.replace(" ", "\n"), fontSize = 30.sp, lineHeight = 34.sp, fontWeight = FontWeight.ExtraBold)
                    Text("in books", fontSize = 20.sp, fontWeight = FontWeight.Bold)
                }
                WrappedFigure(model.log.settings.picture, finished, 92.dp)
            }
            Row {
                Amount("${finished.size}", if (finished.size == 1) "book" else "books", Modifier.weight(1f))
                if (recap.pages > 0) Amount("${recap.pages}", "pages", Modifier.weight(1f))
                val spent = if (recap.readingSeconds == 0) "listening" else if (recap.listeningSeconds == 0) "reading" else "with books"
                if (seconds >= 60) Amount(seconds.hoursMinutes, spent, Modifier.weight(1f))
            }
            Row {
                Amount("${recap.daysRead}", if (recap.daysRead == 1) "day read" else "days read", Modifier.weight(1f))
                Amount("${recap.longestStreak}", "in a row", Modifier.weight(1f))
                if (recap.fullDays > 0) Amount("${recap.fullDays}", if (recap.fullDays == 1) "goal met" else "goals met", Modifier.weight(1f))
            }
            ReadList(model, read, 4, 40.dp)
            Text("Reading Log", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF1D1D1F))
        }
    }
}

@Composable
private fun Amount(value: String, label: String, modifier: Modifier) {
    Column(modifier) {
        Text(value, fontSize = 24.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1)
        Text(label, fontSize = 13.sp, fontWeight = FontWeight.Medium)
    }
}
