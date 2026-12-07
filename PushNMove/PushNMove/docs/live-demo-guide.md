# PushNMove AI-03.3 Live Demo Guide

## Primary flow

1. Open Image Puzzle Generator and select Smart Generation.
2. Choose a bundled photograph from the offline Photographs menu, import from Photos, or capture a new image with the camera.
3. Review the upright original preview and the actual Vision concepts and confidences.
4. Select the intended concept, or enter a manual correction when recognition is uncertain.
5. Generate a variation at the default 12×12 resolution; use Pixel Art Mode for faithful pixel conversion.
6. Review the generated artwork, palette, structural status, and solver verification separately.
7. Use Play Puzzle, Watch Solution, Open in Editor, or Regenerate Variation only when the displayed status supports that action.

The camera path uses the same normalized image buffer as Photos and file import. No live network connection is needed for bundled demonstrations.

## Recommended comparisons

For the detailed flower-garden photograph, show Pixel Art Mode beside Smart Generation. Pixel Art Mode demonstrates direct sampling and may preserve photographic texture; Smart Generation should show a larger flower-inspired composition using observed pink, yellow, and green RGB colors. Do not claim a puzzle is solvable until the authoritative verifier reports a solution.

Recommended additional examples are the cat-garden photograph and butterfly-on-flower photograph. They demonstrate subject selection when several concepts are plausible.

## RGB editor demonstration

Open a generated draft in the editor. Use the ColorPicker to choose an opaque custom color, paint a region, use the eyedropper, and playtest. Native export preserves the dynamic palette. QR export uses version 5 when needed and keeps value 15 reserved for empty cells; if the compact QR limit is exceeded, use native .pnm sharing.

## Reporting discipline

Record actual Vision labels, returned confidence values, orientation result, dimensions, colors used, group count, structural validation, solver result, action count, and duration. Simulator recognition is not physical-device evidence. The current checkpoint does not claim presentation readiness until three real-photo examples have independently verified solutions and Watch Solution playback on the target device.

## Unified AI flow

1. Choose Create Manually, Create from Image, or Create from Text.
2. For text, try “A purple butterfly with blue wings”; on unsupported devices confirm the Procedural Text Generation label.
3. Review the generated preview, verification state, and estimated difficulty before accepting it.
4. Open Smart Edit, propose a recolor or symmetry change, compare original and proposed drafts, then accept or reject.
5. During gameplay, request a directional, specific, or exact hint. Hints are derived from a verified local route and are invalidated by state changes.
6. Save, reopen, play, and verify both native and QR sharing without changing player progress.

Record the actual generation provenance, verification state, estimated difficulty, elapsed time, and availability summary. Foundation Models and physical-device Vision validation are environment-dependent; do not substitute simulator output for device evidence.

## Batch 2 live checks

1. Open a campaign level, Controls & Accessibility, and Physical Controller.
2. Open the custom editor and exercise selection, bounded transform, symmetry, custom RGB, and gadget inspection.
3. Run solvability analysis and open the reusable level preview.
4. In Create from Text, enter short and long prompts in landscape; use the keyboard Done action or submit key before Generate.

A simulator without a physical controller validates only the settings and deterministic semantic mapping. Bluetooth pairing, held-input cancellation, haptics, actual Foundation Models responses, and full preview/detail-screen integration remain manual checks.

## Batch 3 AR demonstration

1. Open any current campaign, saved, imported, or generated puzzle and choose **Play in AR**.
2. On a compatible iPhone, grant camera access, scan a stationary tabletop or floor, and tap the horizontal-surface reticle to place the board.
3. Confirm placement, use the visible joystick to move, and use Jump, Grab, Push, Pull, Undo, and Reset. These actions call the existing `GameState`.
4. Choose Adjust to enter placement mode; pinch to resize and rotate the board, then lock placement. Reposition returns to scanning without changing logical puzzle coordinates.
5. Demonstrate tracking recovery, rewind, and Exit AR. Repeat with an AI-generated puzzle after it has been accepted by the existing generation workflow.

The Simulator displays an explicit non-camera fallback and cannot establish real plane detection, camera permission behavior, or physical AR playability. The physical checklist remains: place, resize/rotate, movement, jump, grab/push/pull, gadgets, rewind, goal completion, reposition, and return to normal mode.
