import Foundation

/// Original procedural images used by tests and the repeatable classroom demo.
nonisolated enum PuzzleDemoFixtures {
    struct PhotographicFixture: Identifiable, Sendable {
        let id: String
        let name: String
        let assetName: String
        let category: String
        let sourceURL: String
        let attribution: String
        let license: String
        let retrievalDate: String
    }

    static let photographic: [PhotographicFixture] = [
        PhotographicFixture(id: "apple", name: "Red Apple", assetName: "PhotoApple", category: "Objects", sourceURL: "User-provided attachment; source URL pending verification", attribution: "User-provided", license: "Not independently verified", retrievalDate: "2026-12-02"),
        PhotographicFixture(id: "butterfly-flower", name: "Butterfly on Flower", assetName: "PhotoButterflyFlower", category: "Animals", sourceURL: "https://www.pexels.com/photo/close-up-photo-of-monarch-butterfly-on-top-of-flower-1046287/", attribution: "Debadutta", license: "Pexels Free license", retrievalDate: "2026-12-02"),
        PhotographicFixture(id: "cat-garden", name: "Cat in Garden", assetName: "PhotoCatGarden", category: "Animals", sourceURL: "User-provided attachment; source URL pending verification", attribution: "User-provided", license: "Not independently verified", retrievalDate: "2026-12-02"),
        PhotographicFixture(id: "flower-garden", name: "Pink and Yellow Flower Garden", assetName: "PhotoFlowerGarden", category: "Nature", sourceURL: "User-provided attachment; source URL pending verification", attribution: "User-provided", license: "Not independently verified", retrievalDate: "2026-12-02"),
        PhotographicFixture(id: "mountain-lake", name: "Mountain and Lake", assetName: "PhotoMountainLake", category: "Scenes", sourceURL: "User-provided attachment; source URL pending verification", attribution: "User-provided", license: "Not independently verified", retrievalDate: "2026-12-02"),
        PhotographicFixture(id: "sunflower", name: "Sunflower", assetName: "PhotoSunflower", category: "Nature", sourceURL: "https://www.pexels.com/photo/close-up-shot-of-a-sunflower-13008775/", attribution: "Laura Paredis", license: "Pexels Free license", retrievalDate: "2026-12-02")
    ]

    static let all: [(name: String, image: ImagePixelBuffer)] = [
        ("Solid Repair Demo", solid()), ("Heart", heart()), ("Star", star()), ("Cat", cat()),
        ("Pixel Gem", pixelGem()), ("Landscape", landscape()), ("Dense Maze", difficult())
    ]

    static func solid(size: Int = 8) -> ImagePixelBuffer {
        raster(width: size, height: size) { _, _ in ImagePixel(red: 220, green: 62, blue: 65, alpha: 255) }
    }

    static func heart(size: Int = 8) -> ImagePixelBuffer {
        raster(width: size, height: size) { x, y in
            let nx = (Double(x) + 0.5) / Double(size) * 2 - 1
            let ny = 1 - (Double(y) + 0.5) / Double(size) * 2
            let value = pow(nx * nx + ny * ny - 0.72, 3) - nx * nx * pow(ny, 3)
            return value <= 0 ? ImagePixel(red: 225, green: 45, blue: 75, alpha: 255) : .clear
        }
    }

    static func star(size: Int = 8) -> ImagePixelBuffer {
        raster(width: size, height: size) { x, y in
            let cx = Double(x) - Double(size - 1) / 2, cy = Double(y) - Double(size - 1) / 2
            let angle = atan2(cy, cx), radius = hypot(cx, cy)
            let boundary = Double(size) * (0.26 + 0.13 * cos(5 * angle))
            return radius <= boundary ? ImagePixel(red: 245, green: 197, blue: 45, alpha: 255) : .clear
        }
    }

    static func cat() -> ImagePixelBuffer {
        raster(width: 5, height: 5) { x, y in
            let occupied = [(0,0),(4,0),(0,1),(1,1),(2,1),(3,1),(4,1),(1,2),(2,2),(3,2),(1,3),(2,3),(3,3),(1,4),(3,4)].contains { $0.0 == x && $0.1 == y }
            return occupied ? ImagePixel(red: 54, green: 118, blue: 210, alpha: 255) : .clear
        }
    }

    static func pixelGem() -> ImagePixelBuffer {
        raster(width: 8, height: 8) { x, y in
            guard abs(x - 3) + abs(y - 3) <= 5 else { return .clear }
            return x < 3 ? ImagePixel(red: 55, green: 164, blue: 92, alpha: 255) : ImagePixel(red: 54, green: 118, blue: 210, alpha: 255)
        }
    }

    static func landscape() -> ImagePixelBuffer {
        raster(width: 12, height: 8) { x, y in
            if y >= 5 { return ImagePixel(red: 55, green: 164, blue: 92, alpha: 255) }
            if (x - 3) * (x - 3) + (y - 2) * (y - 2) <= 2 { return ImagePixel(red: 239, green: 193, blue: 55, alpha: 255) }
            return .clear
        }
    }

    static func difficult() -> ImagePixelBuffer {
        raster(width: 12, height: 12) { x, y in
            guard (x + 2 * y).isMultiple(of: 3) || (x > 2 && x < 9 && y > 2 && y < 9) else { return .clear }
            return ImagePuzzlePalette.colors[(x + y) % ImagePuzzlePalette.colors.count]
        }
    }

    private static func raster(width: Int, height: Int, pixel: (Int, Int) -> ImagePixel) -> ImagePixelBuffer {
        ImagePixelBuffer(width: width, height: height, pixels: (0..<height).flatMap { y in (0..<width).map { x in pixel(x, y) } })
    }
}
