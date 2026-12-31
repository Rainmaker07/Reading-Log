package com.rainmaker07.readinglog.data

import android.content.Context
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.messaging.FirebaseMessaging
import com.rainmaker07.readinglog.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.Base64
import kotlin.coroutines.resume

/** Firestore and anonymous sign-in, spoken to directly. See server/firestore.rules. */
class Cloud(context: Context) {
    private val kept = context.getSharedPreferences("cloud", Context.MODE_PRIVATE)
    private var token = ""
    private var member = ""
    private var until = 0L

    private suspend fun send(
        address: String, method: String = "GET", body: String? = null, bearer: String? = null,
        type: String = "application/json",
    ): JSONObject = withContext(Dispatchers.IO) {
        val connection = URL(address).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 15_000
            connection.readTimeout = 20_000
            connection.requestMethod = method
            bearer?.let { connection.setRequestProperty("Authorization", "Bearer $it") }
            if (body != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", type)
                connection.outputStream.use { it.write(body.toByteArray()) }
            }
            if (connection.responseCode !in 200..299) throw IOException("${connection.url.host} answered ${connection.responseCode}")
            val text = connection.inputStream.use { it.readBytes().decodeToString() }
            try { JSONObject(text) } catch (e: JSONException) { JSONObject() }
        } finally {
            connection.disconnect()
        }
    }

    /** Who you are to the server. */
    suspend fun member(): String {
        if (System.currentTimeMillis() < until) return member
        val key = BuildConfig.FIREBASE_API_KEY
        val refresh = kept.getString("refresh", null)
        val reply = if (refresh != null) send(
            "https://securetoken.googleapis.com/v1/token?key=$key", "POST",
            "grant_type=refresh_token&refresh_token=$refresh", type = "application/x-www-form-urlencoded",
        ) else send("https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$key", "POST", """{"returnSecureToken":true}""")
        token = reply.optString("id_token").ifEmpty { reply.optString("idToken") }
        member = reply.optString("user_id").ifEmpty { reply.optString("localId") }
        val next = reply.optString("refresh_token").ifEmpty { reply.optString("refreshToken") }
        if (token.isEmpty() || member.isEmpty() || next.isEmpty()) throw IOException("Sign-in gave no answer")
        kept.edit().putString("refresh", next).apply()
        until = System.currentTimeMillis() + 50 * 60_000
        return member
    }

    private fun documents(path: String) =
        "https://firestore.googleapis.com/v1/projects/${BuildConfig.FIREBASE_PROJECT_ID}/databases/(default)/documents/$path"

    suspend fun save(data: ByteArray, room: String, push: String?) {
        val fields = JSONObject().put("sealed", JSONObject().put("bytesValue", Base64.getEncoder().encodeToString(data)))
        if (push != null) {
            fields.put("push", JSONObject().put("stringValue", push))
            fields.put("platform", JSONObject().put("stringValue", "android"))
        }
        val me = member()
        send(documents("rooms/$room/members/$me"), "PATCH", JSONObject().put("fields", fields).toString(), token)
    }

    suspend fun fetch(room: String): List<Pair<String, ByteArray>> {
        member()
        val all = send(documents("rooms/$room/members?pageSize=50"), bearer = token).optJSONArray("documents") ?: return emptyList()
        return (0 until all.length()).mapNotNull { i ->
            val document = all.getJSONObject(i)
            val sealed = document.optJSONObject("fields")?.optJSONObject("sealed")?.optString("bytesValue").orEmpty()
            val data = runCatching { Base64.getDecoder().decode(sealed) }.getOrNull()
            if (data == null || data.size <= 28) null else document.getString("name").substringAfterLast('/') to data
        }
    }

    suspend fun delete(room: String) {
        val me = member()
        send(documents("rooms/$room/members/$me"), "DELETE", bearer = token)
    }

    /** A notification that doesn't get through is not worth a fuss. */
    suspend fun notify(room: String, kind: String, to: String?, name: String) {
        if (!BuildConfig.PUSH_URL.startsWith("https://")) return
        try {
            member()
            send(BuildConfig.PUSH_URL, "POST", JSONObject().put("room", room).put("kind", kind).put("to", to).put("name", name).toString(), token)
        } catch (e: IOException) {
            return
        }
    }

    companion object {
        /** False in builds made without a server to share through. */
        val isAvailable = BuildConfig.FIREBASE_PROJECT_ID.isNotEmpty() && BuildConfig.FIREBASE_API_KEY.isNotEmpty()

        /** This phone's address for notifications, or null. */
        suspend fun pushAddress(context: Context): String? {
            if (BuildConfig.FIREBASE_APP_ID.isEmpty() || BuildConfig.FIREBASE_SENDER_ID.isEmpty() || !isAvailable) return null
            if (FirebaseApp.getApps(context).isEmpty()) {
                val options = FirebaseOptions.Builder().setApplicationId(BuildConfig.FIREBASE_APP_ID)
                    .setApiKey(BuildConfig.FIREBASE_API_KEY).setProjectId(BuildConfig.FIREBASE_PROJECT_ID)
                    .setGcmSenderId(BuildConfig.FIREBASE_SENDER_ID).build()
                FirebaseApp.initializeApp(context, options)
            }
            return suspendCancellableCoroutine { waiting ->
                FirebaseMessaging.getInstance().token.addOnCompleteListener { waiting.resume(if (it.isSuccessful) it.result else null) }
            }
        }
    }
}
