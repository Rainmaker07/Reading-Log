import SwiftUI

/// Choices about how the app looks, apart from your goals.
struct SettingsView: View {
    @AppStorage("seeThroughBookSheet") private var isSeeThrough = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("See-through book list", isOn: $isSeeThrough)
                } footer: {
                    Text("The list of books you switch between on Today. Off, it is solid, in the colours of your picture.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done", systemImage: "checkmark") { dismiss() } } }
        }
    }
}
