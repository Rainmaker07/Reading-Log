import SwiftUI
import SwiftData

@main
struct ReadingLogApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate

    init() {
        ReadingActions.didFail = SaveProblem.tell
        ReadingActions.didSave = {
            Reminders.update()
            TogetherStore.shared.publishSoon()
        }
        ReadingActions.fillInDays(in: Store.container.mainContext)
        if Demo.isOn {
            DemoData.fill()
            TogetherStore.shared.fillDemo()
        }
    }

    var body: some Scene {
        WindowGroup {
            StatsProvider(content: RootView())
                .environmentObject(SettingsStore.shared)
                .environmentObject(SessionManager.shared)
                .preferredColorScheme(Demo.isDark ? .dark : nil)
        }
        .modelContainer(Store.container)
    }
}

extension EnvironmentValues {
    /// The whole log, added up once for every screen.
    @Entry var stats = Stats(entries: [], settings: ReadingSettings())
    /// Changes at midnight, so no screen keeps showing yesterday.
    @Entry var today = Date()
}

/// Works out the statistics when the log, a goal or the day changes, and shares them.
private struct StatsProvider<Content: View>: View {
    let content: Content

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var session: SessionManager
    @Environment(\.scenePhase) private var scenePhase
    @Query(ReadingEntry.withBooks) private var entries: [ReadingEntry]
    @State private var today = Date()

    var body: some View {
        content
            .environment(\.stats, Stats(entries: entries.map(\.info), settings: settings.value))
            .environment(\.today, today)
            .onChange(of: scenePhase, initial: true) {
                guard scenePhase == .active else { return }
                today = Date()
                Reminders.update()
                BookDetails.fill(in: Store.container.mainContext)
                if TogetherStore.shared.code != nil { Push.register() }
                TogetherStore.shared.publishSoon()
            }
            // So the others see your timer start and stop.
            .onChange(of: session.state) { TogetherStore.shared.publishSoon() }
            .onChange(of: settings.value) {
                Reminders.update()
                TogetherStore.shared.publishSoon()
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in today = Date() }
    }
}

/// Says so when something could not be saved, whatever is open at the time.
@MainActor
enum SaveProblem {
    static func tell() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }
        guard var top = scene?.keyWindow?.rootViewController else { return }
        while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
        guard !(top is UIAlertController) else { return }
        let alert = UIAlertController(title: "That wasn't saved",
                                      message: "Check that your iPhone has free space, then try again.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        top.present(alert, animated: true)
    }
}

enum AppTab: Hashable { case today, goals, journey, library, together }

struct RootView: View {
    @EnvironmentObject private var session: SessionManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = AppTab.today
    @State private var showSession = false
    @State private var finishRequested = false
    @AppStorage("fullTourSeen") private var tourSeen = false
    @AppStorage("seenNews") private var seenNews = 0
    @State private var showTour = false
    @State private var showNews = false
    @State private var showAdd = false
    @State private var wantsToAdd = false

    /// Demo runs stay on the app itself, unless a test asks for one of these.
    private func welcome() {
        ReadingActions.noteForFeats(Store.container.mainContext)
        let asked = ProcessInfo.processInfo.arguments
        if Demo.isOn {
            showTour = asked.contains("-tour")
            showNews = asked.contains("-news")
        } else if session.state == nil {
            if !tourSeen { showTour = true } else if seenNews < News.latest { showNews = true }
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Today", systemImage: "book", value: AppTab.today) {
                TodayView(showSession: $showSession)
            }
            Tab("Goals", systemImage: "target", value: AppTab.goals) { GoalsView() }
            Tab("Journey", systemImage: "calendar", value: AppTab.journey) { JourneyView() }
            Tab("Library", systemImage: "books.vertical", value: AppTab.library) { LibraryView() }
            Tab("Together", systemImage: "person.2", value: AppTab.together) { TogetherView() }
        }
        .fullScreenCover(isPresented: $showSession) {
            SessionView(finishRequested: $finishRequested)
        }
        // On views of their own, so that they don't get in each other's way.
        .background {
            Color.clear.fullScreenCover(isPresented: $showTour, onDismiss: { if wantsToAdd { wantsToAdd = false; showAdd = true } }) {
                TourView { addBook in
                    wantsToAdd = addBook
                    showTour = false
                }
                // Counts as seen once shown, so closing the app halfway doesn't bring it back.
                .onAppear { if !Demo.isOn { tourSeen = true; seenNews = News.latest } }
            }
        }
        .background {
            Color.clear.fullScreenCover(isPresented: $showNews) {
                NewsView(since: seenNews) {
                    if !Demo.isOn { seenNews = News.latest }
                    showNews = false
                }
            }
        }
        .background {
            Color.clear.sheet(isPresented: $showAdd) { NavigationStack { BookSearchView() }.closesForSession() }
        }
        .onAppear(perform: welcome)
        .onChange(of: TogetherStore.shared.openRequested, initial: true) {
            if TogetherStore.shared.openRequested {
                TogetherStore.shared.openRequested = false
                tab = .together
            }
        }
        .onChange(of: scenePhase, initial: true) {
            // Opens the session, which then asks. A form that is open is not taken away.
            if scenePhase == .active, session.state?.isForgotten(at: Date()) == true, !Sheets.shared.isOpen { showSession = true }
        }
        .onOpenURL { url in
            if url.host() == "join" {
                TogetherStore.shared.pendingCode = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.first { $0.name == "code" }?.value
                tab = .together
                return
            }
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
