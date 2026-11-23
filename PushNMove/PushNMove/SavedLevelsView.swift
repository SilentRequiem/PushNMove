import SwiftUI

struct SavedLevelsView: View {
    @AppStorage(HapticOptionKey.menus) private var menuFeedback = false

    let library: CustomLevelLibrary
    let actionLabel: String
    let onSelect: (SavedCustomLevel) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var sharingLevel: SavedCustomLevel?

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
                                    HapticFeedback.selection(enabled: menuFeedback)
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

                                            Text("By \(saved.author) · \(saved.difficultyStars)")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)

                                            if saved.isImported && !saved.allowsRemix {
                                                Text("Creator requested no remixes")
                                                    .font(.caption2)
                                                    .foregroundStyle(.orange)
                                            }
                                        }

                                        Spacer()

                                        Text(actionLabel == "Load" && !saved.canEdit ? "View only" : actionLabel)
                                            .font(.subheadline)
                                            .foregroundStyle(
                                                actionLabel == "Load" && !saved.canEdit
                                                    ? Color.secondary : Color.blue
                                            )
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(actionLabel == "Load" && !saved.canEdit)

                                Button {
                                    HapticFeedback.selection(enabled: menuFeedback)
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        HapticFeedback.selection(enabled: menuFeedback)
                        dismiss()
                    }
                }
            }
        }
        .sheet(item: $sharingLevel) { saved in
            LevelShareView(saved: saved)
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
