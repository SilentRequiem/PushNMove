# Checkpoint 27: Lighting, Goal Flag, and Visual Effects

## Goal

Make the established outdoor toy-garden stage feel more lively without changing any puzzle mechanics, movement, controls, collision, scoring, or level-file formats.

## Visual additions

### Softer outdoor lighting

`StageLighting.swift` places two RealityKit directional lights under the board:

- A warm-stage key light from above and in front of the wall
- A less intense fill light from the opposite side, so the colored blocks retain readable side faces from the Front, Left angle, and Right angle cameras

The clouds, sun, and distant sky shapes use unlit materials, so the backdrop's colors remain stable. The added lights have no shadow component and cannot change any collision or level state. Lighting performance and intensity still need to be reviewed on the phone.

### Pennant goal flag

`GoalFlag.swift` replaces the mint goal sphere with a tiny original 3D flag:

- Cream pole, teal pedestal, yellow tip, mint pennant
- The base position uses the existing `BoardRenderer.playerPosition` and the gameplay floor anchor
- The visual marker never alters the player's goal coordinate or collision rules
- A small reusable confetti burst is attached to the flag but starts disabled

On occupied goal blocks, the flag now retracts behind an original goal emblem when the block is flush, and emerges as the block extends. The emblem and flag follow the block's leading edge; see [Goal Block Reveal](Goal-Block-Reveal.md). On level completion, `ContentView` calls `GoalFlag.setCompleted(true, on:)`. Eight small dots radiate from the flag and shrink to nearly invisible. Undoing the completed move disables them; loading a new level creates a fresh flag. This is a **one-shot victory effect**, not a new scoring or completion rule.

### Block push/pull sparkles

`GroupRenderer.swift` reuses five small colored glimmers on each shape when the existing depth animation starts. The glimmers now originate only where the player touches the block to push or pull, including exposed side faces. They burst outward over 0.30 seconds and shrink to zero. Front and rear face borders are connected by full-depth outline rails **only at true exterior corners**. Adjacent block cells no longer create misleading middle rails on flat side, top, or bottom surfaces. There is no particle physics, timer, global animation loop, or per-frame allocation.

**No new gameplay state:** Sparkles happen only after a successful push or pull changes a block depth. The renderer receives the actual pre-move contact point; Undo, Reset, ordinary movement and failed attempts do not emit sparkles. The depth mesh still follows the existing Checkpoint 26 animation.

## Test coverage

The branch adds five Swift Testing tests for:

- Relative key/fill light intensity and the expected light entities
- The flag's grounded base position
- Flag parts and preallocated completion dots
- Victory reset and unchanged `LevelGoal` behavior
- Sparkle count and depth placement

There are **161 declared tests** on this GitHub branch. The developer must build and run them in Xcode before treating this checkpoint as complete. The local machine may have unpublished character adjustments and therefore a different total.

## iPhone acceptance checklist

- [ ] The stage retains the blue sky, clouds, hills, grass platform and previous camera modes.
- [ ] Blocks look brighter without becoming washed out or losing color contrast.
- [ ] The goal flag is visible and not buried in blocks or hidden behind UI.
- [ ] Pull and push a shape repeatedly, including rapid direction changes. Sparkles should be brief and should not remain on-screen or multiply after many moves.
- [ ] Finish a training level and check that the goal confetti plays once.
- [ ] Undo completion and complete the goal again. The confetti should reset and replay.
- [ ] Reset, load another level, and open a saved custom level. Check flag placement and lighting for each.
- [ ] Try Front, Left angle, and Right angle; check that new lighting and the flag remain readable.
- [ ] Check Invisible Touch and Classic Buttons. Move counts, best scores, undo, and level completion must match the previous build.
- [ ] Build and run the Swift Testing suite. Report actual counts and any compiler errors.
- [ ] Watch phone frame rate and temperature during repeated block pulls.

## Scope and integration

Checkpoint 24's character contact/falling visual problems are still deferred. This checkpoint makes no changes to `GameState.swift`, `CharacterActor.swift`, `CharacterMotion.swift`, or `GameCamera.swift`.

The draft PR for this checkpoint is based on the tested Checkpoint 26 stage history. GitHub's `main` did not yet include the Checkpoint 26 scenery and block animation when development started, so the PR to `main` also carries those earlier changes. Before merging, preserve any local Codex edits and verify the full diff.
