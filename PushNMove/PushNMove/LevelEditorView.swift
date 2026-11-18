import SwiftUI

struct LevelEditorView: View {
    @Binding var draft: LevelEditorDraft
    let onPlaytest: (LevelEditorDraft) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedBrush: EditorBrush = .blue

    private let columns = Array(
        repeating: GridItem(.fixed(46), spacing: 4),
        count: 5
    )

    var body: some View {
        NavigationStack {
            ScrollView {
                HStack(alignment: .top, spacing: 24) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Wall")
                            .font(.headline)

                        LazyVGrid(columns: columns, spacing: 4) {
                            ForEach(0..<2, id: \.self) { y in
                                ForEach(0..<5, id: \.self) { x in
                                    cellButton(x: x, y: y)
                                }
                            }
                        }
                        .frame(width: 246)

                        Text("Start: column 3, on the floor")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("Goal: column \(draft.goalColumn + 1), at the top")
                            .font(.caption)
                            .foregroundStyle(.secondary)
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
                            }
                        }

                        Text("Select a brush, then tap a block. The Goal tool works on the top row.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if !draft.canPlaytest {
                            Text("Add at least one lower block before playtesting.")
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
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Playtest") {
                        onPlaytest(draft)
                    }
                    .disabled(!draft.canPlaytest)
                }
            }
        }
    }

    private func cellButton(x: Int, y: Int) -> some View {
        let cell = draft.level.cell(x: x, y: y)

        return Button {
            draft.apply(selectedBrush, x: x, y: y)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(color(for: cell))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(.black.opacity(0.7), lineWidth: 2)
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
            (cell?.isOccupied == true ? "occupied" : "empty") +
            (y == 0 && x == draft.goalColumn ? ", goal" : "")
        )
    }

    private func color(for cell: LevelCell?) -> Color {
        guard let cell, cell.isOccupied else {
            return Color.gray.opacity(0.13)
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
