package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.model.FoundBook
import com.rainmaker07.readinglog.model.Genre
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.IOException
import java.net.URLEncoder

/**
 * Audiobooks, from Audible's catalogue with Audnexus behind it. Neither needs a
 * key, and neither is promised to stay, so a failure here is never the end of a search.
 */
object Audible {
    suspend fun search(text: String): List<FoundBook> {
        val query = URLEncoder.encode(text, "UTF-8")
        try {
            val found = decode(
                Web.get(
                    "https://api.audible.com/1.0/catalog/products?keywords=$query&num_results=10&products_sort_by=Relevance" +
                        "&image_sizes=500&response_groups=product_desc,contributors,media,product_attrs,category_ladders",
                ).decodeToString(),
            )
            if (found.isNotEmpty()) return found
        } catch (e: IOException) {
            // Audnexus may still answer.
        } catch (e: JSONException) {
        }
        return decodeNexus(Web.get("https://api.audnex.us/books/search?q=$query").decodeToString())
    }

    fun decode(text: String): List<FoundBook> = JSONObject(text).getJSONArray("products").objects().mapNotNull { item ->
        val ladders = item.optJSONArray("category_ladders")?.objects().orEmpty()
        found(
            item, item.optInt("runtime_length_min"), item.optJSONObject("product_images")?.optString("500").orEmpty(),
            item.optString("release_date"), ladders.flatMap { it.names("ladder") },
        )
    }

    fun decodeNexus(text: String): List<FoundBook> = JSONArray(text).objects().mapNotNull { item ->
        // optInt also reads a length given as text, which some records do.
        found(item, item.optInt("runtimeLengthMin"), item.optString("image"), item.optString("releaseDate"), item.names("genres"))
    }

    /** Without a length it is not an audiobook that can be tracked. */
    private fun found(item: JSONObject, minutes: Int, image: String, released: String, genres: List<String>): FoundBook? {
        val title = item.optString("title")
        if (title.isEmpty() || minutes <= 0) return null
        return FoundBook(
            id = "audible:" + item.optString("asin"), title = title,
            author = item.optJSONArray("authors")?.optJSONObject(0)?.optString("name").orEmpty(), pages = 0,
            year = released.take(4).toIntOrNull(), coverUrl = image.ifEmpty { null },
            audioMinutes = minutes, genre = Genre.guess(genres), source = "Audible",
            language = item.optString("language").ifEmpty { null },
        )
    }

    private fun JSONArray.objects(): List<JSONObject> = List(length()) { optJSONObject(it) }.filterNotNull()
    private fun JSONObject.names(key: String): List<String> = optJSONArray(key)?.objects()?.map { it.optString("name") }.orEmpty()
}
