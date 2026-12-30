package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.FoundBook
import org.json.JSONException
import java.io.IOException

/** Looks up an imported book: the edition with its ISBN, then any with its title and author. */
object CoverSearch {
    data class Found(val books: List<FoundBook>, val covers: List<String>, val wasRefused: Boolean)

    private val SERIES = Regex("""\s*\([^()]*#[^()]*\)\s*$""")

    /** Goodreads adds the series, as in "Dune (Dune, #1)", which finds nothing. */
    fun plainTitle(title: String) = title.replace(SERIES, "").substringBefore(':').replace("\"", "").trim()

    fun matches(found: FoundBook, title: String, author: String): Boolean {
        fun plain(text: String) = text.lowercase().takeWhile { it != ':' && it != '(' }.filter { it.isLetterOrDigit() }
        val surname = author.trim().substringAfterLast(' ')
        return plain(title).isNotEmpty() && plain(found.title) == plain(title) &&
            (surname.isEmpty() || found.author.contains(surname, ignoreCase = true))
    }

    suspend fun search(
        book: Book,
        google: suspend (String) -> List<FoundBook> = { GoogleBooks.search(it) },
        open: suspend (String) -> List<FoundBook> = { OpenLibrary.search(it) },
    ): Found {
        val title = plainTitle(book.title)
        val surname = book.author.trim().substringAfterLast(' ')
        val first = mutableListOf<FoundBook>()
        val second = mutableListOf<FoundBook>()
        var wasRefused = false
        // An edition often has no cover of its own, so the second search is not only for books without an ISBN.
        try {
            book.isbn?.let { first += google("isbn:$it") }
            if (first.none { it.hasCover }) {
                val words = "intitle:\"$title\"" + if (surname.isEmpty()) "" else " inauthor:\"$surname\""
                first += google(words).filter { matches(it, book.title, book.author) }
            }
        } catch (e: IOException) {
            wasRefused = true
        } catch (e: JSONException) {
            wasRefused = true
        }
        try {
            book.isbn?.let { second += open("isbn:$it") }
            if (second.none { it.hasCover }) second += open("$title ${book.author}").filter { matches(it, book.title, book.author) }
        } catch (e: IOException) {
            if (first.isEmpty()) throw e
        } catch (e: JSONException) {
            if (first.isEmpty()) throw e
        }
        // Google's pictures first, then Open Library's.
        val covers = first.mapNotNull { it.coverUrl } + second.mapNotNull { book -> book.coverId?.let { OpenLibrary.coverUrl(it, isLarge = true) } }
        return Found(first + second, covers, wasRefused)
    }
}
