package com.rainmaker07.readinglog.ui

import android.graphics.Bitmap
import android.text.format.DateFormat
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.rainmaker07.readinglog.art.Ink
import com.rainmaker07.readinglog.art.Wood
import com.rainmaker07.readinglog.art.color
import com.rainmaker07.readinglog.art.onColor
import com.rainmaker07.readinglog.art.rgb
import com.rainmaker07.readinglog.data.Covers
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.CoverColor
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.material.icons.automirrored.filled.StarHalf
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.StarOutline
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import com.rainmaker07.readinglog.model.short
import kotlin.math.ceil
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.OutlinedTextField
import androidx.compose.ui.text.input.KeyboardType
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.Locale

/** Cards sit on `surfaceContainer`, empty pictures use `surfaceVariant`. */
@Composable
fun ReadingLogTheme(content: @Composable () -> Unit) {
    val colors = if (isSystemInDarkTheme()) {
        darkColorScheme(
            primary = rgb(0xFF8A73), onPrimary = rgb(0x4A1004), primaryContainer = rgb(0x6E2214), onPrimaryContainer = rgb(0xFFDAD2),
            secondaryContainer = rgb(0x4B3A36), onSecondaryContainer = rgb(0xFFDAD2),
            background = Color.Black, surface = Color.Black, surfaceContainer = rgb(0x1C1C1E), surfaceContainerHigh = rgb(0x2C2C2E),
            surfaceVariant = rgb(0x2C2C2E), onSurfaceVariant = rgb(0xB4B4BA),
        )
    } else {
        lightColorScheme(
            primary = rgb(0xBE3018), onPrimary = Color.White, primaryContainer = rgb(0xFFDAD2), onPrimaryContainer = rgb(0x5C1407),
            secondaryContainer = rgb(0xFFDAD2), onSecondaryContainer = rgb(0x5C1407),
            background = rgb(0xF2F2F7), surface = rgb(0xF2F2F7), surfaceContainer = Color.White, surfaceContainerHigh = Color.White,
            surfaceVariant = rgb(0xE5E5EA), onSurfaceVariant = rgb(0x5F5F66),
        )
    }
    MaterialTheme(colors, content = content)
}

fun LocalDate.text(skeleton: String): String {
    val locale = Locale.getDefault()
    return format(DateTimeFormatter.ofPattern(DateFormat.getBestDateTimePattern(locale, skeleton), locale))
}

val quiet: Color @Composable get() = MaterialTheme.colorScheme.onSurfaceVariant

@Composable
fun BigText(text: String, size: Int, modifier: Modifier = Modifier) =
    Text(text, modifier, fontSize = size.sp, lineHeight = (size * 1.1f).sp, fontWeight = FontWeight.ExtraBold, maxLines = 1)

@Composable
fun Card(modifier: Modifier = Modifier, onClick: (() -> Unit)? = null, content: @Composable ColumnScope.() -> Unit) {
    val shape = RoundedCornerShape(26.dp)
    val color = MaterialTheme.colorScheme.surfaceContainer
    val body: @Composable () -> Unit = { Column(Modifier.padding(18.dp), content = content) }
    if (onClick == null) Surface(modifier.fillMaxWidth(), shape, color, content = body)
    else Surface(onClick, modifier.fillMaxWidth(), shape = shape, color = color, content = body)
}

/** The large title at the top of a tab. */
@Composable
fun TabTitle(text: String, action: @Composable RowScope.() -> Unit = {}) {
    Row(Modifier.fillMaxWidth().padding(start = 4.dp, top = 8.dp).height(56.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(text, Modifier.weight(1f).semantics { heading() }, fontSize = 32.sp, fontWeight = FontWeight.Bold)
        action()
    }
}

/** A screen that opens over the tabs, with a close button and one action. */
@Composable
fun Sheet(
    title: String,
    onClose: () -> Unit,
    color: Color = MaterialTheme.colorScheme.background,
    contentColor: Color = MaterialTheme.colorScheme.onBackground,
    actionIcon: ImageVector? = null,
    actionLabel: String = "",
    isActionEnabled: Boolean = true,
    onAction: () -> Unit = {},
    content: @Composable ColumnScope.() -> Unit,
) {
    Surface(Modifier.fillMaxSize(), color = color, contentColor = contentColor) {
        Column(Modifier.statusBarsPadding().navigationBarsPadding().imePadding()) {
            Row(Modifier.fillMaxWidth().height(64.dp).padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                IconButton(onClose) { Icon(Icons.Filled.Close, "Close") }
                Text(
                    title, Modifier.weight(1f).semantics { heading() }, textAlign = TextAlign.Center,
                    style = MaterialTheme.typography.titleMedium, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
                if (actionIcon == null) Spacer(Modifier.width(48.dp))
                else FilledTonalIconButton(onAction, enabled = isActionEnabled) { Icon(actionIcon, actionLabel) }
            }
            content()
        }
    }
}

@Composable
fun SectionTitle(text: String) =
    Text(text, Modifier.padding(start = 4.dp, top = 6.dp).semantics { heading() }, style = MaterialTheme.typography.titleSmall, color = quiet)

@Composable
fun <T> Choice(options: List<T>, selected: T, title: (T) -> String, modifier: Modifier = Modifier, onSelect: (T) -> Unit) {
    SingleChoiceSegmentedButtonRow(modifier.fillMaxWidth()) {
        options.forEachIndexed { i, option ->
            SegmentedButton(
                selected = option == selected, onClick = { onSelect(option) },
                shape = SegmentedButtonDefaults.itemShape(i, options.size), icon = {},
            ) { Text(title(option), maxLines = 1, overflow = TextOverflow.Ellipsis) }
        }
    }
}

@Composable
fun ToggleRow(text: String, isOn: Boolean, onChange: (Boolean) -> Unit) {
    Row(
        Modifier.fillMaxWidth().toggleable(isOn, role = Role.Switch, onValueChange = onChange).padding(vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(text, Modifier.weight(1f))
        Switch(isOn, onCheckedChange = null)
    }
}

@Composable
fun StepperRow(text: String, value: Int, range: IntRange, step: Int, onChange: (Int) -> Unit) {
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        Text(text, Modifier.weight(1f))
        FilledTonalIconButton({ onChange((value - step).coerceIn(range)) }, enabled = value > range.first) { Icon(Icons.Filled.Remove, "Less") }
        FilledTonalIconButton({ onChange((value + step).coerceIn(range)) }, enabled = value < range.last) { Icon(Icons.Filled.Add, "More") }
    }
}

@Composable
fun Confirm(title: String, text: String, action: String, onDismiss: () -> Unit, onConfirm: () -> Unit) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = { Text(text) },
        confirmButton = { TextButton({ onDismiss(); onConfirm() }) { Text(action, color = MaterialTheme.colorScheme.error) } },
        dismissButton = { TextButton(onDismiss) { Text("Cancel") } },
    )
}

@Composable
fun ProgressLine(value: Double, color: Color = LocalContentColor.current) {
    Box(Modifier.fillMaxWidth().height(6.dp).background(color.copy(alpha = 0.18f), CircleShape)) {
        Box(Modifier.fillMaxWidth(value.toFloat().coerceIn(0f, 1f)).fillMaxHeight().background(color, CircleShape))
    }
}

@Composable
fun CoverView(book: Book, covers: Covers, width: Dp) {
    val pixels = with(LocalDensity.current) { width.roundToPx() }
    val image by produceState<Bitmap?>(null, book.cover) {
        value = book.cover?.let { covers.saved(it, pixels) }
    }
    CoverView(book.title, book.author, book.color, image, width, book.isAudio)
}

/** A flat cover with rounded corners. Audiobook artwork is square and is shown whole. */
@Composable
fun CoverView(title: String, author: String, color: CoverColor, image: Bitmap?, width: Dp, isAudio: Boolean = false) {
    // Sized with the cover rather than the phone's text setting, as it is part of the picture.
    val unit = with(LocalDensity.current) { width.toSp() }
    val shape = RoundedCornerShape(width * 0.12f)
    val isSquare = if (image != null) image.height < image.width * 1.2f else isAudio
    Box(Modifier.size(width, if (isSquare) width else width * 1.5f).shadow(5.dp, shape).clip(shape).background(color.color).clearAndSetSemantics {}) {
        if (image != null) {
            Image(image.asImageBitmap(), null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
        } else {
            Column(Modifier.fillMaxSize().padding(width * 0.11f)) {
                Text(
                    title, Modifier.weight(1f), color = color.onColor, maxLines = if (isSquare) 3 else 4, overflow = TextOverflow.Ellipsis,
                    style = TextStyle(fontSize = unit * 0.135f, lineHeight = unit * 0.16f, fontWeight = FontWeight.Bold),
                )
                Text(
                    author, color = color.onColor, maxLines = if (isSquare) 1 else 2, overflow = TextOverflow.Ellipsis,
                    style = TextStyle(fontSize = unit * 0.095f, lineHeight = unit * 0.115f),
                )
            }
        }
    }
}

/** Book spines on a shelf, with dashed gaps for the ones still to read. */
@Composable
fun ShelfView(colors: List<CoverColor>, goal: Int) {
    val slots = maxOf(goal, colors.size, 1)
    val perRow = 12
    Column(
        Modifier.fillMaxWidth().clearAndSetSemantics {},
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        for (row in 0 until (slots + perRow - 1) / perRow) {
            Canvas(Modifier.fillMaxWidth().height(113.dp)) {
                val board = 9.dp.toPx()
                val gap = 3.dp.toPx()
                val edge = 20.dp.toPx()
                val width = (size.width - 2 * edge - (perRow - 1) * gap) / perRow
                val room = size.height - board
                for (column in 0 until perRow) {
                    val i = row * perRow + column
                    if (i >= slots) break
                    val height = room * (0.74f + (i * 7) % 5 * 0.06f)
                    val corner = Offset(edge + column * (width + gap), room - height)
                    val round = CornerRadius(gap)
                    if (i < colors.size) {
                        drawRoundRect(colors[i].color, corner, Size(width, height), round)
                        drawRect(Color.White.copy(alpha = 0.55f), corner + Offset(0f, 14.dp.toPx()), Size(width, gap))
                        drawRect(Color.White.copy(alpha = 0.2f), corner + Offset(0f, gap), Size(gap, height - gap))
                    } else {
                        val line = 1.5.dp.toPx()
                        drawRoundRect(
                            Ink.copy(alpha = 0.42f), corner + Offset(line / 2, line / 2), Size(width - line, height - line), round,
                            style = Stroke(
                                line, pathEffect = PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 3.dp.toPx())),
                            ),
                        )
                    }
                }
                drawRect(Wood, Offset(0f, room), Size(size.width, board))
            }
        }
    }
}

private val STAR = rgb(0xE88A12)

/** Five stars showing a rating to the nearest half. */
@Composable
fun Stars(rating: Double, size: Dp, modifier: Modifier = Modifier) {
    Row(modifier.semantics(mergeDescendants = true) { contentDescription = "${rating.short} of 5 stars" }) {
        for (star in 1..5) {
            val filled = rating - (star - 1)
            Icon(
                if (filled >= 0.75) Icons.Filled.Star else if (filled >= 0.25) Icons.AutoMirrored.Filled.StarHalf else Icons.Filled.StarOutline,
                null, Modifier.size(size), tint = if (filled >= 0.25) STAR else LocalContentColor.current.copy(alpha = 0.35f),
            )
        }
    }
}

/** Tap a star for it, again for a half and once more for none. Sliding sideways works too. */
@Composable
fun StarRating(rating: Double, onRate: (Double) -> Unit) {
    val current by rememberUpdatedState(rating)
    val rate by rememberUpdatedState(onRate)
    var slid by remember { mutableStateOf<Double?>(null) }
    val width = with(LocalDensity.current) { 40.dp.toPx() }
    Stars(
        slid ?: rating, 40.dp,
        Modifier
            .pointerInput(Unit) {
                detectTapGestures { place ->
                    val star = (place.x / width).toInt().coerceIn(0, 4) + 1.0
                    rate(if (current == star) star - 0.5 else if (current == star - 0.5) 0.0 else star)
                }
            }
            // Only sideways, so that scrolling past changes nothing. Saved once the finger lifts.
            .pointerInput(Unit) {
                detectHorizontalDragGestures(
                    onDragEnd = { slid?.let(rate); slid = null },
                    onDragCancel = { slid = null },
                ) { change, _ -> slid = (ceil(change.position.x / width * 2) / 2.0).coerceIn(0.0, 5.0) }
            },
    )
}

/** A note or a quote, with the page a quote is on. */
@Composable
fun NoteFields(
    note: String, onNote: (String) -> Unit, isQuote: Boolean, onQuote: (Boolean) -> Unit,
    page: String, onPage: (String) -> Unit, hasPages: Boolean,
) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        OutlinedTextField(note, onNote, Modifier.fillMaxWidth(), label = { Text(if (isQuote) "Quote" else "Note or quote") }, maxLines = 8)
        ToggleRow("This is a quote", isQuote, onQuote)
        if (isQuote && hasPages) OutlinedTextField(
            page, { text -> onPage(text.filter { it in '0'..'9' }.take(5)) }, label = { Text("On page") }, singleLine = true,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
        )
    }
}
