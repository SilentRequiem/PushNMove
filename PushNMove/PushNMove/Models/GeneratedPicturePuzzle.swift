import Foundation

/// The result of turning a picture (a photo or a built-in sprite) into a
/// puzzle: the artwork the player sees plus the builder's verified level.
nonisolated struct GeneratedPicturePuzzle: Sendable {
    let artwork: ArtworkGrid
    let build: PlayablePuzzleBuilder.Result

    var draft: LevelEditorDraft { build.draft }
    var isVerified: Bool { build.verification.isVerified }

    static func make(from artwork: ArtworkGrid, variation: Int, builderOptions: PlayablePuzzleBuilder.Options? = nil) -> GeneratedPicturePuzzle {
        var options = builderOptions ?? .init()
        options.variation = variation
        let result = PlayablePuzzleBuilder().build(artwork, options: options)
        return GeneratedPicturePuzzle(artwork: artwork, build: result)
    }

    static func make(
        from image: ImagePixelBuffer,
        subjectMask: [Float]?,
        settings: ArtworkConversionSettings,
        variation: Int,
        builderOptions: PlayablePuzzleBuilder.Options? = nil
    ) -> GeneratedPicturePuzzle {
        let art = ArtworkImageConverter().convert(image, subjectMask: subjectMask, settings: settings)
        return make(from: art, variation: variation, builderOptions: builderOptions)
    }
}
