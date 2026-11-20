import SwiftUI

struct GameOptionsView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var showingDebugHUD: Bool

    @AppStorage(HapticOptionKey.blockLimit)
    private var blockLimitFeedback = false

    @AppStorage(HapticOptionKey.movement)
    private var movementFeedback = false

    @AppStorage(HapticOptionKey.menus)
    private var menuFeedback = false

    @AppStorage(HapticOptionKey.editor)
    private var editorFeedback = false

    @AppStorage(HapticOptionKey.completion)
    private var completionFeedback = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Block limit rumble", isOn: $blockLimitFeedback)
                    Toggle("Movement feedback", isOn: $movementFeedback)
                    Toggle("Menu feedback", isOn: $menuFeedback)
                    Toggle("Editor feedback", isOn: $editorFeedback)
                    Toggle("Level complete feedback", isOn: $completionFeedback)
                } header: {
                    Text("Optional Haptics")
                } footer: {
                    Text("Every haptic effect starts off. Block limit rumble happens when a pull reaches depth 3 or a push fully retracts a block to depth 0. Feedback requires a supported device.")
                }

                Section("Display & Testing") {
                    Toggle("Show Debug HUD", isOn: $showingDebugHUD)
                }
            }
            .navigationTitle("Options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        HapticFeedback.selection(enabled: menuFeedback)
                        dismiss()
                    }
                }
            }
        }
        .onChange(of: menuFeedback) { _, enabled in
            HapticFeedback.selection(enabled: enabled)
        }
    }
}
