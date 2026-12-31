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
 * The home-screen "Colour and more" widget. The app (or its background job) draws the coming days' pictures and saves
 * them in the app's files folder as colour_widget_<date>_<HHmm>.png, then sends REFRESH. A date has one picture from
 * midnight and one from the end of each good time. The widget shows today's latest one that has started, so it stays
 * right for a week without the app being opened; without one it shows the "open the app" note, so an old day is never
 * shown as today. It looks again when the next picture is due, or after midnight. While at least one of these widgets
 * is on the home screen a marker file says so, so the app only fetches the days for a widget somebody has.
 */
class ColourWidgetProvider : AppWidgetProvider() {
    override fun onEnabled(context: Context) {
        File(context.filesDir, PRESENT).writeText("1")
    }

    override fun onDisabled(context: Context) {
        File(context.filesDir, PRESENT).delete()
        TimedPictures.alarms(context).cancel(refreshIntent(context))
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        File(context.filesDir, PRESENT).writeText("1")
        for (id in ids) manager.updateAppWidget(id, build(context))
        lookAgain(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == REFRESH) refreshAll(context)
    }

    companion object {
        const val REFRESH = "com.consumers.astrodaily.REFRESH_WIDGET"
        const val PRESENT = "colour_widget.present"

        /** The times (HHmm) from which today's pictures hold, earliest first. */
        private fun slots(context: Context): List<String> =
            TimedPictures.slots(context, Regex("colour_widget_${TimedPictures.today()}_(\\d{4})\\.png"))

        private fun refreshIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context, 2, Intent(context, ColourWidgetProvider::class.java).setAction(REFRESH),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        private fun lookAgain(context: Context) = TimedPictures.lookAgain(context, slots(context), refreshIntent(context))

        fun build(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.colour_widget)
            val now = TimedPictures.now()
            val slot = slots(context).lastOrNull { it <= now }
            val bitmap = slot?.let { BitmapFactory.decodeFile(File(context.filesDir, "colour_widget_${TimedPictures.today()}_$it.png").path) }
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
            val ids = manager.getAppWidgetIds(ComponentName(context, ColourWidgetProvider::class.java))
            if (ids.isEmpty()) return
            for (id in ids) manager.updateAppWidget(id, build(context))
            lookAgain(context)
        }
    }
}
