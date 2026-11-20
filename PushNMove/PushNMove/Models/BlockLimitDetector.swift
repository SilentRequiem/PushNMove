import Foundation

enum BlockLimitEvent: Equatable {
    case fullyExtended
    case fullyPushedIn
}

/// Keeps limit detection separate from the device's vibration hardware.
enum BlockLimitDetector {
    static func event(
        for action: PlayerAction,
        before: Level,
        after: Level,
        target: GridCellPosition?,
        maxDepth: UInt8 = GameState.maxPullDepth
    ) -> BlockLimitEvent? {
        guard let target,
              let oldCell = before.cell(x: target.x, y: target.y),
              let newCell = after.cell(x: target.x, y: target.y),
              oldCell.isOccupied,
              newCell.isOccupied else {
            return nil
        }

        switch action {
        case .pull:
            return oldCell.pullDepth < maxDepth
                && newCell.pullDepth == maxDepth
                ? .fullyExtended : nil

        case .push:
            return oldCell.pullDepth > 0
                && newCell.pullDepth == 0
                ? .fullyPushedIn : nil

        default:
            return nil
        }
    }
}
