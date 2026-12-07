import Foundation
import Testing
@testable import PushNMove

struct CP45_1CampaignValidationTests {
    @Test func requiredCampaignLevelsHaveValidStructureAndMeasuredSolverOutcomes() {
        let requiredIDs = CampaignCatalog.chapters.flatMap(\.levelIDs)
        var solved = 0
        for id in requiredIDs {
            let game = LevelCatalog.makeGame(for: id)
            guard let goal = game.goal else {
                Issue.record("Level \(id) has no goal")
                continue
            }
            let issues = PuzzleSolverStructuralValidator().validate(
                level: game.level,
                start: game.player,
                goal: goal
            )
            #expect(issues.isEmpty, "Level \(id) structural issues: \(issues)")
            let result = PuzzleSolvabilitySolver().solve(
                level: game.level,
                start: game.player,
                goal: goal,
                configuration: PuzzleSearchPreset.quick.configuration
            )
            switch result.status {
            case .verifiedSolvable:
                solved += 1
            default:
                print("CP45.1 level \(id): \(result.termination.rawValue), expanded=\(result.expandedStates), visited=\(result.visitedStates)")
            }
        }
        print("CP45.1 measured required levels: \(solved)/\(requiredIDs.count) verified with Quick preset")
        #expect(requiredIDs.count == 23)
    }

    @Test func campaignCatalogDoesNotDuplicateStableIdentifiers() {
        let ids = CampaignCatalog.chapters.flatMap(\.levelIDs)
        #expect(Set(ids).count == ids.count)
        #expect(Set(ids) == Set(LevelCatalog.levels.map(\.id)))
    }
}
