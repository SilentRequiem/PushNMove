# Push N' Move QR sharing (PNM1 and PNM2)

This project uses an original, offline QR payload. It does **not** use the Nintendo Pushmo / Pushmo World QR format.

## Supported level data
- Canvas width: 3–16 columns
- Canvas height: 2–16 rows
- Each cell: empty, gray, red, blue, green, or yellow
- Goal column on the top row
- Level name (up to 60 characters, at most 90 UTF-8 bytes for QR export)
- Optional author display name (1–40 characters), creator-assigned difficulty (1–5 stars), and remix preference (PNM2)
- The starting player position is recreated at the bottom-center, depth 2

We do **not** transmit player progress, best scores, or account identifiers. **The author display name is included in the QR if the creator supplies it.** Pull depth is reset to zero in shared levels. Equal neighboring colors automatically form block groups at runtime.

## Binary format
Legacy codes use the ASCII prefix `PNM1:` and URL-safe, unpadded Base64 of:

1. Version (1 byte, value 1)
2. Width (1 byte)
3. Height (1 byte)
4. Goal column, zero-based (1 byte)
5. Name byte length (1 byte)
6. UTF-8 name (1–90 bytes)
7. Cells in row-major order, packed two 4-bit values per byte: values 0–4 are occupied colors, value 15 is empty
8. FNV-1a 32-bit checksum (4 bytes, big-endian)

PNM2 uses prefix `PNM2:` and the same URL-safe Base64 scheme. It extends the header immediately after the 5-byte PNM1 header with author byte length (1 byte), difficulty (1 byte, 1–5), and remix permission (1 byte, 0 or 1). After the extended header come UTF-8 level name, UTF-8 author name, packed cells, and the same 4-byte checksum. The encoder uses PNM1 when author, rating, and remix permission are all defaults, and PNM2 when customized.

**Remix restriction is a preference, not digital rights management.** Imported puzzles marked "no remixes" are view-only in our editor, but no QR format can stop someone from recreating or modifying the artwork outside the app.

The checksum detects accidental corruption, not malicious tampering. Decode rejects invalid sizes, lengths, colors, goal positions, checksum mismatches, unsupported versions, and structurally invalid levels.

## Export
Open **My Levels**, tap the QR button beside a saved level, then choose **Share QR**, **Copy Link**, or **Copy Code**. New QR images contain `pushnmove://import?code=PNM1%3A...` (or `PNM2%3A...` for customized creator details), so the iPhone Camera can offer to open the app when the URL scheme is registered. **Copy Code** copies the original payload for that level. Older app builds can read PNM1 but cannot read new PNM2 metadata. Legacy PNM1 codes remain supported in new app builds.

## Import within Push N' Move
Tap the QR-scan icon beside **My Levels**, or open **Options → Import QR Level**. You can:
- Select **Scan Camera** and point the camera at a QR. Supported codes are recognized automatically, with no tap on the detected code required
- Choose a QR screenshot from Photos (works in the simulator)
- Paste a `PNM1:` or `PNM2:` code or a `pushnmove://` link

A valid code is saved as a new entry in My Levels and opened for play. Unrelated QR codes are ignored by the live scanner; malformed data is rejected when importing.

## Open directly from the iPhone Camera
This **requires a one-time app URL scheme registration in Xcode** because the existing app target uses an automatically generated Info.plist:

1. Select the **PushNMove** target in Xcode, then **Info → URL Types → +**.
2. Set **Identifier** to `com.pushnmove.level-import` and **URL Schemes** to `pushnmove`. Leave the Role as Editor.
3. Build and reinstall Push N' Move on the iPhone. Codes made by an older build should be regenerated, since old QR images only contain `PNM1:` data rather than a link.
4. Display a new QR image on another device and scan it using the iPhone Camera. Choose to open it in Push N' Move. The app opens its import screen with the code prefilled; tap **Import Code** to save and play it.

No website, account, or server is required. This is a custom scheme, not an HTTPS Universal Link; another app could register the same scheme, so always verify imported level contents. If Camera doesn't offer to open the app, use the **Scan QR** button inside Push N' Move, or screenshot import.

**Caution:** Changing only the Swift code does not register the scheme. Both Debug and Release builds should use the same URL Type after adding it in Xcode.

## Validation checklist
1. Resize a draft to 16×16, paint several blocks, and save it.
2. Close and reopen the app, then load that saved draft.
3. Export it as a QR image.
4. On a second device, or using Photos on the same device, import the QR.
5. Compare width, height, colors, empty spaces, and goal location.
6. Attempt to import an unrelated QR code; confirm the app rejects it without deleting any levels.
7. Run the full unit test suite in Xcode.
8. Test camera scanning on real hardware. It won't work in the iOS Simulator.

## Current limits
- QR export only includes the puzzle's editable grid and goal, not pulled gameplay state.
- There is no automatic solvability search yet. A structurally valid imported level may be impossible to beat.
- Large levels may take longer to render because the current RealityKit group meshes are rebuilt when their shape/depth changes.
- QR export preserves creator display name, self-assigned difficulty, and remix preference in PNM2. The richer decorated QR card design is future polish.
- The app respects imported "no remixes" levels, but this cannot prevent copying outside the app.
