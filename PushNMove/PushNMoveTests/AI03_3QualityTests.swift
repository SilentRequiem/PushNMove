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


    @Test func maximumQRColorIndexRoundTrips() throws {
        var level = Level(width: 8, height: 8)
        level.palette = (0..<15).map {
            LevelColor(red: UInt8($0), green: 100, blue: 200)
        }
        level.setCell(x: 3, y: 0, cell: .block(colorIndex: 14))
        level.setCell(x: 3, y: 7, cell: .block(colorIndex: 14))

        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Maximum QR Color",
            level: level,
            goalColumn: 3,
            savedAt: Date()
        )

        let decoded = try LevelShareCodec.decode(
            LevelShareCodec.encode(saved)
        )

        #expect(decoded.level == saved.level)
    }

    @Test func unsupportedQRColorsPreserveNativeFile() throws {
        for index in [15, 16] {
            var level = Level(width: 8, height: 8)
            level.palette = (0..<17).map {
                LevelColor(red: UInt8($0), green: 100, blue: 200)
            }
            level.setCell(x: 3, y: 0, cell: .block(colorIndex: UInt8(index)))
            level.setCell(x: 3, y: 7, cell: .block(colorIndex: UInt8(index)))

            let saved = SavedCustomLevel(
                id: UUID(),
                name: "Extended RGB",
                level: level,
                goalColumn: 3,
                savedAt: Date()
            )

            #expect(throws: LevelShareError.unsupportedColorIndex) {
                _ = try LevelShareCodec.encode(saved)
            }

            let native = try LevelFileCodec.decode(
                LevelFileCodec.encode(saved)
            )

            #expect(native.level == saved.level)
        }
    }

    @Test func oversizedQRPayloadIsRejected() throws {
        var level = Level(width: 8, height: 8)
        level.palette = (0..<200).map {
            LevelColor(red: UInt8($0), green: 100, blue: 200)
        }
        level.setCell(x: 3, y: 0, cell: .block(colorIndex: 0))
        level.setCell(x: 3, y: 7, cell: .block(colorIndex: 0))

        let saved = SavedCustomLevel(
            id: UUID(),
            name: "Large Palette",
            level: level,
            goalColumn: 3,
            savedAt: Date()
        )

        #expect(saved.isValid)

        #expect(throws: LevelShareError.codeTooLong) {
            _ = try LevelShareCodec.encode(saved)
        }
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

    @Test func decodedImagesKeepTheirTopAtTheTop() throws {
        // 8×8 PNG: top half red, bottom half blue.
        let width = 8, height = 8
        var bytes: [UInt8] = []
        for y in 0..<height {
            for _ in 0..<width { bytes += y < height / 2 ? [230, 20, 20, 255] : [20, 20, 230, 255] }
        }
        let provider = try #require(CGDataProvider(data: Data(bytes) as CFData))
        let image = try #require(CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        ))
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
        let decoded = try ImagePuzzleImageProcessor().decode(data as Data, maximumDimension: 64)
        let top = decoded[decoded.width / 2, 0]
        let bottom = decoded[decoded.width / 2, decoded.height - 1]
        #expect(top.red > top.blue, "top row should be red")
        #expect(bottom.blue > bottom.red, "bottom row should be blue")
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
