package com.rainmaker07.readinglog

import com.rainmaker07.readinglog.model.*
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate

class ImportTests {
    private val goodreads = """
        Title,Author,ISBN,ISBN13,My Rating,Binding,Number of Pages,Date Read,Date Added,Exclusive Shelf,My Review
        "Dune (Dune, #1)",Frank  Herbert,="0441172717",="9780441172719",5,Paperback,687,2024/03/09,2024/01/02,read,"Loved it.<br/>Twice &amp; again"
        Emma,Jane Austen,="",="",0,Audible Audio,,,2024/02/02,currently-reading,
        Ulysses,James Joyce,="",="",1,Hardcover,783,,2024/02/03,did-not-finish,
    """.trimIndent()

    @Test fun readsQuotesCommasAndLineBreaks() =
        assertEquals(listOf(listOf("a", "b"), listOf("x, \"y\"", "one\ntwo"), listOf("last", "")), Csv.split("\uFEFFa,b\r\n\"x, \"\"y\"\"\",\"one\ntwo\"\r\nlast,"))

    @Test fun readsGoodreads() {
        val books = BookImport.of(goodreads)!!
        assertEquals("Goodreads", books.source)
        assertEquals(BookStatus.STOPPED, books.items.single { it.title == "Ulysses" }.status)
        val dune = books.items[0]
        assertEquals("9780441172719", dune.isbn)
        assertEquals("Frank Herbert", dune.author)
        assertEquals("Loved it.\nTwice & again", dune.review)
        assertEquals(LocalDate.of(2024, 3, 9), dune.finished)
        assertTrue(books.items[1].isAudio)
    }

    @Test fun readsStoryGraph() {
        val books = BookImport.of("Title,Authors,ISBN/UID,Format,Read Status,Dates Read,Star Rating\n" +
            "Emma,\"Jane Austen, Someone\",9780141439587,paperback,read,\"2020/01/02-2020/02/03, 2024/05/01-2024/05/06\",4.25")!!
        assertEquals("StoryGraph", books.source)
        assertEquals("Jane Austen", books.items.single().author)
        assertEquals(LocalDate.of(2024, 5, 6), books.items.single().finished)
    }

    @Test fun otherFilesAreRefused() {
        assertNull(BookImport.of("name,price\nMilk,2"))
        assertNull(BookImport.of(""))
    }

    @Test fun theSameBookWrittenDifferentlyIsTakenOnce() {
        val shelf = BookShelf()
        assertTrue(shelf.add("The Hobbit (Middle-earth, #0)", "J.R.R. Tolkien", null))
        assertFalse(shelf.add("The Hobbit", "J. R. R. Tolkien", "9780261102217"))
        assertFalse(shelf.add("There and Back Again", "Tolkien", "9780261102217"))
        assertTrue(shelf.add("Sapiens: A Brief History", "Yuval Noah Harari", null))
        assertFalse(shelf.add("Sapiens", "Yuval Noah Harari", null))
        assertTrue(shelf.add("Star Wars: Thrawn", "Timothy Zahn", null))
        assertTrue(shelf.add("Star Wars: Outbound Flight", "Timothy Zahn", null))
    }

    @Test fun importingTwiceAddsNothingAndEarnsNothing() {
        val books = BookImport.of(goodreads)!!
        val log = Log().importing(books.new(emptyList()))
        assertEquals(3, log.books.size)
        assertEquals(emptyList<BookImport.Item>(), books.new(log.books))
        assertEquals(687, log.books.first { it.title.startsWith("Dune") }.currentPage)
    }
}
