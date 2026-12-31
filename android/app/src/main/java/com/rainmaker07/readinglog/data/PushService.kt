package com.rainmaker07.readinglog.data

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import com.rainmaker07.readinglog.R
import com.rainmaker07.readinglog.ui.MainActivity
import kotlinx.coroutines.flow.MutableSharedFlow

/** The group's notifications while the app is open, when Android leaves showing them to the app. */
class PushService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val text = message.notification?.body ?: return
        arrivals.tryEmit(Unit)
        val notifications = getSystemService(NotificationManager::class.java) ?: return
        notifications.createNotificationChannel(NotificationChannel(CHANNEL, "Together", NotificationManager.IMPORTANCE_HIGH))
        val open = PendingIntent.getActivity(
            this, 2, Intent(this, MainActivity::class.java).putExtra("together", "1"),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        // Does nothing if notifications are not allowed.
        notifications.notify(
            2,
            Notification.Builder(this, CHANNEL).setSmallIcon(R.drawable.ic_cat).setContentTitle("Reading Log")
                .setContentText(text).setContentIntent(open).setAutoCancel(true).build(),
        )
    }

    companion object {
        private const val CHANNEL = "together"

        /** Says that there is something new to fetch. */
        val arrivals = MutableSharedFlow<Unit>(extraBufferCapacity = 1)
    }
}
