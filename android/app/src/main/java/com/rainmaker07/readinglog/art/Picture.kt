package com.rainmaker07.readinglog.art

import com.rainmaker07.readinglog.model.of

enum class Kind { CREATURE, STACK, OBJECT, SCENE }

/** What it takes to earn a picture. */
sealed interface Unlock {
    data object Free : Unlock
    data class FullDays(val days: Int) : Unlock
    data class Streak(val days: Int) : Unlock
    data class Books(val books: Int) : Unlock
    /** Given out by Together, then kept in the settings. */
    data class Together(val hint: String) : Unlock
    /** Earned by how you read. See Feats. */
    data class Feat(val hint: String, val goal: Int, val noun: String) : Unlock
}

/** The colours of the Today screen, as 0xRRGGBB. */
data class Theme(val ground: Int, val lower: Int, val isLowerDark: Boolean = false) {
    /** Fills a whole screen. Scenes have no ground of their own, so they lend the colour below. */
    val backdrop: Int get() = if (isLowerDark) lower else ground
}

/** The part of the drawing area a picture uses. */
data class Box(val left: Int, val top: Int, val width: Int, val height: Int)

/** The picture that fills as you read. `key` is what gets saved, so never change one. */
enum class Picture(val key: String, val title: String, val kind: Kind, val unlock: Unlock, val theme: Theme, val box: Box) {
    CAT("cat", "Cat", Kind.CREATURE, Unlock.Free, Theme(0xFFC94A, 0xFFB82E), Box(0, 0, 320, 340)),
    BEAR("bear", "Bear", Kind.CREATURE, Unlock.Free, Theme(0x8FCBF5, 0x6DB6EA), Box(0, 0, 300, 340)),
    OWL("owl", "Owl", Kind.CREATURE, Unlock.Free, Theme(0xC9B8F0, 0xB5A0E6), Box(0, 0, 300, 340)),
    RABBIT("rabbit", "Rabbit", Kind.CREATURE, Unlock.FullDays(4), Theme(0xF9BFD0, 0xF4A6BD), Box(0, -46, 300, 386)),
    MOUSE("mouse", "Mouse", Kind.CREATURE, Unlock.Streak(7), Theme(0xFFD9A0, 0xFBC578), Box(0, 0, 320, 340)),
    PENGUIN("penguin", "Penguin", Kind.CREATURE, Unlock.Books(3), Theme(0xBDE7EE, 0xFFFFFF), Box(0, 0, 300, 340)),
    FOX("fox", "Fox", Kind.CREATURE, Unlock.Books(10), Theme(0xBFE3A0, 0xA3D27F), Box(0, 0, 334, 348)),
    FROG("frog", "Frog", Kind.CREATURE, Unlock.FullDays(10), Theme(0xF9A897, 0xF4907C), Box(0, 0, 300, 340)),
    DOG("dog", "Dog", Kind.CREATURE, Unlock.Free, Theme(0xBFE0F7, 0xA3CFEF), Box(0, 0, 320, 340)),
    CAPYBARA("capybara", "Capybara", Kind.CREATURE, Unlock.Free, Theme(0xBFE3A0, 0xA3D27F), Box(0, -16, 300, 356)),
    PANDA("panda", "Panda", Kind.CREATURE, Unlock.Streak(3), Theme(0xF9BFD0, 0xF4A6BD), Box(0, 0, 300, 340)),
    KOALA("koala", "Koala", Kind.CREATURE, Unlock.FullDays(6), Theme(0xC4E3C8, 0xA8D3AE), Box(0, 0, 300, 340)),
    ELEPHANT("elephant", "Elephant", Kind.CREATURE, Unlock.Books(2), Theme(0xFFD9A0, 0xFBC578), Box(0, 0, 300, 340)),
    GIRAFFE("giraffe", "Giraffe", Kind.CREATURE, Unlock.FullDays(15), Theme(0xBDE7EE, 0x9BD6E0), Box(0, -16, 300, 356)),
    LION("lion", "Lion", Kind.CREATURE, Unlock.Streak(14), Theme(0xFFE08A, 0xF9CE5E), Box(0, -30, 320, 370)),
    HEDGEHOG("hedgehog", "Hedgehog", Kind.CREATURE, Unlock.FullDays(2), Theme(0xD8C8F2, 0xC3AFE8), Box(-2, -8, 304, 348)),
    RACCOON("raccoon", "Raccoon", Kind.CREATURE, Unlock.Streak(10), Theme(0x8FCBF5, 0x6DB6EA), Box(0, 0, 330, 340)),
    SLOTH("sloth", "Sloth", Kind.CREATURE, Unlock.FullDays(20), Theme(0xCFE8B0, 0xB5D88D), Box(0, 0, 300, 340)),
    PIG("pig", "Pig", Kind.CREATURE, Unlock.Books(1), Theme(0xBDE7D8, 0x9DD6C2), Box(0, 0, 300, 340)),
    SHEEP("sheep", "Sheep", Kind.CREATURE, Unlock.Streak(4), Theme(0xB8DDF5, 0x8FC97A), Box(0, -12, 300, 356)),
    DUCK("duck", "Duck", Kind.CREATURE, Unlock.FullDays(8), Theme(0xA9DDF0, 0x7CC5E0), Box(0, -10, 300, 356)),
    AXOLOTL("axolotl", "Axolotl", Kind.CREATURE, Unlock.Books(8), Theme(0xC9E9F0, 0xA5D8E3), Box(-14, 0, 334, 340)),
    DRAGON("dragon", "Dragon", Kind.CREATURE, Unlock.Books(15), Theme(0xF6D3B0, 0xEDBB8B), Box(-12, -12, 338, 356)),
    MEERKAT("meerkat", "Meerkat", Kind.CREATURE, Unlock.Together("Be in a group with someone"), Theme(0xFFD9A0, 0xFBC578), Box(0, 0, 305, 340)),
    RED_PANDA("redPanda", "Red panda", Kind.CREATURE, Unlock.Together("Start a buddy read"), Theme(0xBFE3A0, 0xA3D27F), Box(0, 0, 314, 340)),
    LEMUR("lemur", "Ring-tailed lemur", Kind.CREATURE, Unlock.Together("Read on the same day as them, 5 times"), Theme(0xD8C8F2, 0xC3AFE8), Box(0, 0, 316, 340)),
    TOUCAN("toucan", "Toucan", Kind.CREATURE, Unlock.Together("Write 10 buddy-read notes"), Theme(0xBDE7EE, 0x9BD6E0), Box(0, 0, 300, 359)),
    CHAMELEON("chameleon", "Chameleon", Kind.CREATURE, Unlock.Together("Finish a book they finished"), Theme(0xFFE08A, 0xF9CE5E), Box(0, 0, 315, 340)),
    OKAPI("okapi", "Okapi", Kind.CREATURE, Unlock.Together("Hit the group goal 4 weeks"), Theme(0xC4E3C8, 0xA8D3AE), Box(0, -4, 300, 344)),
    QUOKKA("quokka", "Quokka", Kind.CREATURE, Unlock.Together("Send 10 reactions"), Theme(0xB8DDF5, 0x93CBEF), Box(0, 0, 314, 340)),
    FENNEC("fennec", "Fennec fox", Kind.CREATURE, Unlock.Together("Both read 7 days in a row"), Theme(0xF6D3B0, 0xEDBB8B), Box(0, -28, 315, 368)),
    PANGOLIN("pangolin", "Pangolin", Kind.CREATURE, Unlock.Together("Hit the group goal once"), Theme(0xBDE7D8, 0x9DD6C2), Box(0, 0, 323, 340)),
    NARWHAL("narwhal", "Narwhal", Kind.CREATURE, Unlock.Together("Finish 3 buddy reads"), Theme(0xCFC3F0, 0xB7A7E6), Box(0, -42, 323, 382)),
    BAT("bat", "Bat", Kind.CREATURE, Unlock.Feat("Read after 10 pm on 5 nights", 5, "night"), Theme(0xC9B8F0, 0xB5A0E6), Box(-10, -12, 320, 352)),
    ROOSTER("rooster", "Rooster", Kind.CREATURE, Unlock.Feat("Read before 8 am on 5 mornings", 5, "morning"), Theme(0xFFE08A, 0xF9CE5E), Box(0, -18, 334, 376)),
    WHALE("whale", "Whale", Kind.CREATURE, Unlock.Feat("Listen to audiobooks for 25 hours", 25, "hour"), Theme(0xBDE7EE, 0x9BD6E0), Box(0, -38, 340, 380)),
    TORTOISE("tortoise", "Tortoise", Kind.CREATURE, Unlock.Feat("Finish a book 2 months after starting it", 1, "book"), Theme(0xF6D3B0, 0xEDBB8B), Box(0, 0, 300, 346)),
    KANGAROO("kangaroo", "Kangaroo", Kind.CREATURE, Unlock.Feat("Finish a book you'd given up on", 1, "book"), Theme(0xFFD9A0, 0xFBC578), Box(0, -20, 348, 374)),
    RAVEN("raven", "Raven", Kind.CREATURE, Unlock.Feat("Finish 3 mysteries", 3, "book"), Theme(0xD8C8F2, 0xC3AFE8), Box(0, 0, 300, 366)),
    UNICORN("unicorn", "Unicorn", Kind.CREATURE, Unlock.Feat("Finish 3 fantasy books", 3, "book"), Theme(0xB8DDF5, 0x93CBEF), Box(0, -42, 342, 382)),
    OCTOPUS("octopus", "Octopus", Kind.CREATURE, Unlock.Feat("Finish 3 sci-fi books", 3, "book"), Theme(0xBDE7D8, 0x9DD6C2), Box(0, 0, 300, 376)),
    SQUIRREL("squirrel", "Squirrel", Kind.CREATURE, Unlock.Feat("Save 20 quotes", 20, "quote"), Theme(0xBFE3A0, 0xA3D27F), Box(0, -12, 354, 352)),
    POLAR_BEAR("polarBear", "Polar bear", Kind.CREATURE, Unlock.Feat("Read 10 days in one December", 10, "day"), Theme(0x8FCBF5, 0x6DB6EA), Box(0, 0, 300, 340)),
    STACK("stack", "Paper stack", Kind.STACK, Unlock.Free, Theme(0xFF7A5F, 0x8F2413, isLowerDark = true), Box(0, 0, 300, 330)),
    OPEN_BOOK("openBook", "Open book", Kind.OBJECT, Unlock.Free, Theme(0xFFD98A, 0xF6C35C), Box(0, 34, 320, 310)),
    BOOKSHELF("bookshelf", "Bookshelf", Kind.OBJECT, Unlock.Books(6), Theme(0xF3DDC2, 0xE3C49E), Box(0, 0, 320, 340)),
    INKWELL("inkwell", "Ink and quill", Kind.OBJECT, Unlock.FullDays(12), Theme(0xCFC3F0, 0xB7A7E6), Box(20, 0, 294, 340)),
    TYPEWRITER("typewriter", "Typewriter", Kind.OBJECT, Unlock.Streak(21), Theme(0xBFE3DA, 0x9DD0C4), Box(0, 0, 320, 340)),
    TEA("tea", "Tea and books", Kind.OBJECT, Unlock.Free, Theme(0xF9C6BC, 0xF3AB9D), Box(0, 0, 320, 340)),
    HILLS("hills", "Hills", Kind.SCENE, Unlock.Free, Theme(0xFFFFFF, 0x0B4B4A, isLowerDark = true), Box(0, 0, 390, 500)),
    SEA("sea", "Seaside", Kind.SCENE, Unlock.Streak(5), Theme(0xFFFFFF, 0x7A5A2B, isLowerDark = true), Box(0, 0, 390, 500)),
    CITY("city", "City", Kind.SCENE, Unlock.Books(5), Theme(0xFFFFFF, 0x2C2F5B, isLowerDark = true), Box(0, 0, 390, 500)),
    DESERT("desert", "Desert", Kind.SCENE, Unlock.Free, Theme(0xFFFFFF, 0x7A3A1C, isLowerDark = true), Box(0, 0, 390, 500)),
    REEF("reef", "Coral reef", Kind.SCENE, Unlock.FullDays(5), Theme(0xFFFFFF, 0x14506B, isLowerDark = true), Box(0, 0, 390, 500)),
    WINTER("winter", "Winter", Kind.SCENE, Unlock.Streak(6), Theme(0xFFFFFF, 0x2C4A7C, isLowerDark = true), Box(0, 0, 390, 500)),
    SPACE("space", "Space", Kind.SCENE, Unlock.FullDays(30), Theme(0xFFFFFF, 0x3B2A70, isLowerDark = true), Box(0, 0, 390, 500)),
    BALLOONS("balloons", "Balloons", Kind.SCENE, Unlock.Books(4), Theme(0xFFFFFF, 0x1F5230, isLowerDark = true), Box(0, 0, 390, 500));

    /** Unfilled body colour. */
    val base: Int get() = if (this == CAT || this == MOUSE) 0xFFF1CC else 0xFFFFFF

    val isForTogether: Boolean get() = unlock is Unlock.Together
    val isFeat: Boolean get() = unlock is Unlock.Feat

    /** The animal's own colour, to show it off in the gallery. */
    val coat: Int?
        get() = when (this) {
            MEERKAT -> 0xD99A4E
            RED_PANDA -> 0xD4572E
            LEMUR -> 0x8A93A3
            TOUCAN -> 0x2B2D42
            CHAMELEON -> 0x3BA55C
            OKAPI -> 0x6B3426
            QUOKKA -> 0xA9743F
            FENNEC -> 0xE0B25E
            PANGOLIN -> 0xB0703A
            NARWHAL -> 0x4A90B8
            BAT -> 0x6A4F8F
            ROOSTER -> 0xD9812F
            WHALE -> 0x2F63A8
            TORTOISE -> 0x8CB04C
            KANGAROO -> 0xC58A52
            RAVEN -> 0x2B2F45
            UNICORN -> 0xB99BE6
            OCTOPUS -> 0xD4569B
            SQUIRREL -> 0xBD622C
            POLAR_BEAR -> 0xCFE0F0
            else -> null
        }

    val fullMessage: String
        get() = when (kind) {
            Kind.CREATURE -> "$title is full!"
            Kind.STACK -> "The stack is complete!"
            Kind.OBJECT, Kind.SCENE -> "The picture is finished!"
        }

    val unlockHint: String
        get() = when (unlock) {
            Unlock.Free -> "Ready"
            is Unlock.FullDays -> "Meet your goal on ${unlock.days} days"
            is Unlock.Streak -> "Read ${unlock.days} days in a row"
            is Unlock.Books -> "Finish " + unlock.books.of("book")
            is Unlock.Together -> unlock.hint
            is Unlock.Feat -> unlock.hint
        }

    fun isUnlocked(fullDays: Int, longestStreak: Int, books: Int): Boolean = when (unlock) {
        Unlock.Free -> true
        is Unlock.FullDays -> fullDays >= unlock.days
        is Unlock.Streak -> longestStreak >= unlock.days
        is Unlock.Books -> books >= unlock.books
        is Unlock.Together -> false
        is Unlock.Feat -> false
    }

    companion object {
        fun of(key: String?): Picture? = entries.firstOrNull { it.key == key }
    }
}
