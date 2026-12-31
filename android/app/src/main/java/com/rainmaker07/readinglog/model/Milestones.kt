package com.rainmaker07.readinglog.model

import com.rainmaker07.readinglog.art.Picture
import java.time.LocalDate

/** Which of the Together animals the group's doings have earned. The same rules as on the iPhone. */
fun milestones(
    me: String, friends: List<Profile>, reactions: Map<String, String>, buddies: List<Buddy>, reads: Map<String, BuddyRead>,
    myDays: List<String>, finished: List<String>, goalWeeks: Int, today: LocalDate,
): Set<Picture> {
    if (friends.isEmpty()) return emptySet()
    val days = myDays.toSet()
    val theirs = friends.flatMap { it.events.orEmpty() }.filter { it.kind == "finished" }.map { it.title.lowercase() }.toSet()
    return listOfNotNull(
        Picture.MEERKAT,
        Picture.RED_PANDA.takeIf { buddies.isNotEmpty() },
        Picture.LEMUR.takeIf { friends.any { (days intersect it.days.orEmpty().toSet()).size >= 5 } },
        Picture.FENNEC.takeIf { friends.any { pairStreak(myDays, it.days.orEmpty(), today) >= 7 } },
        Picture.TOUCAN.takeIf { reads.values.sumOf { it.notes.size } >= 10 },
        Picture.NARWHAL.takeIf { reads.count { (id, read) -> read.percent >= 1 && friends.any { id in it.reads } } >= 3 },
        Picture.CHAMELEON.takeIf { finished.any { it.lowercase() in theirs } },
        Picture.QUOKKA.takeIf { reactions.keys.count { !it.startsWith("$me/") } >= 10 },
        Picture.PANGOLIN.takeIf { goalWeeks >= 1 },
        Picture.OKAPI.takeIf { goalWeeks >= 4 },
    ).toSet()
}
