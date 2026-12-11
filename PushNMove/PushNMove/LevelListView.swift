import SwiftUI

/// Every built-in level in ascending numeric order. Nothing is locked.
struct LevelListView: View {
    let progress: LevelProgress
    let onSelectLevel: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(LevelCatalog.levels) { entry in
                        Button {
                            onSelectLevel(entry.id)
                            dismiss()
                        } label: {
                            LevelRow(
                                entry: entry,
                                level: LevelListView.previewLevel(for: entry.id),
                                completed: progress.isComplete(entry.id),
                                bestMoves: progress.bestMoves(for: entry.id)
                            )
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(PushNMovePalette.card)
                    }
                } footer: {
                    Text("\(progress.completedCount) of \(LevelCatalog.levels.count) levels cleared")
                }
            }
            .scrollContentBackground(.hidden)
            .background(PushNMovePalette.background)
            .navigationTitle("Levels")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private static let previews: [Int: Level] = Dictionary(
        uniqueKeysWithValues: LevelCatalog.levels.map { ($0.id, LevelCatalog.makeGame(for: $0.id).level) }
    )

    static func previewLevel(for id: Int) -> Level {
        previews[id] ?? LevelCatalog.makeGame(for: id).level
    }
}

private struct LevelRow: View {
    let entry: TrainingLevel
    let level: Level
    let completed: Bool
    let bestMoves: Int?

    var body: some View {
        HStack(spacing: 14) {
            Text("\(LevelCatalog.displayNumber(for: entry.id))")
                .font(.title3.monospacedDigit().weight(.bold))
                .frame(width: 36)
                .foregroundStyle(PushNMovePalette.accent)
            LevelThumbnailView(level: level)
                .frame(width: 76, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(entry.description)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(2)
                if let bestMoves {
                    Text("Best: \(bestMoves) moves")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(PushNMovePalette.accent)
                }
            }
            Spacer(minLength: 4)
            Image(systemName: completed ? "checkmark.circle.fill" : "play.circle")
                .font(.title2)
                .foregroundStyle(completed ? .green : .white.opacity(0.8))
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Level \(LevelCatalog.displayNumber(for: entry.id)): \(entry.title)\(completed ? ", cleared" : "")")
    }
}

struct TutorialObjectiveView: View {
    let step: TutorialStep
    let stepNumber: Int
    let stepCount: Int
    let onSkip: () -> Void
    let onRestart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Tutorial · Step \(stepNumber) of \(stepCount)", systemImage: "graduationcap.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(PushNMovePalette.warmGold)
            Text(step.objective.title)
                .font(.headline)
                .foregroundStyle(.white)
            Text(step.message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
            HStack(spacing: 16) {
                Button("Restart", action: onRestart)
                Button("Skip tutorial", action: onSkip)
            }
            .font(.caption.weight(.semibold))
            .tint(PushNMovePalette.warmGold)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PushNMovePalette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(PushNMovePalette.warmGold.opacity(0.6), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tutorial step \(stepNumber) of \(stepCount): \(step.objective.title). \(step.message)")
    }
}
