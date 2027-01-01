package com.rainmaker07.readinglog

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import androidx.test.platform.app.InstrumentationRegistry
import com.rainmaker07.readinglog.data.Database
import com.rainmaker07.readinglog.model.BookStatus
import org.junit.Assert.assertEquals
import org.junit.Test

/** The log someone already has must survive updating the app. */
class UpgradeTests {
    /** The database as version 3 of it was made. */
    private class Old(context: Context, name: String) : SQLiteOpenHelper(context, name, null, 3) {
        override fun onCreate(db: SQLiteDatabase) {
            db.execSQL(
                """CREATE TABLE book (id TEXT PRIMARY KEY, title TEXT NOT NULL, author TEXT NOT NULL,
                   totalPages INTEGER NOT NULL, currentPage INTEGER NOT NULL, color INTEGER NOT NULL, status TEXT NOT NULL,
                   addedAt INTEGER NOT NULL, finishedAt INTEGER, targetDate TEXT, format TEXT NOT NULL,
                   audioLength INTEGER NOT NULL, audioPosition INTEGER NOT NULL, speed REAL NOT NULL, cover TEXT, genre TEXT,
                   isbn TEXT, rating REAL NOT NULL DEFAULT 0, review TEXT NOT NULL DEFAULT '', needsDetails INTEGER NOT NULL DEFAULT 0)""",
            )
            db.execSQL(
                """CREATE TABLE entry (id TEXT PRIMARY KEY, date INTEGER NOT NULL, addedAt INTEGER NOT NULL,
                   pages INTEGER NOT NULL, seconds INTEGER NOT NULL, note TEXT NOT NULL, color INTEGER NOT NULL,
                   finishedBook INTEGER NOT NULL, isAudio INTEGER NOT NULL, audioAdvance INTEGER NOT NULL, bookId TEXT)""",
            )
            db.execSQL("CREATE TABLE state (name TEXT PRIMARY KEY, value TEXT NOT NULL)")
        }

        override fun onUpgrade(db: SQLiteDatabase, from: Int, to: Int) {}
    }

    @Test fun theLogSurvivesAnUpdate() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val name = "upgrade-test.db"
        context.deleteDatabase(name)
        Old(context, name).use {
            val db = it.writableDatabase
            db.execSQL("INSERT INTO book VALUES ('b', 'Emma', 'Jane Austen', 474, 120, 0, 'READING', 1, NULL, NULL, 'PRINT', 0, 0, 1.0, NULL, NULL, NULL, 4.0, 'Good', 0)")
            db.execSQL("INSERT INTO entry VALUES ('e', 2, 2, 30, 600, 'Hm', 0, 0, 0, 0, 'b')")
        }
        Database(context, name).use { database ->
            val log = database.load().first
            val book = log.books.single()
            assertEquals("Emma", book.title)
            assertEquals(120, book.currentPage)
            assertEquals(BookStatus.READING, book.status)
            assertEquals(4.0, book.rating, 0.0)
            val entry = log.entries.single()
            assertEquals(30, entry.pages)
            assertEquals(true, entry.movesBook)
            // And it can be saved again.
            database.save(log, log.copy(entries = emptyList()), null)
            assertEquals(0, database.load().first.entries.size)
        }
        context.deleteDatabase(name)
    }
}
