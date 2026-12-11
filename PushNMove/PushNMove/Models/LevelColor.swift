import Foundation

struct LevelColor: Codable, Equatable, Hashable, Sendable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    init(hex: String) {
        self = Self.parse(hex: hex) ?? LevelColor(red: 0, green: 0, blue: 0)
    }

    nonisolated static func parse(hex: String) -> LevelColor? {
        let normalized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard normalized.count == 6,
              let value = UInt32(normalized, radix: 16) else { return nil }
        return LevelColor(
            red: UInt8((value >> 16) & 0xFF),
            green: UInt8((value >> 8) & 0xFF),
            blue: UInt8(value & 0xFF)
        )
    }

    var hex: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    var rgb: (red: Double, green: Double, blue: Double) {
        (Double(red) / 255, Double(green) / 255, Double(blue) / 255)
    }

    static let legacy: [LevelColor] = [
        LevelColor(red: 139, green: 145, blue: 153),
        LevelColor(red: 220, green: 62, blue: 65),
        LevelColor(red: 54, green: 118, blue: 210),
        LevelColor(red: 55, green: 164, blue: 92),
        LevelColor(red: 239, green: 193, blue: 55)
    ]
}

enum LevelColorPalette {
    static let maximumEntries = 255

    static func normalized(_ colors: [LevelColor]) -> [LevelColor] {
        var result: [LevelColor] = []
        for color in colors where !result.contains(color) {
            guard result.count < maximumEntries else { break }
            result.append(color)
        }
        return result.isEmpty ? LevelColor.legacy : result
    }

    static func index(of color: LevelColor, in colors: inout [LevelColor]) -> UInt8 {
        if let index = colors.firstIndex(of: color) {
            return UInt8(index)
        }
        guard colors.count < maximumEntries else {
            return UInt8(colors.count - 1)
        }
        colors.append(color)
        return UInt8(colors.count - 1)
    }

    static func color(at index: UInt8, in colors: [LevelColor]) -> LevelColor {
        colors.indices.contains(Int(index))
            ? colors[Int(index)]
            : LevelColor.legacy[Int(index) % LevelColor.legacy.count]
    }
}
