package com.consumers.astrodaily

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.Person
import androidx.core.graphics.drawable.IconCompat
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

/** The native service can post data-only reminders with or without a running Flutter engine. */
class DhruvMessagingService : FlutterFirebaseMessagingService() {
    companion object {
        const val OPEN = "com.consumers.astrodaily.DHRUV_OPEN"
        internal val TAP_FIELDS = listOf("dhruv", "title", "body", "click_action", "conversation_id", "type")
        private const val DAILY = "daily"
        private const val FCM_FALLBACK = "fcm_fallback_notification_channel"
        private const val REMINDER_ID = 3106
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val data = message.data
        if (data["dhruv"] != "1" || data["click_action"] != "dhruv") return
        val conversationId = data["conversation_id"]?.takeIf { it.isNotBlank() } ?: return
        val body = data["body"]?.takeIf { it.isNotBlank() } ?: return
        if (!NotificationManagerCompat.from(this).areNotificationsEnabled()) return
        val manager = getSystemService(NotificationManager::class.java)
        val channel = channelFor(manager) ?: return
        val title = getString(R.string.quick_ask_title)
        val messageKey = message.messageId ?: "${message.sentTime}:${body.hashCode()}"
        val tap = Intent(this, MainActivity::class.java)
            .setAction(OPEN)
            .setData(Uri.Builder().scheme("astrodaily").authority("dhruv").appendPath(messageKey).build())
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        TAP_FIELDS.forEach { field -> data[field]?.let { tap.putExtra(field, it) } }
        val pending = PendingIntent.getActivity(this, 0, tap, PendingIntent.FLAG_IMMUTABLE)
        val sender = Person.Builder().setName(title).setKey("dhruv")
            .setIcon(IconCompat.createWithResource(this, R.drawable.dhruv_avatar)).build()
        val style = NotificationCompat.MessagingStyle(
            Person.Builder().setName(getString(R.string.quick_ask_you)).build()
        ).setGroupConversation(false).addMessage(body, message.sentTime.takeIf { it > 0 } ?: System.currentTimeMillis(), sender)
        val publicVersion = NotificationCompat.Builder(this, channel)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .build()
        val notification = NotificationCompat.Builder(this, channel)
            .setSmallIcon(R.drawable.ic_notification)
            .setLargeIcon(BitmapFactory.decodeResource(resources, R.drawable.dhruv_avatar))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(style)
            .setContentIntent(pending)
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(publicVersion)
            .build()
        try {
            manager.notify("dhruv:$conversationId:$messageKey", REMINDER_ID, notification)
        } catch (e: SecurityException) {
            // Permission may be revoked between the check and the system call.
            Log.i("DhruvMessagingService", "Notification permission changed", e)
        }
    }

    private fun channelFor(manager: NotificationManager): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return DAILY
        // Older releases requested daily from FCM without creating it. Preserve any installed fallback channel and its settings.
        val existing = manager.getNotificationChannel(DAILY) ?: manager.getNotificationChannel(FCM_FALLBACK)
        if (existing != null) return existing.id.takeUnless { existing.importance == NotificationManager.IMPORTANCE_NONE }
        manager.createNotificationChannel(NotificationChannel(DAILY, getString(R.string.dhruv_reminders), NotificationManager.IMPORTANCE_DEFAULT))
        return DAILY
    }
}
