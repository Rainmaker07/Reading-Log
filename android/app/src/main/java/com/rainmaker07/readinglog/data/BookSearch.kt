package com.rainmaker07.readinglog.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.rainmaker07.readinglog.model.FoundBook
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import org.json.JSONException
import java.io.IOException

/** Finds books as you type, and keeps what it found until the text changes. */
class BookSearch(
    private val pause: Long = 400,
    private val listen: (suspend (String) -> List<FoundBook>)? = null,
    private val find: suspend (String) -> List<FoundBook> = { Catalogue.search(it) },
) {
    enum class Phase { IDLE, LOADING, DONE, FAILED }

    var text by mutableStateOf("")
    var results by mutableStateOf(emptyList<FoundBook>())
        private set
    var audiobooks by mutableStateOf(emptyList<FoundBook>())
        private set
    var phase by mutableStateOf(Phase.IDLE)
        private set
    private var searched = ""

    /** Asks again for the same words next time, after the language changed. */
    fun forget() {
        searched = ""
    }

    /** Cancelled and started again each time the text changes. */
    suspend fun run() {
        val query = text.trim()
        if (query.length < 3) {
            results = emptyList()
            audiobooks = emptyList()
            phase = Phase.IDLE
            return
        }
        // Coming back to the tab asks again, so keep what is already here.
        if (query == searched && phase == Phase.DONE) return
        delay(pause)
        phase = Phase.LOADING
        val isbn = OpenLibrary.isbn(query)
        // Audiobooks are searched for alongside. An ISBN means nothing to them, so they wait for the title.
        coroutineScope {
            val heard = if (isbn == null) async { quietly(query) } else null
            val found = try {
                find(isbn?.let { "isbn:$it" } ?: query)
            } catch (e: IOException) {
                null
            } catch (e: JSONException) {
                null
            }
            val book = found?.firstOrNull()
            audiobooks = heard?.await() ?: if (book != null) quietly("${book.title} ${book.author}".trim()) else emptyList()
            results = found.orEmpty()
            if (found == null && audiobooks.isEmpty()) {
                phase = Phase.FAILED
            } else {
                searched = query
                phase = Phase.DONE
            }
        }
    }

    /** No audiobooks is a fine answer. */
    private suspend fun quietly(query: String): List<FoundBook> = try {
        listen?.invoke(query).orEmpty()
    } catch (e: IOException) {
        emptyList()
    } catch (e: JSONException) {
        emptyList()
    }
}
