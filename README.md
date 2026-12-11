# Push N Move

Push N Move is a completed semester project: a landscape-first 3D block-pushing puzzle game built with SwiftUI and RealityKit. Players move through compact levels, extend and retract blocks, use mechanical gizmos, recover from mistakes with action-based rewind, and reach flexible goals.

The project demonstrates authoritative simulation, RealityKit rendering, asynchronous resource loading, image-to-puzzle conversion, bounded search, accessibility-aware input, and native Apple media workflows.

## Design objectives

- Make spatial block manipulation readable on touchscreens and keyboard-equipped Macs.
- Keep puzzle rules authoritative and independent from visual animation.
- Let users create and edit artwork without presenting an unverified puzzle as solvable.
- Preserve player agency through rewind, editor undo/redo, previews, and explicit AI-assisted acceptance.
- Treat system services and generated media honestly when they are unavailable or uncertain.

## Platforms and requirements

- iPhone and iPad running the supported iOS/iPadOS deployment target.
- Mac Designed for iPad for keyboard gameplay and Mac-exclusive typed artwork generation.
- Xcode with the current project SDK and RealityKit support.
- Image Playground availability for automatic typed artwork generation on Mac.

The project is not Mac Catalyst and ARKit is not part of the production application.

## Build and run

1. Open `PushNMove/PushNMove.xcodeproj` in Xcode.
2. Select the `PushNMove` scheme.
3. Choose an eligible iPhone/iPad simulator or **My Mac (Designed for iPad)**.
4. Build and run with `Cmd-B` and `Cmd-R`.

The current worktree contains application files and resources that have not yet been staged for publication. Review `PushNMove/PushNMove/docs/proposed-release-manifest.md` before creating a clean public checkout.

## Gameplay

Push N Move combines grid-based movement with continuous presentation. Players can walk, jump, fall, grab, push, pull, move connected block groups, traverse manholes, activate pullout switches, use reset switches, and rewind recorded actions. Camera modes support board inspection without changing logical puzzle state.

The level editor supports painting, RGB/HEX colors, selection, transforms, symmetry, palette tools, flexible goals, manholes, pullout switches, reset switches, block depths, undo/redo, saving, playtesting, and solvability analysis.

## Controls and accessibility

Mobile users can select Invisible Touch, Classic Buttons, or Animated Joystick controls. Handedness, control scale, opacity, haptics, reduced decorative motion, non-color identifiers, and music preferences are persisted.

Mac gameplay supports customizable keyboard bindings for movement, jumping, grabbing, rewind, and pause. The HUD displays configured bindings; focus loss clears active keyboard input and cancels movement/rewind work.

## Creating puzzles

Photo-to-puzzle generation uses PhotosUI/UIKit, orientation handling, bounded downsampling, foreground/background processing, palette mapping, and the existing artwork conversion pipeline.

Mac-exclusive Create from Text sends every typed description through native Apple Image Playground. The original description is preserved while `PuzzleArtworkPrompt` adds concise grid and palette guidance. Explicit SpriteLibrary presets remain available independently.

Approved artwork supports three construction approaches:

- **Automatic / Prioritize Playability** may alter converted artwork to construct and verify a playable puzzle.
- **Preserve Artwork** prioritizes visual fidelity and may produce an unverified result.
- **Artwork Only** preserves converted cells, colors, occupied cells, and negative space exactly. It opens an editable draft without requiring solver success and remains **Not Verified** until analyzed.

Solvability checking reports verified replay, bounded search exhaustion, and structural invalidity separately. Hints and Watch Solution consume verified results only.

## Smart Edit and sharing

Smart Edit interprets supported multi-operation requests into an explicit preview. Users can accept, regenerate, cancel, and undo an accepted edit. Unsupported requests are reported rather than silently replaced.

Saved levels use the current versioned native format with migration for older payloads. Levels can be shared through native files and QR-compatible PNM payloads.

## Character and animation system

The Mac path asynchronously prepares one cached Quaternius Idle character and resources for Walk, Jump, PickUp, Shoot_OneHanded, Walk_Carry, StandUp, and Victory. Rendered bounds are calibrated against the lightweight `simpleFigure` fallback so scale and foot placement remain consistent. Collision push-out and logical player positioning remain authoritative; animation cannot place the character inside a block.

iPhone and iPad retain the original skeletal character path. If Mac preparation fails, `simpleFigure` remains available automatically. Character provenance and export notes are recorded in `Docs/Character-Assets.md`.

## Technical challenges and solutions

### Collision recovery and landing

The visual character could appear landed while its logical position still intersected a block. The investigation compared support detection, rendered bounds, contact offsets, falling transitions, and historical corrections. Collision push-out remains in `GameState`, and rendered placement follows the corrected logical state. A full long-duration Mac acceptance run remains outstanding.

### Mac skeletal resource loading

Synchronous loading of the complete animation library caused a previous Mac level-entry failure. The Mac path now loads Idle first, prepares optional resources individually, caches them, and rejects stale results after scene changes. `simpleFigure` remains the automatic fallback. The intermittent signal-9 termination is still unconfirmed.

### Character sizing

Imported USDZ bounds differed between local and parent coordinate spaces. Calibration now measures final rendered bounds and matches the Quaternius model to `simpleFigure` instead of applying an arbitrary multiplier.

### Artwork conversion performance

Large generated images previously stalled during conversion. Processing is now bounded and cancellable, with stage timings around decoding, downsampling, segmentation, palette work, and grid creation. Automated coverage checks termination and palette limits; runtime acceptance still depends on Apple services.

### Solvability verification

Artwork fidelity and playability can conflict. Construction candidates are evaluated separately from the final selected layout, and only a successfully replayed solution is labeled verified. Artwork Only intentionally permits an unverified editable draft.

### Action-based rewind and keyboard accessibility

Rewind records authoritative actions rather than reversing visual frames. Keyboard movement combines configured keys, normalizes diagonal input, prevents duplicate movement tasks, and resets on focus loss.

### Native media handoff

Image Playground approval, temporary image transfer, PhotosPicker loading, and conversion are separate asynchronous stages. Processing state is cleared on success, failure, cancellation, and stale completion. Native service availability remains an external limitation.

## Testing methodology and current evidence

The active test plan contains 486 enabled tests covering gameplay state, collision push-out, movement, rewind, editor behavior, sharing, artwork conversion, construction modes, prompt routing, and puzzle verification. The last confirmed full regression result is **486/486**.

Current Xcode Debug builds passed for Mac Designed for iPad and an iPhone simulator. Later Release builds and focused test execution were blocked by CoreSimulatorService failures and malformed SwiftUI macro-server responses. The current source is not being reported as having a newly executed full-suite pass.

## Known limitations

- The intermittent Mac signal-9 termination remains unconfirmed and unresolved.
- A 15-minute idle test, repeated-transition memory study, physical-device acceptance, and Release builds remain outstanding.
- Artwork Only does not guarantee solvability.
- Bounded solver exhaustion is inconclusive rather than proof of impossibility.
- Image Playground and Photos behavior depends on Apple system services.
- Some photographic fixture permissions and local music distribution rights require publication review.

## Credits and licensing

The Quaternius Ultimate Animated Character Pack (November 2019) is documented as CC0 1.0. Local USDZ names and animation roles match the documented `Casual2_Male` export architecture; exact binary export lineage should still be retained and reviewed before publication. `Run` and `Run_Carry` remain local-only resources.

Photographic attribution and license status are recorded in `PushNMove/PushNMove/docs/photo-fixture-attributions.md`. Pending rows are not public redistribution approval. Music is preserved locally but excluded from publication until rights are recorded.

## Project structure

- `PushNMove/` — SwiftUI views, RealityKit gameplay, models, conversion, sharing, and resources.
- `PushNMoveTests/` — regression tests and construction/conversion coverage.
- `PushNMove/PushNMove/docs/` — current technical documentation, validation evidence, and historical index.
- `PushNMove.xcodeproj/` — Xcode project and synchronized source configuration.

See `PushNMove/PushNMove/docs/documentation-index.md` for the current documentation map and historical records.
