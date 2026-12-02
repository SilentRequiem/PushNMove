import Foundation

/// A top-side portal attached to a block. Its world depth comes from that
/// block at runtime, so moving the block also moves the opening.
nonisolated struct Manhole: Codable, Equatable, Hashable, Identifiable, Sendable {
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

nonisolated struct ManholeTraversal: Equatable, Sendable {
    let source: Manhole
    let destination: Manhole
    let start: PlayerState
    let end: PlayerState
}
