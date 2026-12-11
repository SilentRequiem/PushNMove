import Foundation
import Testing
@testable import PushNMove

struct TextArtworkRoutingTests {
    @Test func standaloneNumbersAndLettersUseReusableGlyphRouting() throws {
        let router = DeterministicArtworkRouter()

        let seven = router.route("Number 7")
        #expect(seven.route == .deterministicGlyph)
        #expect(seven.glyphText == "7")
        #expect(seven.plan?.operations.isEmpty == false)

        let sevenWord = router.route("Seven")
        #expect(sevenWord.route == .deterministicGlyph)
        #expect(sevenWord.glyphText == "7")

        let letter = router.route("Purple letter K")
        #expect(letter.route == .deterministicGlyph)
        #expect(letter.glyphText == "k")
        #expect(letter.colorName == "purple")
    }

    @Test func multiCharacterGlyphsRemainBoundedAndRasterizable() throws {
        let route = DeterministicArtworkRouter().route("Red number 42")
        #expect(route.route == .deterministicGlyph)
        #expect(route.plan?.width == 16)
        #expect(route.plan?.height == 16)

        let plan = try #require(route.plan)
        let artwork = try ProceduralArtworkRasterizer().rasterize(plan)
        #expect(artwork.occupiedCount > 0)
        #expect(artwork.width <= 16)
        #expect(artwork.height <= 16)
    }

    @Test func geometricRoutingPreservesContainmentAndRelativePlacement() throws {
        let router = DeterministicArtworkRouter()
        let inside = router.route("A blue square inside a yellow circle")
        #expect(inside.route == .deterministicGeometry)
        let insidePlan = try #require(inside.plan)
        #expect(insidePlan.operations.count == 2)
        #expect(insidePlan.operations[0].kind == .rectangle)
        #expect(insidePlan.operations[1].kind == .ellipse)

        let above = router.route("A red triangle above a green rectangle")
        #expect(above.route == .deterministicGeometry)
        let abovePlan = try #require(above.plan)
        #expect(abovePlan.operations.count == 2)
        #expect(abovePlan.operations[0].points.map(\.y).max()! < abovePlan.operations[1].points.map(\.y).min()!)
    }

    @Test func complexRequestsPreferImagePlaygroundWithoutSilentPresetSubstitution() {
        let route = DeterministicArtworkRouter().route("A castle with two blue-roofed towers and a red gate")
        #expect(route.route == .imagePlayground)
        #expect(route.plan == nil)
    }

    @Test func explicitPresetSyntaxIsSeparateFromOriginalArtworkRouting() {
        let router = DeterministicArtworkRouter()
        #expect(router.route("Picture number 7").route == .explicitPreset)
        #expect(router.route("orange").route != .explicitPreset)
        #expect(router.route("orange", method: .presets).route == .explicitPreset)
    }

    @Test func everyTypedDescriptionUsesImagePlayground() {
        let descriptions = [
            "A medieval castle",
            "A rotten orange with brown patches and green mold",
            "A purple dragon wrapped around a golden tower",
            "Number 7",
            "A blue square inside a yellow circle",
            "Three separate purple circles arranged horizontally",
            "Ghanaian Adinkra symbol Gye Nyame",
            "Letter M"
        ]

        for description in descriptions {
            #expect(TypedArtworkRequestRouter.route(description) == .imagePlayground)
        }
        #expect(TypedArtworkRequestRouter.route("   ") == nil)
    }
}
