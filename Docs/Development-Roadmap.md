# Push N' Move development roadmap

Status updated November 22, 2026. These are planned milestones, not promises of a release date. Control, visual and gameplay milestones may be prioritized ahead of VR even though their checkpoint numbers were added later.

## Completed or demonstrated
- Three original training levels, climbing/pull/push physics, Undo, Reset, and move-based scores
- Touch level editor, color tools, Undo/Redo, larger boards up to 16×16, zoom and pan
- On-device saved levels and QR code generation/import
- Direct iPhone Camera links and automatic in-app QR detection have been demonstrated by the developer; PR #6 is a separate draft until merged

## Checkpoint 19: Personalization and opt-in feedback (in review)
- Author display name (never assume a real name)
- Creator-assigned difficulty from 1 to 5 stars, distinguished from any future community rating
- Creator preference: Allow others to remix
- Imported levels marked "do not remix" are not offered for editing inside the app. This is an honor-system preference, not DRM
- PNM2 QR data carries these fields; legacy PNM1 remains importable
- **All haptics OFF by default**, each with its own setting under Options:
  - Heavy rumble for a successful pull to maximum extension or push fully into the wall
  - Light movement feedback
  - Light menu feedback
  - Editor interaction feedback
  - Level completion feedback
- User confirmed the Checkpoint 19 features and tests working on November 22, 2026; PR #7 remains a draft until merged.

## Checkpoint 20: AirDrop and file-based transfer
- iOS Share already offers AirDrop for QR images and level links when available
- Add an explicit offline level-file export/import, so AirDrop recipients can open the saved level directly
- Register a document type/UTType if supported and test receiver behavior, file validation, and backward compatibility

## Checkpoint 21: Automatic level solvability
- Begin with a deterministic search over the actual GameState rules (BFS/A* with state hashing and resource limits)
- Show three outcomes: solvable, provably unsolvable within complete search, or not determined within limits
- Don't label a time-limited search as "unsolvable"
- Add optional AI assistance for suggested changes or hints **after** the reliable search; AI alone cannot prove solvability
- Keep the first prototype local/offline and test against known solvable and impossible training cases

## Checkpoint 22: More creator and discovery features
- Polished level-card previews, author names, difficulty stars, and QR design
- Consider optional user ratings distinct from creator-assigned difficulty
- Remix attribution and an explicit "based on" label when permitted

## Checkpoint 23: VR feasibility
- Evaluate a spatial or immersive experience on compatible hardware, starting with a prototype
- Keep the iPhone landscape experience usable and separate
- Decide supported headset/platform before implementing an immersive renderer or controller interactions

## Checkpoint 24: Selectable gameplay control schemes (high priority)
Replace hard-coded gameplay buttons with a single input-to-action interface, so every control layout sends consistent commands to the same validated GameState rules. **Keep the existing buttons as the default until the new schemes pass tests.** Save the selected scheme in Options and allow switching during play, without changing editor drawing gestures.

### Mode A: Invisible split-touch controls
- No on-screen joystick or action buttons during gameplay. The **left half** is a directional touch surface: drag a finger left/right/forward/backward to move the character in grid steps, with a configurable dead zone and repeat speed.
- **Right-side short tap:** jump. **Right-side touch-and-hold:** enter grab state when standing in reach of a movable block; releasing the touch releases the grab. Use a deliberate hold threshold to prevent accidental jumps.
- **While grabbing, left-side forward/backward drag pushes or pulls the held block** instead of ordinary walking; block movements obey all collision, support, depth-limit and group rules. Side approaches and moving around blocks must behave consistently.
- Support two simultaneous touches (left movement plus right grab). Keep Undo/Reset/Pause reachable in a small options or pause overlay, with an optional temporary hint overlay for learning the gestures.
- Do not interpret a grab as an immediate push/pull. The player must **grab first and then move** toward or away from the block.

### Mode B: Tap-to-move with a contextual action button
- A mobile gesture scheme inspired by Dragalia Lost's touch-first design, **customized to the requested tap-to-destination behavior**, rather than claiming it duplicates that game's exact controls.
- Tap a reachable location to calculate a safe walking path and animate movement there. Never teleport, cross blocked cells or bypass existing climbing rules.
- Show one context-sensitive action button: **Jump**, **Grab**, or **Release**, based on proximity and held state. When holding a block, tapping a reachable push/pull direction requests a validated block movement.
- Provide clear feedback when a tapped destination is unreachable, a target needs a jump, or the action requires a grab. Allow tapping to stop an active path.

### Mode C: Animated virtual joystick and action buttons
- A visible, floating or fixed thumbstick with **Genshin Impact-inspired layout** and **Mupen64Plus-style responsive thumb animation**. Use original artwork and code.
- Joystick thumb follows drag direction, optionally tilts/scales at the edge, and springs smoothly to center on release. Directional movement feeds the same grid-action system.
- Separate Jump and Grab/Release buttons. Grab + joystick forward/back controls pushing/pulling. Keep accessible Undo/Reset/Pause controls.
- Add optional joystick position, size, opacity, left-handed mode, and animation settings.

### Shared controls and Options requirements
- **Options → Controls → Control Scheme** contains a preview and description for each scheme. Selection persists across launches; switches do not erase level progress.
- Provide a brief first-use control tutorial and a way to restore the legacy button controls.
- Input priority: game interaction only; UI overlays, pause menus and the level editor must not trigger movement. Define gesture cancellation, multitouch ownership, long-press threshold and conflict resolution.
- Add an abstraction for movement, jump, grab, release and deliberate push/pull so touch, controller and keyboard inputs follow the same rules.
- Test all schemes on a physical iPhone, including accidental taps, multitouch, latency, UI scaling and accessibility. Haptics continue to default OFF independently of control choice.

## Checkpoint 25: Playable character, animated world and vibrant art (high priority)
- Replace the temporary orange sphere with an **original playable character** with distinct silhouette, readable facing direction and proper hitbox/foot placement.
- Build animation states: idle, walking/running, turning, jumping, landing, climbing, hanging/grabbing, pushing, pulling, falling, celebrating and releasing a block.
- Animate the world: smooth block extension/retraction, connected group motion, subtle easing, impact cues, animated switches/teleports and completion transitions while keeping game logic deterministic.
- Replace the temporary mint goal sphere with an **original 3D flag model** with a pole, cloth/flag waving animation, readable placement and completion reaction.
- Make the environments vibrant: custom materials, lighting, background scenery, shadows, outlines, cohesive UI color palette and strong depth cues. Respect color blindness, high contrast, and Reduce Motion settings.
- Performance check across 3×2 through 16×16 levels; keep block meshes and animations efficient in RealityKit. Design assets originally rather than copying Nintendo character or scenery models.
- Prototype art and motion in a small separate scene before replacing the main gameplay entities.

## Checkpoint 26: Remaining Pushmo-inspired puzzle mechanics (high priority)
The existing prototype already implements connected colored blocks, up-to-three-depth pulling, pushing, basic jumps/climbing and support, goal completion, Undo and Reset. Extend the **original Push N' Move rule system** with the remaining mechanics inspired by Pushmo (3DS) and Pushmo World (Wii U), rather than importing copyrighted game content.

- **Explicit grab state** for each control mode: approach, grab, hold, move toward/away to push/pull, then release; preserve safe-footing/collision checks. Improve moving along exposed block sides and interactions while standing on or beside a group.
- **Color pullout switches** that extend all matching-color groups to their defined maximum when activated.
- **Color pushback switches** that retract matching-color blocks, using consistent collision/support rules.
- **Paired manholes / portals** for moving between matching entrances where the exit is unobstructed.
- **In-level reset switch** as a physical gameplay object, distinct from the pause-menu Reset command.
- Evaluate advanced puzzles with linked/opposing block movement or other gadget combinations only after the core gadget rules are stable.
- Extend the level editor, saved-level format and QR/file format to place, validate, save and import each gadget. Version new data carefully so old PNM1/PNM2 puzzles continue working.
- Add teaching levels for each mechanic, then combination levels. Ensure the future solvability engine includes these same mechanics and does not incorrectly mark gadget levels unsolvable.
- Test boundary cases: maximum depth, unsupported players, occupied portals, simultaneous group interactions, Undo/Reset and goal completion after gadget use.

Reference behavior, not assets or source code:
- [Nintendo Pushmo (3DS) manual](https://csassets.nintendo.com/noaext/image/private/t_KA_PDF/manual-3DS-pushmo-en?_a=DATAg1AAZAA0)
- [Pushmo World mechanics review](https://www.nintendolife.com/reviews/wiiu-eshop/pushmo_world)

## Suggested development order after Checkpoint 19
1. Checkpoint 20: native level-file/AirDrop exchange.
2. Checkpoint 24: shared input layer and all three selectable control schemes, initially behind an Options setting.
3. Checkpoint 25: visible character, flag, vibrant environments and animation, integrated with new action states.
4. Checkpoint 26: grab-and-move rules and missing puzzle gadgets.
5. Checkpoint 21: complete solvability search once the full mechanics are represented, then optional AI hints.
6. Checkpoint 22: polished creator pages, level cards and ratings.
7. Checkpoint 23: VR feasibility and immersive prototype, after the core mobile game is reliable.

## Later polish
- Additional character outfits and environment themes after the original character and core animations are complete
- Level previews, accessibility, contrast and performance optimizations
- Image-to-pixel-level import as a creator aid
- Further gameplay levels and playtesting

Every checkpoint should get a review branch, tests, real-device interaction checks where necessary, and a merge only after verification.
