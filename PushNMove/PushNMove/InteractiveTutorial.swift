import Foundation

enum TutorialObjective: String, CaseIterable, Codable, Sendable {
    case move
    case grab
    case extend
    case climb
    case connectedGroup
    case sideInteraction
    case rewind
    case manhole
    case pulloutSwitch
    case resetSwitch
    case complete

    var title: String {
        switch self {
        case .move: "Move around the puzzle"
        case .grab: "Grab the highlighted block"
        case .extend: "Pull the block into a platform"
        case .climb: "Jump up and reach the flag"
        case .connectedGroup: "Move the connected group"
        case .sideInteraction: "Try a side interaction"
        case .rewind: "Undo an action, then hold Undo to rewind"
        case .manhole: "Use the paired manhole"
        case .pulloutSwitch: "Activate the matching pullout switch"
        case .resetSwitch: "Activate the reset switch"
        case .complete: "Reach the goal"
        }
    }
}

enum TutorialEvent: Equatable, Sendable {
    case moved
    case grabbed
    case extended
    case climbed
    case connectedGroup
    case sideInteraction
    case rewound
    case usedManhole
    case usedPulloutSwitch
    case usedResetSwitch
    case completed
}

struct TutorialStep: Identifiable, Equatable, Sendable {
    let id: String
    let levelID: Int
    let objective: TutorialObjective
    let message: String
}

struct TutorialProgress: Codable, Equatable, Sendable {
    private(set) var stepIndex = 0
    private(set) var skipped = false
    var isFinished: Bool { skipped || stepIndex >= TutorialCatalog.steps.count }
    var currentStep: TutorialStep? {
        guard !skipped else { return nil }
        return TutorialCatalog.steps[safe: stepIndex]
    }

    mutating func consume(_ event: TutorialEvent) -> Bool {
        guard !isFinished, let expected = TutorialCatalog.steps[safe: stepIndex] else { return false }
        guard expected.objective.matches(event) else { return false }
        stepIndex += 1
        return true
    }

    mutating func skip() { skipped = true }
    mutating func restart() { stepIndex = 0; skipped = false }
}

private extension TutorialObjective {
    func matches(_ event: TutorialEvent) -> Bool {
        switch self {
        case .move: if case .moved = event { return true }
        case .grab: if case .grabbed = event { return true }
        case .extend: if case .extended = event { return true }
        case .climb: if case .climbed = event { return true }
        case .connectedGroup: if case .connectedGroup = event { return true }
        case .sideInteraction: if case .sideInteraction = event { return true }
        case .rewind: if case .rewound = event { return true }
        case .manhole: if case .usedManhole = event { return true }
        case .pulloutSwitch: if case .usedPulloutSwitch = event { return true }
        case .resetSwitch: if case .usedResetSwitch = event { return true }
        case .complete: if case .completed = event { return true }
        }
        return false
    }
}

enum TutorialCatalog {
    static let steps: [TutorialStep] = [
        TutorialStep(id: "movement", levelID: 1, objective: .move, message: "Use your selected controls to walk around the starting platform."),
        TutorialStep(id: "grab", levelID: 1, objective: .grab, message: "Face the block and grab it when the interaction indicator appears."),
        TutorialStep(id: "extend", levelID: 1, objective: .extend, message: "Pull the block outward to create a route."),
        TutorialStep(id: "climb", levelID: 1, objective: .climb, message: "Jump onto the new platform and reach the flag."),
        TutorialStep(id: "connected", levelID: 2, objective: .connectedGroup, message: "The matching blocks are connected and move together."),
        TutorialStep(id: "side", levelID: 47, objective: .sideInteraction, message: "Walk around the exposed side and try a side interaction."),
        TutorialStep(id: "rewind", levelID: 3, objective: .rewind, message: "Use Undo to step back, then hold it for continuous rewind."),
        TutorialStep(id: "manhole", levelID: 32, objective: .manhole, message: "Use the paired manhole to cross the route."),
        TutorialStep(id: "pullout", levelID: 37, objective: .pulloutSwitch, message: "Stand on the matching pullout switch."),
        TutorialStep(id: "reset", levelID: 42, objective: .resetSwitch, message: "Use the floor-mounted reset switch."),
        TutorialStep(id: "finish", levelID: 3, objective: .complete, message: "Finish a real puzzle to complete the tutorial.")
    ]
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
