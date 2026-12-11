import Foundation
import Testing
@testable import PushNMove

struct PuzzleArtworkPromptTests {
    @Test func promptPreservesRequestedSubjectColorsAndFeatures() {
        let prompt = PuzzleArtworkPromptBuilder.make(
            userDescription: "a rotten orange with brown patches",
            options: .init(width: 10, height: 8, maximumColors: 5)
        )

        #expect(prompt.contains("a rotten orange with brown patches"))
        #expect(prompt.contains("colors"))
        #expect(prompt.contains("distinguishing features"))
        #expect(prompt.contains("10 by 8"))
        // The finalized template uses an explicit maximum-color phrase.
        #expect(prompt.contains("Maximum 5 solid colors"))
        #expect(!prompt.contains("generic orange"))
    }

    @Test func promptUsesLargeSquarePixelTemplateAndOptionalBackground() {
        let prompt = PuzzleArtworkPromptBuilder.make(
            userDescription: "three blue birds beside a yellow house",
            options: .init(width: 12, height: 12, maximumColors: 6)
        )

        #expect(prompt.hasPrefix("three blue birds beside a yellow house, drawn as a flat 2D image"))
        #expect(prompt.contains("12 by 12 large square pixels"))
        #expect(prompt.contains("Maximum 6 solid colors"))
        #expect(prompt.contains("Large recognizable shapes"))
        #expect(prompt.contains("clearly defined color regions"))
        #expect(prompt.contains("Isolated on a plain, contrasting background with no additional scenery"))
        #expect(!prompt.contains("puzzle board"))
        #expect(!prompt.contains("8-bit"))
    }

    @Test func promptRespectsExplicitBackgroundRequests() {
        let prompt = PuzzleArtworkPromptBuilder.make(
            userDescription: "a red kite against a blue sky background",
            options: .init(width: 10, height: 8, maximumColors: 5)
        )

        #expect(prompt.contains("a red kite against a blue sky background"))
        #expect(!prompt.contains("Isolated on a plain, contrasting background"))
    }

    @Test func finalRegressionDescriptionsPreserveTheirSourceTextAndConstraints() {
        let descriptions = [
            "A medieval castle",
            "A rotten orange with brown patches and green mold",
            "A purple dragon wrapped around a golden tower",
            "Number 7",
            "A blue square inside a yellow circle",
            "Three separate purple circles arranged horizontally"
        ]

        for description in descriptions {
            let prompt = PuzzleArtworkPromptBuilder.make(
                userDescription: description,
                options: .init(width: 16, height: 12, maximumColors: 4)
            )
            #expect(prompt.contains(description))
            #expect(prompt.contains("16 by 12 large square pixels"))
            #expect(prompt.contains("Maximum 4 solid colors"))
        }
    }

    @Test func artworkConversionKeepsSourceColorsWithinThePaletteLimit() {
        let red = ImagePixel(red: 220, green: 30, blue: 40, alpha: 255)
        let blue = ImagePixel(red: 30, green: 80, blue: 220, alpha: 255)
        let clear = ImagePixel.clear
        var pixels = Array(repeating: clear, count: 64)
        for y in 2..<6 {
            for x in 1..<7 {
                pixels[y * 8 + x] = (x < 4 ? red : blue)
            }
        }

        var settings = ArtworkConversionSettings()
        settings.longSide = 8
        settings.maximumColors = 2
        settings.coverageThreshold = 0.2
        let grid = ArtworkImageConverter().convert(
            ImagePixelBuffer(width: 8, height: 8, pixels: pixels),
            subjectMask: nil,
            settings: settings
        )

        #expect(grid.width <= 8)
        #expect(grid.height <= 8)
        #expect(grid.distinctColors.count <= 2)
        let sourceColors = [
            LevelColor(red: red.red, green: red.green, blue: red.blue),
            LevelColor(red: blue.red, green: blue.green, blue: blue.blue)
        ]
        #expect(grid.distinctColors.allSatisfy { color in
            sourceColors.contains { source in
                source.red == color.red && source.green == color.green && source.blue == color.blue
            }
        })
    }

    @Test func artworkConversionPreservesWhiteSubjectAndInteriorNegativeSpace() {
        let dark = ImagePixel(red: 20, green: 25, blue: 35, alpha: 255)
        let white = ImagePixel(red: 255, green: 255, blue: 255, alpha: 255)
        let clear = ImagePixel.clear
        var pixels = Array(repeating: dark, count: 144)
        for y in 3..<9 {
            for x in 3..<9 {
                pixels[y * 12 + x] = white
            }
        }
        for y in 5..<7 {
            for x in 5..<7 {
                pixels[y * 12 + x] = clear
            }
        }

        var settings = ArtworkConversionSettings()
        settings.longSide = 12
        settings.maximumColors = 3
        settings.coverageThreshold = 0.2
        let grid = ArtworkImageConverter().convert(
            ImagePixelBuffer(width: 12, height: 12, pixels: pixels),
            subjectMask: nil,
            settings: settings
        )

        let whiteColor = LevelColor(red: white.red, green: white.green, blue: white.blue)
        #expect(grid.cells.contains(whiteColor))
        #expect(grid.cells.contains(nil))
    }

    @Test func keyboardStateResetClearsHeldMovementAndRewind() {
        var state = KeyboardInputState()
        let firstPress = state.press(.moveForward)
        let rewindPress = state.press(.rewind)
        let duplicatePress = state.press(.moveForward)
        #expect(firstPress)
        #expect(rewindPress)
        #expect(!duplicatePress)
        #expect(state.directionalInput.isActive)

        state.reset()
        #expect(state.pressed.isEmpty)
        #expect(!state.directionalInput.isActive)
    }

    @Test func keyboardDirectionsCombineWithoutCreatingDuplicatePresses() {
        var state = KeyboardInputState()
        _ = state.press(.moveForward)
        _ = state.press(.moveRight)

        #expect(state.directionalInput.vector.x > 0)
        #expect(state.directionalInput.vector.y > 0)
        let repeatedDirection = state.press(.moveRight)
        #expect(!repeatedDirection)
    }
}
