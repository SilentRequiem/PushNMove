# Checkpoint 23: Invisible Split-Screen Touch Controls

This checkpoint implements the first of three planned touch layouts. It **reuses the same GameState action handling** and never changes the puzzle rules.

## Default controls

The control surface is transparent. There is no on-screen movement stick, jump button, or grab button.

| Finger gesture | Action |
| --- | --- |
| Drag left half upward | Walk toward the wall |
| Drag left half downward | Walk away from the wall |
| Drag left half left/right | Walk sideways |
| Keep dragging on left half | Repeat movement at a controlled pace |
| Brief tap on right half | Jump |
| Hold the right half for ~0.28 seconds | Grab an accessible block |
| While holding right, drag left half up/down | Push/pull the grabbed block |
| Release the right finger | Release the grabbed block |
| Cancel a touch (app/modal interruption) | Release grip and stop repeating movement |

The left and right fingers are tracked independently, even when one finger crosses the midpoint after touching down. Each finger's **starting region** determines its role.

The left control has an 18-point dead zone to reject accidental motion. The repeat interval is 0.17 seconds while held outside that zone. Short right taps allow up to 28 points of travel and must end before the 0.28-second hold threshold.

These are **prototype tuning values** that can be adjusted after device testing.

## Classic fallback

Open **Options → Controls → Classic Buttons (Testing)** to bring back the existing movement arrows and Grab/Release and Jump buttons. **Invisible Touch (Default)** is initially selected. The choice is stored in `@AppStorage` so it survives restarts.

Undo, Reset, and the menu remain available with either layout. This fallback is useful for accessibility, Xcode Simulator testing, and diagnosing touch issues.

## Checkpoint 28: Animated joystick

Options now includes **Animated Joystick + Buttons**. This third control mode has an animated mint joystick on the left and separate Jump / Grab buttons on the right. Grab toggles until Release is pressed, making push/pull possible without holding two fingers. It uses the same `PlayerAction` movement rules as the other modes. See [Animated Joystick Controls](Animated-Joystick-Controls.md) for layout, testing, and gesture details.

## Why the implementation uses UIKit

The implementation uses a transparent multi-touch-enabled `UIView` bridged through `UIViewRepresentable`. It receives `touchesBegan`, `touchesMoved`, `touchesEnded`, and `touchesCancelled`, tracking one finger on each side. The UIView dispatches standard `PlayerAction` values and has no dependency on how blocks are rendered.

The input timer handles the right-side hold threshold and continuous left-side movement. It is stopped when all touches end, a view disappears, or game menus disable touch input. A hold never becomes a jump on release.

See Apple's [multitouch UIKit guide](https://developer.apple.com/documentation/uikit/implementing-a-multi-touch-app).

## Device verification checklist

- [ ] Build in Xcode, then run the **137 Swift Testing** tests.
- [ ] In Training 01, drag on the left side in all four directions. No virtual stick or movement buttons should appear.
- [ ] Check left movement stops immediately when you lift your finger.
- [ ] Tap right briefly to jump. A long hold must **not** trigger a jump.
- [ ] Stand in grab range, hold right, then move left finger downward to pull and upward to push. Keep both fingers pressed concurrently.
- [ ] Release the right finger and confirm the block is no longer grabbed.
- [ ] Hold right out of reach, then release; no unwanted jump or stuck grab state.
- [ ] Open Levels, Editor, My Levels, and QR/file import. Touch input must not continue moving the player behind sheets.
- [ ] Change Options → Controls to Classic Buttons, test the old buttons, then switch back. Relaunch and check the selection is remembered.
- [ ] Test both portrait and landscape on a real device, particularly the placement of Undo/Reset and the upper menus.

## Deferred work

Checkpoint 28 implements the animated visible stick and two action buttons. Tap-to-move pathfinding, controller remapping, and additional accessibility switches remain future work.

Checkpoint 25 added a **Perspective / Camera View** button to inspect block depth from the front, left, or right. It switches viewpoints without changing the puzzle state or touch direction mapping.

**Known testing limit:** Unit tests cover touch direction classification, thresholds, and timing decisions. The true multi-finger interaction and UIKit/SwiftUI hit testing need a physical-device check.
