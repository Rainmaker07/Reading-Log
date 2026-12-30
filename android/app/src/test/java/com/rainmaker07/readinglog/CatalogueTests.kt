package com.rainmaker07.readinglog

import com.rainmaker07.readinglog.data.Catalogue
import com.rainmaker07.readinglog.model.FoundBook
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.IOException

class CatalogueTests {
    @Test fun googleComesFirstAndOpenLibraryFillsTheGaps() = runTest {
        val google = FoundBook("g", "Emma", "Jane Austen", 0, year = 2003)
        val same = FoundBook("o", "Emma: A Novel", "Austen", 474, year = 1815, coverId = 7)
        val other = FoundBook("p", "Persuasion", "Jane Austen", 249)
        val found = Catalogue.search("x", { listOf(google) }, { listOf(other, same) })
        assertEquals(listOf("g", "p"), found.map { it.id })
        assertEquals(474, found[0].pages)
        assertEquals(7L, found[0].coverId)
        assertEquals(1815, found[0].year)
    }

    @Test fun eitherCanAnswerAlone() = runTest {
        val book = FoundBook("g", "G", "", 0)
        val offline: suspend (String) -> List<FoundBook> = { throw IOException() }
        assertEquals(listOf(book), Catalogue.search("x", offline, { listOf(book) }))
        assertEquals(listOf(book), Catalogue.search("x", { listOf(book) }, offline))
        assertEquals(emptyList<FoundBook>(), Catalogue.search("x", offline, { emptyList() }))
        assertTrue(runCatching { Catalogue.search("x", offline, offline) }.isFailure)
    }
}
