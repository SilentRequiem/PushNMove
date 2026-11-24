# Checkpoint 29: Goal Block Reveal

## Gameplay presentation

A goal attached to an occupied wall block now has two original visual elements:

- A compact yellow-and-teal **goal emblem** on the front face of the goal block
- A small mint **pennant flag** hidden within that block until it is pulled outward

At **pull depth 0**, the front emblem is visible and the flag is tucked inside the block. When the block moves out to depth 1, 2, or 3, the flag rises above its top edge and remains attached to the **leading face** as the block extends farther. If the player pushes it all the way back in, the flag retracts again.

The symbol and flag move smoothly with the changed block depth over the existing 0.14-second block tween. The flag's reveal/retract animation lasts 0.23 seconds. This is all original procedural RealityKit geometry: no externally sourced models, textures, or UI symbols.

## How the correct block is found

The authored `LevelGoal(column:depth:elevation:)` identifies the goal's column and elevation. The **raised flag's actual finish depth** now follows the goal block's current pull depth, rather than using the original authored `goal.depth`. For a goal at elevation 1 or higher, the presentation locates the occupied wall cell **immediately below that elevation**:

```swift
let cellRow = level.height - goal.elevation
```

Only an occupied cell gets the new badge/retractable flag. A ground-level or unsupported goal continues to use the prior free-standing flag marker.

The block visual's front edge is always read from the actual current cell depth using `BoardRenderer.frontZ(for: cell.pullDepth)`. It does **not** use the fixed `goal.depth` to position the emblem. This prevents the flag from remaining behind when a block gets pulled farther outward than the initial goal depth.

## Implementation

- `GoalFlag.make(for:in:)`: constructs the small badge and hidden flag on an occupied goal block
- `GoalFlag.sync(_:for:in:)`: notices changes in the block's actual pull depth, moves the badge to the outer face, and raises or lowers the flag with a visual-only animation
- `ContentView`: calls `GoalFlag.sync` as part of the existing RealityKit update pass before updating the win confetti

`GameState` and `LevelGoal` now share the live goal-block cell lookup with `GoalFlag`. A hidden flag at pull depth 0 cannot be collected. Once raised, the character must **walk into the column, elevation, and outward depth of the flag** to finish. Simply jumping or landing on the supporting block, or standing behind the flag, no longer finishes the level. Undo and Reset restore the win-trigger state. Block collision, block-grab rules, level formats, and QR sharing are unchanged. The existing victory-confetti effect remains on the flag.

## Verification in Xcode

- [ ] Build and run all Swift tests. **195 declared** on this integration branch; local count may differ
- [ ] Open a training level containing an occupied goal block. The face emblem is visible while retracted; the flag is not hovering above the wall
- [ ] Pull the goal block outward once. The flag rises above its top, while the front emblem stays attached to the outward face
- [ ] Continue pulling to depths 2 and 3 where permitted. The emblem and flag remain on the **outermost** face rather than staying at depth 1
- [ ] Push all the way back to depth 0. The flag retracts without losing the emblem
- [ ] Undo a pull and then redo it manually. The flag should track the restored depth
- [ ] Switch Front, Left angle, Right angle. The flag must be readable and not buried inside geometry
- [ ] Move an unrelated block. The goal symbol and flag should not jump
- [ ] Jump or land directly onto the extended goal block. It should not finish the level merely because the player arrived on the block
- [ ] Walk behind an extended flag at pull depth 2 or 3. The old depth-1 goal position must not finish the level
- [ ] Walk forward or sideways **to the flag at the block's current outer depth**. The level should finish and show the existing completion particles
- [ ] Undo the finishing walk, then return to the flag. Reset must clear the collected state
- [ ] Open a custom level. For unsupported or ground goals, the original standalone flag remains visible
- [ ] Verify the recently fixed character animation/collision, contact sparkles, slower movement, and depth outlines are unaffected

The original retractable-flag visuals were verified in Xcode. The new **walk-to-flag win rule** is a separate gameplay fix and still needs Xcode test and visual verification.
