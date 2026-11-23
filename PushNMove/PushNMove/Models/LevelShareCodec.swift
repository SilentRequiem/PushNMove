import Foundation

enum LevelShareError: Error, Equatable {
    case invalidLevel
    case invalidCode
    case unsupportedVersion
    case corruptedCode
}

/// Offline QR format. PNM1 remains readable; PNM2 adds creator details.
enum LevelShareCodec {
    static let prefix = "PNM1:"
    static let extendedPrefix = "PNM2:"
    private static let maxTextLength = 800

    static func acceptsPrefix(_ code: String) -> Bool {
        code.hasPrefix(prefix) || code.hasPrefix(extendedPrefix)
    }

    static func encode(_ saved: SavedCustomLevel) throws -> String {
        guard saved.isValid else { throw LevelShareError.invalidLevel }

        let nameBytes = Array(saved.name.utf8)
        let authorBytes = Array(saved.author.utf8)

        guard !nameBytes.isEmpty, nameBytes.count <= 90,
              !authorBytes.isEmpty, authorBytes.count <= 90 else {
            throw LevelShareError.invalidLevel
        }

        let extended = saved.author != "Anonymous"
            || saved.difficulty != 3
            || !saved.allowsRemix

        var bytes: [UInt8] = [
            extended ? 2 : 1,
            UInt8(saved.level.width),
            UInt8(saved.level.height),
            UInt8(saved.goalColumn),
            UInt8(nameBytes.count)
        ]

        if extended {
            bytes.append(UInt8(authorBytes.count))
            bytes.append(UInt8(saved.difficulty))
            bytes.append(saved.allowsRemix ? 1 : 0)
        }

        bytes.append(contentsOf: nameBytes)
        if extended {
            bytes.append(contentsOf: authorBytes)
        }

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

        let checksum = checksum32(bytes)
        bytes.append(UInt8((checksum >> 24) & 255))
        bytes.append(UInt8((checksum >> 16) & 255))
        bytes.append(UInt8((checksum >> 8) & 255))
        bytes.append(UInt8(checksum & 255))

        let encoded = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        return (extended ? extendedPrefix : prefix) + encoded
    }

    static func decode(_ text: String) throws -> SavedCustomLevel {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.utf8.count <= maxTextLength,
              acceptsPrefix(trimmed) else {
            throw LevelShareError.invalidCode
        }

        let extended = trimmed.hasPrefix(extendedPrefix)
        let expectedVersion: UInt8 = extended ? 2 : 1
        let textPrefix = extended ? extendedPrefix : prefix

        var base64 = String(trimmed.dropFirst(textPrefix.count))
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")

        while base64.count % 4 != 0 {
            base64.append("=")
        }

        guard let decoded = Data(base64Encoded: base64) else {
            throw LevelShareError.invalidCode
        }

        let bytes = Array(decoded)
        guard bytes.count >= (extended ? 13 : 10) else {
            throw LevelShareError.invalidCode
        }

        guard bytes[0] == expectedVersion else {
            throw LevelShareError.unsupportedVersion
        }

        let width = Int(bytes[1])
        let height = Int(bytes[2])
        let goal = Int(bytes[3])
        let nameLength = Int(bytes[4])
        let authorLength = extended ? Int(bytes[5]) : 0
        let difficulty = extended ? Int(bytes[6]) : 3
        let allowsRemix = extended ? bytes[7] == 1 : true
        let flagsValid = !extended || bytes[7] <= 1

        guard (LevelEditorDraft.minWidth...LevelEditorDraft.maxWidth).contains(width),
              (LevelEditorDraft.minHeight...LevelEditorDraft.maxHeight).contains(height),
              (0..<width).contains(goal),
              (1...90).contains(nameLength),
              (!extended || (1...90).contains(authorLength)),
              (1...5).contains(difficulty),
              flagsValid else {
            throw LevelShareError.invalidCode
        }

        let packedCount = (width * height + 1) / 2
        let headerCount = extended ? 8 : 5
        let expectedCount = headerCount + nameLength + authorLength + packedCount + 4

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

        let nameStart = headerCount
        let authorStart = nameStart + nameLength

        guard let name = String(
            data: Data(bytes[nameStart..<authorStart]),
            encoding: .utf8
        ),
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        name.count <= 60 else {
            throw LevelShareError.invalidCode
        }

        var author = "Anonymous"

        if extended {
            guard let decodedAuthor = String(
                data: Data(bytes[authorStart..<(authorStart + authorLength)]),
                encoding: .utf8
            ),
            !decodedAuthor.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            decodedAuthor.count <= 40 else {
                throw LevelShareError.invalidCode
            }
            author = decodedAuthor
        }

        var level = Level(width: width, height: height)
        let gridStart = authorStart + authorLength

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

        let saved = SavedCustomLevel(
            id: UUID(),
            name: name,
            level: level,
            goalColumn: goal,
            savedAt: Date(),
            author: author,
            difficulty: difficulty,
            allowsRemix: allowsRemix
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
