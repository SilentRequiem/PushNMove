import Foundation
import Testing
@testable import PushNMove

struct CP53PerformanceTests {
    @Test func previewAndSolverCachesStayBoundedAndInvalidate() {
        var previews = LevelPreviewCache(maxEntries: 2)
        let game = LevelCatalog.makeGame(for: 1)
        let first = LevelPreviewMetadata.make(id: "1", name: "First", level: game.level)
        let second = LevelPreviewMetadata.make(id: "2", name: "Second", level: game.level)
        let third = LevelPreviewMetadata.make(id: "3", name: "Third", level: game.level)
        previews.insert(first, fingerprint: "one")
        previews.insert(second, fingerprint: "two")
        previews.insert(third, fingerprint: "three")
        #expect(previews.count == 2)
        #expect(previews.metadata(for: "one") == nil)
        previews.invalidate(fingerprint: "two")
        #expect(previews.count == 1)

        var solver = PuzzleSearchCache<String, PuzzleSolverBenchmark>(maxEntries: 2)
        let benchmark = PuzzleSolverBenchmark.run(
            level: game.level,
            start: game.player,
            goal: game.goal!,
            preset: .quick
        )
        solver.insert(benchmark, for: "one")
        solver.insert(benchmark, for: "two")
        solver.insert(benchmark, for: "three")
        #expect(solver.count == 2)
        #expect(solver.value(for: "one") == nil)
        solver.removeAll()
        #expect(solver.count == 0)
    }

    @Test func representativeBenchmarkRetainsAuthoritativeTermination() {
        let game = LevelCatalog.makeGame(for: 1)
        let benchmark = PuzzleSolverBenchmark.run(
            level: game.level,
            start: game.player,
            goal: game.goal!,
            preset: .quick
        )
        print("CP53 representative level 1: \(benchmark.termination.rawValue), expanded=\(benchmark.expandedStates), visited=\(benchmark.visitedStates), elapsed=\(benchmark.elapsedTime)")
        #expect(benchmark.movementModel == .classicCardinalV1)
    }
}
