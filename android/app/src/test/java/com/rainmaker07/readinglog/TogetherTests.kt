package com.rainmaker07.readinglog

import com.rainmaker07.readinglog.model.GroupCode
import com.rainmaker07.readinglog.model.pairStreak
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.LocalDate
import java.util.Base64

/** The iOS app tests the same code and the same locked text, so the two can read each other. */
class TogetherTests {
    private val code = "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8"
    private val locked = "AAECAwQFBgcICQoLPCC7fqiHp2mve7ep3NhaQaP06VWdHn1GGEWk63xLLJIjZd6YzrV3/FaeX9W4tRgI3mlQvXTjj/od80tgOtnVzMIM9Ez+4RBMLGWIQs+tbYBd77sRVFlzE4DRvu4dhtzjv4t73IQaszj3eByIaFdHUotFTovBrkz0Kd1t7aCAB2DSIWij0PXncyqFKdVY+HbiDsTRBQUho3q8c8hVjrudgva1pDXLuqETxkHx2v3h88/1obgAsYtR9gSxpecwsMSHdiKo1i3/taZbOaHEgGHq+bxS2FRTdd6WFOK4/WEzrZdxAe6P3hAxFWJ3iDiFbFBxiuHcFPlDq583EEURqaZi+jahl+L+vyZKVeVSN5kYFir42qW55fijlVF0FnNjkJhxISGwapbl7HbmHgB6OruS5rTqeSos7Ls1ohE/fv4facnr5ApF/wVa04PCWQx98XkD53/1vrwstTp5k0hWvYE1onUP277wMQG4ApWEAbWZQgrimHoVh59nsr3fFKehe3kQw+K2tvJ1uqjEA9xFHjtvq8IpHtrrSTyzHyr+dmHGmT9qLTYCt7g/FYKC/DSelMPAIBY5H9ZgRCBF1ltKtSj3P4jQQw=="

    @Test fun readsWhatAnotherPhoneWrote() {
        val group = GroupCode.of("Join with this: $code")!!
        assertEquals("0db2e0a173c2a4b2c08c7108a0a3a6aa", group.room)
        val profile = group.open(Base64.getDecoder().decode(locked))!!
        assertEquals("Ana", profile.name)
        assertEquals("Emma", profile.events!![0].title)
        assertEquals(0.25, profile.reads["b"]!!.notes[0].at, 0.0)
        assertEquals(profile, group.open(group.seal(profile)))
        assertNull(GroupCode.new().open(group.seal(profile)))
    }

    @Test fun pairStreakNeedsBoth() {
        val today = LocalDate.of(2026, 6, 10)
        val days = (0L until 4).map { today.minusDays(it).toString() }
        assertEquals(4, pairStreak(days, days, today))
        assertEquals(3, pairStreak(days, days.drop(1), today))
    }
}

class CoverSearchTests {
    @Test fun seriesAndSubtitlesAreLeftOutOfSearches() {
        assertEquals("Dune", com.rainmaker07.readinglog.data.CoverSearch.plainTitle("Dune (Dune, #1)"))
        assertEquals("Sapiens", com.rainmaker07.readinglog.data.CoverSearch.plainTitle("Sapiens: A Brief History of Humankind"))
    }
}

class PercentAndLanguageTests {
    @Test fun percentAndPagesAgree() {
        val percent = com.rainmaker07.readinglog.model.Percent
        for (total in listOf(100, 101, 333, 904)) for (p in 0..100) assertEquals(p, percent.of(percent.page(p, total), total))
    }

    @Test fun otherLanguagesAreLeftOut() {
        val found = com.rainmaker07.readinglog.model.FoundBook("a", "A", "", 0, language = "german")
        val english = com.rainmaker07.readinglog.data.SearchLanguage.ENGLISH
        assertEquals(0, english.filter(listOf(found)).size)
        assertEquals(1, english.filter(listOf(found.copy(language = null))).size)
    }
}

class MilestoneTests {
    @Test fun animalsAreEarnedByReadingWithSomeone() {
        val friend = com.rainmaker07.readinglog.model.Profile("a", "A", 0, "2026-12-01")
        fun earned(friends: List<com.rainmaker07.readinglog.model.Profile>, weeks: Int) = com.rainmaker07.readinglog.model.milestones(
            "me", friends, emptyMap(), emptyList(), emptyMap(), emptyList(), emptyList(), weeks, java.time.LocalDate.of(2026, 12, 1),
        )
        assertEquals(0, earned(emptyList(), 9).size)
        assertEquals(3, earned(listOf(friend), 4).size)
    }
}
