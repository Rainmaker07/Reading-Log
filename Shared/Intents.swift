import AppIntents
import Foundation

// These conform to LiveActivityIntent so the system runs them inside the app,
// which keeps a single writer for the reading log.

struct QuickLogIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Log Reading"
    static let description = IntentDescription("Adds pages or minutes to the book you are reading.")

    @Parameter(title: "Amount", default: 5) var amount: Int

    init() {}
    init(amount: Int) { self.amount = amount }

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        QuickLog.add(amount)
        #endif
        return .result()
    }
}

struct ToggleSessionIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause or Resume Reading"

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if !WIDGET
        await SessionManager.shared.toggleAndWait()
        #endif
        return .result()
    }
}
