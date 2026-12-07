import SwiftUI

struct ControlsAccessibilitySettingsView: View {
    @Bindable var preferences: ControlPreferences
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ControlSchemeSettingsSection(preferences: preferences)
                ControlLayoutSettingsSection(preferences: preferences)
                if preferences.controlMode == .invisible || preferences.controlMode == .joystick {
                    AnalogSettingsSection(preferences: preferences)
                }
                InteractionSettingsSection(preferences: preferences)
                ControllerSettingsSection(preferences: preferences)
                AudioSettingsSection(preferences: preferences)
                AccessibilityFeedbackSettingsSection(preferences: preferences)
                Section {
                    Button("Restore Control Defaults", role: .destructive) {
                        preferences.restoreDefaults()
                    }
                    .accessibilityHint("Resets control customization without changing levels, scores, or progress.")
                }
            }
            .navigationTitle("Controls & Accessibility")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct ControllerSettingsSection: View {
    @Bindable var preferences: ControlPreferences
    @State private var manager = ControllerManager()

    var body: some View {
        Section("Physical Controller") {
            Toggle("Enable controller input", isOn: $preferences.controllerEnabled)
            Label(
                manager.isConnected
                    ? "Connected: \(manager.activeControllerName ?? "Controller")"
                    : "No compatible controller connected",
                systemImage: manager.isConnected ? "gamecontroller.fill" : "gamecontroller"
            )
            if let profileName = manager.profileName {
                Text("Profile: \(profileName)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Toggle("Hide touch controls while connected", isOn: $preferences.controllerHidesTouch)
            Text("Left stick moves, the d-pad provides cardinal movement, A jumps, left shoulder grabs, Y undoes or rewinds while held, Menu pauses, and Options requests a hint. Camera input remains bounded by the existing camera system.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("Refresh connection") { manager.refresh() }
        }
        .task { manager.refresh() }
    }
}

private struct ControlSchemeSettingsSection: View {
    @Bindable var preferences: ControlPreferences

    var body: some View {
        Section("Control Scheme") {
            Picker("Control scheme", selection: $preferences.controlMode) {
                ForEach(GameControlMode.allCases) { mode in Text(mode.title).tag(mode) }
            }
            Text(preferences.controlMode.accessibilityDescription)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

private struct ControlLayoutSettingsSection: View {
    @Bindable var preferences: ControlPreferences

    var body: some View {
        Section("Layout and Handedness") {
            Picker("Handedness", selection: $preferences.handedness) {
                ForEach(ControlHandedness.allCases) { handedness in Text(handedness.title).tag(handedness) }
            }
            LabeledContent("Control size", value: preferences.controlScale, format: .percent.precision(.fractionLength(0)))
            Slider(value: $preferences.controlScale, in: ControlPreferences.Limits.controlScale, step: 0.05) { Text("Control size") }
            LabeledContent("Control opacity", value: preferences.controlOpacity, format: .percent.precision(.fractionLength(0)))
            Slider(value: $preferences.controlOpacity, in: ControlPreferences.Limits.controlOpacity, step: 0.05) { Text("Control opacity") }
            if preferences.controlMode == .invisible {
                Toggle("Show Invisible Touch region guides", isOn: $preferences.showInvisibleGuides)
            }
        }
    }
}

private struct AnalogSettingsSection: View {
    @Bindable var preferences: ControlPreferences

    var body: some View {
        Section("Analog Input") {
            LabeledContent("Sensitivity", value: preferences.analogSensitivity, format: .number.precision(.fractionLength(1)))
            Slider(value: $preferences.analogSensitivity, in: ControlPreferences.Limits.analogSensitivity, step: 0.1) { Text("Sensitivity") }
            LabeledContent("Dead zone", value: preferences.analogDeadZone, format: .percent.precision(.fractionLength(0)))
            Slider(value: $preferences.analogDeadZone, in: ControlPreferences.Limits.analogDeadZone, step: 0.05) { Text("Dead zone") }
            Text("Sensitivity changes how quickly a gesture reaches full input. It does not change maximum walking speed.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

private struct InteractionSettingsSection: View {
    @Bindable var preferences: ControlPreferences

    var body: some View {
        Section("Interaction Behavior") {
            if preferences.controlMode == .invisible {
                Picker("Invisible Touch grab", selection: $preferences.grabBehavior) {
                    ForEach(GrabInputBehavior.allCases) { behavior in Text(behavior.title).tag(behavior) }
                }
            } else {
                Text("This control scheme keeps its explicit Grab and Release actions.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct AudioSettingsSection: View {
    @Bindable var preferences: ControlPreferences

    var body: some View {
        Section("Audio") {
            Toggle("Mute audio", isOn: $preferences.audioMuted)
            LabeledContent("Master volume", value: preferences.masterVolume, format: .percent.precision(.fractionLength(0)))
            Slider(value: $preferences.masterVolume, in: ControlPreferences.Limits.audioVolume) { Text("Master volume") }
            LabeledContent("Music volume", value: preferences.musicVolume, format: .percent.precision(.fractionLength(0)))
            Slider(value: $preferences.musicVolume, in: ControlPreferences.Limits.audioVolume) { Text("Music volume") }
            LabeledContent("Sound effects", value: preferences.soundEffectsVolume, format: .percent.precision(.fractionLength(0)))
            Slider(value: $preferences.soundEffectsVolume, in: ControlPreferences.Limits.audioVolume) { Text("Sound effects") }
            Button("Preview sound") {
                AudioManager.shared.start(using: preferences)
                AudioManager.shared.play(.confirm)
            }
            Text("Push N Move uses original procedural tones and a gentle generated loop. Audio is optional and does not affect puzzle logic.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

private struct AccessibilityFeedbackSettingsSection: View {
    @Bindable var preferences: ControlPreferences

    var body: some View {
        Section("Accessibility and Feedback") {
            Toggle("Haptic feedback", isOn: $preferences.hapticsEnabled)
            Toggle("Reduce decorative motion", isOn: $preferences.reducedDecorativeMotion)
            Toggle("Show non-color puzzle identifiers", isOn: $preferences.nonColorIdentifiers)
            Text("Essential character, block, jump, and rewind movement remains visible.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

extension GameControlMode {
    var accessibilityDescription: String {
        switch self {
        case .invisible: "Drag in the movement region; tap or hold in the action region."
        case .joystick: "Use the visible analog stick with separate Jump and Grab buttons."
        case .buttons: "Use cardinal direction and action buttons for deterministic testing."
        case .tapToMove: "Select a reachable scene destination, then choose explicit contextual actions."
        }
    }
}
