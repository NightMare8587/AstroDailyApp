package com.consumers.astrodaily

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.view.View
import android.widget.RemoteViews
import java.io.File

/**
 * The home-screen "your day" widget. The app (or its background job) draws the card as a picture and saves it in the
 * app's files folder with the date it is for, then sends REFRESH. The widget shows that picture while it is still
 * today's, and a short "open the app" note otherwise, so an old day is never shown as today. When a good time ends it
 * moves on to day_widget_<HHmm>.png, saved along with it. Tapping it opens the app.
 */
class DayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, build(context))
        lookAgain(context)
    }

    override fun onDisabled(context: Context) {
        TimedPictures.alarms(context).cancel(refreshIntent(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == REFRESH) refreshAll(context)
    }

    companion object {
        const val REFRESH = "com.consumers.astrodaily.REFRESH_WIDGET"
        const val FILE = "day_widget.png"
        const val DATE_FILE = "day_widget.date"

        private fun slots(context: Context): List<String> = TimedPictures.slots(context, Regex("day_widget_(\\d{4})\\.png"))

        private fun refreshIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context, 1, Intent(context, DayWidgetProvider::class.java).setAction(REFRESH),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        private fun lookAgain(context: Context) = TimedPictures.lookAgain(context, slots(context), refreshIntent(context))

        fun build(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.day_widget)
            val now = TimedPictures.now()
            val slot = slots(context).lastOrNull { it <= now }
            val file = File(context.filesDir, slot?.let { "day_widget_$it.png" } ?: FILE)
            val dateFile = File(context.filesDir, DATE_FILE)
            val date = if (dateFile.exists()) dateFile.readText().trim() else null
            val bitmap = if (file.exists() && date == TimedPictures.today()) BitmapFactory.decodeFile(file.path) else null
            if (bitmap != null) {
                views.setImageViewBitmap(R.id.widget_image, bitmap)
                views.setViewVisibility(R.id.widget_image, View.VISIBLE)
                views.setViewVisibility(R.id.widget_empty, View.GONE)
            } else {
                views.setViewVisibility(R.id.widget_image, View.GONE)
                views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
            }
            val open = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            val pending = PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            return views
        }

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, DayWidgetProvider::class.java))
            if (ids.isEmpty()) return
            for (id in ids) manager.updateAppWidget(id, build(context))
            lookAgain(context)
        }
    }
}
