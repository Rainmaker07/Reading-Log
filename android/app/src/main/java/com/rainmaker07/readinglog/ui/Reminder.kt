package com.rainmaker07.readinglog.ui

import android.Manifest
import android.app.TimePickerDialog
import android.os.Build
import android.text.format.DateFormat
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import java.time.LocalTime
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle

/** The switch for the daily reminder, and its time once it is on. */
@Composable
fun ReminderSwitch(model: AppModel) {
    val minute = model.log.settings.reminder
    val context = LocalContext.current
    var isBlocked by remember { mutableStateOf(false) }
    fun set(value: Int?) = model.updateSettings { it.copy(reminder = value) }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { isAllowed ->
        if (!isAllowed) {
            set(null)
            isBlocked = true
        }
    }
    ToggleRow("Daily reminder", minute != null) { isOn ->
        set(if (isOn) 20 * 60 + 30 else null)
        if (isOn && Build.VERSION.SDK_INT >= 33) ask.launch(Manifest.permission.POST_NOTIFICATIONS)
    }
    if (minute != null) {
        val time = LocalTime.of(minute / 60, minute % 60).format(DateTimeFormatter.ofLocalizedTime(FormatStyle.SHORT))
        TextButton({
            TimePickerDialog(context, { _, hour, m -> set(hour * 60 + m) }, minute / 60, minute % 60, DateFormat.is24HourFormat(context)).show()
        }) { Text("At $time") }
    }
    if (isBlocked) AlertDialog(
        onDismissRequest = { isBlocked = false },
        title = { Text("Notifications are off for Reading Log") },
        text = { Text("Allow them in your phone's settings to get a reminder.") },
        confirmButton = { TextButton({ isBlocked = false }) { Text("OK") } },
    )
}
