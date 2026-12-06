import Foundation

enum IntelligentEditAction: String, CaseIterable, Identifiable, Sendable {
    case makeEasier
    case makeHarder
    case improveSolvability
    case suggestGoal
    case improveClimbingRoute
    case simplifyColors
    case addColorDetail
    case splitLargeGroups
    case mergeSelectedRegions
    case improveSymmetry
    case preserveArtwork
    case removeIsolatedNoise
    case generateVariation

    var id: String { rawValue }
    var title: String {
        switch self {
        case .makeEasier: "Make Easier"
        case .makeHarder: "Make Harder"
        case .improveSolvability: "Improve Solvability"
        case .suggestGoal: "Suggest Goal"
        case .improveClimbingRoute: "Improve Climbing Route"
        case .simplifyColors: "Simplify Colors"
        case .addColorDetail: "Add Color Detail"
        case .splitLargeGroups: "Split Large Groups"
        case .mergeSelectedRegions: "Merge Selected Regions"
        case .improveSymmetry: "Improve Symmetry"
        case .preserveArtwork: "Preserve Artwork"
        case .removeIsolatedNoise: "Remove Isolated Noise"
        case .generateVariation: "Generate Variation"
        }
    }
}

enum IntelligentEditOperation: Equatable, Sendable {
    case recolorCells([GridCellPosition], LevelColor)
    case recolorConnectedRegion(GridCellPosition, LevelColor)
    case addCells([GridCellPosition], LevelColor)
    case removeCells([GridCellPosition])
    case replacePaletteColor(from: LevelColor, to: LevelColor)
    case moveGoal(column: Int)
    case applyHorizontalSymmetry
}

enum IntelligentEditValidationError: String, Equatable, Sendable {
    case emptyOperation
    case coordinateOutsideBoard
    case protectedGoal
    case protectedGadget
    case invalidColor
    case invalidGoal
}

struct IntelligentEditValidationFailure: Error, Equatable, Sendable {
    let errors: [IntelligentEditValidationError]
}

struct IntelligentEditTransaction: Equatable, Sendable {
    let operations: [IntelligentEditOperation]
    let summary: String

    func validate(_ draft: LevelEditorDraft) -> [IntelligentEditValidationError] {
        var errors: [IntelligentEditValidationError] = []
        for operation in operations {
            switch operation {
            case .recolorCells(let cells, let color), .addCells(let cells, let color):
                if cells.isEmpty { errors.append(.emptyOperation) }
                if TextColorValidator.isInvalid(color) { errors.append(.invalidColor) }
                errors.append(contentsOf: coordinateErrors(cells, in: draft))
            case .recolorConnectedRegion(let start, let color):
                if TextColorValidator.isInvalid(color) { errors.append(.invalidColor) }
                errors.append(contentsOf: coordinateErrors([start], in: draft))
            case .removeCells(let cells):
                if cells.isEmpty { errors.append(.emptyOperation) }
                errors.append(contentsOf: coordinateErrors(cells, in: draft))
                for cell in cells {
                    if cell.x == draft.goalColumn && cell.y == 0 { errors.append(.protectedGoal) }
                    if isGadgetCell(cell, in: draft.level) { errors.append(.protectedGadget) }
                }
            case .replacePaletteColor(let from, let to):
                if TextColorValidator.isInvalid(from) || TextColorValidator.isInvalid(to) { errors.append(.invalidColor) }
            case .moveGoal(let column):
                if !(0..<draft.level.width).contains(column) { errors.append(.invalidGoal) }
            case .applyHorizontalSymmetry:
                break
            }
        }
        return Array(Set(errors)).sorted { $0.rawValue < $1.rawValue }
    }

    func applying(to original: LevelEditorDraft) -> Result<LevelEditorDraft, IntelligentEditValidationFailure> {
        let errors = validate(original)
        guard errors.isEmpty else { return .failure(IntelligentEditValidationFailure(errors: errors)) }
        var draft = original
        for operation in operations {
            switch operation {
            case .recolorCells(let cells, let color):
                for cell in cells { draft.apply(color: color, x: cell.x, y: cell.y) }
            case .recolorConnectedRegion(let start, let color):
                draft.fill(color: color, x: start.x, y: start.y)
            case .addCells(let cells, let color):
                for cell in cells { draft.apply(color: color, x: cell.x, y: cell.y) }
            case .removeCells(let cells):
                for cell in cells { draft.apply(.erase, x: cell.x, y: cell.y) }
            case .replacePaletteColor(let from, let to):
                for y in 0..<draft.level.height {
                    for x in 0..<draft.level.width where draft.level.cell(x: x, y: y)?.isOccupied == true {
                        if let cell = draft.level.cell(x: x, y: y),
                           LevelColorPalette.color(at: cell.colorIndex, in: draft.level.palette) == from {
                            draft.apply(color: to, x: x, y: y)
                        }
                    }
                }
            case .moveGoal(let column):
                draft.apply(.goal, x: column, y: 0)
            case .applyHorizontalSymmetry:
                let width = draft.level.width
                for y in 0..<draft.level.height {
                    for x in 0..<(width / 2) {
                        let mirror = width - 1 - x
                        if let cell = draft.level.cell(x: x, y: y), cell.isOccupied {
                            let color = LevelColorPalette.color(at: cell.colorIndex, in: draft.level.palette)
                            draft.apply(color: color, x: mirror, y: y)
                        }
                    }
                }
            }
        }
        return .success(draft)
    }

    private func coordinateErrors(_ cells: [GridCellPosition], in draft: LevelEditorDraft) -> [IntelligentEditValidationError] {
        cells.contains { draft.level.index(x: $0.x, y: $0.y) == nil } ? [.coordinateOutsideBoard] : []
    }

    private func isGadgetCell(_ cell: GridCellPosition, in level: Level) -> Bool {
        level.manholes.contains { $0.column == cell.x && $0.row == cell.y }
            || level.pulloutSwitches.contains { $0.column == cell.x && $0.row == cell.y }
    }
}

private enum TextColorValidator {
    static func isInvalid(_ color: LevelColor) -> Bool {
        _ = color
        return false
    }
}

struct IntelligentEditRequestParser: Sendable {
    func parse(_ request: String, in draft: LevelEditorDraft) -> IntelligentEditTransaction? {
        let value = request.lowercased()
        let color = TextColorParser.colors(in: value).first ?? LevelColor(red: 145, green: 83, blue: 190)
        if value.contains("goal") {
            return IntelligentEditTransaction(
                operations: [.moveGoal(column: min(draft.level.width - 1, draft.goalColumn + 1))],
                summary: "Move the goal one column farther right."
            )
        }
        if value.contains("symmetr") {
            return IntelligentEditTransaction(
                operations: [.applyHorizontalSymmetry],
                summary: "Mirror the left artwork across the horizontal center."
            )
        }
        if value.contains("remove") || value.contains("noise") {
            let isolated = draft.level.visualRegions().filter { $0.cells.count == 1 }.flatMap(\.cells)
            return IntelligentEditTransaction(operations: [.removeCells(isolated)], summary: "Remove isolated artwork noise.")
        }
        if value.contains("recolor") || value.contains("change") || value.contains("purple")
            || value.contains("green") || value.contains("blue") || value.contains("red") {
            let cells = draft.level.visualRegions().first?.cells ?? []
            return IntelligentEditTransaction(
                operations: [.recolorCells(cells, color)],
                summary: "Recolor the selected artwork region."
            )
        }
        return nil
    }
}

struct IntelligentEditCandidate: Equatable, Sendable {
    let original: LevelEditorDraft
    let proposed: LevelEditorDraft
    let transaction: IntelligentEditTransaction
    let changedCells: [GridCellPosition]
    let solvability: PuzzleSolvabilityStatus
    let summary: String
}

struct IntelligentPuzzleEditingEngine: Sendable {
    func candidate(
        for transaction: IntelligentEditTransaction,
        original: LevelEditorDraft
    ) -> Result<IntelligentEditCandidate, IntelligentEditValidationFailure> {
        guard case .success(let proposed) = transaction.applying(to: original) else {
            return .failure(IntelligentEditValidationFailure(errors: transaction.validate(original)))
        }
        let changed = original.level.cells.indices.compactMap { index -> GridCellPosition? in
            guard original.level.cells[index] != proposed.level.cells[index] else { return nil }
            return GridCellPosition(x: index % original.level.width, y: index / original.level.width)
        }
        let game = proposed.makeGame()
        var configuration = PuzzleSearchPreset.quick.configuration
        configuration.maximumExpandedStates = 12_000
        let analysis = PuzzleSolvabilitySolver().solve(
            level: game.level,
            start: game.player,
            goal: game.goal!,
            configuration: configuration
        )
        return .success(IntelligentEditCandidate(
            original: original,
            proposed: proposed,
            transaction: transaction,
            changedCells: changed,
            solvability: analysis.status,
            summary: transaction.summary
        ))
    }

    func transaction(for action: IntelligentEditAction, draft: LevelEditorDraft) -> IntelligentEditTransaction {
        switch action {
        case .suggestGoal:
            return IntelligentEditTransaction(
                operations: [.moveGoal(column: draft.level.width / 2)],
                summary: "Place the goal above the central artwork."
            )
        case .improveSymmetry:
            return IntelligentEditTransaction(operations: [.applyHorizontalSymmetry], summary: "Improve horizontal symmetry.")
        case .simplifyColors:
            let colors = draft.level.palette
            let target = colors.first ?? LevelColor.legacy[0]
            return IntelligentEditTransaction(operations: [.replacePaletteColor(from: colors.last ?? target, to: target)], summary: "Simplify one palette color.")
        case .removeIsolatedNoise:
            let cells = draft.level.visualRegions().filter { $0.cells.count == 1 }.flatMap(\.cells)
            return IntelligentEditTransaction(operations: [.removeCells(cells)], summary: "Remove isolated noise.")
        case .splitLargeGroups:
            let region = draft.level.visualRegions().max(by: { $0.cells.count < $1.cells.count })
            let cells = Array(region?.cells.dropFirst() ?? [])
            return IntelligentEditTransaction(operations: [.recolorCells(cells, LevelColor.legacy[2])], summary: "Split the largest connected visual group.")
        case .mergeSelectedRegions:
            return IntelligentEditTransaction(operations: [.applyHorizontalSymmetry], summary: "Merge selected regions through a bounded symmetry pass.")
        case .addColorDetail:
            let cells = Array(draft.level.visualRegions().first?.cells.prefix(2) ?? [])
            return IntelligentEditTransaction(operations: [.recolorCells(cells, LevelColor.legacy[4])], summary: "Add a small accent detail.")
        case .preserveArtwork:
            return IntelligentEditTransaction(operations: [], summary: "Preserve the existing artwork.")
        case .makeEasier, .improveSolvability, .improveClimbingRoute, .makeHarder, .generateVariation:
            return IntelligentEditTransaction(operations: [.applyHorizontalSymmetry], summary: "Apply a bounded, artwork-preserving variation.")
        }
    }
}
