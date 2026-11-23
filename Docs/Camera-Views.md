# Checkpoint 25: Perspective Camera Views

Checkpoint 25 adds a dedicated **Perspective** button to the gameplay controls. This makes the front and sides of pulled blocks easier to inspect without modifying the puzzle.

## Controls

The button appears next to the bottom HUD, close to Undo and Reset. Each press cycles through:

1. **Front:** the usual nearly straight-on view
2. **Left angle:** a view from the left, slightly elevated
3. **Right angle:** a view from the right, slightly elevated
4. **Front:** return to the default camera

The current view is shown below the icon. A camera transition takes about 0.32 seconds. Switching to another level returns to Front.

## Implementation

- `Game/GameCamera.swift` owns the view presets, board-relative camera distance, and transitions.
- `ContentView.swift` owns only the selected camera mode and its button. The existing `RealityView` camera entity remains in the scene.
- The camera is moved only when the selected mode changes, so movement and animation updates cannot restart the transition.
- Level geometry and world-space camera positions are unchanged by camera interactions.

**What never changes:** `GameState`, block positions, movement directions, touch-zone assignments, collision, footing, scoring, game history, and saved levels. Left drag still means world-left or world-right even if the camera is showing the opposite side.

## Manual checks

- [ ] Open Training 01. Press Perspective three times: Front → Left → Right → Front.
- [ ] Pull a block outward, switch views, and confirm the block's exposed face becomes easier to judge.
- [ ] While holding a block, cycle views. The character must not release the grip or add to the move count.
- [ ] Try a jump and a fall in an angled view. The camera must not alter the outcome.
- [ ] Try both Invisible Touch and Classic Buttons. The camera button must remain accessible.
- [ ] Load a different training level and a custom level. The camera returns to Front.
- [ ] Check landscape and portrait layouts for button overlap with other controls.
- [ ] Build and run all existing Swift Testing tests plus four camera-mode tests.

## Existing character-rendering issue

Checkpoint 24's character contact, falling, and occlusion visuals remain unresolved. The user's last local Xcode run passed 151 tests, but those local character adjustments have not all been incorporated into GitHub's `main` branch. **Checkpoint 25 does not claim to fix those visuals.** It is intentionally a separate camera-only feature and must be integrated carefully with the local Xcode changes.

Future enhancements could include camera zoom, character-following inspection, and camera control preferences, after basic view cycling has been tested.
