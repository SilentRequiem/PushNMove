import Foundation

/// A top-mounted gadget that fully extends every block matching its color.
/// Its position follows the supporting block at runtime.
nonisolated struct PulloutSwitch: Codable, Equatable, Hashable, Identifiable, Sendable {
    let id: UUID
    var column: Int
    var row: Int
    var colorIndex: UInt8

    init(id: UUID = UUID(), column: Int, row: Int, colorIndex: UInt8) {
        self.id = id
        self.column = column
        self.row = row
        self.colorIndex = colorIndex
    }
}

/// Presentation metadata retained with history for eventual reverse playback.
nonisolated struct PulloutSwitchActivation: Equatable, Sendable {
    let pulloutSwitch: PulloutSwitch
    let affectedCells: [GridCellPosition]
    let start: PlayerState
    let end: PlayerState
}
