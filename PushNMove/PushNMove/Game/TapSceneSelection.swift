import RealityKit
import simd

enum TapSceneSelection {
    static let layerName = "TapSelectionLayer"
    static let groundName = "TapGround"
    static let blockPrefix = "TapBlock_"
    private static let signaturePrefix = "TapSelectionSignature_"

    static func makeLayer(for level: Level) -> Entity {
        let layer = Entity()
        layer.name = layerName
        let signature = Entity()
        signature.name = signaturePrefix + selectionSignature(for: level)
        layer.addChild(signature)

        let spacing = BoardRenderer.blockSize + BoardRenderer.blockGap
        let floorY = -Float(level.height - 1) * spacing / 2
            - BoardRenderer.blockSize / 2
        let ground = selectableEntity(
            name: groundName,
            shape: .generateBox(size: [
                Float(level.width) * spacing,
                0.008,
                Float(GameState.maxPlayerDepth + 1) * BoardRenderer.depthStep
            ])
        )
        ground.position = [
            0,
            floorY - 0.004,
            Float(GameState.maxPlayerDepth) * BoardRenderer.depthStep / 2
        ]
        layer.addChild(ground)

        for row in 0..<level.height {
            for column in 0..<level.width {
                guard let cell = level.cell(x: column, y: row), cell.isOccupied else {
                    continue
                }
                let length = BoardRenderer.blockSize
                    + Float(cell.pullDepth) * BoardRenderer.depthStep
                let entity = selectableEntity(
                    name: blockName(column: column, row: row),
                    shape: .generateBox(size: [spacing, spacing, length])
                )
                let center = BoardRenderer.blockCenter(
                    x: column, y: row, in: level
                )
                entity.position = [
                    center.x,
                    center.y,
                    BoardRenderer.centerZ(for: cell.pullDepth)
                ]
                layer.addChild(entity)
            }
        }
        return layer
    }

    static func sync(in board: Entity, from level: Level) {
        guard let current = board.findEntity(named: layerName) else { return }
        let expected = signaturePrefix + selectionSignature(for: level)
        guard current.children.contains(where: { $0.name == expected }) else {
            current.removeFromParent()
            board.addChild(makeLayer(for: level))
            return
        }
    }

    static func resolve(
        entityName: String,
        hitPoint: SIMD3<Float>,
        level: Level
    ) -> SceneSelectionTarget? {
        if entityName == groundName {
            return .surface(
                position: BoardRenderer.gridPosition(for: hitPoint, in: level),
                elevation: 0
            )
        }
        guard let cellPosition = blockCell(from: entityName),
              let cell = level.cell(x: cellPosition.x, y: cellPosition.y),
              cell.isOccupied else { return nil }

        let center = BoardRenderer.blockCenter(
            x: cellPosition.x, y: cellPosition.y, in: level
        )
        let halfWidth = (BoardRenderer.blockSize + BoardRenderer.blockGap) / 2
        let top = center.y + halfWidth
        let front = BoardRenderer.frontZ(for: cell.pullDepth)
        let elevation = level.height - cellPosition.y
        let radius = GameState.continuousCollisionRadius + 0.52

        if abs(hitPoint.y - top) <= 0.025 {
            let depth = min(
                max(hitPoint.z / BoardRenderer.depthStep, 0),
                Float(cell.pullDepth)
            )
            return .surface(
                position: [Float(cellPosition.x), depth],
                elevation: elevation
            )
        }

        if abs(hitPoint.z - front) <= 0.035 {
            return .blockFace(
                cell: cellPosition,
                face: .front,
                approach: [Float(cellPosition.x), Float(cell.pullDepth) + radius],
                elevation: elevation - 1
            )
        }
        guard cell.pullDepth > 0 else { return nil }
        let depth = min(max(hitPoint.z / BoardRenderer.depthStep, 1), Float(cell.pullDepth))
        if hitPoint.x < center.x {
            return .blockFace(
                cell: cellPosition,
                face: .left,
                approach: [Float(cellPosition.x) - 1, depth],
                elevation: elevation - 1
            )
        }
        return .blockFace(
            cell: cellPosition,
            face: .right,
            approach: [Float(cellPosition.x) + 1, depth],
            elevation: elevation - 1
        )
    }

    static func markerPosition(
        for target: SceneSelectionTarget,
        in level: Level
    ) -> SIMD3<Float> {
        var player = PlayerState(
            column: Int(target.destination.x.rounded()),
            depth: Int(target.destination.y.rounded()),
            elevation: target.elevation,
            facing: .up,
            preciseColumn: target.destination.x,
            preciseDepth: target.destination.y
        )
        if case .blockFace(let cell, _, _, _) = target {
            player.column = cell.x
        }
        return BoardRenderer.playerPosition(for: player, in: level)
            + [0, 0.012, 0]
    }

    private static func selectableEntity(
        name: String,
        shape: ShapeResource
    ) -> Entity {
        let entity = Entity()
        entity.name = name
        entity.components.set(InputTargetComponent())
        var collision = CollisionComponent(shapes: [shape])
        collision.filter = CollisionFilter(group: [], mask: [])
        entity.components.set(collision)
        return entity
    }

    private static func blockName(column: Int, row: Int) -> String {
        "\(blockPrefix)\(column)_\(row)"
    }

    private static func blockCell(from name: String) -> GridCellPosition? {
        guard name.hasPrefix(blockPrefix) else { return nil }
        let values = name.dropFirst(blockPrefix.count).split(separator: "_")
        guard values.count == 2,
              let column = Int(values[0]), let row = Int(values[1]) else {
            return nil
        }
        return GridCellPosition(x: column, y: row)
    }

    private static func selectionSignature(for level: Level) -> String {
        level.cells.map { $0.isOccupied ? String($0.pullDepth) : "x" }
            .joined(separator: "-")
    }
}
