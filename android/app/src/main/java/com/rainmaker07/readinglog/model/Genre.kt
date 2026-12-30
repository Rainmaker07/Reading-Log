package com.rainmaker07.readinglog.model

import com.rainmaker07.readinglog.art.IconData
import com.rainmaker07.readinglog.art.IconLayer

enum class Genre(val title: String) {
    MYSTERY("Mystery"), FANTASY("Fantasy"), SCIFI("Sci-fi"), ROMANCE("Romance"), HISTORY("History"),
    POETRY("Poetry"), BIOGRAPHY("Biography"), SCIENCE("Ideas"), CLASSICS("Classics");

    val picture: List<IconLayer>
        get() = when (this) {
            MYSTERY -> IconData.mystery
            FANTASY -> IconData.fantasy
            SCIFI -> IconData.scifi
            ROMANCE -> IconData.romance
            HISTORY -> IconData.history
            POETRY -> IconData.poetry
            BIOGRAPHY -> IconData.biography
            SCIENCE -> IconData.science
            CLASSICS -> IconData.classics
        }

    companion object {
        fun named(name: String?): Genre? = entries.firstOrNull { it.name == name }

        /** Catalogues describe books in their own words. The most telling ones are looked for first. */
        private val words = listOf(
            MYSTERY to listOf("mystery", "detective", "crime", "thriller", "suspense"),
            SCIFI to listOf("science fiction", "sci-fi", "dystopia"),
            FANTASY to listOf("fantasy", "fairy tale", "magic"),
            ROMANCE to listOf("romance", "love stories"),
            POETRY to listOf("poetry", "poems"),
            BIOGRAPHY to listOf("biography", "autobiography", "memoir"),
            CLASSICS to listOf("classic"),
            HISTORY to listOf("history", "historical"),
            SCIENCE to listOf("popular science", "philosophy", "psychology", "self-help", "business", "science & "),
        )

        /** The genre that most subjects point to, the earlier one if two are level. */
        fun guess(subjects: List<String>): Genre? {
            val lower = subjects.map { it.lowercase() }
            var best: Genre? = null
            var most = 0
            for ((genre, known) in words) {
                val count = lower.count { subject -> known.any { it in subject } }
                if (count > most) {
                    best = genre
                    most = count
                }
            }
            return best
        }
    }
}
