package com.consumers.astrodaily

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.content.res.Resources
import android.net.Uri
import android.os.Build
import android.util.AtomicFile
import androidx.core.app.NotificationCompat
import androidx.core.app.Person
import androidx.core.graphics.drawable.IconCompat
import androidx.core.app.RemoteInput
import androidx.core.content.ContextCompat
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.Operation
import androidx.work.WorkManager
import androidx.work.workDataOf
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.File
import java.io.FileNotFoundException
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.UUID
import java.util.concurrent.TimeUnit

class QuickAskReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val notification = QuickAskNotification(context)
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> notification.restore()
            QuickAskNotification.REPLY -> {
                val text = RemoteInput.getResultsFromIntent(intent)
                    ?.getCharSequence(QuickAskNotification.TEXT)?.toString()?.trim().orEmpty()
                val operation = notification.reply(intent.data?.lastPathSegment, text) ?: return
                val broadcast = goAsync()
                operation.result.addListener({ broadcast.finish() }, ContextCompat.getMainExecutor(context))
            }
            QuickAskNotification.DISMISS -> notification.dismiss(intent.data?.lastPathSegment)
        }
    }
}

internal class QuickAskNotification(private val context: Context) {
    companion object {
        const val REPLY = "com.consumers.astrodaily.QUICK_ASK_REPLY"
        const val DISMISS = "com.consumers.astrodaily.QUICK_ASK_DISMISS"
        const val OPEN = "com.consumers.astrodaily.QUICK_ASK_OPEN"
        const val TEXT = "question"
        const val DESTINATION = "destination"
        private const val CHANNEL = "quick_ask"
        private const val ID = 3105
        private val lock = Any()
    }

    // This data belongs to this installation. The worker stores only a request ID in WorkManager.
    private val file = AtomicFile(File(context.noBackupFilesDir, "quick_ask.json"))
    private val manager get() = context.getSystemService(NotificationManager::class.java)
    private val work get() = WorkManager.getInstance(context)

    private fun read(): JSONObject = try {
        JSONObject(file.readFully().toString(Charsets.UTF_8))
    } catch (_: FileNotFoundException) {
        JSONObject()
    } catch (_: JSONException) {
        file.delete()
        JSONObject()
    }

    private fun save(state: JSONObject) {
        val stream = file.startWrite()
        try {
            stream.write(state.toString().toByteArray(Charsets.UTF_8))
            file.finishWrite(stream)
        } catch (e: Exception) {
            file.failWrite(stream)
            throw e
        }
    }

    fun clear(analyticsOwner: String? = null) = synchronized(lock) {
        val existing = if (analyticsOwner != null) read() else null
        val counts = existing?.takeIf { it.optString("owner") == analyticsOwner }
            ?.optJSONObject("analytics")
        if (existing != null && counts != null) {
            save(JSONObject().put("owner", analyticsOwner)
                .put("key", UUID.randomUUID().toString()).put("analytics", counts))
        } else {
            file.delete()
        }
        manager.cancel(ID)
        work.cancelAllWorkByTag(CHANNEL)
        Unit
    }

    private fun allowed(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N || !manager.areNotificationsEnabled()) return false
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE
    }

    fun prepare(
        owner: String, lang: String, baseUrl: String, reopen: Boolean, clearCap: Boolean
    ): Map<String, Long>? = synchronized(lock) {
        var state = read()
        if (state.optString("owner") != owner) {
            clear()
            state = JSONObject().put("owner", owner).put("key", UUID.randomUUID().toString())
        }
        state.put("lang", lang).put("baseUrl", baseUrl)
        if (reopen) {
            state.remove("dismissed")
            if (state.optString("status") == "birth") state.remove("status")
        }
        if (clearCap) resetLimit(state, force = true)
        save(state)

        if (!allowed()) return null
        ensureChannel(lang)
        restore(state)
        if (!hasToken(state)) return emptyMap()
        mapOf("issuedAt" to state.optLong("issuedAt"), "expiresAt" to state.getLong("expiresAt"))
    }

    fun install(owner: String, token: String, expiresAt: Long) = synchronized(lock) {
        val state = read()
        if (state.optString("owner") != owner || !allowed()) return
        state.put("token", token).put("issuedAt", System.currentTimeMillis()).put("expiresAt", expiresAt)
        if (state.optString("status") == "open") state.remove("status")
        save(state)
        render(state)
    }

    fun restore() = synchronized(lock) { restore(read()) }

    private fun restore(state: JSONObject) {
        val pending = state.optString("pending")
        if (pending.isNotEmpty()) enqueue(pending)
        if (resetLimit(state)) save(state)
        scheduleUnlock(state)
        render(state)
    }

    fun dismiss(key: String?) = synchronized(lock) {
        val state = read()
        if (key == null || state.optString("key") != key) return
        save(state.put("dismissed", true))
        manager.cancel(ID)
    }

    fun reply(key: String?, text: String): Operation? = synchronized(lock) {
        if (text.isEmpty() || key == null || !allowed()) return null
        val state = read()
        if (state.optString("key") != key || state.has("pending")) return null
        resetLimit(state)
        if (state.has("unlockAt")) return null
        if (!hasToken(state)) {
            save(state.put("status", "open").removeToken())
            render(state)
            return null
        }
        val id = UUID.randomUUID().toString()
        addTurn(state, text, user = true)
        save(state.put("pending", id).put("status", "thinking"))
        render(state)
        enqueue(id)
    }

    private fun enqueue(id: String): Operation {
        val request = OneTimeWorkRequestBuilder<QuickAskWorker>()
            .setInputData(workDataOf("reply" to id))
            .addTag(CHANNEL)
            .build()
        return work.enqueueUniqueWork("$CHANNEL:$id", ExistingWorkPolicy.KEEP, request)
    }

    private fun scheduleUnlock(state: JSONObject) {
        val unlockAt = state.optLong("unlockAt")
        if (unlockAt == 0L) return
        val key = state.getString("key")
        val request = OneTimeWorkRequestBuilder<QuickAskWorker>()
            .setInputData(workDataOf("unlock" to key))
            .setInitialDelay((unlockAt - System.currentTimeMillis()).coerceAtLeast(0), TimeUnit.MILLISECONDS)
            .addTag(CHANNEL)
            .build()
        work.enqueueUniqueWork(unlockWorkName(key, unlockAt), ExistingWorkPolicy.KEEP, request)
    }

    private fun unlockWorkName(key: String, unlockAt: Long) = "$CHANNEL:unlock:$key:$unlockAt"

    fun unlock(key: String) = synchronized(lock) {
        val state = read()
        if (key == state.optString("key") && resetLimit(state)) {
            save(state)
            render(state)
        }
    }

    private fun resetLimit(state: JSONObject, force: Boolean = false): Boolean {
        val unlockAt = state.optLong("unlockAt")
        val status = state.optString("status")
        if (unlockAt == 0L && !isLimitStatus(status)) return false
        if (!force && unlockAt > System.currentTimeMillis()) return false
        state.remove("unlockAt")
        if (isLimitStatus(status)) state.remove("status")
        if (force && unlockAt != 0L) {
            work.cancelUniqueWork(unlockWorkName(state.getString("key"), unlockAt))
        }
        return true
    }

    private fun hasToken(state: JSONObject): Boolean =
        state.has("token") && state.optLong("expiresAt") > System.currentTimeMillis()

    private fun JSONObject.removeToken() = apply {
        remove("token")
        remove("issuedAt")
        remove("expiresAt")
    }

    fun question(id: String): QuickAskQuestion? = synchronized(lock) {
        val state = read()
        if (state.optString("pending") != id) return null
        if (!hasToken(state)) {
            complete(id, null, QuickAskResult("open"))
            return null
        }
        val turns = state.getJSONArray("turns")
        val text = turns.getJSONObject(turns.length() - 1).getString("text")
        QuickAskQuestion(state.getString("baseUrl"), state.getString("token"), text, state.getString("lang"))
    }

    fun takeAnalytics(owner: String): Map<String, Int> = synchronized(lock) {
        val state = read()
        if (state.optString("owner") != owner) return emptyMap()
        val counts = state.optJSONObject("analytics") ?: return emptyMap()
        state.remove("analytics")
        save(state)
        mapOf("sent" to counts.optInt("sent"), "limit" to counts.optInt("limit"))
    }

    fun complete(id: String, token: String?, result: QuickAskResult) = synchronized(lock) {
        val state = read()
        if (state.optString("pending") != id) return
        state.remove("pending")
        val status = if (result.status == "open" && token != null && token != state.optString("token")) {
            "failed" // A new token arrived while this request was in flight.
        } else {
            result.status
        }
        state.put("status", status)
        val counter = when (status) {
            "answered", "answered_cap" -> "sent"
            "free_cap", "premium_cap", "rate" -> "limit"
            else -> null
        }
        if (counter != null) {
            val counts = state.optJSONObject("analytics") ?: JSONObject()
            counts.put(counter, counts.optInt(counter) + 1)
            state.put("analytics", counts)
        }
        if (status == "open") state.removeToken()
        result.answer?.let { addTurn(state, it, user = false) }
        if (result.retryAfter > 0) {
            state.put("unlockAt", System.currentTimeMillis() + TimeUnit.SECONDS.toMillis(result.retryAfter))
        }
        save(state)
        scheduleUnlock(state)
        render(state)
    }

    private fun addTurn(state: JSONObject, text: String, user: Boolean) {
        val previous = state.optJSONArray("turns") ?: JSONArray()
        val turns = JSONArray()
        for (i in (previous.length() - 5).coerceAtLeast(0) until previous.length()) {
            turns.put(previous.getJSONObject(i))
        }
        turns.put(JSONObject().put("text", text).put("at", System.currentTimeMillis()).put("user", user))
        state.put("turns", turns)
    }

    private fun isLimitStatus(status: String): Boolean =
        status == "free_cap" || status == "premium_cap" || status == "answered_cap"

    private fun limitText(resources: Resources, locale: Locale, unlockAt: Long): String {
        if (unlockAt <= 0) return resources.getString(R.string.quick_ask_cap_later)
        val now = Calendar.getInstance()
        val until = Calendar.getInstance().apply { timeInMillis = unlockAt }
        val tomorrow = (now.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 1) }
        fun sameDay(day: Calendar): Boolean =
            until.get(Calendar.YEAR) == day.get(Calendar.YEAR) &&
                until.get(Calendar.DAY_OF_YEAR) == day.get(Calendar.DAY_OF_YEAR)
        val date = Date(unlockAt)
        val clock = SimpleDateFormat("h:mm a", locale).format(date)
        val time = if (locale.language == "en") clock.lowercase(locale) else clock
        return when {
            sameDay(now) -> resources.getString(R.string.quick_ask_cap_after, time)
            sameDay(tomorrow) -> resources.getString(R.string.quick_ask_cap_next_day, time)
            else -> resources.getString(
                R.string.quick_ask_cap_dated, time, SimpleDateFormat("d MMM", locale).format(date)
            )
        }
    }

    private fun ensureChannel(lang: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val locale = Locale.forLanguageTag(lang)
        val resources = context.createConfigurationContext(Configuration(context.resources.configuration).apply {
            setLocale(locale)
        }).resources
        manager.createNotificationChannel(NotificationChannel(CHANNEL, resources.getString(R.string.quick_ask_title), NotificationManager.IMPORTANCE_LOW))
    }

    private fun render(state: JSONObject) {
        if (!allowed() || !state.has("owner") || state.optBoolean("dismissed")) return
        val tokenValid = hasToken(state)
        val status = state.optString("status")
        if (!tokenValid && status.isEmpty()) return
        val locale = Locale.forLanguageTag(state.optString("lang", "en"))
        val resources = context.createConfigurationContext(Configuration(context.resources.configuration).apply {
            setLocale(locale)
        }).resources
        val title = resources.getString(R.string.quick_ask_title)
        ensureChannel(state.optString("lang", "en"))
        val openApp = !tokenValid || status == "open"
        val destination = when {
            openApp -> "app"
            status == "free_cap" -> "premium"
            status == "birth" -> "birth"
            else -> "ask"
        }
        val contentIntent = PendingIntent.getActivity(
            context, destination.hashCode(), Intent(context, MainActivity::class.java).setAction(OPEN)
                .putExtra(DESTINATION, destination)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val key = state.getString("key")
        val publicVersion = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("AstroDaily")
            .setContentText(title)
            .build()
        val builder = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentIntent(contentIntent)
            .setDeleteIntent(broadcast(DISMISS, key, PendingIntent.FLAG_IMMUTABLE))
            .setOngoing(true)
            .setSilent(true)
            .setOnlyAlertOnce(true)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(publicVersion)

        val guide = Person.Builder().setName(title).setKey("dhruv")
            .setIcon(IconCompat.createWithResource(context, R.drawable.dhruv_avatar)).build()
        val style = NotificationCompat.MessagingStyle(Person.Builder().setName(resources.getString(R.string.quick_ask_you)).build())
            .setGroupConversation(false)
        val turns = state.optJSONArray("turns") ?: JSONArray()
        for (i in 0 until turns.length()) {
            val turn = turns.getJSONObject(i)
            style.addMessage(turn.getString("text"), turn.getLong("at"), if (turn.getBoolean("user")) null else guide)
        }
        val statusText = when {
            openApp -> resources.getString(R.string.quick_ask_open)
            isLimitStatus(status) -> limitText(resources, locale, state.optLong("unlockAt"))
            status == "thinking" -> resources.getString(R.string.quick_ask_thinking)
            status == "rate" -> resources.getString(R.string.quick_ask_rate)
            status == "birth" -> resources.getString(R.string.quick_ask_birth)
            status == "failed" -> resources.getString(R.string.quick_ask_failed)
            turns.length() == 0 -> resources.getString(R.string.quick_ask_prompt)
            else -> null
        }
        if (statusText != null) style.addMessage(statusText, System.currentTimeMillis(), guide)
        builder.setStyle(style)

        if (destination == "premium") {
            builder.addAction(0, resources.getString(R.string.quick_ask_premium), contentIntent)
        } else if (!openApp && status != "birth" && !state.has("pending") && !state.has("unlockAt")) {
            val label = resources.getString(R.string.quick_ask_reply)
            val action = NotificationCompat.Action.Builder(0, label, broadcast(REPLY, key, PendingIntent.FLAG_MUTABLE))
                .addRemoteInput(RemoteInput.Builder(TEXT).setLabel(label).build())
                .setAllowGeneratedReplies(false)
                .setAuthenticationRequired(true)
            builder.addAction(action.build())
        }
        manager.notify(ID, builder.build())
    }

    private fun broadcast(action: String, key: String, flags: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context, 0, Intent(context, QuickAskReceiver::class.java).setAction(action)
                .setData(Uri.Builder().scheme("astrodaily").authority("quick-ask").appendPath(key).build()),
            PendingIntent.FLAG_UPDATE_CURRENT or flags
        )
}
