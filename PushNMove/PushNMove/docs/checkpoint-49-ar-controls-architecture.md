# CP49 — AR Controls and Board Positioning

Status: implemented in the integration branch; checkpoint commit is recorded in the batch progress document.

AR recommends the existing visible joystick and uses the existing continuous movement and airborne movement APIs. Action buttons expose jump, grab/release, push, pull, undo, reset, reposition, and exit. Placement taps are handled only before gameplay is locked, so placement and gameplay gestures cannot both mutate the puzzle.

The anchored board has bounded scale and rotation primitives through `ARBoardTransform`. Reposition removes the existing anchor and returns to surface scanning. The normal virtual camera preferences are unchanged. Controller input remains optional and is not presented as physical-hardware validated.
