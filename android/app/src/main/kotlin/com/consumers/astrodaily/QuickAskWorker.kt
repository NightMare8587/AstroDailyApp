package com.consumers.astrodaily

import android.content.Context
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

internal data class QuickAskQuestion(val baseUrl: String, val token: String, val text: String, val lang: String)
internal data class QuickAskResult(val status: String, val answer: String? = null, val retryAfter: Long = 0)

class QuickAskWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        val notification = QuickAskNotification(applicationContext)
        inputData.getString("unlock")?.let {
            notification.unlock(it)
            return Result.success()
        }
        val id = inputData.getString("reply") ?: return Result.failure()
        val question = notification.question(id) ?: return Result.success()
        // WorkManager can restart an interrupted worker. The server may already have received the question.
        val result = if (runAttemptCount == 0) send(question) else QuickAskResult("failed")
        notification.complete(id, question.token, result)
        return Result.success()
    }

    private fun send(question: QuickAskQuestion): QuickAskResult = try {
        val body = JSONObject().put("text", question.text).put("lang", question.lang).toString().toByteArray()
        val connection = URL("${question.baseUrl.trimEnd('/')}/v1/quick-ask").openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "POST"
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 15_000
            connection.readTimeout = 60_000
            connection.doOutput = true
            connection.setFixedLengthStreamingMode(body.size)
            connection.setRequestProperty("Authorization", "Bearer ${question.token}")
            connection.setRequestProperty("Content-Type", "application/json; charset=utf-8")
            connection.outputStream.use { it.write(body) }

            when (connection.responseCode) {
                200 -> {
                    val response = connection.inputStream.bufferedReader(Charsets.UTF_8).use { JSONObject(it.readText()) }
                    val exhausted = response.optInt("remaining_today", -1) == 0
                    QuickAskResult(
                        if (exhausted) "answered_cap" else "answered",
                        answer = response.getString("reply"),
                        retryAfter = if (exhausted) response.optLong("retry_after_seconds") else 0
                    )
                }
                401, 403 -> QuickAskResult("open")
                409 -> QuickAskResult("birth")
                429 -> {
                    runCatching {
                        val response = connection.errorStream?.bufferedReader(Charsets.UTF_8)
                            ?.use { JSONObject(it.readText()) }
                        if (response?.optString("reason") == "daily_limit") {
                            QuickAskResult(
                                if (response.optBoolean("premium")) "premium_cap" else "free_cap",
                                retryAfter = response.optLong("retry_after_seconds")
                            )
                        } else {
                            QuickAskResult("rate")
                        }
                    }.getOrElse { QuickAskResult("rate") }
                }
                else -> QuickAskResult("failed")
            }
        } finally {
            connection.disconnect()
        }
    } catch (_: Exception) {
        QuickAskResult("failed")
    }
}
