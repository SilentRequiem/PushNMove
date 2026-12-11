import Foundation

enum TextArtworkGenerationMethod: String, CaseIterable, Identifiable, Sendable {
    case automatic
    case imagePlayground
    case proceduralDrawing
    case presets

    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .imagePlayground: "Image Playground"
        case .proceduralDrawing: "Procedural Drawing"
        case .presets: "Presets"
        }
    }
}

struct DeterministicArtworkRoute: Sendable {
    let route: PuzzleGenerationRoute
    let plan: DrawingPlan?
    let glyphText: String?
    let colorName: String?
}

struct DeterministicArtworkRouter: Sendable {
    private let numberWords: [String: String] = [
        "zero": "0", "one": "1", "two": "2", "three": "3", "four": "4",
        "five": "5", "six": "6", "seven": "7", "eight": "8", "nine": "9"
    ]
    private let colorWords = Set(["black", "white", "gray", "grey", "red", "orange", "yellow", "green", "blue", "purple", "pink", "brown"])
    private let shapeWords = Set(["square", "rectangle", "circle", "ellipse", "triangle", "polygon"])

    func route(_ request: String, method: TextArtworkGenerationMethod = .automatic) -> DeterministicArtworkRoute {
        let normalized = request.lowercased()
        if normalized.contains("picture number") {
            return DeterministicArtworkRoute(route: .explicitPreset, plan: nil, glyphText: nil, colorName: nil)
        }
        if method == .presets {
            return DeterministicArtworkRoute(route: .explicitPreset, plan: nil, glyphText: nil, colorName: nil)
        }
        if method == .imagePlayground {
            return DeterministicArtworkRoute(route: .imagePlayground, plan: nil, glyphText: nil, colorName: nil)
        }
        if let glyph = glyphRequest(in: normalized, original: request), let plan = GlyphArtworkTool().plan(for: glyph.text, color: glyph.color) {
            return DeterministicArtworkRoute(route: .deterministicGlyph, plan: plan, glyphText: glyph.text, colorName: glyph.color)
        }
        if let plan = geometricPlan(in: normalized) {
            return DeterministicArtworkRoute(route: .deterministicGeometry, plan: plan, glyphText: nil, colorName: nil)
        }
        if method == .proceduralDrawing {
            return DeterministicArtworkRoute(route: .originalDrawing, plan: nil, glyphText: nil, colorName: nil)
        }
        return DeterministicArtworkRoute(route: .imagePlayground, plan: nil, glyphText: nil, colorName: nil)
    }

    private func glyphRequest(in request: String, original: String) -> (text: String, color: String)? {
        let words = request.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        let color = words.first(where: { colorWords.contains($0) }) ?? "white"
        if let numeric = words.first(where: { $0.allSatisfy(\.isNumber) }) {
            return (numeric, color)
        }
        let hasExplicitGlyphWord = words.contains("number") || words.contains("digit")
        if let word = words.first(where: { numberWords[$0] != nil }), hasExplicitGlyphWord || words.count == 1 {
            return (numberWords[word]!, color)
        }
        if let letterIndex = words.firstIndex(of: "letter"), words.indices.contains(letterIndex + 1) {
            let value = words[letterIndex + 1].filter { $0.isLetter }
            if !value.isEmpty { return (value, color) }
        }
        let ignored = colorWords.union(["a", "an", "the", "blue", "red", "green", "purple", "yellow", "orange", "number", "digit", "letter", "of", "with"])
        let candidate = words.filter { !ignored.contains($0) && $0.allSatisfy(\.isLetter) }.joined()
        if !candidate.isEmpty && candidate.count <= 8 && candidate.allSatisfy(\.isLetter) && original.contains(where: { $0.isUppercase }) {
            return (candidate, color)
        }
        return nil
    }

    private func geometricPlan(in request: String) -> DrawingPlan? {
        let words = request.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        var objects: [(shape: String, color: LevelColor)] = []
        var currentColor = LevelColor(red: 245, green: 245, blue: 245)
        for word in words {
            if let color = TextColorParser.parse(word), colorWords.contains(word) {
                currentColor = color
            } else if shapeWords.contains(word) {
                objects.append((word, currentColor))
            }
        }
        guard !objects.isEmpty, objects.count <= 8 else { return nil }
        let relation = words.contains("inside") || words.contains("within") ? "inside"
            : words.contains("above") || words.contains("over") ? "above"
            : words.contains("beside") || words.contains("along") || words.contains("row") ? "row"
            : "default"
        let operations = objects.enumerated().map { index, object in
            operation(for: object.shape, color: object.color, index: index, count: objects.count, relation: relation)
        }
        return DrawingPlan(width: 16, height: 16, operations: operations, summary: "Deterministic geometric composition with \(relation) relationship.")
    }

    private func operation(for shape: String, color: LevelColor, index: Int, count: Int, relation: String) -> DrawingOperation {
        let bounds: (Double, Double, Double, Double)
        switch relation {
        case "inside":
            bounds = index == 0 ? (0.36, 0.36, 0.64, 0.64) : (0.14, 0.14, 0.86, 0.86)
        case "above":
            bounds = index == 0 ? (0.25, 0.10, 0.75, 0.40) : (0.25, 0.58, 0.75, 0.90)
        case "row":
            let width = 0.72 / Double(max(1, count))
            let left = 0.14 + Double(index) * width
            bounds = (left, 0.28, left + width * 0.78, 0.72)
        default:
            let width = 0.72 / Double(max(1, count))
            let left = 0.14 + Double(index) * width
            bounds = (left, 0.24, left + width * 0.78, 0.76)
        }
        let (x0, y0, x1, y1) = bounds
        let points: [DrawingPoint]
        let kind: DrawingOperationKind
        switch shape {
        case "circle", "ellipse":
            kind = .ellipse
            points = [DrawingPoint(x: x0, y: y0), DrawingPoint(x: x1, y: y1)]
        case "triangle":
            kind = .polygon
            points = [
                DrawingPoint(x: (x0 + x1) / 2, y: y0),
                DrawingPoint(x: x1, y: y1),
                DrawingPoint(x: x0, y: y1)
            ]
        case "polygon":
            kind = .polygon
            points = [
                DrawingPoint(x: (x0 + x1) / 2, y: y0),
                DrawingPoint(x: x1, y: (y0 + y1) / 2),
                DrawingPoint(x: (x0 + x1) / 2, y: y1),
                DrawingPoint(x: x0, y: (y0 + y1) / 2)
            ]
        default:
            kind = .rectangle
            points = [DrawingPoint(x: x0, y: y0), DrawingPoint(x: x1, y: y1)]
        }
        return DrawingOperation(kind: kind, points: points, colorHex: color.hex, filled: true, layer: index)
    }
}

/// Typed descriptions intentionally have one automatic route. Deterministic
/// artwork utilities remain available to explicit callers and other features.
enum TypedArtworkRequestRouter {
    static func route(_ description: String) -> PuzzleGenerationRoute? {
        description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : .imagePlayground
    }
}
