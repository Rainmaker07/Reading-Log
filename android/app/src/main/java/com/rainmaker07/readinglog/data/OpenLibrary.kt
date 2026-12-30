package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.model.FoundBook
import com.rainmaker07.readinglog.model.Genre
import org.json.JSONObject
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

    suspend fun search(text: String): List<FoundBook> = search(text, SearchLanguage.ANY)

    suspend fun search(text: String, language: SearchLanguage): List<FoundBook> {
        // An ISBN names one edition, whatever its language.
        val words = if (language.libraryCode == null || text.startsWith("isbn:")) text else "$text language:${language.libraryCode}"
        val query = URLEncoder.encode(words, "UTF-8")
        val fields = "key,title,author_name,number_of_pages_median,first_publish_year,cover_i,subject"
        return decode(Web.get("https://openlibrary.org/search.json?q=$query&limit=20&fields=$fields").decodeToString())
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
                genre = Genre.guess(doc.optJSONArray("subject")?.let { all -> List(all.length()) { all.optString(it) } }.orEmpty()),
            )
        }.distinctBy { it.id }
    }

    /** The cover's image file, or null if there is none or it can't be reached. */
    suspend fun cover(id: Long, isLarge: Boolean): ByteArray? = Web.picture(coverUrl(id, isLarge))

    fun coverUrl(id: Long, isLarge: Boolean) = "https://covers.openlibrary.org/b/id/$id-${if (isLarge) "L" else "M"}.jpg"

    /** Covers of a book's editions, as their numbers. */
    suspend fun editionCovers(title: String, author: String): List<Long> {
        val query = "title=" + URLEncoder.encode(title, "UTF-8") + "&author=" + URLEncoder.encode(author, "UTF-8")
        val docs = JSONObject(Web.get("https://openlibrary.org/search.json?$query&limit=1&fields=key").decodeToString()).getJSONArray("docs")
        val work = docs.optJSONObject(0)?.optString("key")?.takeIf { it.startsWith("/works/") } ?: return emptyList()
        return decodeEditions(Web.get("https://openlibrary.org$work/editions.json?limit=40").decodeToString())
    }

    fun decodeEditions(text: String): List<Long> {
        val entries = JSONObject(text).getJSONArray("entries")
        return List(entries.length()) { entries.getJSONObject(it).optJSONArray("covers")?.optLong(0) ?: 0 }
            .filter { it > 0 }.distinct().take(12)
    }
}
