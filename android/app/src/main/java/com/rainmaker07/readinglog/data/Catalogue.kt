package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.model.FoundBook
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import org.json.JSONException
import java.io.IOException
import java.text.Normalizer

/** Google Books and Open Library together. Google's books come first, and each is filled in from the other. */
object Catalogue {
    suspend fun search(text: String, language: SearchLanguage): List<FoundBook> =
        search(text, { GoogleBooks.search(it, language) }, { OpenLibrary.search(it, language) })

    suspend fun search(
        text: String,
        first: suspend (String) -> List<FoundBook> = { GoogleBooks.search(it) },
        second: suspend (String) -> List<FoundBook> = { OpenLibrary.search(it) },
    ): List<FoundBook> = coroutineScope {
        // Google may be over its daily limit, which is not worth mentioning.
        val asked = async { attempt { first(text) } }
        val also = async { attempt { second(text) } }
        val google = asked.await().getOrDefault(emptyList())
        val open = also.await()
        // Nothing found is only an answer if a catalogue could be reached.
        if (google.isEmpty()) open.getOrThrow()
        merge(google + open.getOrDefault(emptyList()))
    }

    /** Keeps a failure as a value, so one catalogue can't cancel the other. */
    private suspend fun attempt(search: suspend () -> List<FoundBook>): Result<List<FoundBook>> = try {
        Result.success(search())
    } catch (e: IOException) {
        Result.failure(e)
    } catch (e: JSONException) {
        Result.failure(e)
    }

    /** One row for each book, keeping the place of the first and whatever the others add. */
    fun merge(found: List<FoundBook>): List<FoundBook> {
        val books = LinkedHashMap<String, FoundBook>()
        for (book in found) {
            val key = key(book)
            val kept = books[key]
            books[key] = if (kept == null) book else kept.copy(
                // Open Library keeps larger covers, and the year a book first came out.
                coverId = kept.coverId ?: book.coverId,
                coverUrl = kept.coverUrl ?: book.coverUrl,
                pages = if (kept.pages > 0) kept.pages else book.pages,
                genre = kept.genre ?: book.genre,
                year = listOfNotNull(kept.year, book.year).minOrNull(),
            )
        }
        return books.values.toList()
    }

    /** The title without a subtitle or series, and the author's last name. */
    private fun key(book: FoundBook): String {
        fun plain(text: String) = Normalizer.normalize(text, Normalizer.Form.NFD).lowercase().filter { it.isLetterOrDigit() }
        val title = book.title.takeWhile { it != ':' && it != '(' }
        return plain(title) + "|" + plain(book.author.substringAfterLast(' '))
    }
}
