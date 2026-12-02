//
//  PlayerAction.swift
//  PushNMove
//
//  Created by Computer Science Swift on 10/31/26.
//


import Foundation

/// Lists the actions that touch, keyboard, and controller input can send.
nonisolated enum PlayerAction: Sendable {
    case move(GridDirection)
    case pull
    case push
    case jump
    case grab
    case releaseGrab
    case undo
    case reset
}

nonisolated extension PlayerAction {
    var isJump: Bool {
        if case .jump = self { return true }
        return false
    }

    var isBlockManipulation: Bool {
        if case .push = self { return true }
        if case .pull = self { return true }
        return false
    }

    var isReleaseGrab: Bool {
        if case .releaseGrab = self { return true }
        return false
    }
}
