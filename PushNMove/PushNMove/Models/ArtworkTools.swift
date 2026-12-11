import Foundation

/// Deterministic artwork capabilities exposed to model-directed generation.
/// These tools operate on bounded normalized coordinates and never execute model code.
struct ArtworkToolRegistry: Sendable {
    func resolveColor(_ value: String) -> LevelColor? {
        TextColorParser.parse(value)
    }

    func rectangle(from start: DrawingPoint, to end: DrawingPoint, color: String, filled: Bool = true, layer: Int = 0) -> DrawingOperation? {
        guard let color = resolveColor(color) else { return nil }
        return DrawingOperation(kind: .rectangle, points: [start, end], colorHex: color.hex, filled: filled, layer: layer)
    }

    func ellipse(from start: DrawingPoint, to end: DrawingPoint, color: String, filled: Bool = true, layer: Int = 0) -> DrawingOperation? {
        guard let color = resolveColor(color) else { return nil }
        return DrawingOperation(kind: .ellipse, points: [start, end], colorHex: color.hex, filled: filled, layer: layer)
    }

    func polygon(_ points: [DrawingPoint], color: String, filled: Bool = true, layer: Int = 0) -> DrawingOperation? {
        guard let color = resolveColor(color) else { return nil }
        return DrawingOperation(kind: .polygon, points: points, colorHex: color.hex, filled: filled, layer: layer)
    }

    func line(_ points: [DrawingPoint], color: String, layer: Int = 0) -> DrawingOperation? {
        guard let color = resolveColor(color) else { return nil }
        return DrawingOperation(kind: .line, points: points, colorHex: color.hex, filled: false, layer: layer)
    }

    func compose(_ operations: [DrawingOperation], width: Int = 16, height: Int = 16, summary: String? = nil) throws -> DrawingPlan {
        let plan = DrawingPlan(width: width, height: height, operations: operations, summary: summary)
        try plan.validate()
        return plan
    }
}

/// General-purpose low-resolution glyph rendering, not a catalog of subject sprites.
struct GlyphArtworkTool: Sendable {
    private let glyphs: [Character: [String]] = [
        "0": ["11111", "10001", "10011", "10101", "11001", "10001", "11111"],
        "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
        "2": ["11110", "00001", "00001", "01110", "10000", "10000", "11111"],
        "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
        "4": ["10010", "10010", "10010", "11111", "00010", "00010", "00010"],
        "5": ["11111", "10000", "10000", "11110", "00001", "00001", "11110"],
        "6": ["01110", "10000", "10000", "11110", "10001", "10001", "01110"],
        "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
        "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
        "9": ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
        "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
        "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
        "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
        "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
        "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
        "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
        "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
        "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
        "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
        "G": ["01111", "10000", "10000", "10111", "10001", "10001", "01110"],
        "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
        "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
        "N": ["10001", "11001", "11001", "10101", "10011", "10011", "10001"],
        "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
        "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
        "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
        "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
        "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
        "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
        "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
        "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
        "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
        "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"]
    ]

    func plan(for text: String, color: String, width: Int = 16, height: Int = 16) -> DrawingPlan? {
        let characters = Array(text.uppercased()).filter { glyphs[$0] != nil }
        guard !characters.isEmpty, let resolved = TextColorParser.parse(color) else { return nil }
        let columns = characters.count * 6 - 1
        let left = max(0.05, (1.0 - min(0.9, Double(columns) / 20.0)) / 2.0)
        let right = min(0.95, left + min(0.9, Double(columns) / 20.0))
        let top = 0.18
        let bottom = 0.82
        let cellWidth = (right - left) / Double(columns)
        let cellHeight = (bottom - top) / 7.0
        var operations: [DrawingOperation] = []
        for (characterIndex, character) in characters.enumerated() {
            guard let rows = glyphs[character] else { continue }
            let offset = characterIndex * 6
            for (y, row) in rows.enumerated() {
                for (x, value) in row.enumerated() where value == "1" {
                    operations.append(DrawingOperation(
                        kind: .rectangle,
                        points: [
                            DrawingPoint(x: left + Double(offset + x) * cellWidth, y: top + Double(y) * cellHeight),
                            DrawingPoint(x: left + Double(offset + x + 1) * cellWidth, y: top + Double(y + 1) * cellHeight)
                        ],
                        colorHex: resolved.hex,
                        filled: true,
                        layer: 1
                    ))
                }
            }
        }
        return DrawingPlan(width: width, height: height, operations: operations, summary: "General glyph rendering for \(String(characters)).")
    }
}

struct ArtworkSemanticRequirements: Equatable, Sendable {
    var subjectCategory: String?
    var requiredColors: [String] = []
    var requiredShapeKinds: [DrawingOperationKind] = []
    var minimumObjectCount: Int = 1
    var relationships: [String] = []
}

enum ArtworkRequirementsFactory {
    static func make(from intent: PuzzleIntent) -> ArtworkSemanticRequirements {
        let subject = intent.subjects.first?.name.lowercased() ?? ""
        let allText = ([subject] + intent.subjects.flatMap { $0.attributes + $0.features + $0.relationships } + intent.colors.map { $0.color } + intent.explicitRequirements).joined(separator: " ").lowercased()
        var shapes: [DrawingOperationKind] = []
        if allText.contains("square") || allText.contains("rectangle") { shapes.append(.rectangle) }
        if allText.contains("circle") || allText.contains("ellipse") { shapes.append(.ellipse) }
        if allText.contains("triangle") || allText.contains("polygon") { shapes.append(.polygon) }
        let colors = allText.split { !$0.isLetter }.compactMap { TextColorParser.parse(String($0)) }.map { $0.hex }
        let category: String?
        if subject.contains("number") || subject.contains("digit") || subject == "seven" || subject.rangeOfCharacter(from: .decimalDigits) != nil { category = "number" }
        else if subject.contains("letter") || subject.contains("character") { category = "letter" }
        else { category = nil }
        return ArtworkSemanticRequirements(
            subjectCategory: category,
            requiredColors: Array(Set(colors)),
            requiredShapeKinds: shapes,
            minimumObjectCount: max(1, intent.subjects.count),
            relationships: intent.subjects.flatMap { $0.relationships }
        )
    }
}

struct ArtworkValidationResult: Equatable, Sendable {
    var passed: Bool
    var failures: [String]
    var validatedRequirements: [String]
    var notes: [String]

    static func pass(_ requirements: [String], notes: [String] = []) -> Self {
        Self(passed: true, failures: [], validatedRequirements: requirements, notes: notes)
    }
}

struct SemanticArtworkValidator: Sendable {
    func validate(plan: DrawingPlan, artwork: ArtworkGrid, requirements: ArtworkSemanticRequirements) -> ArtworkValidationResult {
        var failures: [String] = []
        var validated: [String] = []
        if artwork.occupiedCount == 0 { failures.append("Rasterized artwork is empty.") }
        if plan.operations.count < requirements.minimumObjectCount {
            failures.append("Expected at least \(requirements.minimumObjectCount) drawing objects; received \(plan.operations.count).")
        } else {
            validated.append("object count")
        }
        for kind in requirements.requiredShapeKinds {
            guard plan.operations.contains(where: { $0.kind == kind }) else {
                failures.append("Missing required \(kind.rawValue) shape.")
                continue
            }
            validated.append("\(kind.rawValue) shape")
        }
        for requested in requirements.requiredColors {
            guard let requestedColor = TextColorParser.parse(requested),
                  artwork.cells.contains(where: { $0 == requestedColor }) else {
                failures.append("Required color \(requested) is absent from rasterized artwork.")
                continue
            }
            validated.append("color \(requested)")
        }
        if let category = requirements.subjectCategory, ["number", "letter", "glyph"].contains(category.lowercased()) {
            if plan.operations.contains(where: { $0.kind == .rectangle || $0.kind == .filledRegion }) && artwork.occupiedCount > 0 {
                validated.append("\(category) geometry is present")
            } else {
                failures.append("No rasterized glyph geometry was produced.")
            }
        } else if requirements.subjectCategory != nil {
            return ArtworkValidationResult(
                passed: failures.isEmpty,
                failures: failures,
                validatedRequirements: validated,
                notes: ["Geometric checks do not prove recognition of a general visual subject."]
            )
        }
        return ArtworkValidationResult(passed: failures.isEmpty, failures: failures, validatedRequirements: validated, notes: [])
    }
}

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
struct ArtworkGeometryTool: Tool {
    let name = "artworkGeometry"
    let description = "Create one validated geometric primitive for a bounded artwork plan."

    @Generable
    struct Arguments {
        @Guide(description: "rectangle, ellipse, line, polygon, or filledRegion")
        var kind: String
        var points: [FoundationDrawingPointResponseV2]
        var colorHex: String
        var filled: Bool
        var layer: Int
    }

    func call(arguments: Arguments) async throws -> String {
        guard DrawingOperationKind(rawValue: arguments.kind.lowercased()) != nil else {
            throw PuzzleIntelligenceServiceError.invalidResponse("Unknown artwork operation \(arguments.kind).")
        }
        let points = arguments.points.map { DrawingPoint(x: $0.x, y: $0.y) }
        let operation = DrawingOperation(kind: DrawingOperationKind(rawValue: arguments.kind.lowercased())!, points: points, colorHex: arguments.colorHex, filled: arguments.filled, layer: arguments.layer)
        try operation.validate()
        return "Validated \(operation.kind.rawValue) operation with \(operation.points.count) points."
    }
}
#endif
