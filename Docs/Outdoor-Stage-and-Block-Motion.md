# Checkpoint 26: Outdoor Garden Stage and Smooth Block Motion

## Stage look

The game now has an original **toy-garden** outdoor setting, replacing the previous all-black scene. Its visuals are made entirely in RealityKit, with no downloaded textures or external artwork.

The `StageEnvironment` contains:

- A large pastel-blue backdrop, visible behind the wall from all camera modes
- Distant rounded green hills
- A warm yellow sun and soft white clouds
- A grass-covered floating playground platform
- Rounded trees to frame the puzzle without obscuring the block faces

This is intentionally a light, colorful presentation so the movable block shapes and character remain readable. The stage scales with the dimensions of the active puzzle.

**No new physics:** Scenery has no collision components. It does not affect player support, movement, the wall grid, grab reach, level completion, undo, or scoring.

## Smooth pull and push

Previously `GroupRenderer.sync` identified a visual shape by its pull depth. Every successful push/pull removed and replaced the mesh, making the block jump instantly to its new size.

In Checkpoint 26, a shape's identity is based on its grid position, color, and cell count, without including the pull depth. When the shape's depth changes:

1. Read its previous rendered depth and current transform.
2. Generate the new depth mesh and outline.
3. Initially scale the new mesh along its local Z-axis to match its previous visible length.
4. Ease the shape's Z-scale and Z-center to the new depth over **0.14 seconds**.
5. Leave the shape's back face anchored at the wall.

For interrupted animations, the next transition starts from the current visible scale and position. Input and collision are still immediate and use `GameState`'s final depth values. Only the visual mesh is eased.

If the region's membership changes, the renderer may still recreate the affected mesh rather than tween it. This is deliberate for this first iteration.

## How it interacts with earlier checkpoints

- **Invisible Touch** and Classic Buttons work unchanged.
- **Perspective Camera** shows the garden from Front, Left angle, and Right angle. Scenery is placed behind the board.
- **Character rendering:** Prior contact/fall visuals remain deferred and unresolved. This checkpoint is not an attempt to correct them.
- Custom levels use the same stage with dimensions derived from their width and height.

## Xcode and device verification

- [ ] Build the Checkpoint 26 branch with your current local character and camera changes preserved.
- [ ] Run all Swift tests. This stacked GitHub branch declares **156** tests, but the local suite may differ because of unpublished character fixes.
- [ ] Run Training 01 and confirm the black backdrop is replaced by blue sky and an outdoor toy-garden setting.
- [ ] Pull one block to depths 1, 2, and 3. The front should advance smoothly rather than teleport.
- [ ] Push it back three steps. Check that the rear face remains aligned with the wall.
- [ ] Try quick repeated pulls and pushes. No shape should disappear, flash, or grow unexpectedly.
- [ ] Use Undo and Reset; verify correct final block depth and outline.
- [ ] Change camera modes. Check grass and decorations remain behind the gameplay and do not hide the character.
- [ ] Check Training 02/03 and a wider custom level. The backdrop should still fill the screen.
- [ ] Compare gameplay move counts and pull-depth messages against the previous build; they must not change.
- [ ] Check iPhone performance while dragging continuously.

## Current integration status

Checkpoint 26 is a **stacked PR** based on the unmerged Checkpoint 25 camera branch. Your local Xcode project already has additional Checkpoint 24 character changes, so do not overwrite or reset your local work to test this branch. Preserve local commits and review merge conflicts before building.
