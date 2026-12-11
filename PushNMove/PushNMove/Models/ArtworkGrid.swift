import Foundation

/// A small pixel-art picture: one optional color per grid cell.
/// Image and text generation both produce one of these; the playable
/// puzzle builder then turns it into blocks.
nonisolated struct ArtworkGrid: Equatable, Sendable {
    let width: Int
    let height: Int
    var cells: [LevelColor?]

    init(width: Int, height: Int, cells: [LevelColor?]) {
        precondition(width > 0 && height > 0 && cells.count == width * height)
        self.width = width
        self.height = height
        self.cells = cells
    }

    init(width: Int, height: Int) {
        self.init(width: width, height: height, cells: Array(repeating: nil, count: width * height))
    }

    subscript(x: Int, y: Int) -> LevelColor? {
        get { cells[y * width + x] }
        set { cells[y * width + x] = newValue }
    }

    var occupiedCount: Int { cells.reduce(0) { $0 + ($1 == nil ? 0 : 1) } }

    var distinctColors: [LevelColor] {
        var result: [LevelColor] = []
        for case let color? in cells where !result.contains(color) { result.append(color) }
        return result
    }

    /// Removes empty rows and columns around the picture.
    func trimmed() -> ArtworkGrid {
        var minX = width, maxX = -1, minY = height, maxY = -1
        for y in 0..<height {
            for x in 0..<width where self[x, y] != nil {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { return self }
        var result = ArtworkGrid(width: maxX - minX + 1, height: maxY - minY + 1)
        for y in minY...maxY {
            for x in minX...maxX { result[x - minX, y - minY] = self[x, y] }
        }
        return result
    }

    /// Nearest-neighbor resample to a new size (used for sprites).
    func resampled(width newWidth: Int, height newHeight: Int) -> ArtworkGrid {
        guard newWidth != width || newHeight != height else { return self }
        var result = ArtworkGrid(width: newWidth, height: newHeight)
        for y in 0..<newHeight {
            for x in 0..<newWidth {
                let sx = min(width - 1, Int((Double(x) + 0.5) * Double(width) / Double(newWidth)))
                let sy = min(height - 1, Int((Double(y) + 0.5) * Double(height) / Double(newHeight)))
                result[x, y] = self[sx, sy]
            }
        }
        return result
    }
}

/// OKLab: a perceptual color space where straight-line distance roughly
/// matches how different two colors look.
nonisolated struct OKLab: Equatable, Sendable {
    var l: Double
    var a: Double
    var b: Double

    init(l: Double, a: Double, b: Double) {
        self.l = l
        self.a = a
        self.b = b
    }

    init(_ color: LevelColor) {
        self.init(red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255)
    }

    init(red: Double, green: Double, blue: Double) {
        let r = Self.linear(red), g = Self.linear(green), bl = Self.linear(blue)
        let lms0 = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * bl)
        let lms1 = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * bl)
        let lms2 = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * bl)
        l = 0.2104542553 * lms0 + 0.7936177850 * lms1 - 0.0040720468 * lms2
        a = 1.9779984951 * lms0 - 2.4285922050 * lms1 + 0.4505937099 * lms2
        b = 0.0259040371 * lms0 + 0.7827717662 * lms1 - 0.8086757660 * lms2
    }

    var levelColor: LevelColor {
        let l0 = l + 0.3963377774 * a + 0.2158037573 * b
        let m0 = l - 0.1055613458 * a - 0.0638541728 * b
        let s0 = l - 0.0894841775 * a - 1.2914855480 * b
        let l3 = l0 * l0 * l0, m3 = m0 * m0 * m0, s3 = s0 * s0 * s0
        let r = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3
        let g = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3
        let bl = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3
        func byte(_ value: Double) -> UInt8 {
            UInt8(max(0, min(255, (Self.gamma(value) * 255).rounded())))
        }
        return LevelColor(red: byte(r), green: byte(g), blue: byte(bl))
    }

    func distance(to other: OKLab) -> Double {
        let dl = l - other.l, da = a - other.a, db = b - other.b
        return (dl * dl + da * da + db * db).squareRoot()
    }

    var chroma: Double { (a * a + b * b).squareRoot() }

    private static func linear(_ value: Double) -> Double {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private static func gamma(_ value: Double) -> Double {
        let clamped = max(0, min(1, value))
        return clamped <= 0.0031308 ? clamped * 12.92 : 1.055 * pow(clamped, 1 / 2.4) - 0.055
    }
}

nonisolated extension LevelColor {
    /// The same hue made lighter (positive) or darker (negative) in OKLab.
    func shaded(by delta: Double) -> LevelColor {
        var lab = OKLab(self)
        lab.l = max(0.08, min(0.97, lab.l + delta))
        return lab.levelColor
    }

    func perceptualDistance(to other: LevelColor) -> Double {
        OKLab(self).distance(to: OKLab(other))
    }
}

/// Options for turning a photo into pixel art.
nonisolated struct ArtworkConversionSettings: Equatable, Sendable {
    /// Cells along the picture's longer side.
    var longSide = 12
    var maximumColors = 6
    var removeBackground = true
    /// Fraction of a cell that must be subject to become a block.
    var coverageThreshold = 0.42
    var cleansNoise = true
}

/// Photo → pixel art. Crops to the subject, picks the grid shape from the
/// subject's proportions, averages every source pixel inside each cell,
/// and chooses a palette from the picture itself.
nonisolated struct ArtworkImageConverter: Sendable {
    func convert(
        _ image: ImagePixelBuffer,
        subjectMask: [Float]?,
        settings: ArtworkConversionSettings
    ) -> ArtworkGrid {
        let startedAt = Date()
        func log(_ stage: String) {
            print("[ArtworkConversion] \(stage) elapsed=\(String(format: "%.2f", Date().timeIntervalSince(startedAt)))s")
        }

        print("[ArtworkConversion] received image dimensions=\(image.width)x\(image.height) pixels=\(image.pixels.count)")
        log("background detection started")
        let weights = foregroundWeights(image, mask: subjectMask, removeBackground: settings.removeBackground)
        log("background detection completed")
        let box = subjectBounds(weights: weights, width: image.width, height: image.height)
        log("foreground extraction completed bounds=\(box.width)x\(box.height)")
        let (gridWidth, gridHeight) = gridSize(boxWidth: box.width, boxHeight: box.height, longSide: settings.longSide)
        log("target grid selected \(gridWidth)x\(gridHeight)")

        // Area-average each cell in linear light, weighted by subject coverage.
        log("downsampling and cell sampling started")
        var samples: [(color: OKLab, coverage: Double)?] = Array(repeating: nil, count: gridWidth * gridHeight)
        for gy in 0..<gridHeight {
            let y0 = box.minY + gy * box.height / gridHeight
            let y1 = max(y0 + 1, box.minY + (gy + 1) * box.height / gridHeight)
            for gx in 0..<gridWidth {
                let x0 = box.minX + gx * box.width / gridWidth
                let x1 = max(x0 + 1, box.minX + (gx + 1) * box.width / gridWidth)
                var total = 0.0, coverage = 0.0
                var r = 0.0, g = 0.0, b = 0.0
                for y in y0..<min(y1, image.height) {
                    for x in x0..<min(x1, image.width) {
                        let index = y * image.width + x
                        let weight = weights[index]
                        total += 1
                        coverage += weight
                        guard weight > 0.05 else { continue }
                        let pixel = image.pixels[index]
                        r += weight * Self.linear(pixel.red)
                        g += weight * Self.linear(pixel.green)
                        b += weight * Self.linear(pixel.blue)
                    }
                }
                guard total > 0, coverage > 0 else { continue }
                let fraction = coverage / total
                let color = OKLab(
                    red: Self.gamma(r / coverage),
                    green: Self.gamma(g / coverage),
                    blue: Self.gamma(b / coverage)
                )
                // Retain moderately covered cells so small accent colors are not
                // discarded before palette selection.
                let accentCoverage = min(settings.coverageThreshold, 0.20)
                guard fraction >= settings.coverageThreshold || fraction >= accentCoverage else { continue }
                samples[gy * gridWidth + gx] = (color, fraction)
            }
        }

        log("downsampling and cell sampling completed")
        if !samples.contains(where: { $0 != nil }) {
            // Nothing passed the threshold; keep the center so there is something to edit.
            let center = image.pixels[(image.height / 2) * image.width + image.width / 2]
            samples[(gridHeight / 2) * gridWidth + gridWidth / 2] = (
                OKLab(LevelColor(red: center.red, green: center.green, blue: center.blue)), 1
            )
        }

        log("palette extraction started samples=\(samples.compactMap { $0 }.count)")
        let centers = ArtworkPalette.kMeans(
            samples.compactMap { $0.map { ($0.color, $0.coverage) } },
            maximumColors: settings.maximumColors
        )
        log("palette extraction completed centers=\(centers.count)")
        // Quantize to colors that actually occurred in the source image. The
        // centroids still choose representative groups, but conversion does not
        // invent a new color absent from the approved artwork.
        // Build a bounded histogram in linear time. The previous array contains
        // scan was quadratic for high-entropy 1024×1024 Image Playground images.
        log("source palette extraction started")
        var sourceColorCounts: [LevelColor: Int] = [:]
        sourceColorCounts.reserveCapacity(min(image.pixels.count, 4_096))
        for pixel in image.pixels where pixel.alpha > 0 {
            let color = LevelColor(red: pixel.red, green: pixel.green, blue: pixel.blue)
            sourceColorCounts[color, default: 0] += 1
        }
        let sourceColors = sourceColorCounts
            .sorted { lhs, rhs in
                if lhs.value == rhs.value {
                    return lhs.key.red < rhs.key.red
                }
                return lhs.value > rhs.value
            }
            .prefix(4_096)
            .map(\.key)
        log("source palette extraction completed unique=\(sourceColorCounts.count) candidates=\(sourceColors.count)")
        let palette = centers.map { center in
            sourceColors.min { OKLab($0).distance(to: center) < OKLab($1).distance(to: center) }
                ?? center.levelColor
        }
        log("palette remapping started")
        var grid = ArtworkGrid(width: gridWidth, height: gridHeight)
        for index in samples.indices {
            guard let sample = samples[index] else { continue }
            grid.cells[index] = palette.min { OKLab($0).distance(to: sample.color) < OKLab($1).distance(to: sample.color) }
        }
        if settings.cleansNoise {
            grid = ArtworkCleanup.clean(grid)
            log("artwork cleanup completed")
        }
        let result = grid.trimmed()
        log("ArtworkGrid creation completed dimensions=\(result.width)x\(result.height)")
        return result
    }

    // MARK: Subject

    private func foregroundWeights(_ image: ImagePixelBuffer, mask: [Float]?, removeBackground: Bool) -> [Double] {
        let count = image.pixels.count
        let hasTransparency = image.pixels.contains { $0.alpha < 250 }
        if let mask, mask.count == count, removeBackground {
            return image.pixels.indices.map { Double(max(0, min(1, mask[$0]))) * Double(image.pixels[$0].alpha) / 255 }
        }
        if hasTransparency {
            return image.pixels.map { Double($0.alpha) / 255 }
        }
        guard removeBackground else { return Array(repeating: 1, count: count) }
        // No Vision mask: treat colors close to the border's average as background.
        let border = borderColor(image)
        return image.pixels.map { pixel in
            let lab = OKLab(LevelColor(red: pixel.red, green: pixel.green, blue: pixel.blue))
            let distance = lab.distance(to: border)
            return min(1, max(0, (distance - 0.06) / 0.08))
        }
    }

    private func borderColor(_ image: ImagePixelBuffer) -> OKLab {
        var l = 0.0, a = 0.0, b = 0.0, n = 0.0
        func add(_ pixel: ImagePixel) {
            let lab = OKLab(LevelColor(red: pixel.red, green: pixel.green, blue: pixel.blue))
            l += lab.l; a += lab.a; b += lab.b; n += 1
        }
        for x in 0..<image.width { add(image[x, 0]); add(image[x, image.height - 1]) }
        for y in 0..<image.height { add(image[0, y]); add(image[image.width - 1, y]) }
        return OKLab(l: l / n, a: a / n, b: b / n)
    }

    private func subjectBounds(weights: [Double], width: Int, height: Int) -> (minX: Int, minY: Int, width: Int, height: Int) {
        var minX = width, maxX = -1, minY = height, maxY = -1
        for y in 0..<height {
            for x in 0..<width where weights[y * width + x] > 0.5 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY, (maxX - minX) >= 3, (maxY - minY) >= 3 else {
            return (0, 0, width, height)
        }
        return (minX, minY, maxX - minX + 1, maxY - minY + 1)
    }

    private func gridSize(boxWidth: Int, boxHeight: Int, longSide: Int) -> (Int, Int) {
        let long = min(max(longSide, 4), LevelEditorDraft.maxWidth)
        let aspect = Double(boxWidth) / Double(max(1, boxHeight))
        var width: Int, height: Int
        if aspect >= 1 {
            width = long
            height = Int((Double(long) / aspect).rounded())
        } else {
            height = long
            width = Int((Double(long) * aspect).rounded())
        }
        // Very thin subjects still get a little room to climb.
        width = min(max(width, max(LevelEditorDraft.minWidth, long / 2)), LevelEditorDraft.maxWidth)
        height = min(max(height, max(LevelEditorDraft.minHeight, long / 2)), LevelEditorDraft.maxHeight)
        return (width, height)
    }

    private static func linear(_ byte: UInt8) -> Double {
        let value = Double(byte) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private static func gamma(_ value: Double) -> Double {
        let clamped = max(0, min(1, value))
        return clamped <= 0.0031308 ? clamped * 12.92 : 1.055 * pow(clamped, 1 / 2.4) - 0.055
    }
}

/// Picks a small palette that represents the picture's own colors.
nonisolated enum ArtworkPalette {
    /// Weighted k-means in OKLab with a deterministic farthest-point start.
    /// Colors closer than `mergeDistance` are merged afterwards.
    static func kMeans(
        _ samples: [(OKLab, Double)],
        maximumColors: Int,
        mergeDistance: Double = 0.045
    ) -> [OKLab] {
        guard !samples.isEmpty else { return [] }
        let k = min(max(1, maximumColors), samples.count)
        // Start from the sample with the largest weight, then repeatedly the farthest one.
        var centers = [samples.max { $0.1 < $1.1 }!.0]
        while centers.count < k {
            let next = samples.max { lhs, rhs in
                let dl = centers.map { $0.distance(to: lhs.0) }.min()! * lhs.1
                let dr = centers.map { $0.distance(to: rhs.0) }.min()! * rhs.1
                return dl < dr
            }!
            if centers.contains(where: { $0.distance(to: next.0) < 1e-6 }) { break }
            centers.append(next.0)
        }
        for _ in 0..<12 {
            var sums = Array(repeating: (l: 0.0, a: 0.0, b: 0.0, w: 0.0), count: centers.count)
            for (color, weight) in samples {
                let index = centers.indices.min { centers[$0].distance(to: color) < centers[$1].distance(to: color) }!
                sums[index].l += color.l * weight
                sums[index].a += color.a * weight
                sums[index].b += color.b * weight
                sums[index].w += weight
            }
            var moved = false
            for index in centers.indices where sums[index].w > 0 {
                let updated = OKLab(l: sums[index].l / sums[index].w, a: sums[index].a / sums[index].w, b: sums[index].b / sums[index].w)
                if updated.distance(to: centers[index]) > 1e-4 { moved = true }
                centers[index] = updated
            }
            if !moved { break }
        }
        var merged: [OKLab] = []
        for center in centers where !merged.contains(where: { $0.distance(to: center) < mergeDistance }) {
            merged.append(center)
        }
        return merged
    }
}

/// Removes single-cell specks while keeping small, high-contrast details
/// such as eyes.
nonisolated enum ArtworkCleanup {
    static func clean(_ grid: ArtworkGrid) -> ArtworkGrid {
        var result = grid
        for y in 0..<grid.height {
            for x in 0..<grid.width {
                guard let color = grid[x, y] else { continue }
                let neighbors = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
                    .filter { $0.0 >= 0 && $0.0 < grid.width && $0.1 >= 0 && $0.1 < grid.height }
                    .map { grid[$0.0, $0.1] }
                let occupied = neighbors.compactMap { $0 }
                if occupied.isEmpty {
                    result[x, y] = nil
                    continue
                }
                guard !occupied.contains(color) else { continue }
                // A lone color surrounded by one other color: recolor unless it
                // stands out strongly (a likely detail worth keeping).
                var counts: [LevelColor: Int] = [:]
                for neighbor in occupied { counts[neighbor, default: 0] += 1 }
                if let (majority, count) = counts.max(by: { $0.value < $1.value }),
                   count >= 3,
                   color.perceptualDistance(to: majority) < 0.22 {
                    result[x, y] = majority
                }
            }
        }
        return result
    }
}
