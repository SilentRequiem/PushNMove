import Foundation
import Vision

enum ImageGenerationMode: String, CaseIterable, Identifiable, Sendable {
    case smart
    case pixelArt

    var id: String { rawValue }
    var title: String { self == .smart ? "Smart Generation" : "Pixel Art Mode" }
}

enum SemanticConceptFamily: String, CaseIterable, Identifiable, Sendable {
    case flower
    case cat
    case dog
    case wingedInsect
    case fruit
    case bicycle
    case mountain
    case landscape
    case unknown

    var id: String { rawValue }
    var title: String {
        switch self {
        case .flower: "Flower"
        case .cat: "Cat"
        case .dog: "Dog"
        case .wingedInsect: "Butterfly / Winged Insect"
        case .fruit: "Fruit"
        case .bicycle: "Bicycle"
        case .mountain: "Mountain"
        case .landscape: "Landscape"
        case .unknown: "Other"
        }
    }
}

struct RecognizedImageConcept: Identifiable, Equatable, Sendable {
    let id: String
    let label: String
    let confidence: Double?
    let family: SemanticConceptFamily
    let source: String
    let isUserProvided: Bool

    init(label: String, confidence: Double?, family: SemanticConceptFamily, source: String, isUserProvided: Bool = false) {
        self.id = "\(family.rawValue):\(label.lowercased())"
        self.label = label
        self.confidence = confidence
        self.family = family
        self.source = source
        self.isUserProvided = isUserProvided
    }
}

struct ForegroundInstanceSummary: Identifiable, Equatable, Sendable {
    let id: Int
    let relativeArea: Double
    let maskAvailable: Bool
}

enum ImageAnalysisMethod: String, Sendable {
    case visionClassificationAndForeground
    case visionClassificationOnly
    case userProvidedConcept
    case unavailable
}

struct ImageAnalysisResult: Equatable, Sendable {
    let concepts: [RecognizedImageConcept]
    let primarySubjectCandidates: [RecognizedImageConcept]
    let secondarySubjectCandidates: [RecognizedImageConcept]
    let sceneCategories: [String]
    let foregroundInstances: [ForegroundInstanceSummary]
    let dominantSubjectColors: [ImagePixel]
    let shapeHints: [String]
    let method: ImageAnalysisMethod
    let limitations: [String]
    let recognitionDuration: TimeInterval

    static let unavailable = ImageAnalysisResult(
        concepts: [], primarySubjectCandidates: [], secondarySubjectCandidates: [],
        sceneCategories: [], foregroundInstances: [], dominantSubjectColors: [],
        shapeHints: [], method: .unavailable,
        limitations: ["Vision returned no supported concepts."], recognitionDuration: 0
    )
}

enum SemanticConceptNormalizer {
    static func normalize(label: String) -> SemanticConceptFamily {
        let value = label.lowercased()
        let groups: [(SemanticConceptFamily, [String])] = [
            (.flower, ["flower", "rose", "daisy", "tulip", "blossom", "sunflower", "petal", "garden"]),
            (.cat, ["cat", "kitten", "tabby", "feline"]),
            (.dog, ["dog", "puppy", "canine", "retriever", "terrier"]),
            (.wingedInsect, ["butterfly", "monarch", "moth", "insect"]),
            (.fruit, ["apple", "pear", "orange", "fruit", "banana"]),
            (.bicycle, ["bicycle", "bike", "mountain bike", "road bike"]),
            (.mountain, ["mountain", "peak", "alpine", "summit"]),
            (.landscape, ["landscape", "beach", "forest", "lake", "garden", "building"])
        ]
        return groups.first { _, labels in labels.contains { value.contains($0) } }?.0 ?? .unknown
    }

    static func concept(label: String, confidence: Double?, source: String) -> RecognizedImageConcept {
        RecognizedImageConcept(label: label, confidence: confidence, family: normalize(label: label), source: source)
    }
}

nonisolated struct SemanticImageAnalyzer: Sendable {
    func analyze(_ image: ImagePixelBuffer) throws -> ImageAnalysisResult {
        let started = Date()
        let processor = ImagePuzzleImageProcessor()
        let cgImage = try processor.cgImage(from: image)
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        let classification = VNClassifyImageRequest()
        var requests: [VNRequest] = [classification]
        if #available(iOS 17.0, *) {
            requests.append(VNRecognizeAnimalsRequest())
        }
        try handler.perform(requests)

        var concepts: [RecognizedImageConcept] = []
        if let values = classification.results as? [VNClassificationObservation] {
            concepts.append(contentsOf: values.prefix(12).map {
                SemanticConceptNormalizer.concept(label: $0.identifier, confidence: Double($0.confidence), source: "VNClassifyImageRequest")
            })
        }
        if #available(iOS 17.0, *), let animalRequest = requests.compactMap({ $0 as? VNRecognizeAnimalsRequest }).first,
           let animals = animalRequest.results as? [VNRecognizedObjectObservation] {
            concepts.append(contentsOf: animals.flatMap { observation in
                observation.labels.prefix(2).map {
                    SemanticConceptNormalizer.concept(label: $0.identifier, confidence: Double($0.confidence), source: "VNRecognizeAnimalsRequest")
                }
            })
        }

        var unique: [RecognizedImageConcept] = []
        var seen = Set<String>()
        for concept in concepts where !seen.contains(concept.id) {
            seen.insert(concept.id)
            unique.append(concept)
        }
        let ranked = unique.sorted {
            ($0.confidence ?? 0) > ($1.confidence ?? 0)
        }
        let primary = ranked.filter { $0.family != .unknown }.prefix(4)
        let scenes = ranked.filter { $0.family == .landscape || $0.label.lowercased().contains("scene") }.prefix(4).map(\.label)
        let instances = try? processor.foregroundInstanceSummaries(for: image)
        return ImageAnalysisResult(
            concepts: ranked,
            primarySubjectCandidates: Array(primary),
            secondarySubjectCandidates: Array(ranked.dropFirst(primary.count).prefix(6)),
            sceneCategories: scenes,
            foregroundInstances: instances ?? [],
            dominantSubjectColors: processor.dominantColors(in: image, mask: nil),
            shapeHints: Array(Set(primary.flatMap(shapeHints(for:)))).sorted(),
            method: instances == nil ? .visionClassificationOnly : .visionClassificationAndForeground,
            limitations: [
                "Vision labels and masks are confidence-scored observations, not unrestricted image understanding.",
                "Foreground instance masks identify regions; they do not identify object categories by themselves."
            ],
            recognitionDuration: Date().timeIntervalSince(started)
        )
    }

    private func shapeHints(for concept: RecognizedImageConcept) -> [String] {
        switch concept.family {
        case .flower: ["petals", "stem", "leaves", "central bloom"]
        case .cat: ["pointed ears", "eyes", "face", "tail"]
        case .dog: ["ears", "face", "body", "tail"]
        case .wingedInsect: ["symmetrical wings", "central body", "wing markings"]
        case .fruit: ["rounded fruit", "stem", "leaf"]
        case .bicycle: ["two wheels", "frame", "handlebar", "seat"]
        case .mountain: ["peak", "snow cap", "water or vegetation"]
        case .landscape: ["foreground", "horizon", "silhouette"]
        case .unknown: []
        }
    }
}

nonisolated struct SemanticPuzzleGenerator: Sendable {
    func generate(
        concept: RecognizedImageConcept,
        source: ImagePixelBuffer,
        settings: ImagePuzzleSettings,
        variationSeed: UInt64 = 0
    ) -> ImagePuzzleGenerationResult {
        let validated = settings.validated()
        let width = validated.gridWidth
        let height = validated.gridHeight
        var level = Level(width: width, height: height)
        var random = SeededGenerator(seed: variationSeed)
        let colors = SemanticColorSelector().colors(for: concept.family, source: source)
        level.palette = LevelColorPalette.normalized([
            colors.primary, colors.secondary, colors.accent, colors.highlight, colors.shadow
        ])
        func put(_ x: Int, _ y: Int, _ color: LevelColor) {
            guard x >= 0, x < width, y >= 0, y < height else { return }
            let index = UInt8(level.palette.firstIndex(of: color) ?? 0)
            level.setCell(x: x, y: y, cell: .block(colorIndex: index))
        }
        let cx = width / 2
        switch concept.family {
        case .flower:
            let center = max(3, min(height - 3, height / 2 - 1 + Int(variationSeed % 3) - 1))
            let radius = max(2, min(width, height) / 3)
            for y in 0..<height {
                for x in 0..<width {
                    let dx = x - cx, dy = y - center
                    let bloom = Double(dx * dx + dy * dy) <= Double(radius * radius)
                    let opening = abs(dx) <= max(1, radius / 3) && abs(dy) <= max(1, radius / 3)
                    if bloom && !opening { put(x, y, (dy + dx + Int(variationSeed)) % 3 == 0 ? colors.highlight : colors.primary) }
                }
            }
            put(cx, center, colors.accent)
            for y in center + 1..<height {
                put(cx, y, colors.secondary)
                if y.isMultiple(of: 2) {
                    put(max(0, cx - 1), y, colors.shadow)
                    put(min(width - 1, cx + 1), y + 1, colors.secondary)
                }
            }
        case .cat, .dog:
            let top = max(1, height / 5)
            for y in top...min(height - 1, top + height / 2) {
                let half = max(1, min(width / 3, (y - top) / 2 + 2))
                for x in (cx - half)...(cx + half) { put(x, y, colors.primary) }
            }
            put(cx - 2, top, colors.primary); put(cx + 2, top, colors.primary)
            put(cx - 1, top + 2, colors.accent); put(cx + 1, top + 2, colors.accent)
            for y in stride(from: height - 3, through: max(0, height / 2), by: -1) {
                put(min(width - 1, cx + 3 + (y % 2)), y, colors.secondary)
            }
        case .wingedInsect:
            let center = height / 3
            for y in max(1, center - 2)...min(height - 1, center + 2) { put(cx, y, colors.accent) }
            for y in 0..<height {
                let spread = max(1, (height - abs(y - center)) / 2)
                for dx in 1...spread { put(cx - dx, y, colors.primary); put(cx + dx, y, colors.primary) }
            }
            put(cx - 2, center, colors.secondary); put(cx + 2, center, colors.secondary)
        case .fruit:
            let center = max(2, height / 2)
            let radius = max(2, min(width, height) / 3)
            for y in 1..<height {
                for x in 0..<width where (x - cx) * (x - cx) + (y - center) * (y - center) <= radius * radius {
                    put(x, y, colors.primary)
                }
            }
            put(cx, max(0, center - radius), colors.secondary)
            put(min(width - 1, cx + 1), max(0, center - radius - 1), colors.secondary)
        case .bicycle:
            let wheelY = max(2, height * 2 / 3)
            let radius = max(1, min(width, height) / 5)
            for x in 0..<width { for y in 0..<height {
                let left = (x - width / 4) * (x - width / 4) + (y - wheelY) * (y - wheelY)
                let right = (x - 3 * width / 4) * (x - 3 * width / 4) + (y - wheelY) * (y - wheelY)
                if abs(left - radius * radius) <= radius || abs(right - radius * radius) <= radius { put(x, y, colors.primary) }
            }}
            put(cx, wheelY - radius, colors.secondary); put(cx - 1, wheelY - radius - 1, colors.secondary)
            put(cx, wheelY, colors.accent)
        case .mountain, .landscape:
            for y in 0..<height {
                let peak = height / 3 + Int(random.next() * 2)
                let distance = abs(y - peak)
                let span = max(0, width / 2 - distance * 2)
                for x in (cx - span)...(cx + span) where y >= peak { put(x, y, y == peak ? colors.accent : colors.primary) }
            }
            for x in 0..<width where x % 3 == Int(random.next() * 3) { put(x, height - 1, colors.secondary) }
        case .unknown:
            return ImagePuzzleGenerator().generate(from: source, settings: validated)
        }
        let goalColumn = max(0, min(width - 1, cx))
        if level.cell(x: goalColumn, y: 0)?.isOccupied != true { put(goalColumn, 0, colors.accent) }
        if !(0..<width).contains(where: { level.cell(x: $0, y: height - 1)?.isOccupied == true }) { put(cx, height - 1, colors.secondary) }
        let draft = LevelEditorDraft(level: level, goalColumn: goalColumn)
        let used = Array(Set(level.cells.filter(\.isOccupied).map(\.colorIndex))).sorted()
        return ImagePuzzleGenerationResult(
            draft: draft,
            validation: GeneratedPuzzleStructuralValidator().validate(draft),
            occupiedCellCount: level.cells.filter(\.isOccupied).count,
            paletteIndices: used,
            backgroundMethod: "Semantic foreground-guided procedural generation",
            mode: .smart,
            semanticConcept: concept.family,
            semanticFeatureSummary: ShapeFeatureCatalog.features(for: concept.family),
            variationSeed: variationSeed
        )
    }
}

struct SemanticColorSet: Sendable {
    let primary: LevelColor
    let secondary: LevelColor
    let accent: LevelColor
    let highlight: LevelColor
    let shadow: LevelColor
}

struct SemanticColorSelector: Sendable {
    func colors(for family: SemanticConceptFamily, source: ImagePixelBuffer) -> SemanticColorSet {
        let observed = source.pixels.filter { $0.alpha > 0 }
        func observedColor(_ fallback: LevelColor, predicate: (ImagePixel) -> Bool) -> LevelColor {
            guard let pixel = observed.first(where: predicate) else { return fallback }
            return LevelColor(red: pixel.red, green: pixel.green, blue: pixel.blue)
        }
        let subject = observed.isEmpty ? LevelColor.legacy[0] : LevelColor(red: observed[observed.count / 2].red, green: observed[observed.count / 2].green, blue: observed[observed.count / 2].blue)
        let green = observedColor(LevelColor(red: 45, green: 150, blue: 70)) { Int($0.green) > Int($0.red) + 15 && $0.green > $0.blue }
        let warm = observedColor(LevelColor(red: 245, green: 180, blue: 35)) { Int($0.red) > Int($0.blue) + 35 && Int($0.green) > Int($0.blue) + 20 }
        let vivid = observedColor(subject) { max($0.red, $0.green, $0.blue) - min($0.red, $0.green, $0.blue) > 70 }
        switch family {
        case .flower:
            return SemanticColorSet(primary: vivid, secondary: green, accent: warm, highlight: LevelColor(red: 255, green: 220, blue: 60), shadow: LevelColor(red: 135, green: 45, blue: 110))
        case .fruit:
            return SemanticColorSet(primary: vivid, secondary: green, accent: warm, highlight: LevelColor(red: 255, green: 235, blue: 180), shadow: LevelColor(red: 120, green: 35, blue: 35))
        case .cat, .dog, .mountain, .landscape:
            return SemanticColorSet(primary: LevelColor(red: subject.red, green: subject.green, blue: subject.blue), secondary: green, accent: warm, highlight: LevelColor(red: 235, green: 235, blue: 235), shadow: LevelColor(red: 70, green: 70, blue: 70))
        case .wingedInsect:
            return SemanticColorSet(primary: vivid, secondary: LevelColor(red: 25, green: 25, blue: 25), accent: warm, highlight: LevelColor(red: 250, green: 250, blue: 240), shadow: green)
        case .bicycle:
            return SemanticColorSet(primary: LevelColor(red: 45, green: 45, blue: 50), secondary: LevelColor(red: 45, green: 120, blue: 190), accent: LevelColor(red: 220, green: 65, blue: 55), highlight: LevelColor(red: 235, green: 235, blue: 235), shadow: LevelColor(red: 100, green: 70, blue: 45))
        case .unknown:
            return SemanticColorSet(primary: LevelColor(red: subject.red, green: subject.green, blue: subject.blue), secondary: green, accent: warm, highlight: LevelColor(red: 240, green: 240, blue: 240), shadow: LevelColor(red: 70, green: 70, blue: 70))
        }
    }
}

enum ShapeFeatureCatalog {
    static func features(for family: SemanticConceptFamily) -> [String] {
        switch family {
        case .flower: ["petals", "central bloom", "stem", "leaves"]
        case .cat: ["pointed ears", "eyes", "face", "tail"]
        case .dog: ["ears", "face", "body", "tail"]
        case .wingedInsect: ["symmetrical wings", "central body", "wing markings"]
        case .fruit: ["rounded fruit", "stem", "leaf"]
        case .bicycle: ["two wheels", "frame", "handlebar", "seat"]
        case .mountain, .landscape: ["peak", "foreground", "horizon"]
        case .unknown: []
        }
    }
}

private struct SeededGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> Double {
        state = 2862933555777941757 &* state &+ 3037000493
        return Double(state % 10_000) / 10_000
    }
}
