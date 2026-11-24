# Recovery of original Checkpoint 24 character fixes

This patch restores the **tested local code** from `checkpoint-25-integration`, supplied as `original-character-fixes.patch`. It is a selective recovery: character behavior is taken from the original patch, while newer gameplay presentation remains in place.

## What the original patch restores

- `CharacterActor.update` accepts `isAtReachableSurface` and `visualOffset`.
- When a block is reachable, `contactOffset` brings the actor toward the facing block by `BoardRenderer.blockSize * 0.76` on the corresponding axis.
- Push/pull updates the character transform immediately to match `GroupRenderer`'s immediate block state changes.
- A fall animates over 0.22 seconds with `.easeIn`, rather than using the ordinary 0.14-second ease-in-out movement.
- Falls display the root-stable Quaternius **Idle** clip instead of replaying Jump's vertical skeletal root motion.
- `ContentView` resets the landing visual offset before each action, and sets a `BoardRenderer.depthStep * 0.4` depth correction for front/back movement that results in falling. Lateral falls have zero correction.
- The landing offset resets when changing to a catalog level, starting an editor playtest, or loading a saved level.
- Landing offsets temporarily suspend reach contact until cleared on a subsequent action, just as in the tested local patch.

## Newer features retained deliberately

The source patch was generated against an earlier ContentView. Applying it wholesale would **remove** new features. This integration retains:

- `GoalFlag.sync`, including the working goal emblem and retractable pennant.
- `blockSparkleContact`, including the successful push/pull contact effects.
- Checkpoint 28 joystick and slower 0.26-second input repeat.
- Checkpoint 29 clean block-silhouette corner rails (from its base branch).
- Front/left/right camera modes and all existing level actions.
- Existing `GameState` collision, support, and push/pull rules.

The original patch did **not** add a 0.22-second walking tween. We intentionally keep the original working 0.14-second walk tween. Tune walking separately only after verifying this recovery in Xcode.

## Xcode QA

- [ ] Build and run the **188 declared Swift tests** (not executed by the GitHub integration).
- [ ] Confirm the Quaternius model and clips load from the recovered `QuaterniusHero_*.usdz` files in the app bundle.
- [ ] Approach a reachable block, grab using **Shoot_OneHanded**, and push/pull while checking for a visible gap.
- [ ] Check front and side grabs; no character-through-block visual clipping.
- [ ] Walk off a ledge in each direction. The character should fall without the Jump clip penetrating the landing surface.
- [ ] Check landing alignment and the next step after falling. No persistent contact offset.
- [ ] Check natural occlusion when moving behind a taller wall.
- [ ] Check Undo, Reset, camera switching, level loads and editor playtests.
- [ ] Confirm the goal emblem, pop-up flag, edge outlines and contact sparkles still work.

## Local safety

This PR does **not** include generated USDZ files or the user's uncommitted `project.pbxproj` and `Info.plist` settings. Save those locally before merging.

Do not use `git reset --hard` or `git clean`. The original GitHub Desktop stash contains the ten USDZ files, but if the files have already been recovered from Xcode's app bundle, leave the stash intact instead of popping it over existing copies.

The previous reconstruction PR #25 is superseded by this patch-based recovery.
