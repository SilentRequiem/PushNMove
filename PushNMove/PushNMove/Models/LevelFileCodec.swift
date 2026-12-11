import Foundation
import UniformTypeIdentifiers

/// Push N Move's versioned native level file. The payload is JSON, not a 3DS file.
extension UTType {
    static let pushNMoveLevel = UTType(
        exportedAs: "com.silentrequiem.pushnmove.level",
        conformingTo: .json
    )
}

enum LevelFileError: Error, Equatable {
    case invalidLevel
    case invalidFile
    case unsupportedVersion
    case fileTooLarge

    var message: String {
        switch self {
        case .invalidLevel:
            return "This level cannot be shared as a .pnm file."
        case .invalidFile:
            return "This is not a valid Push N Move level file."
        case .unsupportedVersion:
            return "This level file needs a newer version of Push N Move."
        case .fileTooLarge:
            return "This level file is too large."
        }
    }
}

enum LevelFileCodec {
    static let fileExtension = "pnm"
    static let maxFileBytes = 128 * 1024

    private static let signature = "PushNMoveLevel"
    private static let currentVersion = 6

    private struct Envelope: Codable {
        let format: String
        let version: Int
        let name: String
        let level: Level
        let goalColumn: Int
        let goalRow: Int?
    }

    /// Keeps every cell's color, group ID and initial depth. Unlike the compact
    /// QR format, the native file does not discard extended initial blocks.
    static func encode(_ saved: SavedCustomLevel) throws -> Data {
        guard isSafeLevel(saved) else {
            throw LevelFileError.invalidLevel
        }

        let payload = Envelope(
            format: signature,
            version: currentVersion,
            name: saved.name,
            level: saved.level,
            goalColumn: saved.goalColumn,
            goalRow: saved.goalRow
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(payload)
        guard data.count <= maxFileBytes else {
            throw LevelFileError.fileTooLarge
        }
        return data
    }

    /// Validates untrusted input before returning a fresh, independently saved
    /// level. Importing a file never overwrites an existing custom level.
    static func decode(_ data: Data) throws -> SavedCustomLevel {
        guard !data.isEmpty else {
            throw LevelFileError.invalidFile
        }
        guard data.count <= maxFileBytes else {
            throw LevelFileError.fileTooLarge
        }

        let payload: Envelope
        do {
            payload = try JSONDecoder().decode(Envelope.self, from: data)
        } catch {
            throw LevelFileError.invalidFile
        }

        guard payload.format == signature else {
            throw LevelFileError.invalidFile
        }
        guard (1...currentVersion).contains(payload.version) else {
            throw LevelFileError.unsupportedVersion
        }

        let level = SavedCustomLevel(
            id: UUID(),
            name: payload.name,
            level: payload.level,
            goalColumn: payload.goalColumn,
            goalRow: payload.goalRow ?? 0,
            savedAt: Date()
        )

        guard isSafeLevel(level) else {
            throw LevelFileError.invalidFile
        }
        return level
    }

    /// Read a file obtained from Files or an incoming AirDrop document.
    /// The caller owns any security-scoped access for the supplied URL.
    static func read(from url: URL) throws -> SavedCustomLevel {
        guard url.isFileURL,
              url.pathExtension.lowercased() == fileExtension else {
            throw LevelFileError.invalidFile
        }

        if let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
           size > maxFileBytes {
            throw LevelFileError.fileTooLarge
        }

        return try decode(Data(contentsOf: url))
    }

    /// A unique temporary file keeps the AirDrop/share sheet's source alive
    /// until iOS has finished transferring it.
    static func makeTemporaryShareURL(for saved: SavedCustomLevel) throws -> URL {
        let data = try encode(saved)
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(
            "PushNMoveExports", isDirectory: true
        )
        try manager.createDirectory(
            at: directory, withIntermediateDirectories: true
        )

        let safeName = saved.name.map { character in
            character.isLetter || character.isNumber ? String(character) : "-"
        }.joined().trimmingCharacters(in: CharacterSet(charactersIn: "-"))

        let base = safeName.isEmpty ? "PushNMove-Level" : String(safeName.prefix(48))
        let filename = "\(base)-\(UUID().uuidString.prefix(8)).pnm"
        let url = directory.appendingPathComponent(filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    private static func isSafeLevel(_ saved: SavedCustomLevel) -> Bool {
        let name = saved.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard saved.isValid,
              !name.isEmpty,
              name.count <= 60,
              saved.name.utf8.count <= 90 else {
            return false
        }

        let manholePositions = Set(saved.level.manholes.map {
            GridCellPosition(x: $0.column, y: $0.row)
        })
        let switchPositions = Set(saved.level.pulloutSwitches.map {
            GridCellPosition(x: $0.column, y: $0.row)
        })
        let resetPositions = Set(saved.level.resetSwitches.map {
            GridCellPosition(x: $0.column, y: $0.depth)
        })
        guard manholePositions.count == saved.level.manholes.count,
              switchPositions.count == saved.level.pulloutSwitches.count,
              resetPositions.count == saved.level.resetSwitches.count,
              manholePositions.isDisjoint(with: switchPositions),
              Set(saved.level.manholes.map(\.id)).count
                == saved.level.manholes.count,
              Set(saved.level.pulloutSwitches.map(\.id)).count
                == saved.level.pulloutSwitches.count,
              Set(saved.level.resetSwitches.map(\.id)).count
                == saved.level.resetSwitches.count else {
            return false
        }

        let paletteIsValid = saved.level.palette.count <= LevelColorPalette.maximumEntries
            && Set(saved.level.palette).count == saved.level.palette.count
        return paletteIsValid && saved.level.cells.allSatisfy { cell in
            if !cell.isOccupied {
                return cell == .empty
            }
            return Int(cell.colorIndex) < saved.level.palette.count
                && cell.pullDepth <= GameState.maxPullDepth
        } && saved.level.manholes.allSatisfy { manhole in
            (0..<saved.level.width).contains(manhole.column)
                && (0..<saved.level.height).contains(manhole.row)
                && Int(manhole.colorIndex) < saved.level.palette.count
                && saved.level.cell(
                    x: manhole.column, y: manhole.row
                )?.isOccupied == true
        } && saved.level.pulloutSwitches.allSatisfy { pulloutSwitch in
            (0..<saved.level.width).contains(pulloutSwitch.column)
                && (0..<saved.level.height).contains(pulloutSwitch.row)
                && Int(pulloutSwitch.colorIndex) < saved.level.palette.count
                && saved.level.cell(
                    x: pulloutSwitch.column, y: pulloutSwitch.row
                )?.isOccupied == true
                && saved.level.cells.contains { cell in
                    cell.isOccupied && cell.colorIndex == pulloutSwitch.colorIndex
                }
        } && saved.level.resetSwitches.allSatisfy { resetSwitch in
            (0..<saved.level.width).contains(resetSwitch.column)
                && (1...GameState.maxPlayerDepth).contains(resetSwitch.depth)
        }
    }
}
