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
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The home-screen "your day" widget. The app draws the card as a picture and hands it over with the date it is for
 * (see MainActivity). The widget shows that picture while it is still today's, and a short "open the app" note
 * otherwise, so an old day is never shown as today. Tapping it opens the app.
 */
class DayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, build(context))
    }

    companion object {
        const val PREFS = "astrodaily_widget"
        const val FILE = "day_widget.png"

        private fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

        fun build(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.day_widget)
            val file = File(context.filesDir, FILE)
            val date = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("date", null)
            val bitmap = if (file.exists() && date == today()) BitmapFactory.decodeFile(file.path) else null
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
            for (id in ids) manager.updateAppWidget(id, build(context))
        }
    }
}
