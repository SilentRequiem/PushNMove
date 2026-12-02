import Observation
import RealityKit
import SwiftUI

@MainActor @Observable
final class SolutionDemonstrationModel {
    enum PlaybackState: Equatable { case ready, playing, paused, finished, stopped, mismatch(String) }
    enum Speed: String, CaseIterable, Identifiable { case normal, faster; var id: String { rawValue } }

    let draft: LevelEditorDraft
    let solution: VerifiedPuzzleSolution
    private(set) var game: GameState
    private(set) var stepIndex = 0
    private(set) var state: PlaybackState = .ready
    private(set) var pose: CharacterPose = .idle
    var speed: Speed = .normal
    var cameraTracking: CameraTrackingMode = .follow
    private var playbackTask: Task<Void, Never>?
    private let definition: PuzzleImmutableDefinition

    init(draft: LevelEditorDraft, solution: VerifiedPuzzleSolution) {
        self.draft = draft
        self.solution = solution
        let game = draft.makeGame()
        self.game = game
        self.definition = PuzzleImmutableDefinition(level: game.level, start: game.player, goal: game.goal!)
    }

    var currentInstruction: String {
        guard solution.steps.indices.contains(stepIndex) else { return state == .finished ? "Verified solution complete" : "Ready" }
        return solution.steps[stepIndex].action.instruction
    }

    func play() {
        guard state != .playing && state != .finished else { return }
        state = .playing
        playbackTask?.cancel()
        playbackTask = Task { [weak self] in await self?.run() }
    }

    func pause() {
        guard state == .playing else { return }
        playbackTask?.cancel(); playbackTask = nil; state = .paused
        pose = CharacterMotion.restingPose(isGrabbing: game.isGrabbing, isComplete: game.isComplete)
    }

    func restart() {
        playbackTask?.cancel()
        game = draft.makeGame()
        stepIndex = 0
        pose = .idle
        state = .ready
    }

    func stop() {
        playbackTask?.cancel(); playbackTask = nil
        game = draft.makeGame(); stepIndex = 0; pose = .idle; state = .stopped
    }

    @discardableResult
    func executeNextStep() -> Bool {
        guard solution.steps.indices.contains(stepIndex) else { return false }
        let step = solution.steps[stepIndex]
        let beforePlayer = game.player
        let beforeLevel = game.level
        let wasGrabbing = game.isGrabbing
        game.handle(step.action.playerAction)
        let resultingState = definition.state(from: game)
        guard resultingState == step.expectedState else {
            state = .mismatch("Playback diverged at action \(stepIndex + 1).")
            pose = .idle
            return false
        }
        pose = CharacterMotion.pose(for: step.action.playerAction, before: beforePlayer, after: game.player, levelChanged: beforeLevel != game.level, wasGrabbing: wasGrabbing, isGrabbing: game.isGrabbing, isComplete: game.isComplete)
        stepIndex += 1
        return true
    }

    private func run() async {
        while state == .playing && solution.steps.indices.contains(stepIndex) {
            guard executeNextStep() else { return }
            let delay = speed == .normal ? 0.62 : 0.30
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
        }
        guard state == .playing else { return }
        guard game.isComplete else { state = .mismatch("Playback ended without authoritative completion."); return }
        state = .finished
        pose = .celebrate
    }
}

struct SolutionDemonstrationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: SolutionDemonstrationModel

    init(draft: LevelEditorDraft, solution: VerifiedPuzzleSolution) {
        _model = State(initialValue: SolutionDemonstrationModel(draft: draft, solution: solution))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                RealityView { content in
                    content.camera = .virtual
                    let board = BoardRenderer.makeBoard(from: model.game.level)
                    board.addChild(CharacterActor.make(for: model.game.player, in: model.game.level))
                    if let goal = model.game.goal { board.addChild(GoalFlag.make(for: goal, in: model.game.level)) }
                    content.add(board)
                    let camera = PerspectiveCamera(); camera.name = GameCamera.name
                    GameCamera.configureInitial(camera, in: model.game.level); content.add(camera)
                } update: { content in
                    guard let board = content.entities.first(where: { $0.name == "BoardRoot" }) else { return }
                    GroupRenderer.sync(in: board, from: model.game.level)
                    if let actor = board.findEntity(named: CharacterActor.rootName) {
                        CharacterActor.update(actor, for: model.game.player, in: model.game.level, isAtReachableSurface: model.game.isGrabbing && model.game.targetBlock != nil, visualOffset: .zero, pose: model.pose)
                    }
                    if let goal = model.game.goal, let flag = board.findEntity(named: GoalFlag.rootName) { GoalFlag.sync(flag, for: goal, in: model.game.level) }
                    if let camera = content.entities.first(where: { $0.name == GameCamera.name }) as? PerspectiveCamera {
                        GameCamera.apply(.front, tracking: model.cameraTracking, renderedPlayerPosition: BoardRenderer.playerPosition(for: model.game.player, in: model.game.level), to: camera, in: model.game.level)
                    }
                }
                .frame(minHeight: 300)
                .clipShape(RoundedRectangle(cornerRadius: 14))

                VStack(spacing: 8) {
                    Text("Action \(min(model.stepIndex + 1, max(1, model.solution.steps.count))) of \(model.solution.steps.count): \(model.currentInstruction)")
                        .font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                    ProgressView(value: Double(model.stepIndex), total: Double(max(1, model.solution.steps.count)))
                    if case .mismatch(let message) = model.state { Label(message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) }
                    HStack {
                        Button(model.state == .paused ? "Resume" : "Play") { model.play() }.disabled(model.state == .playing || model.state == .finished)
                        Button("Pause") { model.pause() }.disabled(model.state != .playing)
                        Button("Restart") { model.restart() }
                        Button("Stop") { model.stop() }
                        Picker("Speed", selection: $model.speed) { Text("Normal").tag(SolutionDemonstrationModel.Speed.normal); Text("Faster").tag(SolutionDemonstrationModel.Speed.faster) }.pickerStyle(.segmented).frame(maxWidth: 210)
                        Picker("Camera", selection: $model.cameraTracking) { Text("Fixed").tag(CameraTrackingMode.fixed); Text("Follow").tag(CameraTrackingMode.follow) }.pickerStyle(.segmented).frame(maxWidth: 190)
                    }.buttonStyle(.bordered)
                }
            }
            .padding()
            .navigationTitle("Watch Verified Solution")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { model.stop(); dismiss() } } }
        }
        .interactiveDismissDisabled(model.state == .playing)
        .onDisappear { model.stop() }
    }
}
