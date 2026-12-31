import Foundation

/// Which of the Together animals the group's doings have earned.
enum Milestones {
    /// - Parameters:
    ///   - myDays: the recent days you read, as day keys.
    ///   - finished: the titles you finished lately.
    ///   - goalWeeks: the weeks in which the group reached its page goal.
    static func earned(me: String, friends: [Profile], reactions: [String: String], buddies: [Profile.Buddy],
                       reads: [String: Profile.Read], myDays: [String], finished: [String], goalWeeks: Int,
                       today: Date, calendar: Calendar = .current) -> Set<Companion> {
        guard !friends.isEmpty else { return [] }
        var earned: Set<Companion> = [.meerkat]
        if !buddies.isEmpty { earned.insert(.redPanda) }
        let days = Set(myDays)
        if friends.contains(where: { days.intersection($0.days ?? []).count >= 5 }) { earned.insert(.lemur) }
        if friends.contains(where: { TogetherStore.pairStreak(myDays, $0.days ?? [], today: today, calendar: calendar) >= 7 }) {
            earned.insert(.fennec)
        }
        if reads.values.reduce(0, { $0 + $1.notes.count }) >= 10 { earned.insert(.toucan) }
        let together = reads.filter { id, read in read.percent >= 1 && friends.contains { $0.reads?[id] != nil } }
        if together.count >= 3 { earned.insert(.narwhal) }
        let theirs = Set(friends.flatMap { ($0.events ?? []).filter { $0.kind == .finished }.map { $0.title.lowercased() } })
        if finished.contains(where: { theirs.contains($0.lowercased()) }) { earned.insert(.chameleon) }
        if reactions.keys.filter({ !$0.hasPrefix(me + "/") }).count >= 10 { earned.insert(.quokka) }
        if goalWeeks >= 1 { earned.insert(.pangolin) }
        if goalWeeks >= 4 { earned.insert(.okapi) }
        return earned
    }
}
