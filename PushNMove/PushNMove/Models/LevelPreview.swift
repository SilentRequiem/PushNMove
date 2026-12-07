import SwiftUI
import Foundation

struct LevelPreviewMetadata: Equatable, Sendable, Identifiable {
    let id: String
    let name: String
    let width: Int
    let height: Int
    let occupiedCellCount: Int
    let colorCount: Int
    let connectedGroupCount: Int
    let gadgetNames: [String]
    let difficulty: DifficultyRating
    let difficultyExplanation: String
    let verification: String
    let verifiedSolutionLength: Int?
    let isCompleted: Bool

    static func make(id: String, name: String, level: Level, estimate: DifficultyEstimate? = nil, verification: String = "Not analyzed", solutionLength: Int? = nil, completed: Bool = false) -> LevelPreviewMetadata {
        LevelPreviewMetadata(
            id: id,
            name: name,
            width: level.width,
            height: level.height,
            occupiedCellCount: level.cells.filter(\.isOccupied).count,
            colorCount: Set(level.cells.filter(\.isOccupied).map(\.colorIndex)).count,
            connectedGroupCount: level.visualRegions().count,
            gadgetNames: Array(repeating: "Manhole", count: level.manholes.count)
                + Array(repeating: "Pullout switch", count: level.pulloutSwitches.count)
                + Array(repeating: "Reset switch", count: level.resetSwitches.count),
            difficulty: estimate?.rating ?? .unrated,
            difficultyExplanation: estimate?.explanation ?? "Difficulty has not been estimated.",
            verification: verification,
            verifiedSolutionLength: solutionLength,
            isCompleted: completed
        )
    }
}

enum LevelPreviewSort: String, CaseIterable, Hashable, Sendable {
    case name
    case difficulty
    case boardSize
    case verification
}

struct LevelPreviewCache: Sendable {
    private var values: [String: LevelPreviewMetadata] = [:]
    private var insertionOrder: [String] = []
    let maxEntries: Int

    init(maxEntries: Int = 64) {
        self.maxEntries = max(1, maxEntries)
    }

    mutating func metadata(for fingerprint: String) -> LevelPreviewMetadata? { values[fingerprint] }

    mutating func insert(_ metadata: LevelPreviewMetadata, fingerprint: String) {
        if values[fingerprint] == nil {
            insertionOrder.append(fingerprint)
        }
        values[fingerprint] = metadata
        while insertionOrder.count > maxEntries {
            let evicted = insertionOrder.removeFirst()
            values.removeValue(forKey: evicted)
        }
    }

    mutating func invalidate(fingerprint: String) {
        values.removeValue(forKey: fingerprint)
        insertionOrder.removeAll { $0 == fingerprint }
    }

    var count: Int { values.count }
}

struct LevelThumbnailView: View {
    let level: Level

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, size in
                let cellWidth = size.width / CGFloat(max(level.width, 1))
                let cellHeight = size.height / CGFloat(max(level.height, 1))
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.12)))
                for y in 0..<level.height {
                    for x in 0..<level.width {
                        guard let cell = level.cell(x: x, y: y), cell.isOccupied else { continue }
                        let color = LevelColorPalette.color(at: cell.colorIndex, in: level.palette)
                        let rect = CGRect(x: CGFloat(x) * cellWidth, y: CGFloat(y) * cellHeight, width: max(1, cellWidth - 1), height: max(1, cellHeight - 1))
                        context.fill(Path(rect), with: .color(Color(red: color.rgb.red, green: color.rgb.green, blue: color.rgb.blue)))
                    }
                }
            }
            .accessibilityLabel("\(level.width) by \(level.height) puzzle preview with \(level.cells.filter(\.isOccupied).count) occupied cells")
        }
        .aspectRatio(CGFloat(max(level.width, 1)) / CGFloat(max(level.height, 1)), contentMode: .fit)
    }
}
