package com.rainmaker07.readinglog.data

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.rainmaker07.readinglog.R
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.ui.MainActivity
import java.time.ZoneId
import java.time.ZonedDateTime

/**
 * A gentle daily nudge that stays quiet once you have read, and on rest days.
 * One alarm is set for the next time; when it rings, it decides and sets the one after.
 */
object Reminders {
    private const val CHANNEL = "reminders"

    /** The next time it is that minute of the day. */
    fun next(now: ZonedDateTime, minute: Int): ZonedDateTime {
        val today = now.toLocalDate().atTime(minute / 60, minute % 60).atZone(now.zone)
        return if (today > now) today else now.toLocalDate().plusDays(1).atTime(minute / 60, minute % 60).atZone(now.zone)
    }

    /** A day's goal need not be met, only started. */
    fun isWanted(log: Log, zone: ZoneId, now: ZonedDateTime): Boolean {
        val day = now.toLocalDate()
        val stats = log.stats(zone)
        return log.settings.reminder != null && day !in stats.readDays && !stats.isRestDay(day)
    }

    /** Sets or takes away the alarm. */
    fun schedule(context: Context, minute: Int?) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val ring = PendingIntent.getBroadcast(
            context, 0, Intent(context, ReminderReceiver::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (minute == null) alarms.cancel(ring)
        // Within a few minutes is close enough, and needs no special permission.
        else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next(ZonedDateTime.now(), minute).toInstant().toEpochMilli(), ring)
    }

    fun show(context: Context, log: Log) {
        val notifications = context.getSystemService(NotificationManager::class.java) ?: return
        notifications.createNotificationChannel(NotificationChannel(CHANNEL, "Daily reminder", NotificationManager.IMPORTANCE_DEFAULT))
        val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        val text = log.currentBook?.let { "${it.title} is waiting where you left it." } ?: "A few minutes is enough."
        // Does nothing if notifications are not allowed.
        notifications.notify(
            1,
            Notification.Builder(context, CHANNEL).setSmallIcon(R.drawable.ic_cat).setContentTitle("Time for a few pages?")
                .setContentText(text).setContentIntent(open).setAutoCancel(true).build(),
        )
    }
}

/** Rings the reminder, and sets the alarm again after the phone restarts or the app is updated. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val log = Database(context).use { it.load().first }
        if (intent.action == null && Reminders.isWanted(log, ZoneId.systemDefault(), ZonedDateTime.now())) Reminders.show(context, log)
        Reminders.schedule(context, log.settings.reminder)
    }
}
