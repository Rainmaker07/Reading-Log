import SwiftUI

/// The streak, the last week of it, and the savers that protect it.
struct StreakView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.stats) private var stats
    @Environment(\.today) private var today
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let run = stats.streakRun(today: today)
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Streak").font(.headline)
                            Text(run.current.of("day")).font(.system(size: 44, weight: .heavy, design: .rounded))
                            Text("Best \(run.longest.of("day"))").font(.subheadline.weight(.medium))
                        }
                        week(run)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(Color.ink)
                    .background(Color.sun, in: .rect(cornerRadius: 28))
                    Card {
                        HStack(spacing: 14) {
                            Image(systemName: "shield.fill").font(.title2).foregroundStyle(.white)
                                .frame(width: 50, height: 50).background(CoverColor.blue.color, in: .rect(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(run.savers == 0 ? "No streak saver yet" : "\(run.savers.of("streak saver")) ready").font(.headline)
                                Text("A saver is used by itself on a day you miss.").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Earn the next one").font(.headline)
                            Text("Beat your daily goal on \(Stats.daysToSaver) days to earn a saver. You can hold \(Stats.maxSavers).")
                                .font(.subheadline).foregroundStyle(.secondary)
                            HStack(spacing: 6) {
                                ForEach(0..<Stats.daysToSaver, id: \.self) { i in
                                    Capsule().fill(i < run.progress ? CoverColor.blue.color : Color(.systemGray5)).frame(height: 10)
                                }
                            }
                            Text("\(run.progress) of \(Stats.daysToSaver) days").font(.footnote.weight(.semibold))
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Your streak")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close", systemImage: "xmark") { dismiss() } } }
        }
    }

    private func week(_ run: Stats.Streak) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                let calendar = Calendar.current
                let day = calendar.startOfDay(for: calendar.date(byAdding: .day, value: i - 6, to: today) ?? today)
                let saved = run.saved.contains(day), read = stats.hasRead(on: day)
                VStack(spacing: 6) {
                    Text(day, format: .dateTime.weekday(.narrow)).font(.caption.weight(.semibold))
                    ZStack {
                        Circle().fill(saved ? CoverColor.blue.color : read ? CoverColor.tomato.color : Color.white.opacity(0.7))
                        if saved { Image(systemName: "shield.fill").foregroundStyle(.white) }
                        else if read { Image(systemName: "checkmark").font(.footnote.bold()) }
                        else if stats.isRestDay(day) { Image(systemName: "moon.zzz.fill").font(.footnote) }
                    }
                    .frame(width: 36, height: 36)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel("\(day.formatted(.dateTime.weekday(.wide))), \(saved ? "saved" : read ? "read" : stats.isRestDay(day) ? "rest day" : "not read")")
            }
        }
    }
}
