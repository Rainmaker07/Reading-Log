package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.BuildConfig
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.URLEncoder

/** Extra covers from Google Books, for builds made with a key. */
object GoogleBooks {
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
        }.filter { it.isNotEmpty() }.map { it.replace("http://", "https://").replace("&edge=curl", "") }
    }
}
