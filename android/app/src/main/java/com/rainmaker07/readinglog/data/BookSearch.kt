package com.rainmaker07.readinglog.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.rainmaker07.readinglog.model.FoundBook
import kotlinx.coroutines.delay
import org.json.JSONException
import java.io.IOException

/** Finds books as you type, and keeps what it found until the text changes. */
class BookSearch(private val pause: Long = 400, private val find: suspend (String) -> List<FoundBook> = OpenLibrary::search) {
    enum class Phase { IDLE, LOADING, DONE, FAILED }

    var text by mutableStateOf("")
    var results by mutableStateOf(emptyList<FoundBook>())
        private set
    var phase by mutableStateOf(Phase.IDLE)
        private set
    private var searched = ""

    /** Cancelled and started again each time the text changes. */
    suspend fun run() {
        val query = text.trim()
        if (query.length < 3) {
            results = emptyList()
            phase = Phase.IDLE
            return
        }
        // Coming back to the tab asks again, so keep what is already here.
        if (query == searched && phase == Phase.DONE) return
        delay(pause)
        phase = Phase.LOADING
        try {
            results = find(OpenLibrary.isbn(query)?.let { "isbn:$it" } ?: query)
            searched = query
            phase = Phase.DONE
        } catch (e: IOException) {
            fail()
        } catch (e: JSONException) {
            fail()
        }
    }

    private fun fail() {
        results = emptyList()
        phase = Phase.FAILED
    }
}
