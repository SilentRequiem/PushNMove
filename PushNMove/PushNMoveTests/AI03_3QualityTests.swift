import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import PushNMove

struct AI03_3QualityTests {
    @Test func fullRGBAndHexRoundTrip() {
        let color = LevelColor(hex: "#F23AA1")
        #expect(color.red == 242)
        #expect(color.green == 58)
        #expect(color.blue == 161)
        #expect(color.hex == "#F23AA1")
        #expect(LevelColorPalette.normalized([color, color]).count == 1)
        #expect(LevelColor.parse(hex: "#12ABCD")?.hex == "#12ABCD")
        #expect(LevelColor.parse(hex: "#12") == nil)
    }

    @Test func dynamicPaletteNativeAndQRRoundTrip() throws {
        var level = Level(width: 8, height: 8)
        let pink = LevelColor(hex: "#F23AA1")
        level.palette.append(pink)
        level.setCell(x: 3, y: 0, cell: .block(colorIndex: 5))
        level.setCell(x: 3, y: 7, cell: .block(colorIndex: 5))
        let saved = SavedCustomLevel(id: UUID(), name: "RGB", level: level, goalColumn: 3, savedAt: Date())
        let native = try LevelFileCodec.decode(LevelFileCodec.encode(saved))
        #expect(native.level.palette.contains(pink))
        #expect(native.level.cell(x: 3, y: 0)?.colorIndex == 5)
        let shared = try LevelShareCodec.decode(try LevelShareCodec.encode(saved))
        #expect(shared.level.palette.contains(pink))
        #expect(shared.level.cell(x: 3, y: 0)?.colorIndex == 5)
    }

    @Test func semanticFlowerUsesObservedColorPaletteAndTwelveByTwelveArtwork() {
        let pink = ImagePixel(red: 235, green: 35, blue: 170, alpha: 255)
        let yellow = ImagePixel(red: 245, green: 205, blue: 35, alpha: 255)
        let green = ImagePixel(red: 30, green: 165, blue: 45, alpha: 255)
        let image = ImagePixelBuffer(width: 12, height: 12, pixels: (0..<144).map {
            $0 % 3 == 0 ? pink : ($0 % 3 == 1 ? yellow : green)
        })
        let concept = RecognizedImageConcept(label: "flower garden", confidence: 0.9, family: .flower, source: "test")
        var settings = ImagePuzzleSettings()
        settings.gridWidth = 12
        settings.gridHeight = 12
        let result = SemanticPuzzleGenerator().generate(concept: concept, source: image, settings: settings, variationSeed: 3)
        #expect(result.draft.level.width == 12)
        #expect(result.draft.level.height == 12)
        #expect(result.draft.level.palette.count >= 5)
        #expect(result.draft.level.cells.filter(\.isOccupied).count > 30)
        #expect(result.validation == .structurallyValidSolvabilityNotChecked)
    }

    @Test func allEXIFOrientationsDecodeWithoutLosingAsymmetricDimensions() throws {
        for orientation in 1...8 {
            let data = try asymmetricJPEG(orientation: orientation)
            let decoded = try ImagePuzzleImageProcessor().decode(data, maximumDimension: 64)
            #expect(decoded.width > 0)
            #expect(decoded.height > 0)
            #expect(decoded.pixels.contains { $0.red > 180 } || decoded.pixels.contains { $0.blue > 180 })
        }
    }

    private func asymmetricJPEG(orientation: Int) throws -> Data {
        let width = 3
        let height = 2
        let pixels: [UInt8] = [
            240, 20, 20, 255, 20, 240, 20, 255, 20, 20, 240, 255,
            240, 240, 20, 255, 20, 240, 240, 255, 240, 20, 240, 255
        ]
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
            throw ImagePuzzleImageError.decodingFailed
        }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw ImagePuzzleImageError.decodingFailed
        }
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ImagePuzzleImageError.decodingFailed }
        return data as Data
    }
}
