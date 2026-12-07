import Testing
import RealityKit
@testable import PushNMove

@MainActor
struct ARPreviewTests {
    @Test func previewBoardExcludesGardenEnvironment() {
        let level = LevelCatalog.makeGame(for: 1).level
        let preview = BoardRenderer.makeARPreviewBoard(from: level)
        #expect(preview.name == "ARPreviewBoardRoot")
        #expect(preview.findEntity(named: StageEnvironment.rootName) == nil)
        #expect(preview.findEntity(named: "ShapeLayer") != nil)
    }

    @Test func previewScaleTargetsPracticalPhysicalWidth() {
        let level = LevelCatalog.makeGame(for: 1).level
        let scale = ARPreviewSizing.scale(for: level)
        let width = (Float(max(level.width - 1, 1)) * (BoardRenderer.blockSize + BoardRenderer.blockGap) + BoardRenderer.blockSize) * scale
        #expect(width >= 0.30)
        #expect(width <= 0.45)
    }

    @Test func previewRestingOffsetKeepsBoardAboveSurface() {
        let level = LevelCatalog.makeGame(for: 1).level
        let scale = ARPreviewSizing.scale(for: level)
        #expect(ARPreviewSizing.restingOffset(for: level, scale: scale) > 0)
    }

    @Test func previewPlacementRequiresRaycastDrivenSurfaceState() {
        var state = ARPlacementStateMachine()
        #expect(state.phase == .scanning)
        let placedWithoutSurface = state.apply(.place(ARBoardTransform()))
        #expect(!placedWithoutSurface)
        let found = state.apply(.surfaceDetected)
        #expect(found)
        #expect(state.phase == .surfaceDetected)
    }

    @Test func previewRemovalDoesNotModifyLogicalLevel() {
        let game = LevelCatalog.makeGame(for: 1)
        let original = game.level
        var placement = ARPlacementStateMachine()
        _ = placement.apply(.surfaceDetected)
        _ = placement.apply(.place(ARBoardTransform()))
        _ = placement.apply(.removePlacement)
        #expect(game.level == original)
        #expect(!placement.isPlaced)
    }

    @Test func previewRotationRemainsUprightAroundWorldVerticalAxis() {
        let transform = ARBoardTransform(yaw: .pi / 2)
        let localUp = ARCoordinateConverter.worldPosition(for: [0, 1, 0], using: transform)
        #expect(localUp.y == transform.scale)
        #expect(localUp.x == 0)
        #expect(localUp.z == 0)
    }
}
