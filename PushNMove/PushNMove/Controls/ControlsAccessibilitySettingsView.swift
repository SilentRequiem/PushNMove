import SwiftUI

struct ControlsAccessibilitySettingsView: View {
    @Bindable var preferences: ControlPreferences
    @Environment(\.dismiss) private var dismiss
    @AppStorage("PushNMove.cameraTrackingMode.v1")
    private var cameraTrackingModeRaw = CameraTrackingMode.fixed.rawValue
    @State private var showingAbout = false
    @State private var keyboardConflictMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Controls") {
                    Picker("Control scheme", selection: $preferences.controlMode) {
                        ForEach(GameControlMode.allCases) { mode in Text(mode.title).tag(mode) }
                    }
                    Text(preferences.controlMode.accessibilityDescription)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Picker("Handedness", selection: $preferences.handedness) {
                        ForEach(ControlHandedness.allCases) { handedness in Text(handedness.title).tag(handedness) }
                    }
                    LabeledContent("Control size", value: preferences.controlScale, format: .percent.precision(.fractionLength(0)))
                    Slider(value: $preferences.controlScale, in: ControlPreferences.Limits.controlScale, step: 0.05) { Text("Control size") }
                    LabeledContent("Control opacity", value: preferences.controlOpacity, format: .percent.precision(.fractionLength(0)))
                    Slider(value: $preferences.controlOpacity, in: ControlPreferences.Limits.controlOpacity, step: 0.05) { Text("Control opacity") }
                }

                if preferences.controlMode == .invisible {
                    Section("Invisible Touch") {
                        Picker("Grab", selection: $preferences.grabBehavior) {
                            ForEach(GrabInputBehavior.allCases) { behavior in Text(behavior.title).tag(behavior) }
                        }
                        Toggle("Show touch region guides", isOn: $preferences.showInvisibleGuides)
                    }
                }

                if preferences.controlMode != .buttons {
                    Section("Analog Movement") {
                        LabeledContent("Sensitivity", value: preferences.analogSensitivity, format: .number.precision(.fractionLength(1)))
                        Slider(value: $preferences.analogSensitivity, in: ControlPreferences.Limits.analogSensitivity, step: 0.1) { Text("Sensitivity") }
                        LabeledContent("Dead zone", value: preferences.analogDeadZone, format: .percent.precision(.fractionLength(0)))
                        Slider(value: $preferences.analogDeadZone, in: ControlPreferences.Limits.analogDeadZone, step: 0.05) { Text("Dead zone") }
                        Text("Sensitivity changes how quickly a drag reaches full input. It does not change walking speed.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Music") {
                    Toggle("Music", isOn: $preferences.musicEnabled)
                    if preferences.musicEnabled {
                        LabeledContent("Volume", value: preferences.musicVolume, format: .percent.precision(.fractionLength(0)))
                        Slider(value: $preferences.musicVolume, in: ControlPreferences.Limits.musicVolume, step: 0.05) { Text("Music volume") }
                    }
                }

                if PushNMovePlatform.isRunningOnMac {
                    Section("Keyboard Controls") {
                        Toggle("Enable keyboard controls", isOn: $preferences.keyboardEnabled)
                        Picker("Grab behavior", selection: $preferences.grabBehavior) {
                            ForEach(GrabInputBehavior.allCases) { behavior in
                                Text(behavior.title).tag(behavior)
                            }
                        }
                        ForEach(KeyboardGameplayAction.allCases) { action in
                            keyboardBindingRow(for: action)
                        }
                        Button("Restore Keyboard Defaults") {
                            preferences.restoreKeyboardDefaults()
                            keyboardConflictMessage = nil
                        }
                        if let keyboardConflictMessage {
                            Text(keyboardConflictMessage)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Camera") {
                    Picker("Camera", selection: $cameraTrackingModeRaw) {
                        Text("Show whole puzzle").tag(CameraTrackingMode.fixed.rawValue)
                        Text("Follow character").tag(CameraTrackingMode.follow.rawValue)
                    }
                }

                Section("Accessibility and Feedback") {
                    Toggle("Haptic feedback", isOn: $preferences.hapticsEnabled)
                    Toggle("Reduce decorative motion", isOn: $preferences.reducedDecorativeMotion)
                    Toggle("Show non-color puzzle identifiers", isOn: $preferences.nonColorIdentifiers)
                    Text("Essential character, block, jump, and rewind movement remains visible.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button("About & Credits") { showingAbout = true }
                    Button("Restore Defaults", role: .destructive) {
                        preferences.restoreDefaults()
                        cameraTrackingModeRaw = CameraTrackingMode.fixed.rawValue
                    }
                    .accessibilityHint("Resets settings without changing levels, scores, or progress.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showingAbout) { AboutView() }
        }
    }

    @ViewBuilder
    private func keyboardBindingRow(for action: KeyboardGameplayAction) -> some View {
        let binding = preferences.keyboardBinding(for: action)
        VStack(alignment: .leading, spacing: 6) {
            Text(action.title)
                .font(.subheadline.weight(.semibold))
            HStack {
                keyboardKeyMenu(action: action, slot: .primary, selected: binding.primary)
                keyboardKeyMenu(action: action, slot: .secondary, selected: binding.secondary)
            }
        }
    }

    private func keyboardKeyMenu(
        action: KeyboardGameplayAction,
        slot: KeyboardBindingSlot,
        selected: KeyboardKey?
    ) -> some View {
        Menu {
            Button("None") {
                _ = preferences.setKeyboardKey(nil, for: action, slot: slot)
            }
            ForEach(KeyboardKey.allCases) { key in
                if preferences.conflictingKeyboardActions(for: key, excluding: action).isEmpty {
                    Button(key.title) {
                        guard preferences.setKeyboardKey(key, for: action, slot: slot) else {
                            keyboardConflictMessage = "That key is already assigned to another action."
                            return
                        }
                        keyboardConflictMessage = nil
                    }
                }
            }
        } label: {
            Label("\(slot.title): \(selected?.title ?? "None")", systemImage: "keyboard")
                .lineLimit(1)
        }
        .accessibilityLabel("\(action.title) \(slot.title) key")
    }
}
