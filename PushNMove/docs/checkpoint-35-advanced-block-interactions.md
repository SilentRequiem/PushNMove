# Checkpoint 35: Advanced block interactions

## Interaction rules

- A front grip requires the character to stand exactly one depth step beyond
  the selected block face.
- A side grip requires at least one step of extension and contact with the
  exposed left or right face.
- A block can only move along its existing depth axis. The character moves
  with that face while maintaining the grip.
- A manually moved group cannot contain the block supporting the character.
- Pulling stops before the character loses footing. Pushing stops before the
  character enters another block.
- Facing away from the wall does not select a block surface.
- Connected blocks move as one group and must begin at a common depth.

The target representation records a block cell, explicit contact face, and
grab direction. This avoids inferring left and right contacts from camera
orientation and can later accept additional world-space approach directions.

## Development-level solutions

All featured movable blocks begin fully retracted.

- **47 — Around the Side:** pull the center block twice from the front,
  release, walk left, face right, grab its exposed side, pull once, release,
  then extend the right flag block twice, jump onto it, step inward, and walk
  back out to the flag.
- **48 — Side Push and Pull:** pull the center block twice, move to its left
  side, side-pull once, side-push once, release, and use the right flag block.
- **49 — Side by Side:** expose the connected blue pair from the front, move
  around its left edge, side-pull the pair to full depth, then finish at the
  right-hand flag block.
- **50 — No Room to Push:** expose the center block, approach its right side,
  observe the blocked inward step, move around to the open side, adjust the
  block, and finish on the right flag block.
- **51 — Gadget Side Route:** pull the center manhole block once to expose the
  opening, adjust it from the side, expose the matching upper opening, then
  return to the right flag block.

## Reset-switch reachability

Development levels 42–46 place their floor reset switch at depth 4. It is one
walk and one forward jump from the common depth-2 starting position, remains
inside the useful play area, and retains the existing jump-to-activate behavior.
