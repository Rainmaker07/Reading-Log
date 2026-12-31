package com.rainmaker07.readinglog.data

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import com.rainmaker07.readinglog.model.Book
import com.rainmaker07.readinglog.model.BookFormat
import com.rainmaker07.readinglog.model.BookStatus
import com.rainmaker07.readinglog.model.CoverColor
import com.rainmaker07.readinglog.model.Entry
import com.rainmaker07.readinglog.model.Genre
import com.rainmaker07.readinglog.model.Log
import com.rainmaker07.readinglog.model.ReadingSettings
import com.rainmaker07.readinglog.model.Session
import java.time.LocalDate

/** Keeps the log on the phone. Each save writes only what changed, all of it or none of it. */
class Database(context: Context, name: String? = "readinglog.db") : SQLiteOpenHelper(context, name, null, 4) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """CREATE TABLE book (id TEXT PRIMARY KEY, title TEXT NOT NULL, author TEXT NOT NULL,
               totalPages INTEGER NOT NULL, currentPage INTEGER NOT NULL, color INTEGER NOT NULL, status TEXT NOT NULL,
               addedAt INTEGER NOT NULL, finishedAt INTEGER, targetDate TEXT, format TEXT NOT NULL,
               audioLength INTEGER NOT NULL, audioPosition INTEGER NOT NULL, speed REAL NOT NULL, cover TEXT, genre TEXT,
               isbn TEXT, rating REAL NOT NULL DEFAULT 0, review TEXT NOT NULL DEFAULT '', needsDetails INTEGER NOT NULL DEFAULT 0, pastFinishes TEXT NOT NULL DEFAULT '', rereadFrom INTEGER)""",
        )
        db.execSQL(
            """CREATE TABLE entry (id TEXT PRIMARY KEY, date INTEGER NOT NULL, addedAt INTEGER NOT NULL,
               pages INTEGER NOT NULL, seconds INTEGER NOT NULL, note TEXT NOT NULL, color INTEGER NOT NULL,
               finishedBook INTEGER NOT NULL, isAudio INTEGER NOT NULL, audioAdvance INTEGER NOT NULL, bookId TEXT,
               isQuote INTEGER NOT NULL DEFAULT 0, quotePage INTEGER NOT NULL DEFAULT 0, day TEXT,
               movesBook INTEGER NOT NULL DEFAULT 1)""",
        )
        db.execSQL("CREATE TABLE state (name TEXT PRIMARY KEY, value TEXT NOT NULL)")
    }

    override fun onUpgrade(db: SQLiteDatabase, from: Int, to: Int) {
        if (from < 2) db.execSQL("ALTER TABLE book ADD COLUMN genre TEXT")
        if (from < 3) {
            db.execSQL("ALTER TABLE book ADD COLUMN isbn TEXT")
            db.execSQL("ALTER TABLE book ADD COLUMN rating REAL NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE book ADD COLUMN review TEXT NOT NULL DEFAULT ''")
            db.execSQL("ALTER TABLE book ADD COLUMN needsDetails INTEGER NOT NULL DEFAULT 0")
        }
        if (from < 4) {
            db.execSQL("ALTER TABLE book ADD COLUMN pastFinishes TEXT NOT NULL DEFAULT ''")
            db.execSQL("ALTER TABLE entry ADD COLUMN isQuote INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE entry ADD COLUMN quotePage INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE book ADD COLUMN rereadFrom INTEGER")
            db.execSQL("ALTER TABLE entry ADD COLUMN day TEXT")
            db.execSQL("ALTER TABLE entry ADD COLUMN movesBook INTEGER NOT NULL DEFAULT 1")
        }
    }

    fun load(): Pair<Log, Session?> {
        val db = readableDatabase
        val log = Log(
            books = db.rows("SELECT * FROM book ORDER BY addedAt") { it.book() },
            entries = db.rows("SELECT * FROM entry ORDER BY addedAt") { it.entry() },
            settings = ReadingSettings.fromJson(db.state("settings")),
        )
        return log to Session.fromJson(db.state("session"))
    }

    fun save(old: Log, new: Log, session: Session?) {
        val db = writableDatabase
        db.beginTransaction()
        try {
            db.sync("book", old.books, new.books, { it.id }, { it.values() })
            db.sync("entry", old.entries, new.entries, { it.id }, { it.values() })
            db.put("settings", new.settings.toJson())
            if (session == null) db.delete("state", "name = 'session'", null) else db.put("session", session.toJson())
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    private fun <T : Any> SQLiteDatabase.sync(table: String, old: List<T>, new: List<T>, id: (T) -> String, values: (T) -> ContentValues) {
        if (old === new) return
        val before = old.associateByTo(HashMap(), id)
        for (row in new) if (before.remove(id(row)) != row) insertWithOnConflict(table, null, values(row), SQLiteDatabase.CONFLICT_REPLACE).also {
            check(it != -1L) { "Could not save to $table" }
        }
        // Whatever is left was not in the new list.
        for (gone in before.keys) delete(table, "id = ?", arrayOf(gone))
    }

    private fun SQLiteDatabase.put(name: String, value: String) {
        val row = ContentValues().apply { put("name", name); put("value", value) }
        insertWithOnConflict("state", null, row, SQLiteDatabase.CONFLICT_REPLACE)
    }

    private fun SQLiteDatabase.state(name: String): String? =
        rawQuery("SELECT value FROM state WHERE name = ?", arrayOf(name)).use { if (it.moveToFirst()) it.getString(0) else null }

    private fun <T> SQLiteDatabase.rows(query: String, read: (Cursor) -> T): List<T> =
        rawQuery(query, null).use { cursor -> buildList { while (cursor.moveToNext()) add(read(cursor)) } }

    private fun Cursor.at(name: String) = getColumnIndexOrThrow(name)
    private fun Cursor.text(name: String): String = getString(at(name))
    private fun Cursor.int(name: String): Int = getInt(at(name))
    private fun Cursor.long(name: String): Long = getLong(at(name))
    private fun Cursor.textOrNull(name: String): String? = at(name).let { if (isNull(it)) null else getString(it) }
    private fun Cursor.longOrNull(name: String): Long? = at(name).let { if (isNull(it)) null else getLong(it) }

    private fun Cursor.book() = Book(
        id = text("id"), title = text("title"), author = text("author"),
        totalPages = int("totalPages"), currentPage = int("currentPage"), color = CoverColor.of(int("color")),
        status = text("status").let { name -> BookStatus.entries.firstOrNull { it.name == name } } ?: BookStatus.READING,
        addedAt = long("addedAt"), finishedAt = longOrNull("finishedAt"), targetDate = textOrNull("targetDate")?.let(LocalDate::parse),
        format = text("format").let { name -> BookFormat.entries.firstOrNull { it.name == name } } ?: BookFormat.PRINT,
        audioLength = int("audioLength"), audioPosition = int("audioPosition"), speed = getDouble(at("speed")), cover = textOrNull("cover"),
        genre = Genre.named(textOrNull("genre")),
        isbn = textOrNull("isbn"), rating = getDouble(at("rating")), review = text("review"), needsDetails = int("needsDetails") != 0,
        pastFinishes = text("pastFinishes").split(',').mapNotNull { it.toLongOrNull() }, rereadFrom = longOrNull("rereadFrom"),
    )

    private fun Book.values() = ContentValues().apply {
        put("id", id); put("title", title); put("author", author)
        put("totalPages", totalPages); put("currentPage", currentPage); put("color", color.ordinal); put("status", status.name)
        put("addedAt", addedAt); put("finishedAt", finishedAt); put("targetDate", targetDate?.toString()); put("format", format.name)
        put("audioLength", audioLength); put("audioPosition", audioPosition); put("speed", speed); put("cover", cover); put("genre", genre?.name)
        put("isbn", isbn); put("rating", rating); put("review", review); put("needsDetails", needsDetails)
        put("pastFinishes", pastFinishes.joinToString(",")); put("rereadFrom", rereadFrom)
    }

    private fun Cursor.entry() = Entry(
        id = text("id"), date = long("date"), addedAt = long("addedAt"), pages = int("pages"), seconds = int("seconds"),
        note = text("note"), color = CoverColor.of(int("color")), finishedBook = int("finishedBook") != 0,
        isAudio = int("isAudio") != 0, audioAdvance = int("audioAdvance"), bookId = textOrNull("bookId"),
        isQuote = int("isQuote") != 0, quotePage = int("quotePage"),
        day = textOrNull("day")?.let(LocalDate::parse), movesBook = int("movesBook") != 0,
    )

    private fun Entry.values() = ContentValues().apply {
        put("id", id); put("date", date); put("addedAt", addedAt); put("pages", pages); put("seconds", seconds); put("note", note)
        put("color", color.ordinal); put("finishedBook", finishedBook); put("isAudio", isAudio); put("audioAdvance", audioAdvance)
        put("bookId", bookId); put("isQuote", isQuote); put("quotePage", quotePage)
        put("day", day?.toString()); put("movesBook", movesBook)
    }
}
