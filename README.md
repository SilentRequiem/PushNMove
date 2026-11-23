# Push N Move

**Push N Move** is an original pull-block puzzle game for iPhone, built with **SwiftUI** and **RealityKit**. The player climbs a colorful wall by pulling shapes outward, pushing them inward, jumping onto exposed surfaces, and planning a route to the goal.

This started as a **CSC 395: Advanced Swift App Development** project at Hampton University. The goal is to turn a tested gameplay prototype into a complete, accessible mobile puzzle game with its own character, visuals, levels, editor, and controls.

The original Nintendo 3DS game *Pushmo* is a **gameplay research reference**, not a source of code or assets shipped in this app. Push N Move is an independent project, not an official Nintendo or Intelligent Systems product.

## Current features

- Grid-based walking, jumping, ledge support, gravity, and collision checks
- Connected same-color shapes that move together in depth
- Grab/Release: grab a reachable face, move **toward** the wall to push or **away** to pull
- Three depth steps for pullable blocks, with support, clearance, and depth-limit feedback
- Prevention of moving a block group supporting the player
- Undo, reset, move counts, level completion, and saved best scores
- Three introductory levels and a selectable level list
- Studio-style level editor with painting, fill, eraser, color picker, resizing, undo/redo, and playtesting
- Offline custom-level saving, QR export/import, QR deep links, and camera/photo scanning
- **Checkpoint 22:** native **`.pnm`** level files for sharing through AirDrop, Messages, or Files and importing back into My Levels
- **Checkpoint 23:** invisible dual-zone touch controls, with classic buttons selectable from Options
- **Checkpoint 24 (in progress):** character action states, initial Quaternius integration, and a small original humanoid fallback

The initial character system now uses a small humanoid fallback and can load Quaternius USDZ assets when they are bundled. The Quaternius animated asset conversion remains to be verified in Xcode. Richer graphics and two more control schemes are planned.

## Getting started

**Requirements:** macOS with an appropriate version of Xcode, a compatible iPhone or iOS Simulator, and an Apple development team for signing to a physical device. The project currently targets **iOS 27.0** in its Xcode settings. You may need to configure your own signing team in Xcode.

1. Clone or download this repository.
2. Open **`PushNMove/PushNMove.xcodeproj`** in Xcode.
3. Select the **PushNMove** scheme and your iPhone or simulator.
4. Build and run with **Cmd + R**.
5. Run the Swift Testing suite with **Cmd + U**.

The app does not require an account, paid server, or network connection to play custom levels or exchange saved level files.

## How to play the current prototype

**Default invisible touch controls:** Drag on the **left half** of the play area to move. Swipe upward toward the wall, downward away from it, or left/right to move sideways. Tap the **right half** to jump. Hold a finger on the right half (about 0.28 seconds) to grab a block in reach, then drag up/down with your left finger to push/pull. Releasing your right finger lets go. The two fingers can act simultaneously.

**Classic fallback:** Open **Options → Controls → Classic Buttons (Testing)** to restore the directional arrows and Grab/Jump buttons. This choice is saved between app launches. Undo and Reset are still available in the normal HUD.

A side grab only works when a block has an exposed side. You cannot move the block supporting your character, and a side pull stops when your footing or clearance runs out.

The invisible mode has no visible joystick or movement/jump/grab buttons. For accessibility and early testing, the button mode remains available. Two additional selectable schemes are still planned: tap-to-move with contextual actions and an animated visible virtual joystick with buttons. See [Touch Controls](Docs/Touch-Controls.md).

## Build your own level

Open **Editor**, draw a wall using the available colors and tools, place the goal at the top, and **Playtest** it. Save the draft to **My Levels**. A connected region of matching-colored cells moves together, so painting neighboring cells can merge a movable shape.

The prototype editor currently supports widths up to 16 and heights up to 16. Structural validation prevents saving certain incomplete boards; a full solvability checker and creator-clear verification are still planned.

### Share or import a level

- **QR:** My Levels → share icon → **Share QR** or **Copy Link/Code**. Import with the camera, an image, or pasted code.
- **Native file:** My Levels → share icon → **Share .pnm File**. Choose AirDrop, Messages, or Save to Files from the iOS share sheet.
- **Import a file:** My Levels → **Import** → **Choose .pnm File**, review the level, then confirm the import. Opening a recognized `.pnm` file from iOS Files or AirDrop also brings it into the import flow.

Imported levels are added as independent local copies. Existing levels are not overwritten. AirDropping a file to a Mac can be used to store or inspect it; this iOS app itself does not currently run natively on macOS.

**Format:** `.pnm` version 1 is a small JSON document containing the level name, grid, every block's color/group/depth, and goal column. It is not compatible with the original 3DS game's level data. See [Native level file format](Docs/Native-Level-Files.md). The compact `PNM1:` QR format remains supported separately.

## Project structure

| Path | Purpose |
| --- | --- |
| `PushNMove/PushNMove/Game/GameState.swift` | Movement, collision, grabbing, rules, undo/reset, and level completion |
| `PushNMove/PushNMove/Game/CharacterMotion.swift` | Maps accepted input actions to idle/walk/jump/grab/push/pull/fall poses and imported clip names |
| `PushNMove/PushNMove/Game/CharacterActor.swift` | Creates, positions, orients and animates the Quaternius actor or original fallback |
| `PushNMove/PushNMove/Controls/InvisibleTouchControls.swift` | Independent finger tracking, touch half selection, tap/hold input, and movement cadence |
| `PushNMove/PushNMove/Game/BoardRenderer.swift` | World-space positioning and board materials |
| `PushNMove/PushNMove/Game/GroupRenderer.swift` | RealityKit meshes for connected shapes |
| `PushNMove/PushNMove/Models/` | Level data, editor drafts, saved levels, progress, QR and native-file codecs |
| `PushNMove/PushNMove/LevelEditorView.swift` | Level editing UI and playtest entry |
| `PushNMove/PushNMove/LevelShareView.swift` | QR and native-file sharing |
| `PushNMove/PushNMove/LevelImportView.swift` | QR scanning and `.pnm` file import |
| `PushNMove/PushNMove/ContentView.swift` | Main game and menu interface |
| `PushNMove/PushNMoveTests/` | Swift Testing gameplay, persistence, editor, and sharing regressions |
| `Docs/` | Sharing and file-format notes |

**Design approach:** Game rules live in `GameState`, not in the RealityKit renderer. A level has an editable grid definition; a game session changes its own copy of the block depths. This lets one set of mechanics support different input schemes and predictable tests.

## Roadmap

- **Checkpoint 22:** AirDrop / `.pnm` native sharing and import
- **Checkpoint 23:** Invisible split-screen touch controls: left drag to move, right tap to jump, right hold to grab
- **Checkpoint 24 (in progress):** Quaternius `Casual2_Male` USDZ character, action-based animation state and local fallback; see [Character Assets](Docs/Character-Assets.md)
- **Checkpoint 26 (in progress):** smooth push/pull block motion and an original outdoor toy-garden stage; see [Stage and Block Motion](Docs/Outdoor-Stage-and-Block-Motion.md)
- Future polish: modeled goal flag, richer lighting, audio, and haptics
- **Perspective / Camera View button:** Switch from the default frontal view to a depth-revealing angled perspective, then return to default. Preserve character position and the same movement rules, keep the wall visible, and offer a clear reset-view action.
- **360-degree character movement:** Let the character turn and move freely around the play area with continuous directional input, while retaining reliable block interaction, ledge collision, jump targeting, and support checks. Treat analog movement and facing separately from the current four-direction grid rules, and verify how diagonal/free movement should work against the original game reference before changing gameplay.
- Animated virtual joystick and buttons; alternate tap-to-move controls; selectable options
- Remaining Pushmo-inspired mechanics: switches, reset pads, paired/inverted manholes, diagonal jumping, clearer collision/footing behavior, and rewind
- Improved Studio: block-group previews, more colors and tools, accessories, creator/difficulty/remix permissions, level-revision tracking, and clear-before-sharing
- Larger campaign with tutorials, progression, accessibility options, and more puzzles

See [QR Sharing](Docs/QR-Sharing.md) for the earlier QR checkpoint.

## Status and testing

The user verified **137/137 Swift Testing tests and invisible two-finger controls** after Checkpoint 23. Checkpoint 24 adds nine animation and clip-mapping tests, bringing the total to **146 declared tests** pending an Xcode run. Actual USDZ import, skeletal animation and physical-device rendering are still unverified. Automated tests do not replace device verification.

## Credits and scope

Developed for learning and as an original game project. The mechanics of *Pushmo / Pullblox* are studied through publicly documented rules and separately held, user-owned research notes. **No Nintendo ROM, console keys, saves, extracted copyrighted assets, or generated decompilation source are included in this application.**

The `pRecomp` research workspace is separate from this repository. Push N Move's assets and implementation should remain independently developed.
