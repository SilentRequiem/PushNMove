import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import PushNMove

@MainActor
struct ImagePuzzleGenerationTests {
    @Test func solidImageGeneratesValidRetractedDraft() {
        let result = generate(buffer(width: 8, height: 8, fill: red))
        #expect(result.validation == .structurallyValidSolvabilityNotChecked)
        #expect(result.draft.canPlaytest)
        #expect(result.draft.level.cells.filter(\.isOccupied).allSatisfy { $0.pullDepth == 0 })
    }

    @Test func deterministicOutputForIdenticalInputs() {
        let image = checkerboard(width: 10, height: 6)
        #expect(generate(image) == generate(image))
    }

    @Test func transparentPixelsBecomeEmpty() {
        var pixels = Array(repeating: ImagePixel.clear, count: 64)
        pixels[27] = blue
        pixels[28] = blue
        let result = generate(ImagePixelBuffer(width: 8, height: 8, pixels: pixels), cleanup: false)
        #expect(result.occupiedCellCount < 8)
    }

    @Test func keepBackgroundOccupiesTheWholeGrid() {
        var settings = ImagePuzzleSettings()
        settings.backgroundMode = .keep
        settings.removesSmallRegions = false
        let result = ImagePuzzleGenerator().generate(from: checkerboard(width: 8, height: 8), settings: settings)
        #expect(result.occupiedCellCount == 64)
    }

    @Test func paletteLimitIsRespected() {
        var settings = ImagePuzzleSettings()
        settings.maximumPaletteColors = 2
        settings.backgroundMode = .keep
        let result = ImagePuzzleGenerator().generate(from: rainbow(), settings: settings)
        #expect(result.paletteIndices.count <= 2)
        #expect(result.draft.level.cells.allSatisfy { !$0.isOccupied || $0.colorIndex <= 4 })
    }

    @Test func selectedBackgroundColorUsesTolerance() {
        var settings = ImagePuzzleSettings()
        settings.backgroundMode = .selectedColor
        settings.backgroundColor = white
        settings.backgroundTolerance = 0.1
        settings.removesSmallRegions = false
        var pixels = Array(repeating: white, count: 64)
        for y in 2...5 { for x in 2...5 { pixels[y * 8 + x] = red } }
        let result = ImagePuzzleGenerator().generate(from: ImagePixelBuffer(width: 8, height: 8, pixels: pixels), settings: settings)
        #expect(result.occupiedCellCount < 30)
        #expect(result.occupiedCellCount >= 16)
    }

    @Test func explicitForegroundMaskControlsOccupancy() {
        var settings = ImagePuzzleSettings()
        settings.backgroundMode = .automatic
        settings.removesSmallRegions = false
        var mask = Array(repeating: UInt8(0), count: 64)
        for y in 2...5 { for x in 2...5 { mask[y * 8 + x] = 255 } }
        let result = ImagePuzzleGenerator().generate(from: buffer(width: 8, height: 8, fill: green), settings: settings, foregroundMask: mask)
        #expect(result.backgroundMethod == "Vision foreground mask")
        #expect(result.occupiedCellCount >= 16 && result.occupiedCellCount <= 18)
    }

    @Test func automaticModeFallsBackDeterministically() {
        var settings = ImagePuzzleSettings()
        settings.backgroundMode = .automatic
        settings.removesSmallRegions = false
        var pixels = Array(repeating: white, count: 64)
        for y in 2...5 { for x in 2...5 { pixels[y * 8 + x] = blue } }
        let result = ImagePuzzleGenerator().generate(from: ImagePixelBuffer(width: 8, height: 8, pixels: pixels), settings: settings)
        #expect(result.backgroundMethod.contains("fallback"))
        #expect(result.occupiedCellCount < 30)
    }

    @Test func cleanupRemovesIsolatedNoise() {
        var pixels = Array(repeating: ImagePixel.clear, count: 64)
        pixels[9] = red
        for y in 4...6 { for x in 4...6 { pixels[y * 8 + x] = blue } }
        let cleaned = generate(ImagePixelBuffer(width: 8, height: 8, pixels: pixels), cleanup: true)
        let uncleaned = generate(ImagePixelBuffer(width: 8, height: 8, pixels: pixels), cleanup: false)
        #expect(cleaned.occupiedCellCount < uncleaned.occupiedCellCount)
    }

    @Test func topToBottomCoordinateOrientationIsPreserved() {
        var pixels = Array(repeating: ImagePixel.clear, count: 64)
        for x in 0..<8 { pixels[x] = red; pixels[7 * 8 + x] = blue }
        let result = generate(ImagePixelBuffer(width: 8, height: 8, pixels: pixels), cleanup: false)
        #expect(result.draft.level.cell(x: 0, y: 0)?.colorIndex == 1)
        #expect(result.draft.level.cell(x: 0, y: 7)?.colorIndex == 2)
    }

    @Test func fitPreservesNonSquareImageWithPadding() {
        var settings = ImagePuzzleSettings()
        settings.gridWidth = 8; settings.gridHeight = 8; settings.aspectMode = .fit
        settings.backgroundMode = .transparency; settings.removesSmallRegions = false
        let result = ImagePuzzleGenerator().generate(from: buffer(width: 16, height: 4, fill: red), settings: settings)
        #expect(result.occupiedCellCount < 40)
    }

    @Test func cropFillsNonSquareTarget() {
        var settings = ImagePuzzleSettings()
        settings.aspectMode = .crop; settings.backgroundMode = .keep; settings.removesSmallRegions = false
        let result = ImagePuzzleGenerator().generate(from: buffer(width: 16, height: 4, fill: red), settings: settings)
        #expect(result.occupiedCellCount == 64)
    }

    @Test func settingsClampToEditorAndPaletteLimits() {
        var settings = ImagePuzzleSettings()
        settings.gridWidth = 99; settings.gridHeight = 0; settings.maximumPaletteColors = 99
        settings.backgroundTolerance = -1; settings.occupancyThreshold = 2
        let valid = settings.validated()
        #expect(valid.gridWidth == 16 && valid.gridHeight == 2)
        #expect(valid.maximumPaletteColors == 5)
        #expect(valid.backgroundTolerance == 0 && valid.occupancyThreshold == 0.95)
    }

    @Test func invalidDraftReportsStructuralIssues() {
        let draft = LevelEditorDraft(level: Level(width: 3, height: 2), goalColumn: 1)
        guard case .invalid(let issues) = GeneratedPuzzleStructuralValidator().validate(draft) else {
            Issue.record("Expected invalid draft"); return
        }
        #expect(!issues.isEmpty)
    }

    @Test func generatedDraftRoundTripsThroughNativeAndQRFormats() throws {
        let draft = generate(checkerboard(width: 8, height: 8)).draft
        let saved = SavedCustomLevel(
            id: UUID(), name: "Generated", level: draft.level,
            goalColumn: draft.goalColumn, savedAt: Date()
        )
        let native = try LevelFileCodec.decode(LevelFileCodec.encode(saved))
        let qr = try LevelShareCodec.decode(LevelShareCodec.encode(saved))
        #expect(native.level == draft.level)
        #expect(qr.level == draft.level)
    }

    @Test func decoderDownsamplesLargeProceduralImage() throws {
        let data = try pngData(width: 1200, height: 600, color: red)
        let decoded = try ImagePuzzleImageProcessor().decode(data, maximumDimension: 128)
        #expect(max(decoded.width, decoded.height) <= 128)
        #expect(decoded.width == 128 && decoded.height == 64)
    }

    @Test func decoderAppliesOrientationMetadata() throws {
        let data = try imageData(width: 4, height: 2, color: red, type: .jpeg, properties: [
            kCGImagePropertyOrientation: 6
        ])
        let decoded = try ImagePuzzleImageProcessor().decode(data, maximumDimension: 64)
        #expect(decoded.width == 2)
        #expect(decoded.height == 4)
    }

    @Test func photoTransferFailureClearsProcessingState() {
        let model = ImagePuzzleGeneratorModel()
        model.isProcessing = true

        model.failImport("Photos could not provide the selected image.")

        #expect(!model.isProcessing)
        #expect(model.errorMessage == "Photos could not provide the selected image.")
        #expect(model.status == "Photo Library transfer failed.")
    }

    @Test func highEntropy1024SourceTerminatesAtRequestedGridSizes() {
        let image = ImagePixelBuffer(
            width: 1_024,
            height: 1_024,
            pixels: (0..<(1_024 * 1_024)).map { index in
                let x = index % 1_024
                let y = index / 1_024
                return ImagePixel(
                    red: UInt8(x % 256),
                    green: UInt8(y % 256),
                    blue: UInt8((x + y) % 256),
                    alpha: 255
                )
            }
        )

        for gridSize in [8, 12, 16] {
            var settings = ArtworkConversionSettings()
            settings.longSide = gridSize
            settings.maximumColors = 5
            settings.removeBackground = false
            settings.cleansNoise = false

            let startedAt = Date()
            let artwork = ArtworkImageConverter().convert(image, subjectMask: nil, settings: settings)
            let duration = Date().timeIntervalSince(startedAt)
            print("[ArtworkConversionTest] grid=\(gridSize)x\(gridSize) duration=\(String(format: "%.2f", duration))s")

            #expect(artwork.width > 0)
            #expect(artwork.height > 0)
            #expect(artwork.distinctColors.count <= settings.maximumColors)
            #expect(duration < 10)
        }
    }

    private let red = ImagePixel(red: 230, green: 35, blue: 45, alpha: 255)
    private let blue = ImagePixel(red: 35, green: 95, blue: 230, alpha: 255)
    private let green = ImagePixel(red: 35, green: 210, blue: 80, alpha: 255)
    private let white = ImagePixel(red: 255, green: 255, blue: 255, alpha: 255)

    private func generate(_ image: ImagePixelBuffer, cleanup: Bool = true) -> ImagePuzzleGenerationResult {
        var settings = ImagePuzzleSettings()
        settings.backgroundMode = .transparency
        settings.removesSmallRegions = cleanup
        return ImagePuzzleGenerator().generate(from: image, settings: settings)
    }

    private func buffer(width: Int, height: Int, fill: ImagePixel) -> ImagePixelBuffer {
        ImagePixelBuffer(width: width, height: height, pixels: Array(repeating: fill, count: width * height))
    }

    private func checkerboard(width: Int, height: Int) -> ImagePixelBuffer {
        ImagePixelBuffer(width: width, height: height, pixels: (0..<width * height).map { index in
            ((index / width) + index % width).isMultiple(of: 2) ? red : blue
        })
    }

    private func rainbow() -> ImagePixelBuffer {
        let colors = ImagePuzzlePalette.colors
        return ImagePixelBuffer(width: 10, height: 10, pixels: (0..<100).map { colors[$0 % colors.count] })
    }

    private func pngData(width: Int, height: Int, color: ImagePixel) throws -> Data {
        try imageData(width: width, height: height, color: color, type: .png)
    }

    private func imageData(
        width: Int,
        height: Int,
        color: ImagePixel,
        type: UTType,
        properties: [CFString: Any]? = nil
    ) throws -> Data {
        let components = [color.red, color.green, color.blue, color.alpha]
        let bytes = Array(repeating: components, count: width * height).flatMap { $0 }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
            throw ImagePuzzleImageError.decodingFailed
        }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else { throw ImagePuzzleImageError.decodingFailed }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary?)
        guard CGImageDestinationFinalize(destination) else { throw ImagePuzzleImageError.decodingFailed }
        return data as Data
    }
}
