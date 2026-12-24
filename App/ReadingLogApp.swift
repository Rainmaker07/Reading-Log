import SwiftUI
import SwiftData

@main
struct ReadingLogApp: App {
    init() {
        if Demo.isOn { DemoData.fill() }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(SettingsStore.shared)
                .environmentObject(SessionManager.shared)
                .preferredColorScheme(Demo.isDark ? .dark : nil)
        }
        .modelContainer(Store.container)
    }
}

enum AppTab: Hashable { case today, goals, journey, library, search }

struct RootView: View {
    @EnvironmentObject private var session: SessionManager
    @State private var tab = AppTab.today
    @State private var showSession = false
    @State private var finishRequested = false

    var body: some View {
        TabView(selection: $tab) {
            Tab("Today", systemImage: "book", value: AppTab.today) {
                TodayView(showSession: $showSession)
            }
            Tab("Goals", systemImage: "target", value: AppTab.goals) { GoalsView() }
            Tab("Journey", systemImage: "calendar", value: AppTab.journey) { JourneyView() }
            Tab("Library", systemImage: "books.vertical", value: AppTab.library) { LibraryView() }
            Tab(value: AppTab.search, role: .search) {
                NavigationStack { BookSearchView() }
            }
        }
        .fullScreenCover(isPresented: $showSession) {
            SessionView(finishRequested: $finishRequested)
        }
        .onOpenURL { url in
            guard session.state != nil else { return }
            let finish = url.host() == "finish"
            if showSession { finishRequested = finish; return }
            Sheets.shared.closeAll {
                finishRequested = finish
                showSession = true
            }
        }
    }
}
