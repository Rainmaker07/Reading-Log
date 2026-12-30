package com.rainmaker07.readinglog.data

import com.rainmaker07.readinglog.model.FoundBook

/** The language search results come in. English unless you choose another. */
enum class SearchLanguage(val code: String, val title: String, val libraryCode: String?) {
    ENGLISH("en", "English", "eng"), GERMAN("de", "German", "ger"), FRENCH("fr", "French", "fre"), SPANISH("es", "Spanish", "spa"),
    ITALIAN("it", "Italian", "ita"), DUTCH("nl", "Dutch", "dut"), PORTUGUESE("pt", "Portuguese", "por"),
    SWEDISH("sv", "Swedish", "swe"), DANISH("da", "Danish", "dan"), NORWEGIAN("no", "Norwegian", "nor"), ANY("", "Any language", null);

    /** Leaves out books known to be in another language. */
    fun filter(books: List<FoundBook>): List<FoundBook> =
        if (this == ANY) books else books.filter { it.language?.equals(title, ignoreCase = true) ?: true }

    companion object {
        fun of(code: String) = entries.firstOrNull { it.code == code } ?: ENGLISH
    }
}
