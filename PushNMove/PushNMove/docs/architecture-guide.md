# Push N Move Architecture

SwiftUI owns application composition, sheets, settings, editor workflows, and the gameplay HUD. ContentView.swift owns the active GameState, routes touch and keyboard actions into authoritative PlayerAction transitions, and updates RealityKit entities.

Game/GameState.swift is the gameplay authority: movement, jumping, grabbing, block depth, gadgets, completion, reset, undo, and rewind state live there. BoardRenderer.swift, GroupRenderer.swift, CharacterActor.swift, GoalFlag.swift, and gadget renderers turn that logical state into a RealityKit scene.

Puzzle models in Models/Level.swift, LevelCell.swift, LevelColor.swift, and gadget types preserve grid geometry and custom RGB palettes. LevelEditorDraft.swift, AdvancedEditorTools.swift, and EditorChangeHistory.swift provide editable artwork and undo/redo. CustomLevelLibrary.swift and the file/share codecs persist native and QR-compatible levels.

Image workflows combine PhotosUI/UIKit selection with ImageIO/Core Image/Vision preprocessing and deterministic local generation. Text workflows use typed parsing and procedural fallback, with Foundation Models availability treated as optional. The solver in Models/PuzzleSolvability.swift uses authoritative simulation and independent replay verification; hints, difficulty, and Watch Solution consume verified results.

AudioSystem.swift centralizes procedural AVFoundation playback. ControlPreferences.swift persists control, accessibility, haptic, controller, and audio settings. LevelPreview.swift plus bounded caches provide metadata and thumbnail reuse.

AR files and experiments are intentionally not part of this stable architecture; they remain in archive-ar-development.

## Current production boundaries

`GameState` is the source of truth for logical position, support, collision push-out, movement, actions, rewind, gadgets, and completion. `CharacterActor` is a projection of that state. Animation resources cannot authorize movement or override a collision-corrected position.

On Mac Designed for iPad, `CharacterActor` prepares the Idle USDZ first, then extracts the seven optional production clips individually: Walk, Jump, PickUp, Shoot_OneHanded, Walk_Carry, StandUp, and Victory. A single cached prototype is retained with animation resources rather than a complete mesh per clip. Scene and preparation tokens reject results belonging to an inactive or replaced gameplay session. `simpleFigure` is the automatic recovery path. Mobile continues to use the complete skeletal path.

Typed artwork descriptions are Mac-exclusive and use native Image Playground. `PuzzleArtworkPrompt` preserves the user description while adding selected grid and palette constraints. Photo and preset workflows converge on the existing image conversion and `ArtworkGrid` pipeline. Automatic construction may modify artwork to pursue solvability; Preserve Artwork and Artwork Only retain fidelity priorities, with Artwork Only intentionally remaining unverified until analysis.

## Engineering decisions and limitations

- Collision recovery was kept in the authoritative simulation after visual penetration was observed; a separate Mac physics system was not introduced.
- Character size is calibrated from final rendered bounds against `simpleFigure`, avoiding coordinate-space double scaling.
- Conversion work is bounded and cancellable after a generated-image hang; stage logging remains useful for diagnosing system-service handoff failures.
- Rewind replays authoritative actions instead of reversing animation frames.
- Native Apple media controllers remain the system UI. The application does not replace Image Playground or add a third-party generator.
- The intermittent Mac signal-9 termination remains unconfirmed; no memory-pressure conclusion is claimed.
