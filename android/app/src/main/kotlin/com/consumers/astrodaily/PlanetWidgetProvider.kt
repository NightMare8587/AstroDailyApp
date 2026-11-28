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
 * The home-screen "planet card" widget: the day's five planet cards, one at a time. The app (or its background job)
 * draws each card as a picture and saves them in the app's files folder with the date they are for, then sends
 * REFRESH. The cards turn over by themselves every 7 seconds (the flipper in the layout), and a tap turns to the
 * next one at once. An old day is never shown as today: until today's cards exist there is a short "open the app" note.
 * While at least one of these widgets is on the home screen a marker file says so, so the app only fetches the cards
 * for a widget somebody has.
 */
class PlanetWidgetProvider : AppWidgetProvider() {
    override fun onEnabled(context: Context) {
        File(context.filesDir, PRESENT).writeText("1")
    }

    override fun onDisabled(context: Context) {
        File(context.filesDir, PRESENT).delete()
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        File(context.filesDir, PRESENT).writeText("1")
        for (id in ids) manager.updateAppWidget(id, build(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            REFRESH -> refreshAll(context)
            NEXT -> {
                val manager = AppWidgetManager.getInstance(context)
                val ids = manager.getAppWidgetIds(ComponentName(context, PlanetWidgetProvider::class.java))
                val views = RemoteViews(context.packageName, R.layout.planet_widget)
                views.showNext(R.id.planet_flipper)
                manager.partiallyUpdateAppWidget(ids, views)
            }
        }
    }

    companion object {
        const val REFRESH = "com.consumers.astrodaily.REFRESH_WIDGET"
        const val NEXT = "com.consumers.astrodaily.NEXT_PLANET_CARD"
        const val PRESENT = "planet_widget.present"
        const val DATE_FILE = "planet_widget.date"
        private val IMAGES = intArrayOf(R.id.planet_image_0, R.id.planet_image_1, R.id.planet_image_2, R.id.planet_image_3, R.id.planet_image_4)

        private fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

        fun build(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.planet_widget)
            val dateFile = File(context.filesDir, DATE_FILE)
            val date = if (dateFile.exists()) dateFile.readText().trim() else null
            val bitmaps = if (date == today()) IMAGES.indices.map { i ->
                val f = File(context.filesDir, "planet_widget_$i.png")
                if (f.exists()) BitmapFactory.decodeFile(f.path) else null
            } else emptyList()
            if (bitmaps.size == IMAGES.size && bitmaps.all { it != null }) {
                for (i in IMAGES.indices) views.setImageViewBitmap(IMAGES[i], bitmaps[i])
                views.setViewVisibility(R.id.planet_flipper, View.VISIBLE)
                views.setViewVisibility(R.id.planet_empty, View.GONE)
            } else {
                views.setViewVisibility(R.id.planet_flipper, View.GONE)
                views.setViewVisibility(R.id.planet_empty, View.VISIBLE)
            }
            val next = Intent(context, PlanetWidgetProvider::class.java).setAction(NEXT)
            val pending = PendingIntent.getBroadcast(context, 1, next, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            views.setOnClickPendingIntent(R.id.planet_widget_root, pending)
            return views
        }

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, PlanetWidgetProvider::class.java))
            for (id in ids) manager.updateAppWidget(id, build(context))
        }
    }
}
