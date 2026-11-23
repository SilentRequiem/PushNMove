# Push N' Move QR sharing (PNM1)

This project uses an original, offline QR payload. It does **not** use the Nintendo Pushmo / Pushmo World QR format.

## Supported level data
- Canvas width: 3–16 columns
- Canvas height: 2–16 rows
- Each cell: empty, gray, red, blue, green, or yellow
- Goal column on the top row
- Level name (up to 60 characters, at most 90 UTF-8 bytes for QR export)
- The starting player position is recreated at the bottom-center, depth 2

We do **not** transmit player progress, personal data, best scores, or accounts. Pull depth is reset to zero in shared levels. Equal neighboring colors automatically form block groups at runtime.

## Binary format
A QR encodes the ASCII prefix `PNM1:` and URL-safe, unpadded Base64 of:

1. Version (1 byte, value 1)
2. Width (1 byte)
3. Height (1 byte)
4. Goal column, zero-based (1 byte)
5. Name byte length (1 byte)
6. UTF-8 name (1–90 bytes)
7. Cells in row-major order, packed two 4-bit values per byte: values 0–4 are occupied colors, value 15 is empty
8. FNV-1a 32-bit checksum (4 bytes, big-endian)

The checksum detects accidental corruption, not malicious tampering. Decode rejects invalid sizes, lengths, colors, goal positions, checksum mismatches, unsupported versions, and structurally invalid levels.

## Export
Open **My Levels**, tap the QR button beside a saved level, then choose **Share QR**, **Copy Link**, or **Copy Code**. New QR images contain `pushnmove://import?code=PNM1%3A...`, so the iPhone Camera can offer to open the app when the URL scheme is registered. **Copy Code** keeps the original compact `PNM1:` payload for older builds.

## Import within Push N' Move
Tap the QR-scan icon beside **My Levels**, or open **Options → Import QR Level**. You can:
- Select **Scan Camera** and point the camera at a QR. Supported codes are recognized automatically, with no tap on the detected code required
- Choose a QR screenshot from Photos (works in the simulator)
- Paste a legacy `PNM1:` code or a new `pushnmove://` link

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
- QR cards with artwork, difficulty ratings, and optional author names are future polish.
