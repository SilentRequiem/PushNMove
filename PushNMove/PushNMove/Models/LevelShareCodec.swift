import Foundation

enum LevelShareError: Error, Equatable {
    case invalidLevel
    case invalidCode
    case unsupportedVersion
    case corruptedCode
    case unsupportedColorIndex
    case codeTooLong
}

/// Original offline QR format for Push N' Move. No server or account needed.
enum LevelShareCodec {
    static let prefix = "PNM1:"
    private static let legacyVersion: UInt8 = 1
    private static let manholeVersion: UInt8 = 2
    private static let pulloutSwitchVersion: UInt8 = 3
    private static let resetSwitchVersion: UInt8 = 4
    private static let paletteVersion: UInt8 = 5
    private static let flexibleGoalVersion: UInt8 = 6
    private static let maxTextLength = 800

    static func encode(_ saved: SavedCustomLevel) throws -> String {
        guard saved.isValid else { throw LevelShareError.invalidLevel }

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
              manholePositions.isDisjoint(with: switchPositions) else {
            throw LevelShareError.invalidLevel
        }

        let nameBytes = Array(saved.name.utf8)
        guard !nameBytes.isEmpty, nameBytes.count <= 90 else {
            throw LevelShareError.invalidLevel
        }

        let version: UInt8
        if saved.goalRow != 0 {
            version = flexibleGoalVersion
        } else if saved.level.palette != LevelColor.legacy {
            version = paletteVersion
        } else if !saved.level.resetSwitches.isEmpty {
            version = resetSwitchVersion
        } else if !saved.level.pulloutSwitches.isEmpty {
            version = pulloutSwitchVersion
        } else if !saved.level.manholes.isEmpty {
            version = manholeVersion
        } else {
            version = legacyVersion
        }
        var bytes: [UInt8] = [
            version,
            UInt8(saved.level.width),
            UInt8(saved.level.height),
            UInt8(saved.goalColumn),
            UInt8(nameBytes.count)
        ]
        bytes.append(contentsOf: nameBytes)
        if version >= flexibleGoalVersion {
            bytes.append(UInt8(saved.goalRow))
        }

        guard saved.level.palette.count <= 255,
              Set(saved.level.palette).count == saved.level.palette.count else {
            throw LevelShareError.invalidLevel
        }
        if version >= paletteVersion {
            bytes.append(UInt8(saved.level.palette.count))
            for color in saved.level.palette {
                bytes.append(contentsOf: [color.red, color.green, color.blue])
            }
        }

        var nibbleValues: [UInt8] = []
        for cell in saved.level.cells {
            if !cell.isOccupied {
                nibbleValues.append(15)
            } else {
                guard Int(cell.colorIndex) < saved.level.palette.count,
                      cell.pullDepth == 0 else {
                    throw LevelShareError.invalidLevel
                }
                guard cell.colorIndex < 15 else {
                    throw LevelShareError.unsupportedColorIndex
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

        if version >= manholeVersion {
            guard saved.level.manholes.count <= 255 else {
                throw LevelShareError.invalidLevel
            }
            bytes.append(UInt8(saved.level.manholes.count))
            for manhole in saved.level.manholes {
                guard (0..<saved.level.width).contains(manhole.column),
                      (0..<saved.level.height).contains(manhole.row),
                      Int(manhole.colorIndex) < saved.level.palette.count else {
                    throw LevelShareError.invalidLevel
                }
                bytes.append(UInt8(manhole.column))
                bytes.append(UInt8(manhole.row))
                bytes.append(manhole.colorIndex)
            }
        }
        if version >= pulloutSwitchVersion {
            guard saved.level.pulloutSwitches.count <= 255 else {
                throw LevelShareError.invalidLevel
            }
            bytes.append(UInt8(saved.level.pulloutSwitches.count))
            for pulloutSwitch in saved.level.pulloutSwitches {
                guard (0..<saved.level.width).contains(pulloutSwitch.column),
                      (0..<saved.level.height).contains(pulloutSwitch.row),
                      Int(pulloutSwitch.colorIndex) < saved.level.palette.count,
                      saved.level.cell(
                        x: pulloutSwitch.column, y: pulloutSwitch.row
                      )?.isOccupied == true,
                      saved.level.cells.contains(where: {
                        $0.isOccupied
                            && $0.colorIndex == pulloutSwitch.colorIndex
                      }) else {
                    throw LevelShareError.invalidLevel
                }
                bytes.append(UInt8(pulloutSwitch.column))
                bytes.append(UInt8(pulloutSwitch.row))
                bytes.append(pulloutSwitch.colorIndex)
            }
        }
        if version >= resetSwitchVersion {
            guard saved.level.resetSwitches.count <= 255 else {
                throw LevelShareError.invalidLevel
            }
            bytes.append(UInt8(saved.level.resetSwitches.count))
            for resetSwitch in saved.level.resetSwitches {
                guard (0..<saved.level.width).contains(resetSwitch.column),
                      (1...GameState.maxPlayerDepth).contains(resetSwitch.depth) else {
                    throw LevelShareError.invalidLevel
                }
                bytes.append(UInt8(resetSwitch.column))
                bytes.append(UInt8(resetSwitch.depth))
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

        let code = prefix + encoded
        guard code.utf8.count <= maxTextLength else {
            throw LevelShareError.codeTooLong
        }
        return code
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
        guard version == legacyVersion
                || version == manholeVersion
                || version == pulloutSwitchVersion
                || version == resetSwitchVersion
                || version == paletteVersion
                || version == flexibleGoalVersion else {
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

        guard bytes.count > 5 + nameLength else {
            throw LevelShareError.invalidCode
        }
        let goalRow = version >= flexibleGoalVersion
            ? Int(bytes[5 + nameLength]) : 0
        guard (0..<height).contains(goalRow) else {
            throw LevelShareError.invalidCode
        }
        let paletteStart = 5 + nameLength + (version >= flexibleGoalVersion ? 1 : 0)
        let paletteByteCount: Int
        if version >= paletteVersion {
            guard bytes.count > paletteStart else { throw LevelShareError.invalidCode }
            let count = Int(bytes[paletteStart])
            guard count > 0, count <= LevelColorPalette.maximumEntries else {
                throw LevelShareError.invalidCode
            }
            paletteByteCount = 1 + count * 3
        } else {
            paletteByteCount = 0
        }
        let gridStart = paletteStart + paletteByteCount
        let packedCount = (width * height + 1) / 2
        let gridEnd = gridStart + packedCount
        let gadgetBytes: Int
        if version >= manholeVersion {
            guard bytes.count >= gridEnd + 4 else {
                throw LevelShareError.invalidCode
            }
            let manholeBytes = 1 + Int(bytes[gridEnd]) * 3
            if version >= pulloutSwitchVersion {
                let switchCountIndex = gridEnd + manholeBytes
                guard bytes.count >= switchCountIndex + 4 else {
                    throw LevelShareError.invalidCode
                }
                let switchBytes = 1 + Int(bytes[switchCountIndex]) * 3
                if version >= resetSwitchVersion {
                    let resetCountIndex = switchCountIndex + switchBytes
                    guard bytes.count >= resetCountIndex + 4 else {
                        throw LevelShareError.invalidCode
                    }
                    gadgetBytes = manholeBytes + switchBytes
                        + 1 + Int(bytes[resetCountIndex]) * 2
                } else {
                    gadgetBytes = manholeBytes + switchBytes
                }
            } else {
                gadgetBytes = manholeBytes
            }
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
        if version >= paletteVersion {
            let count = Int(bytes[paletteStart])
            level.palette = (0..<count).map { index in
                let offset = paletteStart + 1 + index * 3
                return LevelColor(red: bytes[offset], green: bytes[offset + 1], blue: bytes[offset + 2])
            }
            guard Set(level.palette).count == level.palette.count else {
                throw LevelShareError.invalidCode
            }
        }

        for index in 0..<(width * height) {
            let packed = bytes[gridStart + index / 2]
            let value = index.isMultiple(of: 2)
                ? packed >> 4
                : packed & 0x0F

            let cell: LevelCell
            if value == 15 {
                cell = .empty
            } else if Int(value) < level.palette.count {
                cell = .block(colorIndex: value)
            } else {
                throw LevelShareError.invalidCode
            }

            level.cells[index] = cell
        }

        if version >= manholeVersion {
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
                      Int(manhole.colorIndex) < level.palette.count,
                      level.cell(
                        x: manhole.column, y: manhole.row
                      )?.isOccupied == true else {
                    throw LevelShareError.invalidCode
                }
                level.manholes.append(manhole)
            }
        }
        if version >= pulloutSwitchVersion {
            let manholeCount = Int(bytes[gridEnd])
            let switchCountIndex = gridEnd + 1 + manholeCount * 3
            let switchCount = Int(bytes[switchCountIndex])
            for index in 0..<switchCount {
                let offset = switchCountIndex + 1 + index * 3
                let pulloutSwitch = PulloutSwitch(
                    column: Int(bytes[offset]),
                    row: Int(bytes[offset + 1]),
                    colorIndex: bytes[offset + 2]
                )
                guard (0..<width).contains(pulloutSwitch.column),
                      (0..<height).contains(pulloutSwitch.row),
                      Int(pulloutSwitch.colorIndex) < level.palette.count,
                      level.cell(
                        x: pulloutSwitch.column, y: pulloutSwitch.row
                      )?.isOccupied == true,
                      level.cells.contains(where: {
                        $0.isOccupied
                            && $0.colorIndex == pulloutSwitch.colorIndex
                      }),
                      !level.pulloutSwitches.contains(where: {
                        $0.column == pulloutSwitch.column
                            && $0.row == pulloutSwitch.row
                      }),
                      !level.manholes.contains(where: {
                        $0.column == pulloutSwitch.column
                            && $0.row == pulloutSwitch.row
                      }) else {
                    throw LevelShareError.invalidCode
                }
                level.pulloutSwitches.append(pulloutSwitch)
            }
        }
        if version >= resetSwitchVersion {
            let manholeCount = Int(bytes[gridEnd])
            let switchCountIndex = gridEnd + 1 + manholeCount * 3
            let switchCount = Int(bytes[switchCountIndex])
            let resetCountIndex = switchCountIndex + 1 + switchCount * 3
            let resetCount = Int(bytes[resetCountIndex])
            for index in 0..<resetCount {
                let offset = resetCountIndex + 1 + index * 2
                let resetSwitch = ResetSwitch(
                    column: Int(bytes[offset]),
                    depth: Int(bytes[offset + 1])
                )
                guard (0..<width).contains(resetSwitch.column),
                      (1...GameState.maxPlayerDepth).contains(resetSwitch.depth),
                      !level.resetSwitches.contains(where: {
                          $0.column == resetSwitch.column
                              && $0.depth == resetSwitch.depth
                      }) else {
                    throw LevelShareError.invalidCode
                }
                level.resetSwitches.append(resetSwitch)
            }
        }

        let saved = SavedCustomLevel(
            id: UUID(),
            name: name,
            level: level,
            goalColumn: goal,
            goalRow: goalRow,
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
