# Character animation and contact regression restoration

This work protects the character fixes that were previously tested in Xcode but were not fully represented in the shared repository. It is a reconstruction from the previously verified gameplay behavior, **not a byte-for-byte recovery of uncommitted local code**.

## Previously stable behavior

- The optional Quaternius character continues to use the same **Idle** reference for height and ground alignment across its separate USDZ animation clips
- **Shoot_OneHanded** remains the preferred grab animation, with **PickUp** as fallback
- **Walk** is used for ordinary horizontal steps, **Jump** for deliberate jumps, **Walk_Carry** for successful push/pull, and **Idle** for short falls
- The actor approaches a block as soon as the block is in interaction range, including before Grab, during successful pushes/pulls, and after settling on a reachable surface
- The reach limit for front contact is `BoardRenderer.blockSize * 0.76`; side contact remains on the correct exposed face and keeps the character outside the block
- Push/pull actor transforms synchronize immediately with the updated block state, avoiding a visible character-versus-block movement gap
- Falls place the actor on the new horizontal/depth plane before animating the vertical drop over 0.12 seconds, reducing clipping through walls and platforms
- Ordinary walking gets a 0.22-second visual tween, fitting the slower 0.26-second held input cadence
- No special forced render ordering is introduced: depth-aware RealityKit occlusion remains intact when the player moves behind a wall

## Code ownership

Only **visual** presentation changed:

- `Game/CharacterActor.swift`: visual contact position, render cadence, and fall handling
- `Game/CharacterMotion.swift`: return to stable Idle animation for falling while keeping the existing pose choices and clip priorities
- `ContentView.swift`: pass the current reachable grid cell to `CharacterActor.make` and `CharacterActor.update`
- `PushNMoveTests.swift`: regression coverage

There are **no** changes to `GameState.swift`, the level rules, collision detection, support logic, grab limits, Undo, stage geometry, goal-marker reveal, or saved level format. No character model files are added or changed by this patch.

## Xcode validation

- [ ] Build and run all **193 declared tests** (the local project may have additional unpublished tests)
- [ ] Confirm that the recovered `QuaterniusHero_*.usdz` files are in the **app target** and that the Quaternius model appears rather than the fallback
- [ ] Approach a retracted block. The character should visually move into reachable contact **before** pressing Grab
- [ ] Grab, pull three times where permitted, then push back in. Hands should remain visually close to the active block face with no gap or clipping
- [ ] Grab a block from the **left and right** sides. The character should be outside the side face, not inside the block
- [ ] Walk along a wall, then walk off a ledge. Watch that the actor drops vertically without traveling diagonally through geometry
- [ ] Jump onto a ledge. The jump clip should still play and the actor should land at the correct logical surface
- [ ] Check occlusion from Front, Left angle and Right angle. The character should remain visible when in front of a wall, and be naturally hidden when behind it
- [ ] Confirm the block outlines have no middle rails, contact sparkles appear at the grab position, and the goal flag still emerges correctly
- [ ] Check a failed pull and a supporting-block move: collision/support rules must still reject the move and the character must not play a success animation
- [ ] Check Undo, Reset, level changes, and switching control modes. The actor should never remain stuck in a pose or offset

## Recover the exact previous local version if available

This reconstruction is not guaranteed identical to the old local working implementation. The machine may still have that version in the `checkpoint-25-integration` branch or a reflog commit, which should be preferred for an exact restoration.

From the repository root, **read only**:

```bash
git log --all --oneline -- PushNMove/PushNMove/Game/CharacterActor.swift
git diff main checkpoint-25-integration -- PushNMove/PushNMove/Game/CharacterActor.swift PushNMove/PushNMove/Game/CharacterMotion.swift PushNMove/PushNMove/Game/BoardRenderer.swift PushNMove/PushNMove/ContentView.swift
git reflog --all --oneline -30
```

Review the actual diff before cherry-picking old commits or merging this branch. Never reset, clean or overwrite local assets simply to make a merge succeed.
