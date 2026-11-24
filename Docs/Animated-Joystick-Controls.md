# Checkpoint 28: Animated Joystick and Action Buttons

Checkpoint 28 introduces a third selectable iPhone control scheme that keeps the existing four-direction puzzle rules intact.

## Enable

Open **Options → Controls → Animated Joystick + Buttons**.

The saved choice uses the existing `PushNMove.controlMode.v1` setting. The earlier `invisible` and `buttons` values are unchanged.

## Controls

- **Left joystick:** touch and drag the mint thumb to move toward/away from the wall or side-to-side. Motion follows the strongest directional axis and repeats every 0.17 seconds while held beyond the 18-point dead zone. The thumb is limited to 36 points of travel and springs back on release.
- **Jump:** right-side button performs the existing jump action.
- **Grab / Release:** right-side toggle button grabs a block in reach, stays active while you use the joystick to push or pull, and releases on the next press. You do not need to keep a second finger held down.
- **Undo, Reset, Perspective and Options:** the existing HUD buttons remain available.

The joystick is a UIKit view embedded in SwiftUI. Its drawing and touch handling are local to its own 136-by-136-point area. The Jump and Grab buttons use SwiftUI. Because they are separate views, they can be used without changing the existing Invisible Touch surface.

## Gameplay rules and fallbacks

All joystick actions call `performAction(.move(direction))`, and the Jump/Grab buttons dispatch the same `PlayerAction` values as Classic Buttons. **Nothing in `GameState`, collision, block depth, scoring, saved levels, camera placement, or character animations changes.**

Options still supports:

1. **Invisible Touch (Default)** with left/right gesture zones and right-finger hold.
2. **Animated Joystick + Buttons** with visible stick and toggle grip.
3. **Classic Buttons (Testing)** with on-screen arrows, Grab, and Jump.

Switching modes while a joystick is held stops the repeat timer, clears movement, and returns the thumb to its center. Opening sheets temporarily disables the joystick. The saved control setting persists across relaunches.

## Xcode acceptance

- [ ] Build and run the complete Swift Testing suite. This branch declares **170 tests** before any local unpublished additions.
- [ ] Check Options shows three modes and preserves the selected mode after relaunch.
- [ ] Move the joystick up, down, left and right. The character must take the same grid steps as Invisible Touch.
- [ ] Hold a direction and confirm repeat movement; release and confirm it stops immediately.
- [ ] Move the thumb diagonally; the dominant axis should win without diagonal grid movement.
- [ ] Open the Levels, Editor, My Levels and import sheets while holding a direction. No movement should continue behind a sheet.
- [ ] Grab a reachable block, drag the joystick away to pull three times and toward the wall to push back, then Release.
- [ ] Check Jump while not grabbing, and confirm Classic and Invisible Touch still work.
- [ ] Test the joystick in portrait and landscape. Check it does not block Undo, Reset, the camera switch, or menus.
- [ ] Check the thumb springs back smoothly on release and there are no stuck actions after switching control modes.

## Deferred

360-degree free movement and diagonal movement would require changes to player-state representation, collision, and ledge-support logic. This joystick deliberately stays on the stable four-direction game rules. A future checkpoint can prototype analog movement separately without risking the current tested baseline.
