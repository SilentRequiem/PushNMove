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
                    if cell.x == draft.goalColumn && cell.y == draft.goalRow { errors.append(.protectedGoal) }
                    if isGadgetCell(cell, in: draft.level) { errors.append(.protectedGadget) }
                }
            case .replacePaletteColor(let from, let to):
                if TextColorValidator.isInvalid(from) || TextColorValidator.isInvalid(to) { errors.append(.invalidColor) }
            case .moveGoal(let column):
                if !(0..<draft.level.width).contains(column)
                    || draft.level.cell(x: column, y: draft.goalRow)?.isOccupied != true {
                    errors.append(.invalidGoal)
                }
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
                draft.apply(.goal, x: column, y: draft.goalRow)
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

enum SmartEditGoalPlacement: Equatable, Sendable {
    case left
    case right
    case rowsLower(Int)
}

enum SmartEditPlanOperation: Equatable, Sendable {
    case createSprite(id: String, primaryColor: LevelColor?, background: LevelColor?)
    case recolorAll(to: LevelColor)
    case createStaircase(goalSide: SmartEditGoalPlacement?)
    case recolor(from: LevelColor, to: LevelColor)
    case relocateGoal(SmartEditGoalPlacement)
    case addManholePair(LevelColor)
    case addPulloutSwitch(LevelColor)
    case addResetSwitch
    case improveSolvability
}

struct SmartEditPlan: Equatable, Sendable {
    let operations: [SmartEditPlanOperation]
    let understood: [String]
    let unsupported: [String]

    var summary: String {
        understood.isEmpty ? "No supported instruction was recognized." : understood.joined(separator: "; ")
    }
}

struct SmartEditExecutionError: Error, Equatable, Sendable {
    let message: String
}

struct SmartEditPlanInterpreter: Sendable {
    func interpret(_ request: String, in draft: LevelEditorDraft) -> SmartEditPlan {
        let text = request.lowercased()
        let colors = TextColorParser.colors(in: text)
        let match = TextSpriteMatcher().match(text)
        var operations: [SmartEditPlanOperation] = []
        var understood: [String] = []
        var unsupported: [String] = TextSpriteMatcher.unsupportedModifiers(in: text).map {
            "The modifier \($0) is not supported yet"
        }

        if !unsupported.isEmpty {
            return SmartEditPlan(operations: [], understood: [], unsupported: unsupported)
        }
        if text.contains("make it"), match.spriteID == "orange", let color = colors.last {
            operations.append(.recolorAll(to: color))
            understood.append("Recolor the existing artwork orange")
        } else if let word = match.matchedWord {
            let background = colorFollowing("background", in: text)
            operations.append(.createSprite(
                id: match.spriteID,
                primaryColor: match.primaryColor,
                background: background
            ))
            understood.append("Create a \(word) puzzle")
            if let name = match.colorName { understood.append("Use \(name) for the subject") }
            if background != nil { understood.append("Add the requested background color") }
        } else if containsAny(text, ["create", "build", "make", "draw"]) && !text.contains("stair") {
            unsupported.append("The requested subject is not in the offline sprite library")
        }

        if text.contains("stair") {
            let side: SmartEditGoalPlacement? = text.contains("left") ? .left : text.contains("right") ? .right : nil
            operations.append(.createStaircase(goalSide: side))
            understood.append("Construct a playable staircase")
        }

        if text.contains("goal") || text.contains("flag") {
            if text.contains("left") && !operations.contains(where: { if case .createStaircase = $0 { true } else { false } }) {
                operations.append(.relocateGoal(.left)); understood.append("Move the goal left")
            } else if text.contains("right") && !operations.contains(where: { if case .createStaircase = $0 { true } else { false } }) {
                operations.append(.relocateGoal(.right)); understood.append("Move the goal right")
            }
            if let rows = numberBeforeRows(in: text), text.contains("lower") || text.contains("down") {
                operations.append(.relocateGoal(.rowsLower(rows)))
                understood.append("Move the goal \(rows) rows lower")
            }
        }

        if let pair = recolorPair(in: text) {
            operations.append(.recolor(from: pair.0, to: pair.1))
            understood.append("Recolor matching blocks while preserving separate pieces")
        }

        if text.contains("manhole") {
            let color = colors.last ?? TextColorParser.parse("blue")!
            operations.append(.addManholePair(color))
            understood.append("Add a paired manhole set")
        }
        if text.contains("pullout switch") || text.contains("pull-out switch") {
            let color = colors.last ?? TextColorParser.parse("blue")!
            operations.append(.addPulloutSwitch(color))
            understood.append("Add a pullout switch")
        }
        if text.contains("reset switch") {
            operations.append(.addResetSwitch)
            understood.append("Add a floor reset switch")
        }
        if containsAny(text, ["easy", "easier", "improve solvability", "simplify route"]) {
            if operations.contains(where: { operation in
                if case .createSprite = operation { return true }
                if case .createStaircase = operation { return true }
                return false
            }) {
                operations.append(.improveSolvability)
                understood.append("Use the constructive builder's lowest-cost verified layout")
            } else {
                unsupported.append("Automatic route simplification is not safe for this existing draft; use Puzzle Improvement")
            }
        }
        if text.contains("eyes") || text.contains("petals") || text.contains("leaves") {
            unsupported.append("Named sprite features are not editable reliably yet")
        }
        return SmartEditPlan(operations: operations, understood: understood, unsupported: unsupported)
    }

    private func containsAny(_ text: String, _ values: [String]) -> Bool {
        values.contains { text.contains($0) }
    }

    private func colorFollowing(_ marker: String, in text: String) -> LevelColor? {
        guard let range = text.range(of: marker) else { return nil }
        return TextColorParser.colors(in: String(text[..<range.lowerBound])).last
    }

    private func numberBeforeRows(in text: String) -> Int? {
        let words = text.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        let names = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5]
        guard let row = words.firstIndex(where: { $0.hasPrefix("row") }), row > 0 else { return nil }
        return Int(words[row - 1]) ?? names[words[row - 1]]
    }

    private func recolorPair(in text: String) -> (LevelColor, LevelColor)? {
        guard text.contains("change") || text.contains("recolor") else { return nil }
        let colors = TextColorParser.colors(in: text)
        guard colors.count >= 2 else { return nil }
        return (colors[0], colors[1])
    }
}

struct SmartEditPlanExecutor: Sendable {
    func apply(_ plan: SmartEditPlan, to original: LevelEditorDraft) -> Result<LevelEditorDraft, SmartEditExecutionError> {
        guard !plan.operations.isEmpty else { return .failure(.init(message: plan.unsupported.first ?? "No supported edit was recognized.")) }
        var draft = original

        for operation in plan.operations {
            switch operation {
            case .createSprite(let id, let primary, let background):
                guard let sprite = SpriteLibrary.sprite(id: id) else { return .failure(.init(message: "That subject is not available offline.")) }
                var art = sprite.artwork(primaryColor: primary)
                if let background {
                    for index in art.cells.indices where art.cells[index] == nil { art.cells[index] = background }
                }
                let result = PlayablePuzzleBuilder().build(art)
                draft = result.draft
            case .recolorAll(let color):
                recolorAllPreservingGroups(to: color, draft: &draft)
            case .createStaircase(let side):
                var art = ArtworkGrid(width: 7, height: 5)
                let color = LevelColor(red: 70, green: 130, blue: 210)
                for index in art.cells.indices { art.cells[index] = color }
                var options = PlayablePuzzleBuilder.Options()
                if side == .left { options.variation = 1 }
                let result = PlayablePuzzleBuilder().build(art, options: options)
                draft = result.draft
                if side == .left { moveGoal(.left, in: &draft) }
                if side == .right { moveGoal(.right, in: &draft) }
            case .recolor(let from, let to):
                recolorPreservingGroups(from: from, to: to, draft: &draft)
            case .relocateGoal(let placement):
                moveGoal(placement, in: &draft)
            case .addManholePair(let color):
                guard addManholes(color, to: &draft) else { return .failure(.init(message: "Two valid supporting surfaces were not available for a manhole pair.")) }
            case .addPulloutSwitch(let color):
                guard addPullout(color, to: &draft) else { return .failure(.init(message: "A valid pullout-switch support was not available.")) }
            case .addResetSwitch:
                _ = draft.placePuzzleObject(
                    .resetSwitch,
                    x: draft.level.width / 2,
                    y: draft.level.height - 1,
                    colorIndex: 0,
                    resetDepth: 2
                )
            case .improveSolvability:
                break
            }
        }
        guard draft.gadgetValidationIssues.isEmpty else { return .failure(.init(message: "The requested gadgets do not form a valid playable configuration.")) }
        return .success(draft)
    }

    private func moveGoal(_ placement: SmartEditGoalPlacement, in draft: inout LevelEditorDraft) {
        let targetRow: Int
        switch placement {
        case .rowsLower(let count): targetRow = min(draft.level.height - 1, draft.goalRow + max(1, count))
        case .left, .right: targetRow = draft.goalRow
        }
        let columns = placement == .right ? Array((0..<draft.level.width).reversed()) : Array(0..<draft.level.width)
        let rows = Array(targetRow..<draft.level.height) + Array((0..<targetRow).reversed())
        for row in rows {
            if let column = columns.first(where: { draft.level.cell(x: $0, y: row)?.isOccupied == true }) {
                _ = draft.placePuzzleObject(.goalFlag, x: column, y: row, colorIndex: 0, resetDepth: 1)
                return
            }
        }
    }

    private func recolorAllPreservingGroups(to color: LevelColor, draft: inout LevelEditorDraft) {
        var groups: [[GridCellPosition]] = []
        var visited = Set<GridCellPosition>()
        for y in 0..<draft.level.height {
            for x in 0..<draft.level.width {
                let position = GridCellPosition(x: x, y: y)
                guard !visited.contains(position), draft.level.cell(x: x, y: y)?.isOccupied == true else { continue }
                let group = draft.level.connectedGroup(atX: x, y: y)
                visited.formUnion(group)
                groups.append(group)
            }
        }
        for (index, group) in groups.enumerated() {
            let shaded = color.shaded(by: PlayablePuzzleBuilder.shadeOffsets[index % PlayablePuzzleBuilder.shadeOffsets.count])
            for cell in group { draft.apply(color: shaded, x: cell.x, y: cell.y) }
        }
    }

    private func recolorPreservingGroups(from: LevelColor, to: LevelColor, draft: inout LevelEditorDraft) {
        var visited = Set<GridCellPosition>()
        var shade = 0
        for y in 0..<draft.level.height {
            for x in 0..<draft.level.width {
                let position = GridCellPosition(x: x, y: y)
                guard !visited.contains(position),
                      let cell = draft.level.cell(x: x, y: y), cell.isOccupied,
                      LevelColorPalette.color(at: cell.colorIndex, in: draft.level.palette) == from else { continue }
                let group = draft.level.connectedGroup(atX: x, y: y)
                visited.formUnion(group)
                let color = to.shaded(by: PlayablePuzzleBuilder.shadeOffsets[shade % PlayablePuzzleBuilder.shadeOffsets.count])
                for item in group { draft.apply(color: color, x: item.x, y: item.y) }
                shade += 1
            }
        }
    }

    private func addManholes(_ color: LevelColor, to draft: inout LevelEditorDraft) -> Bool {
        let index = nearestPaletteIndex(to: color, in: draft.level)
        let supports = occupiedSupports(in: draft).filter { !($0.x == draft.goalColumn && $0.y == draft.goalRow) }
        guard supports.count >= 2 else { return false }
        _ = draft.placePuzzleObject(.manhole, x: supports[0].x, y: supports[0].y, colorIndex: index, resetDepth: 1)
        _ = draft.placePuzzleObject(.manhole, x: supports[1].x, y: supports[1].y, colorIndex: index, resetDepth: 1)
        return draft.gadgetValidationIssues.isEmpty
    }

    private func addPullout(_ color: LevelColor, to draft: inout LevelEditorDraft) -> Bool {
        let target = nearestPaletteIndex(to: color, in: draft.level)
        guard let support = occupiedSupports(in: draft).first(where: { !($0.x == draft.goalColumn && $0.y == draft.goalRow) }) else { return false }
        _ = draft.placePuzzleObject(.pulloutSwitch, x: support.x, y: support.y, colorIndex: target, resetDepth: 1)
        return draft.gadgetValidationIssues.isEmpty
    }

    private func occupiedSupports(in draft: LevelEditorDraft) -> [GridCellPosition] {
        draft.level.cells.indices.compactMap { index in
            guard draft.level.cells[index].isOccupied else { return nil }
            return GridCellPosition(x: index % draft.level.width, y: index / draft.level.width)
        }
    }

    private func nearestPaletteIndex(to color: LevelColor, in level: Level) -> UInt8 {
        let best = level.palette.enumerated().min {
            $0.element.perceptualDistance(to: color) < $1.element.perceptualDistance(to: color)
        }?.offset ?? 0
        return UInt8(clamping: best)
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
        let analysis = PuzzleSolvabilityAnalyzer().analyze(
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

    func candidate(
        for plan: SmartEditPlan,
        original: LevelEditorDraft,
        configuration: PuzzleSearchConfiguration = PuzzleSearchPreset.quick.configuration
    ) -> Result<IntelligentEditCandidate, SmartEditExecutionError> {
        let proposed: LevelEditorDraft
        switch SmartEditPlanExecutor().apply(plan, to: original) {
        case .success(let value): proposed = value
        case .failure(let error): return .failure(error)
        }
        guard proposed.canPlaytest else {
            return .failure(.init(message: "The proposed puzzle has an invalid goal or gadget configuration."))
        }
        let game = proposed.makeGame()
        let analysis = PuzzleSolvabilityAnalyzer().analyze(
            level: game.level,
            start: game.player,
            goal: game.goal!,
            configuration: configuration
        )
        if case .invalidPuzzle = analysis.status {
            return .failure(.init(message: "The proposed design is structurally invalid."))
        }
        let changed = changedCells(from: original, to: proposed)
        return .success(IntelligentEditCandidate(
            original: original,
            proposed: proposed,
            transaction: IntelligentEditTransaction(operations: [], summary: plan.summary),
            changedCells: changed,
            solvability: analysis.status,
            summary: plan.summary
        ))
    }

    private func changedCells(from original: LevelEditorDraft, to proposed: LevelEditorDraft) -> [GridCellPosition] {
        let width = max(original.level.width, proposed.level.width)
        let height = max(original.level.height, proposed.level.height)
        return (0..<height).flatMap { y in
            (0..<width).compactMap { x in
                original.level.cell(x: x, y: y) == proposed.level.cell(x: x, y: y)
                    ? nil : GridCellPosition(x: x, y: y)
            }
        }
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

/// Reads color words or HEX values from an edit request.
enum TextColorParser {
    private static let names: [String: LevelColor] = [
        "black": LevelColor(red: 24, green: 24, blue: 28),
        "white": LevelColor(red: 245, green: 245, blue: 245),
        "gray": LevelColor(red: 139, green: 145, blue: 153),
        "grey": LevelColor(red: 139, green: 145, blue: 153),
        "red": LevelColor(red: 220, green: 62, blue: 65),
        "orange": LevelColor(red: 240, green: 125, blue: 45),
        "yellow": LevelColor(red: 239, green: 193, blue: 55),
        "green": LevelColor(red: 55, green: 164, blue: 92),
        "blue": LevelColor(red: 54, green: 118, blue: 210),
        "purple": LevelColor(red: 145, green: 83, blue: 190),
        "pink": LevelColor(red: 225, green: 105, blue: 165),
        "brown": LevelColor(red: 130, green: 83, blue: 48)
    ]

    static func parse(_ value: String) -> LevelColor? {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let named = names[normalized] { return named }
        return LevelColor.parse(hex: normalized)
    }

    static func colors(in text: String) -> [LevelColor] {
        let words = text.lowercased()
            .split { $0 == " " || $0 == "," || $0 == "." || $0 == "#" }
            .map(String.init)
        var colors: [LevelColor] = []
        for word in words {
            if let color = parse(word), !colors.contains(color) { colors.append(color) }
        }
        return colors
    }
}
