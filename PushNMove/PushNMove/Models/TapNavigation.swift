import Foundation
import Observation
import simd

enum SceneSelectionTarget: Equatable {
    case surface(position: SIMD2<Float>, elevation: Int)
    case blockFace(
        cell: GridCellPosition,
        face: BlockContactFace,
        approach: SIMD2<Float>,
        elevation: Int
    )
    case gadget(position: SIMD2<Float>, elevation: Int)
    case goal(position: SIMD2<Float>, elevation: Int)

    var destination: SIMD2<Float> {
        switch self {
        case .surface(let position, _), .gadget(let position, _), .goal(let position, _):
            return position
        case .blockFace(_, _, let approach, _):
            return approach
        }
    }

    var elevation: Int {
        switch self {
        case .surface(_, let elevation), .gadget(_, let elevation), .goal(_, let elevation):
            return elevation
        case .blockFace(_, _, _, let elevation):
            return elevation
        }
    }
}

enum NavigationResult: Equatable {
    case ready([SIMD2<Float>])
    case unreachable
}

/// Bounded path planning over a quarter-grid lattice. Execution remains in the
/// continuous movement controller; these waypoints are intentions, not motion.
enum TapRoutePlanner {
    static let resolution: Float = 0.25
    static let arrivalTolerance: Float = 0.08
    static let maximumVisitedNodes = 2_500
    static let maximumWaypoints = 48

    private struct Node: Hashable {
        let x: Int
        let y: Int

        var position: SIMD2<Float> {
            SIMD2<Float>(Float(x) * resolution, Float(y) * resolution)
        }
    }

    static func route(
        in level: Level,
        from start: SIMD2<Float>,
        to destination: SIMD2<Float>,
        elevation: Int
    ) -> NavigationResult {
        guard isSafe(destination, elevation: elevation, in: level),
              isSafe(start, elevation: elevation, in: level) else {
            return .unreachable
        }
        if segmentIsSafe(from: start, to: destination, elevation: elevation, in: level) {
            return .ready([destination])
        }

        let startNode = node(near: start)
        let goalNode = node(near: destination)
        var frontier = [startNode]
        var costs = [startNode: Float.zero]
        var parent: [Node: Node] = [:]
        var visited = 0

        while !frontier.isEmpty && visited < maximumVisitedNodes {
            frontier.sort {
                score($0, cost: costs[$0] ?? .infinity, goal: goalNode)
                    < score($1, cost: costs[$1] ?? .infinity, goal: goalNode)
            }
            let current = frontier.removeFirst()
            visited += 1
            if current == goalNode {
                let nodes = reconstruct(goalNode, parent: parent)
                let simplified = simplify(
                    nodes.map(\.position) + [destination],
                    elevation: elevation,
                    level: level
                )
                return simplified.count <= maximumWaypoints
                    ? .ready(simplified) : .unreachable
            }

            for neighbor in neighbors(of: current) {
                guard isSafe(neighbor.position, elevation: elevation, in: level),
                      segmentIsSafe(
                        from: current.position,
                        to: neighbor.position,
                        elevation: elevation,
                        in: level
                      ) else { continue }
                let diagonal = neighbor.x != current.x && neighbor.y != current.y
                let candidate = (costs[current] ?? 0) + (diagonal ? 1.414 : 1)
                if candidate < costs[neighbor, default: .infinity] {
                    costs[neighbor] = candidate
                    parent[neighbor] = current
                    if !frontier.contains(neighbor) { frontier.append(neighbor) }
                }
            }
        }
        return .unreachable
    }

    static func isSafe(
        _ position: SIMD2<Float>,
        elevation: Int,
        in level: Level
    ) -> Bool {
        let radius = GameState.continuousCollisionRadius
        guard position.x >= radius - 0.5,
              position.x <= Float(level.width) - 0.5 - radius,
              position.y >= radius - 0.5,
              position.y <= Float(GameState.maxPlayerDepth) + 0.5 - radius else {
            return false
        }

        let row = level.height - 1 - elevation
        if row >= 0 && row < level.height {
            for column in 0..<level.width {
                guard let cell = level.cell(x: column, y: row), cell.isOccupied else {
                    continue
                }
                let minimum = SIMD2<Float>(Float(column) - 0.5, -0.5)
                let maximum = SIMD2<Float>(
                    Float(column) + 0.5, Float(cell.pullDepth) + 0.5
                )
                if simd_distance(position, simd_clamp(position, minimum, maximum))
                    < radius { return false }
            }
        }

        guard elevation > 0 else { return true }
        let supportRow = level.height - elevation
        guard supportRow >= 0 && supportRow < level.height else { return false }
        for column in 0..<level.width where abs(position.x - Float(column)) <= 0.5 {
            guard let cell = level.cell(x: column, y: supportRow), cell.isOccupied else {
                continue
            }
            if position.y >= -0.45 && position.y <= Float(cell.pullDepth) + 0.45 {
                return true
            }
        }
        return false
    }

    static func segmentIsSafe(
        from start: SIMD2<Float>,
        to end: SIMD2<Float>,
        elevation: Int,
        in level: Level
    ) -> Bool {
        let distance = simd_distance(start, end)
        let count = max(1, Int(ceil(distance / 0.05)))
        for index in 0...count {
            let amount = Float(index) / Float(count)
            if !isSafe(simd_mix(start, end, SIMD2<Float>(repeating: amount)),
                       elevation: elevation, in: level) {
                return false
            }
        }
        return true
    }

    private static func node(near position: SIMD2<Float>) -> Node {
        Node(
            x: Int((position.x / resolution).rounded()),
            y: Int((position.y / resolution).rounded())
        )
    }

    private static func neighbors(of node: Node) -> [Node] {
        (-1...1).flatMap { x in
            (-1...1).compactMap { y in
                x == 0 && y == 0 ? nil : Node(x: node.x + x, y: node.y + y)
            }
        }
    }

    private static func score(_ node: Node, cost: Float, goal: Node) -> Float {
        cost + simd_distance(node.position, goal.position) / resolution
    }

    private static func reconstruct(_ goal: Node, parent: [Node: Node]) -> [Node] {
        var path = [goal]
        var current = goal
        while let previous = parent[current] {
            path.append(previous)
            current = previous
        }
        return path.reversed()
    }

    private static func simplify(
        _ path: [SIMD2<Float>],
        elevation: Int,
        level: Level
    ) -> [SIMD2<Float>] {
        guard path.count > 2 else { return path }
        var result = [path[0]]
        var anchor = 0
        while anchor < path.count - 1 {
            var next = path.count - 1
            while next > anchor + 1 && !segmentIsSafe(
                from: path[anchor], to: path[next], elevation: elevation, in: level
            ) {
                next -= 1
            }
            result.append(path[next])
            anchor = next
        }
        return Array(result.dropFirst())
    }
}

@MainActor
@Observable
final class TapNavigationController {
    private(set) var selectedTarget: SceneSelectionTarget?
    private(set) var waypoints: [SIMD2<Float>] = []
    private(set) var isNavigating = false
    private(set) var isUnreachable = false
    private(set) var revision = 0

    func select(_ target: SceneSelectionTarget, route: NavigationResult) {
        selectedTarget = target
        isUnreachable = route == .unreachable
        switch route {
        case .ready(let points):
            waypoints = points
            isNavigating = !points.isEmpty
        case .unreachable:
            waypoints = []
            isNavigating = false
        }
        revision += 1
    }

    func reachedWaypoint() {
        if !waypoints.isEmpty { waypoints.removeFirst() }
        isNavigating = !waypoints.isEmpty
    }

    func cancel(clearSelection: Bool = true) {
        waypoints = []
        isNavigating = false
        isUnreachable = false
        if clearSelection { selectedTarget = nil }
        revision += 1
    }
}
