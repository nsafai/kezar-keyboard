import SwiftUI

@main
struct KezarKeyboardApp: App {
    var body: some Scene {
        WindowGroup {
            SetupView()
        }
    }
}

struct SetupView: View {
    private static let extensionID = "org.kezar.keyboard.extension"

    @State private var text = ""
    @State private var isEnabled = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            List {
                if isEnabled {
                    Section("Turned on") {
                        Label("Kezar Keyboard is on", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text("Hold the globe key under any keyboard and pick Kezar Keyboard. To make it the default, go to Settings, General, Keyboard, Keyboards, tap Edit, and drag it to the top.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        } label: {
                            Label("Turn on in Settings", systemImage: "gear")
                                .font(.headline)
                        }
                    } header: {
                        Text("Turn it on")
                    } footer: {
                        Text("Then tap Keyboards and switch on Kezar Keyboard. If Settings opens on its main page, go to Apps, Kezar Keyboard, Keyboards.")
                    }
                }
                Section("Try it") {
                    TextField("Type here", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                }
                Section("How it works") {
                    Rule(symbol: "hand.tap", text: "You get the key you hit. Keys never grow or shrink behind your back.")
                    Rule(symbol: "space", text: "Space never corrects spelling. Tap a suggestion to use it.")
                    Rule(symbol: "textformat", text: "We add apostrophes and capitals and expand your Text Replacements. For example, dont becomes don't.")
                    Rule(symbol: "delete.left", text: "Backspace right after a fix puts your word back.")
                    Rule(symbol: "face.smiling", text: "Type : and a name, like :taco, to find an emoji.")
                    Rule(symbol: "arrow.left.and.right", text: "Hold space and slide to move the cursor.")
                }
            }
            .navigationTitle("Kezar Keyboard")
        }
        .onAppear(perform: refresh)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
    }

    /// iOS keeps the list of enabled keyboards in the global defaults domain.
    private func refresh() {
        let keyboards = UserDefaults.standard.array(forKey: "AppleKeyboards") as? [String] ?? []
        isEnabled = keyboards.contains(Self.extensionID)
    }
}

private struct Rule: View {
    let symbol: String
    let text: String

    var body: some View {
        Label(text, systemImage: symbol)
    }
}
