import Foundation

struct ImagePixel: Equatable, Sendable {
    var red: UInt8
    var green: UInt8
    var blue: UInt8
    var alpha: UInt8

    static let clear = ImagePixel(red: 0, green: 0, blue: 0, alpha: 0)
}

struct ImagePixelBuffer: Equatable, Sendable {
    let width: Int
    let height: Int
    var pixels: [ImagePixel]

    init(width: Int, height: Int, pixels: [ImagePixel]) {
        precondition(width > 0 && height > 0 && pixels.count == width * height)
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    subscript(x: Int, y: Int) -> ImagePixel {
        pixels[y * width + x]
    }
}

enum ImagePuzzleAspectMode: String, CaseIterable, Identifiable, Sendable {
    case fit
    case crop
    var id: String { rawValue }
}

enum ImagePuzzleBackgroundMode: String, CaseIterable, Identifiable, Sendable {
    case keep
    case transparency
    case automatic
    case selectedColor

    var id: String { rawValue }
    var title: String {
        switch self {
        case .keep: "Keep Background"
        case .transparency: "Transparent Is Empty"
        case .automatic: "Automatic Subject"
        case .selectedColor: "Remove Selected Color"
        }
    }
}

struct ImagePuzzleSettings: Equatable, Sendable {
    var gridWidth = 8
    var gridHeight = 8
    var aspectMode: ImagePuzzleAspectMode = .fit
    var maximumPaletteColors = 5
    var backgroundMode: ImagePuzzleBackgroundMode = .transparency
    var backgroundColor = ImagePixel(red: 255, green: 255, blue: 255, alpha: 255)
    var backgroundTolerance: Double = 0.16
    var occupancyThreshold: Double = 0.18
    var removesSmallRegions = true

    func validated() -> Self {
        var copy = self
        copy.gridWidth = min(max(gridWidth, LevelEditorDraft.minWidth), LevelEditorDraft.maxWidth)
        copy.gridHeight = min(max(gridHeight, LevelEditorDraft.minHeight), LevelEditorDraft.maxHeight)
        copy.maximumPaletteColors = min(max(maximumPaletteColors, 1), ImagePuzzlePalette.colors.count)
        copy.backgroundTolerance = min(max(backgroundTolerance, 0), 1)
        copy.occupancyThreshold = min(max(occupancyThreshold, 0.01), 0.95)
        return copy
    }
}

enum ImagePuzzlePalette {
    // The native editor palette; no generated arbitrary colors enter serialization.
    static let colors: [ImagePixel] = [
        ImagePixel(red: 139, green: 145, blue: 153, alpha: 255),
        ImagePixel(red: 220, green: 62, blue: 65, alpha: 255),
        ImagePixel(red: 54, green: 118, blue: 210, alpha: 255),
        ImagePixel(red: 55, green: 164, blue: 92, alpha: 255),
        ImagePixel(red: 239, green: 193, blue: 55, alpha: 255)
    ]
}

enum GeneratedPuzzleValidation: Equatable, Sendable {
    case invalid([String])
    case structurallyValidSolvabilityNotChecked

    var summary: String {
        switch self {
        case .invalid(let issues): issues.joined(separator: "; ")
        case .structurallyValidSolvabilityNotChecked:
            "Structurally valid. Solvability has not been checked."
        }
    }
}

struct ImagePuzzleGenerationResult: Equatable, Sendable {
    let draft: LevelEditorDraft
    let validation: GeneratedPuzzleValidation
    let occupiedCellCount: Int
    let paletteIndices: [UInt8]
    let backgroundMethod: String
    let mode: ImageGenerationMode
    let semanticConcept: SemanticConceptFamily?
    let semanticFeatureSummary: [String]
    let variationSeed: UInt64

    init(
        draft: LevelEditorDraft,
        validation: GeneratedPuzzleValidation,
        occupiedCellCount: Int,
        paletteIndices: [UInt8],
        backgroundMethod: String,
        mode: ImageGenerationMode = .pixelArt,
        semanticConcept: SemanticConceptFamily? = nil,
        semanticFeatureSummary: [String] = [],
        variationSeed: UInt64 = 0
    ) {
        self.draft = draft
        self.validation = validation
        self.occupiedCellCount = occupiedCellCount
        self.paletteIndices = paletteIndices
        self.backgroundMethod = backgroundMethod
        self.mode = mode
        self.semanticConcept = semanticConcept
        self.semanticFeatureSummary = semanticFeatureSummary
        self.variationSeed = variationSeed
    }
}

nonisolated struct GeneratedPuzzleStructuralValidator {
    func validate(_ draft: LevelEditorDraft) -> GeneratedPuzzleValidation {
        var issues: [String] = []
        let level = draft.level
        if !(LevelEditorDraft.minWidth...LevelEditorDraft.maxWidth).contains(level.width)
            || !(LevelEditorDraft.minHeight...LevelEditorDraft.maxHeight).contains(level.height) {
            issues.append("Unsupported dimensions")
        }
        if level.cells.count != level.width * level.height { issues.append("Invalid cell count") }
        if !level.cells.contains(where: \.isOccupied) { issues.append("The puzzle is empty") }
        if level.cells.contains(where: { $0.isOccupied && $0.colorIndex >= UInt8(ImagePuzzlePalette.colors.count) }) {
            issues.append("Unsupported palette index")
        }
        if level.cells.contains(where: { $0.isOccupied && $0.pullDepth != 0 }) {
            issues.append("Generated blocks must begin retracted")
        }
        if !(0..<level.width).contains(draft.goalColumn)
            || level.cell(x: draft.goalColumn, y: 0)?.isOccupied != true {
            issues.append("The goal is not attached to a top block")
        }
        if !(0..<level.width).contains(where: { level.cell(x: $0, y: level.height - 1)?.isOccupied == true }) {
            issues.append("No floor-row support is present")
        }
        return issues.isEmpty ? .structurallyValidSolvabilityNotChecked : .invalid(issues)
    }
}

nonisolated struct ImagePuzzleGenerator: Sendable {
    func generate(
        from source: ImagePixelBuffer,
        settings rawSettings: ImagePuzzleSettings,
        foregroundMask: [UInt8]? = nil
    ) -> ImagePuzzleGenerationResult {
        let settings = rawSettings.validated()
        var samples = sampleGrid(source, settings: settings, foregroundMask: foregroundMask)
        if settings.removesSmallRegions { removeIsolatedNoise(&samples, width: settings.gridWidth, height: settings.gridHeight) }
        if !samples.contains(where: { $0 != nil }) {
            samples[(settings.gridHeight / 2) * settings.gridWidth + settings.gridWidth / 2] = source[source.width / 2, source.height / 2]
        }

        let selectedPalette = selectPalette(for: samples, limit: settings.maximumPaletteColors)
        var level = Level(width: settings.gridWidth, height: settings.gridHeight)
        for y in 0..<settings.gridHeight {
            for x in 0..<settings.gridWidth {
                guard let pixel = samples[y * settings.gridWidth + x] else { continue }
                level.setCell(x: x, y: y, cell: .block(colorIndex: nearestPaletteIndex(to: pixel, among: selectedPalette)))
            }
        }

        // The current editor represents a goal on row zero and a floor approach on the last row.
        // Add at most two structural anchor cells when an isolated silhouette does not reach them.
        let goalColumn = suggestedGoalColumn(in: level)
        if level.cell(x: goalColumn, y: 0)?.isOccupied != true {
            let color = nearestOccupiedColor(in: level, column: goalColumn) ?? selectedPalette.first ?? 0
            level.setCell(x: goalColumn, y: 0, cell: .block(colorIndex: color))
        }
        if !(0..<level.width).contains(where: { level.cell(x: $0, y: level.height - 1)?.isOccupied == true }) {
            let floorColumn = min(max(level.width / 2, 0), level.width - 1)
            let color = nearestOccupiedColor(in: level, column: floorColumn) ?? selectedPalette.first ?? 0
            level.setCell(x: floorColumn, y: level.height - 1, cell: .block(colorIndex: color))
        }

        let draft = LevelEditorDraft(level: level, goalColumn: goalColumn)
        let used = Array(Set(level.cells.filter(\.isOccupied).map(\.colorIndex))).sorted()
        return ImagePuzzleGenerationResult(
            draft: draft,
            validation: GeneratedPuzzleStructuralValidator().validate(draft),
            occupiedCellCount: level.cells.filter(\.isOccupied).count,
            paletteIndices: used,
            backgroundMethod: backgroundDescription(settings.backgroundMode, usedVisionMask: foregroundMask != nil)
        )
    }

    private func sampleGrid(
        _ source: ImagePixelBuffer,
        settings: ImagePuzzleSettings,
        foregroundMask: [UInt8]?
    ) -> [ImagePixel?] {
        let targetAspect = Double(settings.gridWidth) / Double(settings.gridHeight)
        let sourceAspect = Double(source.width) / Double(source.height)
        var output = Array<ImagePixel?>(repeating: nil, count: settings.gridWidth * settings.gridHeight)
        for y in 0..<settings.gridHeight {
            for x in 0..<settings.gridWidth {
                let u = (Double(x) + 0.5) / Double(settings.gridWidth)
                let v = (Double(y) + 0.5) / Double(settings.gridHeight)
                var su = u
                var sv = v
                if settings.aspectMode == .fit {
                    if sourceAspect > targetAspect {
                        let scale = targetAspect / sourceAspect
                        guard v >= (1 - scale) / 2, v <= 1 - (1 - scale) / 2 else { continue }
                        sv = (v - (1 - scale) / 2) / scale
                    } else {
                        let scale = sourceAspect / targetAspect
                        guard u >= (1 - scale) / 2, u <= 1 - (1 - scale) / 2 else { continue }
                        su = (u - (1 - scale) / 2) / scale
                    }
                } else if sourceAspect > targetAspect {
                    let scale = targetAspect / sourceAspect
                    su = (1 - scale) / 2 + u * scale
                } else {
                    let scale = sourceAspect / targetAspect
                    sv = (1 - scale) / 2 + v * scale
                }
                let sx = min(source.width - 1, max(0, Int(su * Double(source.width))))
                let sy = min(source.height - 1, max(0, Int(sv * Double(source.height))))
                let pixel = source[sx, sy]
                let maskValue = foregroundMask.flatMap { $0.indices.contains(sy * source.width + sx) ? $0[sy * source.width + sx] : nil }
                if isOccupied(pixel, maskValue: maskValue, source: source, settings: settings) {
                    output[y * settings.gridWidth + x] = pixel
                }
            }
        }
        return output
    }

    private func isOccupied(_ pixel: ImagePixel, maskValue: UInt8?, source: ImagePixelBuffer, settings: ImagePuzzleSettings) -> Bool {
        switch settings.backgroundMode {
        case .keep: return true
        case .transparency: return Double(pixel.alpha) / 255 >= settings.occupancyThreshold
        case .selectedColor:
            return colorDistance(pixel, settings.backgroundColor) > settings.backgroundTolerance * 2.2
                && Double(pixel.alpha) / 255 >= settings.occupancyThreshold
        case .automatic:
            if let maskValue { return Double(maskValue) / 255 >= settings.occupancyThreshold }
            let fallback = estimatedBorderColor(source)
            return colorDistance(pixel, fallback) > settings.backgroundTolerance * 2.2
                && Double(pixel.alpha) / 255 >= settings.occupancyThreshold
        }
    }

    private func estimatedBorderColor(_ source: ImagePixelBuffer) -> ImagePixel {
        var border: [ImagePixel] = []
        for x in 0..<source.width { border.append(source[x, 0]); border.append(source[x, source.height - 1]) }
        for y in 1..<max(1, source.height - 1) { border.append(source[0, y]); border.append(source[source.width - 1, y]) }
        guard !border.isEmpty else { return source[0, 0] }
        return ImagePixel(
            red: UInt8(border.map { Int($0.red) }.reduce(0, +) / border.count),
            green: UInt8(border.map { Int($0.green) }.reduce(0, +) / border.count),
            blue: UInt8(border.map { Int($0.blue) }.reduce(0, +) / border.count), alpha: 255
        )
    }

    private func removeIsolatedNoise(_ cells: inout [ImagePixel?], width: Int, height: Int) {
        let original = cells
        for y in 0..<height { for x in 0..<width where original[y * width + x] != nil {
            let neighbors = [(x-1,y),(x+1,y),(x,y-1),(x,y+1)].filter { $0.0 >= 0 && $0.0 < width && $0.1 >= 0 && $0.1 < height }
            if neighbors.allSatisfy({ original[$0.1 * width + $0.0] == nil }) { cells[y * width + x] = nil }
        }}
    }

    private func selectPalette(for samples: [ImagePixel?], limit: Int) -> [UInt8] {
        var counts = Array(repeating: 0, count: ImagePuzzlePalette.colors.count)
        for pixel in samples.compactMap({ $0 }) { counts[Int(nearestPaletteIndex(to: pixel, among: Array(0..<UInt8(counts.count))))] += 1 }
        return counts.indices.sorted { counts[$0] == counts[$1] ? $0 < $1 : counts[$0] > counts[$1] }.prefix(limit).map(UInt8.init)
    }

    private func nearestPaletteIndex(to pixel: ImagePixel, among indices: [UInt8]) -> UInt8 {
        indices.min { colorDistance(pixel, ImagePuzzlePalette.colors[Int($0)]) < colorDistance(pixel, ImagePuzzlePalette.colors[Int($1)]) } ?? 0
    }

    private func colorDistance(_ lhs: ImagePixel, _ rhs: ImagePixel) -> Double {
        let r = Double(Int(lhs.red) - Int(rhs.red)) / 255
        let g = Double(Int(lhs.green) - Int(rhs.green)) / 255
        let b = Double(Int(lhs.blue) - Int(rhs.blue)) / 255
        return sqrt(0.30 * r * r + 0.59 * g * g + 0.11 * b * b)
    }

    private func suggestedGoalColumn(in level: Level) -> Int {
        let occupied = (0..<level.width).filter { x in (0..<level.height).contains { level.cell(x: x, y: $0)?.isOccupied == true } }
        return occupied.min { lhs, rhs in
            let ly = (0..<level.height).first { level.cell(x: lhs, y: $0)?.isOccupied == true } ?? level.height
            let ry = (0..<level.height).first { level.cell(x: rhs, y: $0)?.isOccupied == true } ?? level.height
            return ly == ry ? abs(lhs - level.width / 2) < abs(rhs - level.width / 2) : ly < ry
        } ?? level.width / 2
    }

    private func nearestOccupiedColor(in level: Level, column: Int) -> UInt8? {
        for radius in 0..<max(level.width, level.height) {
            for y in 0..<level.height { for x in 0..<level.width where abs(x - column) + y == radius {
                if let cell = level.cell(x: x, y: y), cell.isOccupied { return cell.colorIndex }
            }}
        }
        return nil
    }

    private func backgroundDescription(_ mode: ImagePuzzleBackgroundMode, usedVisionMask: Bool) -> String {
        switch mode {
        case .automatic: usedVisionMask ? "Vision foreground mask" : "Deterministic border-color fallback"
        case .keep: "Background kept"
        case .transparency: "Source transparency"
        case .selectedColor: "Selected-color threshold"
        }
    }
}
