import SwiftUI

struct AboutView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Push N Move") {
                    LabeledContent("Version", value: "1.0")
                    LabeledContent("Build", value: "1")
                    Text("A cozy 3D puzzle game about extending colorful blocks, building a path, and reaching the goal.")
                }

                Section("Technology") {
                    Text("Built with SwiftUI, RealityKit, Vision, PhotosUI, AVFoundation, and an authoritative local puzzle solver.")
                    Text("Generated puzzles remain editable. Solver results are labeled as verified only after independent replay.")
                }

                Section("Privacy") {
                    Text("Image generation uses photos selected or captured by the player. The stable fallback path is local and does not require a network connection or Apple Intelligence.")
                    Text("Camera access is used for image capture and QR scanning. Push N Move does not retain camera frames.")
                }

                Section("Credits") {
                    Text("Music: \"Bits and Pieces\" and \"Maple Lake\" by Chamber Chu, from the Sdorica -sunset- Original Soundtrack (Rayark). Used in a non-commercial class project.")
                    Text("Character: Casual2_Male from the Ultimate Animated Character Pack (2019) by Quaternius. Licensed under CC0 1.0 Universal.")
                }
            }
            .navigationTitle("About & Credits")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    @Environment(\.dismiss) private var dismiss
}
