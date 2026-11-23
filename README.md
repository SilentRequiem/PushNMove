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

The app currently uses a simple player marker and direct movement buttons. Character animation, richer graphics, and selectable touch controls are planned.

## Getting started

**Requirements:** macOS with an appropriate version of Xcode, a compatible iPhone or iOS Simulator, and an Apple development team for signing to a physical device. The project currently targets **iOS 27.0** in its Xcode settings. You may need to configure your own signing team in Xcode.

1. Clone or download this repository.
2. Open **`PushNMove/PushNMove.xcodeproj`** in Xcode.
3. Select the **PushNMove** scheme and your iPhone or simulator.
4. Build and run with **Cmd + R**.
5. Run the Swift Testing suite with **Cmd + U**.

The app does not require an account, paid server, or network connection to play custom levels or exchange saved level files.

## How to play the current prototype

Use the on-screen directional controls to walk toward the wall. Face an accessible block, then tap **Grab**. While holding it, press **Down** to pull the block outward and **Up** to push it back in. Tap **Release** when finished. Jump onto a reachable ledge, climb to the goal, and use Undo or Reset if needed.

A side grab only works when a block has an exposed side. You cannot move the block supporting your character, and a side pull stops when your footing or clearance runs out.

**Current controls are temporary.** The planned default is an invisible left-side drag to move, right-side tap to jump, and right-side hold to grab while moving forward/backward. Two additional selectable options are planned: tap-to-move with contextual actions, and an animated visible joystick with buttons.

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
- Invisible split-screen touch controls: left drag to move, right tap to jump, right hold to grab
- Playable 3D character; walk, jump, grab, push, pull, land, and fall animations
- Smooth block movement, a modeled goal flag, vibrant environments, lighting, audio, and haptics
- Animated virtual joystick and buttons; alternate tap-to-move controls; selectable options
- Remaining Pushmo-inspired mechanics: switches, reset pads, paired/inverted manholes, diagonal jumping, clearer collision/footing behavior, and rewind
- Improved Studio: block-group previews, more colors and tools, accessories, creator/difficulty/remix permissions, level-revision tracking, and clear-before-sharing
- Larger campaign with tutorials, progression, accessibility options, and more puzzles

See [QR Sharing](Docs/QR-Sharing.md) for the earlier QR checkpoint.

## Status and testing

The Checkpoint 21 build passed **120/120 Swift Testing tests on an iPhone** on November 23, 2026. Checkpoint 22 adds native-file tests, which must still be built and run in Xcode before merging its draft pull request. Automated tests do not replace checking AirDrop, Files, or touch behavior on real devices.

## Credits and scope

Developed for learning and as an original game project. The mechanics of *Pushmo / Pullblox* are studied through publicly documented rules and separately held, user-owned research notes. **No Nintendo ROM, console keys, saves, extracted copyrighted assets, or generated decompilation source are included in this application.**

The `pRecomp` research workspace is separate from this repository. Push N Move's assets and implementation should remain independently developed.
