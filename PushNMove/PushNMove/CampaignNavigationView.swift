import SwiftUI

struct CampaignNavigationView: View {
    let progress: LevelProgress
    let onSelectLevel: (Int) -> Void
    let onOpenTutorial: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedChapterID = CampaignCatalog.chapters.first?.id ?? ""
    @State private var searchText = ""

    private var chapter: CampaignChapter? {
        CampaignCatalog.chapters.first { $0.id == selectedChapterID }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        onOpenTutorial()
                        dismiss()
                    } label: {
                        Label("Interactive Tutorials", systemImage: "graduationcap")
                    }
                }

                Section("Chapters") {
                    ForEach(CampaignCatalog.chapters) { item in
                        Button {
                            selectedChapterID = item.id
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title).font(.headline)
                                    Text(item.description).font(.caption).foregroundStyle(.secondary)
                                    Text("\(item.levelIDs.filter(progress.isComplete).count) of \(item.levelIDs.count) complete")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if !item.isUnlocked(using: progress) {
                                    Image(systemName: "lock.fill").foregroundStyle(.secondary)
                                } else {
                                    Image(systemName: item.id == selectedChapterID ? "chevron.down" : "chevron.right")
                                }
                            }
                            .pnmCard(tint: item.isUnlocked(using: progress) ? PushNMovePalette.parkGreen : .gray)
                        }
                        .disabled(!item.isUnlocked(using: progress))
                    }
                }

                if let chapter {
                    Section(chapter.title) {
                        ForEach(chapter.levelIDs, id: \.self) { levelID in
                            if let entry = CampaignCatalog.entry(for: levelID),
                               searchText.isEmpty || entry.title.localizedCaseInsensitiveContains(searchText) {
                                let available = CampaignCatalog.isAvailable(levelID, progress: progress)
                                Button {
                                    onSelectLevel(levelID)
                                    dismiss()
                                } label: {
                                    let game = LevelCatalog.makeGame(for: levelID)
                                    HStack(spacing: 12) {
                                        LevelThumbnailView(level: game.level)
                                            .frame(width: 76, height: 52)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("\(levelID). \(entry.title)").font(.headline)
                                            Text(entry.description).font(.caption).foregroundStyle(.secondary)
                                            Text(LevelPreviewMetadata.make(
                                                id: String(levelID),
                                                name: entry.title,
                                                level: game.level,
                                                completed: progress.isComplete(levelID)
                                            ).difficulty.title)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: progress.isComplete(levelID) ? "checkmark.circle.fill" : (available ? "play.circle" : "lock.fill"))
                                            .foregroundStyle(progress.isComplete(levelID) ? .green : .secondary)
                                    }
                                }
                                .disabled(!available)
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search campaign levels")
            .navigationTitle("Play")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct TutorialObjectiveView: View {
    let step: TutorialStep
    let onSkip: () -> Void
    let onRestart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Tutorial objective", systemImage: "graduationcap")
                .font(.caption.weight(.semibold))
            Text(step.objective.title).font(.headline)
            Text(step.message).font(.caption)
            HStack {
                Button("Restart", action: onRestart)
                Button("Skip tutorial", action: onSkip)
            }
            .font(.caption)
        }
        .pnmCard(tint: PushNMovePalette.warmGold)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tutorial objective: \(step.objective.title). \(step.message)")
    }
}
