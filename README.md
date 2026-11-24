# Push N Move

**Push N Move** is an original pull-block puzzle game for iPhone, built with **SwiftUI** and **RealityKit**. The player climbs a colorful wall by pulling shapes outward, pushing them inward, jumping onto exposed surfaces, and planning a route to the goal.

This started as a **CSC 395: Advanced Swift App Development** project at Hampton University. The goal is to turn a tested gameplay prototype into a complete, accessible mobile puzzle game with its own character, visuals, levels, editor, and controls.

Push N Move is an independently developed puzzle game with original gameplay code, custom level tools, and openly licensed visual assets.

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
- **Checkpoint 23:** invisible dual-zone touch controls, with classic and animated joystick options selectable from Options
- **Checkpoint 24 (in progress):** character action states, initial Quaternius integration, and a small original humanoid fallback

The Quaternius character and its animations have been tested in Xcode. The game also has a bright garden stage, smoother block motion, a goal pennant, and adjustable camera views. Additional gameplay mechanics and a tap-to-move control scheme remain planned.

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

The invisible mode has no visible movement, jump, or grab controls. Open **Options → Controls → Animated Joystick + Buttons** for a virtual joystick with Jump and toggle-grab buttons, or use Classic Buttons for directional arrows. Tap-to-move remains a future option. See [Touch Controls](Docs/Touch-Controls.md) and [Animated Joystick](Docs/Animated-Joystick-Controls.md).

## Build your own level

Open **Editor**, draw a wall using the available colors and tools, place the goal at the top, and **Playtest** it. Save the draft to **My Levels**. A connected region of matching-colored cells moves together, so painting neighboring cells can merge a movable shape.

The prototype editor currently supports widths up to 16 and heights up to 16. Structural validation prevents saving certain incomplete boards; a full solvability checker and creator-clear verification are still planned.

### Share or import a level

- **QR:** My Levels → share icon → **Share QR** or **Copy Link/Code**. Import with the camera, an image, or pasted code.
- **Native file:** My Levels → share icon → **Share .pnm File**. Choose AirDrop, Messages, or Save to Files from the iOS share sheet.
- **Import a file:** My Levels → **Import** → **Choose .pnm File**, review the level, then confirm the import. Opening a recognized `.pnm` file from iOS Files or AirDrop also brings it into the import flow.

Imported levels are added as independent local copies. Existing levels are not overwritten. AirDropping a file to a Mac can be used to store or inspect it; this iOS app itself does not currently run natively on macOS.

**Format:** `.pnm` version 1 is a small JSON document containing the level name, grid, every block's color/group/depth, and goal column. See [Native level file format](Docs/Native-Level-Files.md). The compact `PNM1:` QR format remains supported separately.

## Project structure

| Path | Purpose |
| --- | --- |
| `PushNMove/PushNMove/Game/GameState.swift` | Movement, collision, grabbing, rules, undo/reset, and level completion |
| `PushNMove/PushNMove/Game/CharacterMotion.swift` | Maps accepted input actions to idle/walk/jump/grab/push/pull/fall poses and imported clip names |
| `PushNMove/PushNMove/Game/CharacterActor.swift` | Creates, positions, orients and animates the Quaternius actor or original fallback |
| `PushNMove/PushNMove/Controls/InvisibleTouchControls.swift` | Invisible dual-zone touch and saved control modes |
| `PushNMove/PushNMove/Controls/VisibleJoystickControls.swift` | Animated joystick, grid direction selection, and repeated movement |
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
- **Checkpoint 25 (tested):** switchable front, left, and right camera perspectives; see [Camera Views](Docs/Camera-Views.md)
- **Checkpoint 26 (tested):** smooth push/pull block motion and an original outdoor toy-garden stage; see [Stage and Block Motion](Docs/Outdoor-Stage-and-Block-Motion.md)
- **Checkpoint 27 (in progress):** a modeled pennant goal flag, warm stage lighting, and small push/pull and victory sparkle effects; see [Stage Polish](Docs/Stage-Polish.md)
- Future polish: audio, haptics, richer stage themes, and motion tuning
- **360-degree character movement:** Let the character turn and move freely around the play area with continuous directional input, while retaining reliable block interaction, ledge collision, jump targeting, and support checks. Treat analog movement and facing separately from the current four-direction grid rules and verify it through dedicated gameplay tests.
- **Checkpoint 28 (in progress):** animated virtual joystick with Jump/Grab buttons, preserving the four-direction puzzle engine; see [Animated Joystick](Docs/Animated-Joystick-Controls.md)
- **Checkpoint 29 (in progress):** a goal emblem on the block face with a pennant that rises when the goal block extends and follows its outer edge; see [Goal Block Reveal](Docs/Goal-Block-Reveal.md)
- **Checkpoint 30 (pending Xcode testing):** to complete a level, walk to the **visible raised flag at the goal block's actual current outer edge**. Landing anywhere on its supporting block or walking behind it no longer counts as reaching the goal
- **Checkpoint 31 (pending Xcode verification):** calmer movement with a 0.40-second held-step cadence, 0.30-second walking transition and no rapid direction-change bypass; see [Movement Cadence](Docs/Movement-Cadence-Polish.md)
- Future alternate control mode: tap-to-move with contextual actions
- Remaining puzzle mechanics: switches, reset pads, paired transport portals, diagonal jumping, clearer collision/footing behavior, and rewind
- Improved Studio: block-group previews, more colors and tools, accessories, creator/difficulty/remix permissions, level-revision tracking, and clear-before-sharing
- Larger campaign with tutorials, progression, accessibility options, and more puzzles

See [QR Sharing](Docs/QR-Sharing.md) for the earlier QR checkpoint.

## Status and testing

Checkpoints 25 to 27 were tested in Xcode, and the character animation and collision issues were subsequently reported fixed with passing tests. Checkpoint 28's joystick requires its own device verification. The original Checkpoint 24 character contact and falling fixes have been selectively restored from the tested local patch while keeping the newer goal flag, sparkles, joystick, and cleaned-up outlines. This Checkpoint 31 branch declares **198 Swift tests**, pending an Xcode run. The previously tested character collision and flag fixes remain unchanged; the new movement cadence still needs hands-on tuning. See [Original Character Fixes Recovery](Docs/Original-Character-Fixes-Recovery.md) for details and visual QA.

## Credits and scope

Developed as an original game project for learning and continued development. The selected character assets come from Quaternius's CC0-licensed Ultimate Animated Character Pack. See the relevant asset documentation for credits and conversion notes.
