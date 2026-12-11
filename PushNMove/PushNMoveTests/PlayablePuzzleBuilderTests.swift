import Foundation
import Testing
@testable import PushNMove

struct PlayablePuzzleBuilderTests {
    static func art(_ rows: [String], _ legend: [Character: String]) -> ArtworkGrid {
        let width = rows.map(\.count).max()!
        var grid = ArtworkGrid(width: width, height: rows.count)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() { grid[x, y] = legend[ch].map(LevelColor.init(hex:)) }
        }
        return grid
    }

    static func disc() -> ArtworkGrid {
        var grid = ArtworkGrid(width: 12, height: 12)
        for y in 0..<12 { for x in 0..<12 {
            let d = hypot(Double(x) - 5.5, Double(y) - 5.5)
            if d < 6 { grid[x, y] = LevelColor(hex: d < 2.5 ? "#F2C94C" : "#D64545") }
        }}
        return grid
    }

    static let banana = art([
        ".........BB.",
        ".........YY.",
        "........YYY.",
        "........YYY.",
        ".......YYYD.",
        "......YYYYD.",
        ".....YYYYD..",
        "...YYYYYD...",
        "BYYYYYYD....",
        ".YYYYDD.....",
        "..DDD.......",
    ], ["Y": "#F2D13A", "D": "#C9962A", "B": "#6B4A2B"])

    static let heart = art([
        ".RRR...RRR..",
        "RRRRR.RRRRR.",
        "RRWRRRRRRRR.",
        "RRRRRRRRRRR.",
        "RRRRRRRRRRR.",
        ".RRRRRRRRR..",
        "..RRRRRRR...",
        "...RRRRR....",
        "....RRR.....",
        ".....R......",
    ], ["R": "#E0414F", "W": "#FFFFFF"])

    static func landscape() -> ArtworkGrid {
        var grid = ArtworkGrid(width: 12, height: 10)
        for y in 0..<10 { for x in 0..<12 {
            grid[x, y] = LevelColor(hex: y < 4 ? "#7DB7E8" : (y < 7 ? "#4E9F4E" : "#8A6A43"))
        }}
        grid[9, 1] = LevelColor(hex: "#F5D547"); grid[10, 1] = LevelColor(hex: "#F5D547")
        return grid
    }

    static let shapes: [(String, ArtworkGrid)] = [
        ("disc", disc()), ("banana", banana), ("heart", heart), ("landscape", landscape())
    ]

    @Test func everyShapeBuildsAVerifiedPuzzle() {
        for (name, art) in Self.shapes {
            let result = PlayablePuzzleBuilder().build(art)
            print("BUILDER \(name): \(result.verification.summary) pieces=\(result.pieceCount) recolored=\(result.recoloredCells)/\(art.cells.count) layouts=\(result.layoutCount) size=\(result.draft.level.width)x\(result.draft.level.height)")
            #expect(result.verification.isVerified, "\(name) was not verified")
            #expect(PlayablePuzzleBuilder.replay(result.solution, draft: result.draft), "\(name) solution does not replay")
        }
    }

    @Test func variationsAlsoVerify() {
        for variation in 1...3 {
            let result = PlayablePuzzleBuilder().build(Self.banana, options: .init(variation: variation))
            #expect(result.verification.isVerified)
        }
    }

    @Test func recoloringStaysSmall() {
        for (name, art) in Self.shapes {
            let result = PlayablePuzzleBuilder().build(art)
            let total = result.draft.level.width * result.draft.level.height
            #expect(result.recoloredCells * 4 <= total, "\(name) recolored \(result.recoloredCells) of \(total)")
        }
    }

    @Test func aWrongSolutionDoesNotVerify() {
        let result = PlayablePuzzleBuilder().build(Self.heart)
        #expect(!PlayablePuzzleBuilder.replay(Array(result.solution.dropLast(3)), draft: result.draft))
    }

    @Test func fidelityMetricsPreserveNegativeSpaceAndIgnoreTranslation() {
        let art = Self.art(["R.R", ".R.", "R.R"], ["R": "#E0414F"])
        var level = Level(width: 5, height: 5)
        level.palette = [LevelColor(hex: "#E0414F")]
        for (x, y) in [(1, 2), (3, 2), (2, 3), (1, 4), (3, 4)] {
            level.setCell(x: x, y: y, cell: .block(colorIndex: 0))
        }
        let metrics = PlayablePuzzleBuilder.fidelity(original: art, candidate: level)
        #expect(metrics.originalOccupiedCells == art.occupiedCount)
        #expect(metrics.removedOccupiedCells == 0)
        #expect(metrics.recoloredCells == 0)
        #expect(metrics.preservedNegativeSpaces > 0)
    }

    @Test func boundedConstructionCanSkipSearchAndUseFallback() {
        var options = PlayablePuzzleBuilder.Options()
        options.candidateLimit = 0
        let result = PlayablePuzzleBuilder().build(Self.heart, options: options)
        #expect(result.verification.isVerified)
        #expect(result.strategy == "staircase fallback")
        #expect(result.evaluatedCandidates == 0)
    }

    @Test func adaptivePaletteStaysWithinQRColorIndexLimit() {
        let art = Self.landscape()
        let ids = PlayablePuzzleBuilder.partition(art, maxPieceSize: 2, horizontalBias: true, seed: 7)
        let (level, _) = PlayablePuzzleBuilder.makeLevel(from: art, pieceIDs: ids, paletteLimit: 12)
        #expect(level.palette.count <= 12)
        #expect(level.cells.filter(\.isOccupied).allSatisfy { $0.colorIndex < 15 })
    }

    @Test func invalidExplicitGoalDoesNotBecomeAnImplicitGoal() {
        var options = PlayablePuzzleBuilder.Options()
        options.explicitGoal = (column: 0, row: 0)
        let art = Self.art(["...", ".R.", "..."], ["R": "#E0414F"])
        #expect(PlayablePuzzleBuilder().buildArtworkPreserving(art, options: options) == nil)
    }

    @Test func candidateRankingPrefersFidelityBeforeConstructionComplexity() {
        var options = PlayablePuzzleBuilder.Options()
        options.candidateLimit = 0
        let base = PlayablePuzzleBuilder().build(Self.heart, options: options)
        let worse = PlayablePuzzleBuilder.Result(
            draft: base.draft,
            verification: .verified(solutionSteps: 20),
            pieceCount: base.pieceCount,
            recoloredCells: 4,
            solution: base.solution,
            layoutCount: 0,
            fidelity: ArtworkFidelityMetrics(originalOccupiedCells: 10, addedOccupiedCells: 4, removedOccupiedCells: 2, recoloredCells: 4, silhouetteOverlap: 0.6, perceptualColorDifference: 0.2, preservedNegativeSpaces: 2, originalNegativeSpaces: 8),
            strategy: "worse"
        )
        let better = ArtworkFidelityMetrics(originalOccupiedCells: 10, addedOccupiedCells: 0, removedOccupiedCells: 0, recoloredCells: 1, silhouetteOverlap: 1, perceptualColorDifference: 0.01, preservedNegativeSpaces: 8, originalNegativeSpaces: 8)
        let preferred = PlayablePuzzleBuilder.Result(
            draft: base.draft,
            verification: .verified(solutionSteps: 4),
            pieceCount: base.pieceCount,
            recoloredCells: 1,
            solution: base.solution,
            layoutCount: 0,
            fidelity: better,
            strategy: "better"
        )
        #expect(PlayablePuzzleBuilder.rankCandidates([worse, preferred]).first?.strategy == "better")
    }

    @Test func automaticManholePairUsesExistingBlocksAndValidates() {
        var level = Level(width: 4, height: 4)
        level.palette = [LevelColor(hex: "#E0414F")]
        for (x, y) in [(1, 1), (1, 2), (2, 1), (2, 2)] {
            level.setCell(x: x, y: y, cell: .block(colorIndex: 0))
        }
        var draft = LevelEditorDraft(level: level, goalColumn: 1, goalRow: 1)
        _ = draft.placePuzzleObject(.manhole, x: 1, y: 1, colorIndex: 0, resetDepth: 1)
        _ = draft.placePuzzleObject(.manhole, x: 2, y: 2, colorIndex: 0, resetDepth: 1)
        #expect(draft.gadgetValidationIssues.isEmpty)
        #expect(draft.level.manholes.count == 2)
        #expect(draft.level.manholes.allSatisfy { draft.level.cell(x: $0.column, y: $0.row)?.isOccupied == true })
    }

    @Test func diagnosticsRecordSharedBudgetAndConstructionOutcome() {
        var options = PlayablePuzzleBuilder.Options()
        options.candidateLimit = 4
        options.maximumSearchDuration = 0.02
        let result = PlayablePuzzleBuilder().build(Self.banana, options: options)
        #expect(result.evaluatedCandidates <= 4)
        #expect(result.strategy == "staircase fallback" || !result.diagnostics.candidates.isEmpty)
        if !result.diagnostics.candidates.isEmpty {
            #expect(result.diagnostics.candidates.allSatisfy { $0.solverDuration >= 0 })
            #expect(result.diagnostics.candidates.contains { $0.strategy.contains("manhole") } || result.evaluatedCandidates <= 1)
        }
    }

    @Test func routeAnalysisSeparatesApproximationFromSolverVerification() {
        let result = PlayablePuzzleBuilder().build(Self.banana)
        let analysis = PlayablePuzzleBuilder.analyzeRoute(in: result.draft.level)
        #expect(analysis.isApproximate)
        #expect(!analysis.exposedSurfaces.isEmpty)
        #expect(analysis.connectedMovableGroups > 0)
        #expect(analysis.highestExposedRow != nil)
    }

    @Test func preserveArtworkPreferenceDoesNotSilentlyUseStaircase() {
        var options = PlayablePuzzleBuilder.Options()
        options.candidateLimit = 0
        options.preservation = .preserveArtwork
        let result = PlayablePuzzleBuilder().build(Self.heart, options: options)
        #expect(result.strategy == "preserve artwork (unverified)")
        #expect(!result.verification.isVerified)
        #expect(result.diagnostics.fallbackReason != nil)
    }

    @Test func artworkOnlyPreservesEveryConvertedCellAndColorWithoutConstruction() {
        var options = PlayablePuzzleBuilder.Options()
        options.preservation = .artworkOnly
        let source = Self.art(["R..B", ".R.B", "...."], ["R": "#E0414F", "B": "#2F80ED"])
        let result = PlayablePuzzleBuilder().build(source, options: options)

        #expect(result.strategy == "artwork only")
        #expect(!result.verification.isVerified)
        #expect(result.recoloredCells == 0)
        #expect(result.diagnostics.candidates.isEmpty)
        #expect(result.draft.level.width == source.width)
        #expect(result.draft.level.height == source.height)
        #expect(result.draft.level.cells.filter(\.isOccupied).count == source.occupiedCount)
        #expect(result.draft.level.palette == source.distinctColors)
        for y in 0..<source.height {
            for x in 0..<source.width {
                let sourceColor = source[x, y]
                let cell = result.draft.level.cell(x: x, y: y)
                #expect((cell?.isOccupied == true) == (sourceColor != nil))
                if let sourceColor, let cell, cell.isOccupied {
                    #expect(result.draft.level.palette[Int(cell.colorIndex)] == sourceColor)
                }
            }
        }
    }

    @Test func effortPresetsHaveBoundedIncreasingCandidateBudgets() {
        #expect(ConstructionEffort.quick.candidateLimit < ConstructionEffort.balanced.candidateLimit)
        #expect(ConstructionEffort.balanced.duration < ConstructionEffort.thorough.duration)
        #expect(ConstructionEffort.extended.duration < ConstructionEffort.unlimited.duration)
    }

    @Test func productionPicturePathRetainsCandidateDiagnosticsOnFallback() {
        var options = PlayablePuzzleBuilder.Options()
        options.effort = .quick
        options.candidateLimit = 4
        options.maximumSearchDuration = 0.05
        let generated = GeneratedPicturePuzzle.make(from: Self.banana, variation: 0, builderOptions: options)
        #expect(generated.build.diagnostics.proposedCandidates > 0)
        #expect(generated.build.evaluatedCandidates == generated.build.diagnostics.proposedCandidates)
        if generated.build.strategy == "staircase fallback" {
            #expect(generated.build.diagnostics.fallbackReason != nil)
        }
    }

    @Test func productionPathCanSelectVerifiedOriginalSilhouette() {
        var options = PlayablePuzzleBuilder.Options()
        options.effort = .quick
        options.candidateLimit = 4
        options.maximumSearchDuration = 0.05
        let simple = Self.art(["....R", "...RR", "..RRR", ".RRRR", "RRRRR"], ["R": "#E0414F"])
        let generated = GeneratedPicturePuzzle.make(from: simple, variation: 0, builderOptions: options)
        #expect(generated.build.diagnostics.proposedCandidates > 0)
        #expect(generated.isVerified)
        #expect(generated.build.strategy != "staircase fallback")
    }
}
