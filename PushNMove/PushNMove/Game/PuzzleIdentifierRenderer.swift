import RealityKit
import UIKit

/// Presentation-only labels provide a redundant cue for color-matched mechanics.
enum PuzzleIdentifierRenderer {
    static let rootName = "PuzzleIdentifierRoot"

    static func sync(in board: Entity, from level: Level, enabled: Bool) {
        let signature = enabled ? level.cells.map {
            "\($0.isOccupied ? 1 : 0)-\($0.colorIndex)-\($0.pullDepth)"
        }.joined(separator: ":") : "disabled"
        if let existing = board.findEntity(named: rootName),
           existing.children.first?.name == signature {
            return
        }
        board.findEntity(named: rootName)?.removeFromParent()
        guard enabled else {
            let disabled = Entity()
            disabled.name = rootName
            let marker = Entity()
            marker.name = signature
            disabled.addChild(marker)
            board.addChild(disabled)
            return
        }

        let relevantColors = Set(
            level.manholes.map(\.colorIndex) + level.pulloutSwitches.map(\.colorIndex)
        )
        guard !relevantColors.isEmpty else { return }

        let root = Entity()
        root.name = rootName
        let signatureMarker = Entity()
        signatureMarker.name = signature
        root.addChild(signatureMarker)

        for row in 0..<level.height {
            for column in 0..<level.width {
                guard let cell = level.cell(x: column, y: row),
                      cell.isOccupied, relevantColors.contains(cell.colorIndex) else { continue }
                let label = makeLabel(for: cell.colorIndex)
                label.position = BlockMechanicIndicator.frontPosition(
                    column: column,
                    row: row,
                    pullDepth: cell.pullDepth,
                    in: level
                ) + [0.026, -0.027, 0.004]
                root.addChild(label)
            }
        }

        for manhole in level.manholes {
            addTopLabel(colorIndex: manhole.colorIndex, column: manhole.column, row: manhole.row, level: level, root: root)
        }
        for pulloutSwitch in level.pulloutSwitches {
            addTopLabel(colorIndex: pulloutSwitch.colorIndex, column: pulloutSwitch.column, row: pulloutSwitch.row, level: level, root: root)
        }
        board.addChild(root)
    }

    private static func addTopLabel(
        colorIndex: UInt8,
        column: Int,
        row: Int,
        level: Level,
        root: Entity
    ) {
        guard let cell = level.cell(x: column, y: row), cell.isOccupied else { return }
        let label = makeLabel(for: colorIndex)
        let center = BoardRenderer.blockCenter(x: column, y: row, in: level)
        label.position = [center.x + 0.025, center.y + BoardRenderer.blockSize / 2 + 0.008, BoardRenderer.frontZ(for: cell.pullDepth)]
        label.orientation = simd_quatf(angle: -.pi / 2, axis: [1, 0, 0])
        root.addChild(label)
    }

    private static func makeLabel(for colorIndex: UInt8) -> ModelEntity {
        let text = PuzzleVisualIdentifier.symbol(for: Int(colorIndex))
        let mesh = MeshResource.generateText(
            text,
            extrusionDepth: 0.0015,
            font: .boldSystemFont(ofSize: 0.035),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byClipping
        )
        return ModelEntity(mesh: mesh, materials: [UnlitMaterial(color: .white)])
    }
}
