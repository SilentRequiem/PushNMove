# Checkpoint 31: deliberate walking cadence

## Motivation

After Checkpoint 30, the character still felt too fast, even with the previous 0.26-second repeat interval. Walking between grid cells used a quick 0.14-second transition. Moving the joystick or touch direction back and forth immediately emitted additional steps, bypassing the repeat interval.

The original Pushmo's exact step interval was **not measured**, so these are intentionally tunable starting values, not an exact reproduction.

## Tuned values

| Component | Previous | This checkpoint |
| --- | --- | --- |
| Repeated grid step, invisible touch and joystick | 0.26 seconds | **0.40 seconds** |
| Visible character walk tween | 0.14 seconds | **0.30 seconds** |
| Reset to resting pose after a walk | 0.32 seconds | **0.48 seconds** |
| Jump and fall visual tween | 0.22 seconds | **unchanged** |
| Other visual pose reset | 0.32 seconds | **unchanged** |
| Grip, jump, collision, and push/pull rules | original | **unchanged** |

A continuous held direction now produces approximately **2.5 steps/second**, compared with approximately **3.85 steps/second** previously. Both inputs emit their first step immediately, then rate-limit subsequent steps **even when the held direction changes rapidly**. Releasing the movement finger resets the cooldown for the next gesture.

This applies to the held-movement side of invisible touch and to the animated joystick. The classic manual arrow buttons still perform one action per tap. When a player is actively grabbing a block, holding the movement direction also uses the shared slower repeat interval. Successful block push/pull presentation stays synchronized immediately with the logical block update.

## Regression checks

- [ ] Run all **198 declared Swift tests** in Xcode
- [ ] Hold the invisible left movement zone: steps should repeat at roughly 0.40-second intervals with the Walk loop staying visible
- [ ] Hold the animated joystick: repeat cadence should match invisible touch
- [ ] Flick the direction rapidly while continuing to hold: there should be no burst of extra steps
- [ ] Release and press again: the next first step should respond promptly
- [ ] Step once using classic arrow buttons: each tap still produces a single move
- [ ] Grab and push/pull: movement rules, attachment, collision feedback, and character contact should remain correct
- [ ] Jump/fall onto and off blocks: previous animation and landing fixes should remain correct
- [ ] Pull the goal block and **walk to the visible flag**, not behind it: Checkpoint 30 win condition should still work
- [ ] Switch camera modes, Undo/Reset and load another level: no held input should remain active

The values are a starting point for playtesting. If it feels too sluggish, try 0.35-0.37 seconds for held repeat while keeping one immediate step per fresh gesture.
