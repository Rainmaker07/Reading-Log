package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.model.FoundBook
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/** Book details from Open Library, a free catalogue that needs no account. */
object OpenLibrary {
    /** The bare ISBN if the text is one, with or without dashes. */
    fun isbn(text: String): String? {
        val bare = text.uppercase().filter { !it.isWhitespace() && it != '-' }
        if (!bare.removeSuffix("X").all { it in '0'..'9' }) return null
        return when {
            bare.length == 10 -> bare
            // Book numbers start with 978 or 979. Others on a cover are prices or shop codes.
            bare.length == 13 && !bare.endsWith("X") && (bare.startsWith("978") || bare.startsWith("979")) -> bare
            else -> null
        }
    }

    suspend fun search(text: String): List<FoundBook> {
        val query = URLEncoder.encode(text, "UTF-8")
        val fields = "key,title,author_name,number_of_pages_median,first_publish_year,cover_i"
        return decode(get("https://openlibrary.org/search.json?q=$query&limit=20&fields=$fields").decodeToString())
    }

    fun decode(text: String): List<FoundBook> {
        val docs = JSONObject(text).getJSONArray("docs")
        return List(docs.length()) { i ->
            val doc = docs.getJSONObject(i)
            FoundBook(
                id = doc.getString("key"),
                title = doc.optString("title").ifEmpty { "Untitled" },
                author = doc.optJSONArray("author_name")?.optString(0).orEmpty(),
                pages = doc.optInt("number_of_pages_median"),
                year = if (doc.has("first_publish_year")) doc.optInt("first_publish_year") else null,
                coverId = if (doc.has("cover_i")) doc.optLong("cover_i") else null,
            )
        }.distinctBy { it.id }
    }

    /** The cover's image file, or null if there is none or it can't be reached. */
    suspend fun cover(id: Long, isLarge: Boolean): ByteArray? = try {
        get("https://covers.openlibrary.org/b/id/$id-${if (isLarge) "L" else "M"}.jpg")
    } catch (e: IOException) {
        null
    }

    private suspend fun get(address: String): ByteArray = withContext(Dispatchers.IO) {
        val connection = URL(address).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 15_000
            connection.readTimeout = 15_000
            connection.setRequestProperty("User-Agent", "ReadingLog")
            if (connection.responseCode != 200) throw IOException("Open Library answered ${connection.responseCode}")
            connection.inputStream.use { it.readBytes() }
        } finally {
            connection.disconnect()
        }
    }
}
