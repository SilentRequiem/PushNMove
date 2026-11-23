import SwiftUI

struct SavedLevelsView: View {
    let library: CustomLevelLibrary
    let actionLabel: String
    let onSelect: (SavedCustomLevel) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var sharingLevel: SavedCustomLevel?
    @State private var showingImportSheet = false

    var body: some View {
        NavigationStack {
            Group {
                if library.savedLevels.isEmpty {
                    ContentUnavailableView(
                        "No Saved Levels",
                        systemImage: "square.stack",
                        description: Text("Create a level in the editor and tap Save.")
                    )
                } else {
                    List {
                        ForEach(library.savedLevels) { saved in
                            HStack(spacing: 12) {
                                Button {
                                    onSelect(saved)
                                } label: {
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(saved.name)
                                                .font(.headline)

                                            Text(
                                                "\(saved.level.width) × \(saved.level.height) wall · Goal at column \(saved.goalColumn + 1)"
                                            )
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        }

                                        Spacer()

                                        Text(actionLabel)
                                            .font(.subheadline)
                                            .foregroundStyle(.blue)
                                    }
                                }
                                .buttonStyle(.plain)

                                Button {
                                    sharingLevel = saved
                                } label: {
                                    Image(systemName: "qrcode")
                                        .font(.title3)
                                }
                                .buttonStyle(.bordered)
                                .accessibilityLabel("Share \(saved.name) as QR")
                            }
                            .padding(.vertical, 5)
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            .navigationTitle("My Levels")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingImportSheet = true
                    } label: {
                        Label("Import", systemImage: "square.and.arrow.down")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(item: $sharingLevel) { saved in
            LevelShareView(saved: saved)
        }
        .sheet(isPresented: $showingImportSheet) {
            LevelImportView(library: library) { _ in
                // The imported level is immediately visible in My Levels.
                showingImportSheet = false
            }
        }
    }

    private func delete(_ offsets: IndexSet) {
        let ids = offsets.compactMap { index in
            library.savedLevels.indices.contains(index)
                ? library.savedLevels[index].id
                : nil
        }

        for id in ids {
            library.remove(id: id)
        }
    }
}
