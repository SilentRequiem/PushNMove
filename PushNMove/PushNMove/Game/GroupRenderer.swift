//
//  GroupRenderer.swift
//  PushNMove
//
//  Created by Computer Science Swift on 11/16/26.
//



import RealityKit
import UIKit

enum GroupRenderer {

    private static let edgeWidth: Float = 0.006
    private static let edgeDepth: Float = 0.003

    /// Creates the layer containing all visible block shapes.
    static func makeLayer(from level: Level) -> Entity {
        let layer = Entity()
        layer.name = "ShapeLayer"

        updateLayer(layer, from: level)

        return layer
    }

    /// Rebuilds only shapes whose layout or depth changed.
    static func sync(
        in board: Entity,
        from level: Level
    ) {
        guard let layer = board.findEntity(
            named: "ShapeLayer"
        ) else {
            return
        }

        updateLayer(layer, from: level)
    }

    private static func updateLayer(
        _ layer: Entity,
        from level: Level
    ) {
        let regions = level.visualRegions()

        let names = Set(
            regions.map { name(for: $0) }
        )

        // Remove shapes that no longer match the level.
        for child in Array(layer.children) {
            if !names.contains(child.name) {
                child.removeFromParent()
            }
        }

        // Keep unchanged shapes instead of rebuilding every frame.
        for region in regions {
            let shapeName = name(for: region)

            if layer.findEntity(named: shapeName) == nil,
               let shape = makeShape(
                from: region,
                in: level
               ) {
                layer.addChild(shape)
            }
        }
    }

    private static func name(
        for region: BlockVisualRegion
    ) -> String {
        guard let first = region.cells.first else {
            return "EmptyShape"
        }

        return "Shape_\(first.x)_\(first.y)_\(region.colorIndex)_\(region.pullDepth)_\(region.cells.count)"
    }

    private static func makeShape(
        from region: BlockVisualRegion,
        in level: Level
    ) -> ModelEntity? {
        guard let mesh = makeMesh(
            from: region,
            in: level
        ) else {
            return nil
        }

        let shape = ModelEntity(
            mesh: mesh,
            materials: [
                BoardRenderer.material(
                    for: region.colorIndex
                )
            ]
        )

        shape.name = name(for: region)
        shape.position.z = BoardRenderer.centerZ(
            for: region.pullDepth
        )

        shape.addChild(
            makeOutline(
                for: region,
                in: level
            )
        )

        return shape
    }

    /// Creates front, back, and exposed side faces.
    private static func makeMesh(
        from region: BlockVisualRegion,
        in level: Level
    ) -> MeshResource? {
        let spacing =
            BoardRenderer.blockSize + BoardRenderer.blockGap

        let length = BoardRenderer.blockSize
            + Float(region.pullDepth) * BoardRenderer.depthStep

        let front = length / 2
        let back = -length / 2
        let members = Set(region.cells)

        var vertices: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        func quad(
            _ a: SIMD3<Float>,
            _ b: SIMD3<Float>,
            _ c: SIMD3<Float>,
            _ d: SIMD3<Float>,
            normal: SIMD3<Float>
        ) {
            let start = UInt32(vertices.count)

            vertices.append(contentsOf: [a, b, c, d])
            normals.append(contentsOf: Array(
                repeating: normal,
                count: 4
            ))

            indices.append(contentsOf: [
                start, start + 1, start + 2,
                start, start + 2, start + 3
            ])
        }

        for cell in region.cells {
            let center = BoardRenderer.blockCenter(
                x: cell.x,
                y: cell.y,
                in: level
            )

            let x0 = center.x - spacing / 2
            let x1 = center.x + spacing / 2
            let y0 = center.y - spacing / 2
            let y1 = center.y + spacing / 2

            // Continuous front and back surfaces.
            quad(
                [x0, y0, front],
                [x1, y0, front],
                [x1, y1, front],
                [x0, y1, front],
                normal: [0, 0, 1]
            )

            quad(
                [x1, y0, back],
                [x0, y0, back],
                [x0, y1, back],
                [x1, y1, back],
                normal: [0, 0, -1]
            )

            // Internal faces are omitted.
            if !members.contains(
                GridCellPosition(x: cell.x - 1, y: cell.y)
            ) {
                quad(
                    [x0, y0, back],
                    [x0, y0, front],
                    [x0, y1, front],
                    [x0, y1, back],
                    normal: [-1, 0, 0]
                )
            }

            if !members.contains(
                GridCellPosition(x: cell.x + 1, y: cell.y)
            ) {
                quad(
                    [x1, y0, front],
                    [x1, y0, back],
                    [x1, y1, back],
                    [x1, y1, front],
                    normal: [1, 0, 0]
                )
            }

            if !members.contains(
                GridCellPosition(x: cell.x, y: cell.y - 1)
            ) {
                quad(
                    [x0, y1, front],
                    [x1, y1, front],
                    [x1, y1, back],
                    [x0, y1, back],
                    normal: [0, 1, 0]
                )
            }

            if !members.contains(
                GridCellPosition(x: cell.x, y: cell.y + 1)
            ) {
                quad(
                    [x0, y0, back],
                    [x1, y0, back],
                    [x1, y0, front],
                    [x0, y0, front],
                    normal: [0, -1, 0]
                )
            }
        }

        var descriptor = MeshDescriptor(name: "BlockShape")
        descriptor.positions = MeshBuffer(vertices)
        descriptor.normals = MeshBuffer(normals)
        descriptor.primitives = .triangles(indices)

        return try? MeshResource.generate(from: [descriptor])
    }

    /// Adds dark trim only to the exposed front edges.
    private static func makeOutline(
        for region: BlockVisualRegion,
        in level: Level
    ) -> Entity {
        let outline = Entity()
        outline.name = "Outline"

        let length = BoardRenderer.blockSize
            + Float(region.pullDepth) * BoardRenderer.depthStep

        outline.position.z = length / 2 + 0.002

        let spacing =
            BoardRenderer.blockSize + BoardRenderer.blockGap

        let members = Set(region.cells)

        let borderMaterial = SimpleMaterial(
            color: .black,
            roughness: 0.85,
            isMetallic: false
        )

        func addEdge(
            position: SIMD3<Float>,
            size: SIMD3<Float>
        ) {
            let edge = ModelEntity(
                mesh: .generateBox(size: size),
                materials: [borderMaterial]
            )

            edge.position = position
            outline.addChild(edge)
        }

        for cell in region.cells {
            let center = BoardRenderer.blockCenter(
                x: cell.x,
                y: cell.y,
                in: level
            )

            let half = spacing / 2

            if !members.contains(
                GridCellPosition(x: cell.x - 1, y: cell.y)
            ) {
                addEdge(
                    position: [center.x - half, center.y, 0],
                    size: [
                        edgeWidth,
                        spacing + edgeWidth,
                        edgeDepth
                    ]
                )
            }

            if !members.contains(
                GridCellPosition(x: cell.x + 1, y: cell.y)
            ) {
                addEdge(
                    position: [center.x + half, center.y, 0],
                    size: [
                        edgeWidth,
                        spacing + edgeWidth,
                        edgeDepth
                    ]
                )
            }

            if !members.contains(
                GridCellPosition(x: cell.x, y: cell.y - 1)
            ) {
                addEdge(
                    position: [center.x, center.y + half, 0],
                    size: [
                        spacing + edgeWidth,
                        edgeWidth,
                        edgeDepth
                    ]
                )
            }

            if !members.contains(
                GridCellPosition(x: cell.x, y: cell.y + 1)
            ) {
                addEdge(
                    position: [center.x, center.y - half, 0],
                    size: [
                        spacing + edgeWidth,
                        edgeWidth,
                        edgeDepth
                    ]
                )
            }
        }

        return outline
    }
}
