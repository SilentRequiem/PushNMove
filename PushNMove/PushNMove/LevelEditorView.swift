import SwiftUI

struct LevelEditorView: View {
    @Binding var draft: LevelEditorDraft
    let library: CustomLevelLibrary
    let onPlaytest: (LevelEditorDraft) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var selectedBrush: EditorBrush = .blue
    @State private var showingSaveAlert = false
    @State private var showingLoadSheet = false
    @State private var levelName = "My Level"
    @State private var notice: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                HStack(alignment: .top, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Wall")
                            .font(.headline)

                        // Explicit rows make erased blocks easy to locate.
                        VStack(spacing: 4) {
                            ForEach(0..<2, id: \.self) { y in
                                HStack(spacing: 4) {
                                    ForEach(0..<5, id: \.self) { x in
                                        cellButton(x: x, y: y)
                                    }
                                }
                            }
                        }

                        Text("Start: column 3, on the floor")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("Goal: column \(draft.goalColumn + 1), at the top")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let notice {
                            Text(notice)
                                .font(.caption)
                                .foregroundStyle(.green)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Brush")
                            .font(.headline)

                        LazyVGrid(
                            columns: [
                                GridItem(.flexible()),
                                GridItem(.flexible())
                            ],
                            spacing: 8
                        ) {
                            ForEach(EditorBrush.allCases) { brush in
                                Button {
                                    selectedBrush = brush
                                    notice = nil
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(color(for: brush))
                                            .frame(width: 14, height: 14)

                                        Text(brush.title)
                                            .font(.caption)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(
                                        selectedBrush == brush
                                            ? Color.blue.opacity(0.22)
                                            : Color.gray.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 8)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(
                                                selectedBrush == brush
                                                    ? Color.blue
                                                    : Color.clear,
                                                lineWidth: 2
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(
                                    selectedBrush == brush ? .isSelected : []
                                )
                            }
                        }

                        Text("Select a brush, then tap a block. The Goal tool works on the top row.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if !draft.canPlaytest {
                            Text("Add at least one lower block before saving or playtesting.")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    .frame(maxWidth: 300)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .navigationTitle("Level Editor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }

                    Button("Load") {
                        showingLoadSheet = true
                    }
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Save") {
                        showingSaveAlert = true
                    }
                    .disabled(!draft.canPlaytest)

                    Button("Playtest") {
                        onPlaytest(draft)
                    }
                    .disabled(!draft.canPlaytest)
                }
            }
        }
        .alert("Save Custom Level", isPresented: $showingSaveAlert) {
            TextField("Level name", text: $levelName)

            Button("Save") {
                if library.save(named: levelName, draft: draft) != nil {
                    notice = "Saved to this device."
                } else {
                    notice = "Enter a level name (60 characters or fewer)."
                }
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You can reopen saved levels from My Levels.")
        }
        .sheet(isPresented: $showingLoadSheet) {
            SavedLevelsView(
                library: library,
                actionLabel: "Load"
            ) { saved in
                draft = saved.makeDraft()
                levelName = saved.name
                notice = "Loaded \(saved.name)."
                showingLoadSheet = false
            }
        }
    }

    private func cellButton(x: Int, y: Int) -> some View {
        let cell = draft.level.cell(x: x, y: y)
        let occupied = cell?.isOccupied == true

        return Button {
            draft.apply(selectedBrush, x: x, y: y)
            notice = nil
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(color(for: cell))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(
                                occupied ? Color.black : Color.gray,
                                lineWidth: occupied ? 2 : 1.5
                            )
                    )

                if y == 0 && x == draft.goalColumn {
                    Image(systemName: "flag.fill")
                        .foregroundStyle(.mint)
                        .shadow(color: .black, radius: 2)
                }
            }
            .frame(width: 46, height: 46)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            "Column \(x + 1), row \(y + 1), " +
            (occupied ? "occupied" : "empty") +
            (y == 0 && x == draft.goalColumn ? ", goal" : "")
        )
    }

    private func color(for cell: LevelCell?) -> Color {
        guard let cell, cell.isOccupied else {
            return Color.gray.opacity(0.22)
        }

        switch cell.colorIndex {
        case 1: return .red
        case 2: return .blue
        case 3: return .green
        case 4: return .yellow
        default: return .gray
        }
    }

    private func color(for brush: EditorBrush) -> Color {
        switch brush {
        case .red: return .red
        case .blue: return .blue
        case .green: return .green
        case .yellow: return .yellow
        case .gray: return .gray
        case .erase: return .black
        case .goal: return .mint
        }
    }
}
