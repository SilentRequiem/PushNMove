# Native level files (.pnm)

Checkpoint 22 adds a versioned, offline, user-created file format for **Push N Move**. It is entirely separate from Nintendo 3DS Pushmo data and separate from the compact `PNM1:` QR code format.

## Share and receive

1. Create and save a level in **Editor**.
2. Open **My Levels**, tap its share icon, then **Share .pnm File**.
3. Use the iOS share sheet to select **AirDrop**, **Save to Files**, Messages, or another compatible destination.
4. On a second iPhone running Push N Move, open the received `.pnm` in Files and choose Push N Move, or open **My Levels → Import → Choose .pnm File**.
5. Review the level's name and dimensions, then tap **Import This File**. The file becomes a new saved copy. No old levels are overwritten.

Sending the file to a Mac saves a portable file for inspection or backup. Push N Move is currently an iOS app; this checkpoint does not create a Mac-native game.

## Version 1 envelope

The file extension is `.pnm`. Its declared Uniform Type Identifier is `com.silentrequiem.pushnmove.level`, conforming to JSON. It is UTF-8 JSON similar to:

```json
{
  "format": "PushNMoveLevel",
  "version": 1,
  "name": "My Puzzle",
  "goalColumn": 1,
  "level": {
    "width": 3,
    "height": 2,
    "cells": [
      {"isOccupied": true, "colorIndex": 4, "pullDepth": 0, "groupID": 0},
      {"isOccupied": true, "colorIndex": 2, "pullDepth": 0, "groupID": 0},
      {"isOccupied": false, "colorIndex": 0, "pullDepth": 0, "groupID": 0},
      {"isOccupied": true, "colorIndex": 1, "pullDepth": 0, "groupID": 0},
      {"isOccupied": true, "colorIndex": 0, "pullDepth": 0, "groupID": 0},
      {"isOccupied": false, "colorIndex": 0, "pullDepth": 0, "groupID": 0}
    ]
  }
}
```

The above is a **format illustration**, not a recommended solvable puzzle. Cells are in row-major order, matching `Level.cells`. Color index `0` is a valid occupied gray block; an empty cell is identified by `isOccupied: false`. The file preserves authored block depth and group IDs. Current gameplay grouping remains based on adjacent same-color cells, not the `groupID` alone.

This is version 1. Any future incompatible change should increment `version` and add an explicit migration path. Old importers reject unsupported versions rather than attempting to guess the format.

## Validation and privacy

- Input is capped at **128 KiB** before decoding.
- Imported levels must match the supported editor size, contain the correct number of cells, have a valid goal and lower support row, and use supported colors and pull depths.
- The filename must end with `.pnm`; app registration uses `UTExportedTypeDeclarations` and `CFBundleDocumentTypes`.
- File imports use security-scoped access when iOS supplies it.
- Each imported level gets a new local UUID and save date, so no existing level is overwritten.
- Sharing uses a unique temporary file and the standard iOS share sheet. No account, cloud service, or server is required.
- The file is **not encrypted**. Do not put private personal information in the level name.
- File ownership, creator/difficulty labels, remix locks, and proof-of-clear are **future model/editor features**; they are not silently inferred or claimed to be preserved in v1.

## Regression tests

`PushNMoveTests.swift` covers native-file round trips, group ID/depth preservation, version rejection, malformed or oversized files, invalid goals and signatures, invalid cell data, independent import, temporary share-file creation, and incorrect extensions.

On-device testing is still essential: Files permissions, AirDrop app routing, preview prompts, and the iOS share sheet cannot be completely verified by unit tests.

For Apple platform behavior, see the official [file importer guidance](https://developer.apple.com/documentation/swiftui/view/fileimporter%28ispresented%3Aallowedcontenttypes%3Aoncompletion%3A%29) and [document type registration](https://developer.apple.com/documentation/UniformTypeIdentifiers/defining-file-and-data-types-for-your-app).
