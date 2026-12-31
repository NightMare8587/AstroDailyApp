package com.consumers.astrodaily

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * For widgets that have several pictures of one date, each named with the HHmm from which it holds: which of them there
 * are, and an alarm to look again when the next one is due, or after midnight.
 */
object TimedPictures {
    private fun format(pattern: String): String = SimpleDateFormat(pattern, Locale.US).format(Date())

    fun today(): String = format("yyyy-MM-dd")

    fun now(): String = format("HHmm")

    /** The times of the files whose whole name matches [name] (its one group is the HHmm), earliest first. */
    fun slots(context: Context, name: Regex): List<String> =
        context.filesDir.list().orEmpty().mapNotNull { name.matchEntire(it)?.groupValues?.get(1) }.sorted()

    fun alarms(context: Context) = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    // Not exact and it does not wake the phone, so it needs no permission; it runs when the phone is next awake.
    fun lookAgain(context: Context, slots: List<String>, refresh: PendingIntent) {
        val now = now()
        val slot = slots.firstOrNull { it > now }
        val next = Calendar.getInstance().apply {
            if (slot == null) add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, slot?.take(2)?.toInt() ?: 0)
            set(Calendar.MINUTE, slot?.drop(2)?.toInt() ?: 0)
            set(Calendar.SECOND, 5)
        }
        alarms(context).setWindow(AlarmManager.RTC, next.timeInMillis, 10 * 60 * 1000L, refresh)
    }
}
