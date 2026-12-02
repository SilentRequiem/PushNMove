import Foundation

/// A floor-mounted switch that retracts every puzzle block when jumped on.
nonisolated struct ResetSwitch: Codable, Equatable, Hashable, Identifiable, Sendable {
    let id: UUID
    var column: Int
    var depth: Int

    init(id: UUID = UUID(), column: Int, depth: Int) {
        self.id = id
        self.column = column
        self.depth = depth
    }
}

/// Captures a reset as one reversible presentation event.
nonisolated struct ResetSwitchActivation: Equatable, Sendable {
    let resetSwitch: ResetSwitch
    let affectedCells: [GridCellPosition]
    let start: PlayerState
    let end: PlayerState
}
