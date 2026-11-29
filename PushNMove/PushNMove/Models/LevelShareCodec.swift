import Foundation

enum LevelShareError: Error, Equatable {
    case invalidLevel
    case invalidCode
    case unsupportedVersion
    case corruptedCode
}

/// Original offline QR format for Push N' Move. No server or account needed.
enum LevelShareCodec {
    static let prefix = "PNM1:"
    private static let legacyVersion: UInt8 = 1
    private static let manholeVersion: UInt8 = 2
    private static let maxTextLength = 800

    static func encode(_ saved: SavedCustomLevel) throws -> String {
        guard saved.isValid else { throw LevelShareError.invalidLevel }

        let nameBytes = Array(saved.name.utf8)
        guard !nameBytes.isEmpty, nameBytes.count <= 90 else {
            throw LevelShareError.invalidLevel
        }

        let version = saved.level.manholes.isEmpty
            ? legacyVersion : manholeVersion
        var bytes: [UInt8] = [
            version,
            UInt8(saved.level.width),
            UInt8(saved.level.height),
            UInt8(saved.goalColumn),
            UInt8(nameBytes.count)
        ]
        bytes.append(contentsOf: nameBytes)

        var nibbleValues: [UInt8] = []
        for cell in saved.level.cells {
            if !cell.isOccupied {
                nibbleValues.append(15)
            } else {
                guard cell.colorIndex <= 4,
                      cell.pullDepth == 0 else {
                    throw LevelShareError.invalidLevel
                }
                nibbleValues.append(cell.colorIndex)
            }
        }

        for index in stride(from: 0, to: nibbleValues.count, by: 2) {
            let high = nibbleValues[index]
            let low = index + 1 < nibbleValues.count
                ? nibbleValues[index + 1] : UInt8(15)
            bytes.append((high << 4) | low)
        }

        if version == manholeVersion {
            guard saved.level.manholes.count <= 255 else {
                throw LevelShareError.invalidLevel
            }
            bytes.append(UInt8(saved.level.manholes.count))
            for manhole in saved.level.manholes {
                guard (0..<saved.level.width).contains(manhole.column),
                      (0..<saved.level.height).contains(manhole.row),
                      manhole.colorIndex <= 4 else {
                    throw LevelShareError.invalidLevel
                }
                bytes.append(UInt8(manhole.column))
                bytes.append(UInt8(manhole.row))
                bytes.append(manhole.colorIndex)
            }
        }

        let checksum = checksum32(bytes)
        bytes.append(UInt8((checksum >> 24) & 255))
        bytes.append(UInt8((checksum >> 16) & 255))
        bytes.append(UInt8((checksum >> 8) & 255))
        bytes.append(UInt8(checksum & 255))

        let encoded = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        return prefix + encoded
    }

    static func decode(_ text: String) throws -> SavedCustomLevel {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix(prefix),
              trimmed.utf8.count <= maxTextLength else {
            throw LevelShareError.invalidCode
        }

        var base64 = String(trimmed.dropFirst(prefix.count))
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        while base64.count % 4 != 0 {
            base64.append("=")
        }

        guard let decoded = Data(base64Encoded: base64) else {
            throw LevelShareError.invalidCode
        }

        let bytes = Array(decoded)
        guard bytes.count >= 10 else {
            throw LevelShareError.invalidCode
        }

        let version = bytes[0]
        guard version == legacyVersion || version == manholeVersion else {
            throw LevelShareError.unsupportedVersion
        }

        let width = Int(bytes[1])
        let height = Int(bytes[2])
        let goal = Int(bytes[3])
        let nameLength = Int(bytes[4])

        guard (LevelEditorDraft.minWidth...LevelEditorDraft.maxWidth).contains(width),
              (LevelEditorDraft.minHeight...LevelEditorDraft.maxHeight).contains(height),
              (0..<width).contains(goal),
              (1...90).contains(nameLength) else {
            throw LevelShareError.invalidCode
        }

        let packedCount = (width * height + 1) / 2
        let gridEnd = 5 + nameLength + packedCount
        let gadgetBytes: Int
        if version == manholeVersion {
            guard bytes.count > gridEnd + 4 else {
                throw LevelShareError.invalidCode
            }
            gadgetBytes = 1 + Int(bytes[gridEnd]) * 3
        } else {
            gadgetBytes = 0
        }
        let expectedCount = gridEnd + gadgetBytes + 4
        guard bytes.count == expectedCount else {
            throw LevelShareError.invalidCode
        }

        let body = Array(bytes.dropLast(4))
        let expectedChecksum = checksum32(body)
        let codeChecksum = bytes.suffix(4).reduce(UInt32(0)) {
            ($0 << 8) | UInt32($1)
        }

        guard expectedChecksum == codeChecksum else {
            throw LevelShareError.corruptedCode
        }

        guard let name = String(
            data: Data(bytes[5..<(5 + nameLength)]),
            encoding: .utf8
        ),
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        name.count <= 60 else {
            throw LevelShareError.invalidCode
        }

        var level = Level(width: width, height: height)
        let gridStart = 5 + nameLength

        for index in 0..<(width * height) {
            let packed = bytes[gridStart + index / 2]
            let value = index.isMultiple(of: 2)
                ? packed >> 4
                : packed & 0x0F

            let cell: LevelCell
            if value == 15 {
                cell = .empty
            } else if value <= 4 {
                cell = .block(colorIndex: value)
            } else {
                throw LevelShareError.invalidCode
            }

            level.cells[index] = cell
        }

        if version == manholeVersion {
            let count = Int(bytes[gridEnd])
            for index in 0..<count {
                let offset = gridEnd + 1 + index * 3
                let manhole = Manhole(
                    column: Int(bytes[offset]),
                    row: Int(bytes[offset + 1]),
                    colorIndex: bytes[offset + 2]
                )
                guard (0..<width).contains(manhole.column),
                      (0..<height).contains(manhole.row),
                      manhole.colorIndex <= 4,
                      level.cell(
                        x: manhole.column, y: manhole.row
                      )?.isOccupied == true else {
                    throw LevelShareError.invalidCode
                }
                level.manholes.append(manhole)
            }
        }

        let saved = SavedCustomLevel(
            id: UUID(),
            name: name,
            level: level,
            goalColumn: goal,
            savedAt: Date()
        )

        guard saved.isValid else {
            throw LevelShareError.invalidCode
        }
        return saved
    }

    private static func checksum32(_ data: [UInt8]) -> UInt32 {
        var hash: UInt32 = 2_166_136_261

        for byte in data {
            hash = (hash ^ UInt32(byte)) &* 16_777_619
        }
        return hash
    }
}
