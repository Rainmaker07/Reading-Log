package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.BuildConfig
import com.rainmaker07.readinglog.model.FoundBook
import com.rainmaker07.readinglog.model.Genre
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.URLEncoder

/** Google Books, for builds made with a key. */
object GoogleBooks {
    /** Fails like any catalogue that can't be asked. Without a key it simply has nothing. */
    suspend fun search(text: String): List<FoundBook> = search(text, SearchLanguage.ANY)

    suspend fun search(text: String, language: SearchLanguage): List<FoundBook> {
        if (BuildConfig.GOOGLE_BOOKS_KEY.isEmpty()) return emptyList()
        val query = URLEncoder.encode(text, "UTF-8")
        // An ISBN names one edition, whatever its language.
        val only = if (language == SearchLanguage.ANY || text.startsWith("isbn:")) "" else "&langRestrict=${language.code}"
        return decodeBooks(Web.get("https://www.googleapis.com/books/v1/volumes?q=$query&maxResults=20$only&key=${BuildConfig.GOOGLE_BOOKS_KEY}").decodeToString())
    }

    fun decodeBooks(text: String): List<FoundBook> {
        val items = JSONObject(text).optJSONArray("items") ?: return emptyList()
        return List(items.length()) { i ->
            val item = items.getJSONObject(i)
            val info = item.getJSONObject("volumeInfo")
            FoundBook(
                id = "google:" + item.getString("id"),
                title = info.optString("title").ifEmpty { "Untitled" },
                author = info.optJSONArray("authors")?.optString(0).orEmpty(),
                pages = info.optInt("pageCount"),
                year = info.optString("publishedDate").take(4).toIntOrNull(),
                coverUrl = info.optJSONObject("imageLinks")?.optString("thumbnail")?.takeIf { it.isNotEmpty() }?.let(::clean),
                genre = Genre.guess(info.optJSONArray("categories")?.let { all -> List(all.length()) { all.optString(it) } }.orEmpty()),
                source = "Google Books",
            )
        }
    }

    /** Covers are listed as http, with a drawn page corner. */
    private fun clean(address: String) = address.replace("http://", "https://").replace("&edge=curl", "")

    suspend fun covers(title: String, author: String): List<String> {
        if (BuildConfig.GOOGLE_BOOKS_KEY.isEmpty()) return emptyList()
        val query = URLEncoder.encode("$title $author", "UTF-8")
        return try {
            decode(Web.get("https://www.googleapis.com/books/v1/volumes?q=$query&maxResults=10&key=${BuildConfig.GOOGLE_BOOKS_KEY}").decodeToString())
        } catch (e: IOException) {
            emptyList()
        } catch (e: JSONException) {
            emptyList()
        }
    }

    fun decode(text: String): List<String> {
        val items = JSONObject(text).optJSONArray("items") ?: return emptyList()
        return List(items.length()) { i ->
            items.getJSONObject(i).optJSONObject("volumeInfo")?.optJSONObject("imageLinks")?.optString("thumbnail").orEmpty()
        }.filter { it.isNotEmpty() }.map(::clean)
    }
}
