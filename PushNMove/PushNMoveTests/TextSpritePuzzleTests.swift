import Foundation
import Testing
@testable import PushNMove

struct TextSpritePuzzleTests {
    @Test func everySpriteBuildsAVerifiedPuzzle() {
        for sprite in SpriteLibrary.all {
            let puzzle = GeneratedPicturePuzzle.make(from: sprite.artwork(), variation: 0)
            #expect(puzzle.isVerified, "\(sprite.id) did not verify: \(puzzle.build.verification.summary)")
            #expect(PlayablePuzzleBuilder.replay(puzzle.build.solution, draft: puzzle.draft))
        }
    }

    @Test func spriteIDsAreUniqueAndRowsAreRectangularEnough() {
        #expect(Set(SpriteLibrary.all.map(\.id)).count == SpriteLibrary.all.count)
        for sprite in SpriteLibrary.all {
            #expect(sprite.rows.count <= LevelEditorDraft.maxHeight)
            #expect((sprite.rows.map(\.count).max() ?? 0) <= LevelEditorDraft.maxWidth)
            for row in sprite.rows {
                for role in row where role != "." {
                    #expect(sprite.colors[role] != nil, "\(sprite.id) uses undefined color \(role)")
                }
            }
        }
    }

    @Test func promptPicksSubjectAndColor() {
        let matcher = TextSpriteMatcher()
        let banana = matcher.match("A yellow banana")
        #expect(banana.spriteID == "banana")
        #expect(banana.colorName == "yellow")
        let cat = matcher.match("a big BLUE cat with eyes")
        #expect(cat.spriteID == "cat")
        #expect(cat.colorName == "blue")
        #expect(matcher.match("two stars").spriteID == "star")
        #expect(matcher.match("ice cream cone").spriteID == "icecream")
        let orange = matcher.match("orange")
        #expect(orange.spriteID == "orange")
        #expect(matcher.match("orange fruit").spriteID == "orange")
        let orangeCat = matcher.match("orange cat")
        #expect(orangeCat.spriteID == "cat")
        #expect(orangeCat.colorName == "orange")
        let orangeApple = matcher.match("orange apple")
        #expect(orangeApple.spriteID == "apple")
        #expect(orangeApple.colorName == "orange")
        #expect(matcher.match("yellow banana").spriteID == "banana")
        #expect(matcher.match("a shark").spriteID == "fish")
    }

    @Test func orangeSpriteBuildsAVerifiedPuzzle() {
        let match = TextSpriteMatcher().match("orange fruit")
        let sprite = SpriteLibrary.sprite(id: match.spriteID)!
        let puzzle = GeneratedPicturePuzzle.make(from: sprite.artwork(primaryColor: match.primaryColor), variation: 0)
        #expect(match.spriteID == "orange")
        #expect(puzzle.isVerified)
        #expect(PlayablePuzzleBuilder.replay(puzzle.build.solution, draft: puzzle.draft))
    }

    @Test func unknownPromptDoesNotClaimAMatchedSubject() {
        let match = TextSpriteMatcher().match("quantum chromodynamics")
        #expect(match.matchedWord == nil)
    }

    @Test func numericSubjectIsNotSilentlyInterpretedAsAPreset() {
        let matcher = TextSpriteMatcher()
        let match = matcher.match("Number 7")
        #expect(TextSpriteMatcher.hasNumericReference(in: "Number 7"))
        #expect(match.matchedWord == nil)
        #expect(match.spriteID != "dog")
    }

    @Test func explicitPictureNumberCanSelectAPreset() {
        let match = TextSpriteMatcher().match("Picture number 7")
        #expect(match.matchedWord == "picture number 7")
        #expect(match.spriteID == SpriteLibrary.all[6].id)
    }

    @Test func unsupportedModifierIsReported() {
        #expect(TextSpriteMatcher.unsupportedModifiers(in: "Rotten Orange") == ["rotten"])
    }

    @Test func colorWordRecolorsOnlyTheMainColor() {
        let sprite = SpriteLibrary.sprite(id: "cat")!
        let blue = LevelColor(hex: "#3478F6")
        let art = sprite.artwork(primaryColor: blue)
        let original = sprite.artwork()
        #expect(art.cells.contains(blue))
        // The green eyes stay green.
        #expect(art.cells.contains(LevelColor(hex: "#8BE04E")))
        #expect(art.occupiedCount == original.occupiedCount)
    }

    @Test func recoloredSpritesStillVerify() {
        for (name, hex) in TextSpriteMatcher.colorWords.sorted(by: { $0.key < $1.key }).prefix(8) {
            let art = SpriteLibrary.sprite(id: "heart")!.artwork(primaryColor: LevelColor(hex: hex))
            #expect(GeneratedPicturePuzzle.make(from: art, variation: 0).isVerified, "\(name) heart")
        }
    }
}
