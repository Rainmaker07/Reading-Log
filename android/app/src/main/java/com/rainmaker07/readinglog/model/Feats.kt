package com.rainmaker07.readinglog.model

import com.rainmaker07.readinglog.art.Picture
import com.rainmaker07.readinglog.art.Unlock
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit

/**
 * How far along you are with the pictures earned by how you read.
 * Late nights, early mornings and December days count from when the challenges began.
 */
fun Log.featProgress(zone: ZoneId): Map<Picture, Int> {
    val since = settings.featsSince ?: System.currentTimeMillis()
    fun at(millis: Long) = Instant.ofEpochMilli(millis).atZone(zone)
    val readings = entries.filter { it.isReading }
    val new = readings.filter { it.addedAt >= since }

    // The small hours belong to the night before.
    val nights = new.filter { at(it.date).hour >= 22 || at(it.date).hour < 4 }.map { at(it.date).minusHours(4).toLocalDate() }.toSet()
    val mornings = new.filter { at(it.date).hour in 4..7 }.map { at(it.date).toLocalDate() }.toSet()
    val decembers = new.map { it.dayIn(zone) }.filter { it.monthValue == 12 }.toSet().groupBy(LocalDate::getYear)

    val byBook = readings.groupBy { it.bookId }
    val isSlow = books.any { book ->
        var previous = Long.MIN_VALUE
        book.finishes.any { finish ->
            val first = byBook[book.id].orEmpty().map { it.date }.filter { it > previous && it <= finish }.minOrNull()
            previous = finish
            first != null && ChronoUnit.DAYS.between(at(first), at(finish)) >= 60
        }
    }
    val cameBack = books.any { book ->
        val gaveUp = settings.stoppedBooks[book.id] ?: return@any false
        book.finishes.any { it.toDay(zone) >= gaveUp.toDay(zone) }
    }
    fun finished(genre: Genre) = books.count { it.genre == genre && it.finishes.isNotEmpty() }

    return mapOf(
        Picture.BAT to nights.size,
        Picture.ROOSTER to mornings.size,
        Picture.WHALE to entries.filter { it.isAudio }.sumOf { it.seconds } / 3600,
        Picture.TORTOISE to if (isSlow) 1 else 0,
        Picture.KANGAROO to if (cameBack) 1 else 0,
        Picture.RAVEN to finished(Genre.MYSTERY),
        Picture.UNICORN to finished(Genre.FANTASY),
        Picture.OCTOPUS to finished(Genre.SCIFI),
        Picture.SQUIRREL to entries.count { it.isQuote },
        Picture.POLAR_BEAR to (decembers.values.maxOfOrNull { it.size } ?: 0),
    )
}

fun earnedFeats(done: Map<Picture, Int>): Set<Picture> =
    done.filter { (picture, count) -> (picture.unlock as? Unlock.Feat)?.let { count >= it.goal } == true }.keys

/** Remembers what can't be worked out from the log later on. */
fun Log.notingFeats(now: Long = System.currentTimeMillis()): Log {
    val gaveUp = books.filter { it.status == BookStatus.STOPPED && it.id !in settings.stoppedBooks }
    if (gaveUp.isEmpty() && settings.featsSince != null) return this
    return copy(
        settings = settings.copy(
            featsSince = settings.featsSince ?: now,
            stoppedBooks = settings.stoppedBooks + gaveUp.associate { it.id to now },
        ),
    )
}
