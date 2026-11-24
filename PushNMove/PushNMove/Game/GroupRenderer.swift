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
    private static let depthMarkerPrefix = "RenderedDepth_"
    private static let transitionDuration: TimeInterval = 0.14
    private static let sparkleName = "BlockMoveSparkles"
    static let sparkleCount = 5

    static func sparkleFrontOffset(for depth: UInt8) -> Float {
        blockLength(for: depth) / 2 + 0.008
    }

    /// Shapes are translated only in Z. The moving shape's X/Y are in board
    /// coordinates, so sparkle origins must use the actual region cells.
    static func sparkleStart(
        for index: Int,
        in region: BlockVisualRegion,
        level: Level
    ) -> SIMD3<Float> {
        let front = sparkleFrontOffset(for: region.pullDepth)
        guard !region.cells.isEmpty else {
            return [0, 0, front]
        }

        let cell = region.cells[index % region.cells.count]
        let center = BoardRenderer.blockCenter(
            x: cell.x,
            y: cell.y,
            in: level
        )
        let spread = BoardRenderer.blockSize * 0.18
        let offsets: [SIMD2<Float>] = [
            [-spread, spread],
            [spread, spread],
            [0, 0],
            [-spread, -spread],
            [spread, -spread]
        ]
        let offset = offsets[index % offsets.count]
        return [
            center.x + offset.x,
            center.y + offset.y,
            front
        ]
    }

    static func blockLength(for depth: UInt8) -> Float {
        BoardRenderer.blockSize + Float(depth) * BoardRenderer.depthStep
    }

    static func relativeDepthScale(from old: UInt8, to new: UInt8) -> Float {
        blockLength(for: old) / blockLength(for: new)
    }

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

        let names = Set(regions.map { name(for: $0) })

        for child in Array(layer.children) where !names.contains(child.name) {
            child.removeFromParent()
        }

        for region in regions {
            let shapeName = name(for: region)
            if let existing = layer.children.first(where: {
                $0.name == shapeName
            }) as? ModelEntity {
                updateDepth(
                    of: existing,
                    to: region,
                    in: level,
                    relativeTo: layer
                )
            } else if let shape = makeShape(from: region, in: level) {
                layer.addChild(shape)
            }
        }
    }

    /// Keep shape identity stable while its pull depth changes.
    static func name(for region: BlockVisualRegion) -> String {
        guard let first = region.cells.first else { return "EmptyShape" }
        return "Shape_\(first.x)_\(first.y)_\(region.colorIndex)_\(region.cells.count)"
    }

    private static func renderedDepthMarker(for depth: UInt8) -> String {
        depthMarkerPrefix + String(depth)
    }

    private static func updateDepth(
        of shape: ModelEntity,
        to region: BlockVisualRegion,
        in level: Level,
        relativeTo layer: Entity
    ) {
        guard let marker = shape.children.first(where: {
            $0.name.hasPrefix(depthMarkerPrefix)
        }) else {
            return
        }

        let oldValue = marker.name.dropFirst(depthMarkerPrefix.count)
        guard let previousDepth = UInt8(oldValue),
              previousDepth != region.pullDepth,
              let newMesh = makeMesh(from: region, in: level),
              var model = shape.model else {
            return
        }

        // Preserve the current appearance if a repeat input interrupts a tween.
        let previousLength = blockLength(for: previousDepth) * shape.scale.z
        let previousCenter = shape.position.z
        let targetLength = blockLength(for: region.pullDepth)

        shape.stopAllAnimations(recursive: false)
        model.mesh = newMesh
        shape.model = model

        shape.findEntity(named: "Outline")?.removeFromParent()
        shape.addChild(makeOutline(for: region, in: level))
        marker.name = renderedDepthMarker(for: region.pullDepth)

        var start = shape.transform
        start.translation.z = previousCenter
        start.scale.z = previousLength / targetLength
        shape.transform = start

        var destination = start
        destination.translation.z = BoardRenderer.centerZ(
            for: region.pullDepth
        )
        destination.scale.z = 1

        shape.move(
            to: destination,
            relativeTo: layer,
            duration: transitionDuration,
            timingFunction: .easeInOut
        )
        pulseSparkles(on: shape, for: region, in: level)
    }

    /// Brief gleams on the changed block faces. Reuse the same dot entities
    /// and shrink them fully to zero at the end so none remain visible.
    private static func pulseSparkles(
        on shape: Entity,
        for region: BlockVisualRegion,
        in level: Level
    ) {
        let root: Entity
        if let existing = shape.children.first(where: {
            $0.name == sparkleName
        }) {
            root = existing
        } else {
            let created = Entity()
            created.name = sparkleName
            let colors: [UIColor] = [
                .white, .systemYellow, .systemMint
            ]
            for index in 0..<sparkleCount {
                let dot = ModelEntity(
                    mesh: .generateSphere(radius: 0.0055),
                    materials: [
                        UnlitMaterial(color: colors[index % colors.count])
                    ]
                )
                dot.name = "Sparkle_\(index)"
                created.addChild(dot)
            }
            shape.addChild(created)
            root = created
        }

        root.position = .zero
        root.isEnabled = true
        let count = Float(sparkleCount)
        for (index, dot) in root.children.enumerated() {
            dot.stopAllAnimations(recursive: false)
            let origin = sparkleStart(
                for: index,
                in: region,
                level: level
            )

            var start = dot.transform
            start.translation = origin
            start.scale = SIMD3<Float>(repeating: 1)
            dot.transform = start

            let angle = Float(index) * (Float.pi * 2 / count)
            var destination = start
            destination.translation = origin + SIMD3<Float>(
                cos(angle) * 0.022,
                sin(angle) * 0.022,
                0.004
            )
            destination.scale = .zero

            dot.move(
                to: destination,
                relativeTo: root,
                duration: 0.30,
                timingFunction: .easeOut
            )
        }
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

        let marker = Entity()
        marker.name = renderedDepthMarker(for: region.pullDepth)
        shape.addChild(marker)

        return shape
    }

    /// Creates front, back, and exposed side faces.
    private static func makeMesh(
        from region: BlockVisualRegion,
        in level: Level
    ) -> MeshResource? {
        let spacing =
            BoardRenderer.blockSize + BoardRenderer.blockGap

        let length = blockLength(for: region.pullDepth)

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

        let length = blockLength(for: region.pullDepth)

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
