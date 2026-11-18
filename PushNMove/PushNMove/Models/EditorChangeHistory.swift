import Foundation

/// Stores editor changes separately from gameplay Undo.
struct EditorChangeHistory {
    static let maxSteps = 50

    private var undoStack: [LevelEditorDraft] = []
    private var redoStack: [LevelEditorDraft] = []
    private var strokeStart: LevelEditorDraft?

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var undoCount: Int { undoStack.count }

    mutating func beginStroke(current: LevelEditorDraft) {
        if strokeStart == nil {
            strokeStart = current
        }
    }

    mutating func endStroke(current: LevelEditorDraft) {
        guard let before = strokeStart else { return }
        strokeStart = nil

        guard before != current else { return }

        undoStack.append(before)
        if undoStack.count > Self.maxSteps {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
    }

    mutating func undo(current: LevelEditorDraft) -> LevelEditorDraft? {
        guard let previous = undoStack.popLast() else {
            return nil
        }

        redoStack.append(current)
        return previous
    }

    mutating func redo(current: LevelEditorDraft) -> LevelEditorDraft? {
        guard let next = redoStack.popLast() else {
            return nil
        }

        undoStack.append(current)
        return next
    }

    mutating func clear() {
        undoStack.removeAll()
        redoStack.removeAll()
        strokeStart = nil
    }
}
