# Checkpoint 24: Character and Animation Foundation

## Selected asset and license

**Pack:** [Ultimate Animated Character Pack (November 2019)](https://quaternius.com/packs/ultimatedanimatedcharacter) by Quaternius.

**Selected starting character:** `Casual2_Male`. This is a placeholder choice we can change later, not the final character design.

The uploaded ZIP has `glTF/Casual2_Male.gltf`, `FBX/Casual2_Male.fbx`, `Blends/Casual2_Male.blend`, and `License.txt`. I inspected the embedded glTF metadata:

- 23 rig joints and 6 mesh primitives.
- 17 animation clips: Death, Defeat, Idle, Jump, PickUp, Punch, RecieveHit, Roll, Run, Run_Carry, Shoot_OneHanded, SitDown, StandUp, SwordSlash, Victory, Walk, Walk_Carry.
- The glTF has its binary data embedded, so a single `.gltf` can be imported into Blender without additional buffer files.
- Its license file declares **CC0 1.0 Universal**, allowing use and adaptation in the published app. Credit is optional, but we will credit Quaternius.

## How RealityKit uses this character

The Swift gameplay remains grid based. `CharacterMotion.swift` chooses an appropriate visual pose from successful actions. `CharacterActor.swift` places, orients, scales and animates the model. Character animations never decide whether an action is allowed.

**Asset loading priority:**

1. If a combined `QuaterniusHero.usdz` exists in the app bundle, load it and select animations by their names.
2. Otherwise, use separate `QuaterniusHero_Idle.usdz`, `QuaterniusHero_Walk.usdz`, etc., from Blender. RealityKit swaps the active visual, since each file has one baked animation.
3. If no USDZ assets are bundled, draw an original small humanoid with basic arm/leg poses so Xcode still builds.

The individually exported USDZ variants are a prototype integration technique. They load separate meshes/skeletons, so they cost more memory than a single shared character rig. We can optimize with a Reality Composer Pro animation library after the animation set works on-device.

**Sizing correction:** Every variant now uses one shared visual scale and offset calculated from the Idle model. This keeps the actor's size and feet-to-ground alignment consistent when switching between clips. The target rendered size is intentionally smaller than the early Checkpoint 24 build; verify the final scale and footing visually on-device.

**Temporary visual mapping:**

| Game pose | Quaternius clip |
| --- | --- |
| Idle | Idle |
| Walk | Walk |
| Jump and Fall | Jump |
| Grab | Shoot_OneHanded (fallback: PickUp) |
| Push and Pull | Walk_Carry |
| Land | StandUp |
| Win | Victory |

Dedicated push, pull, fall and landing clips may need custom animation or editing later. The pack does not include all of them. The current mapping is a starting point.

## Convert selected glTF animations to USDZ on your Mac

Xcode/RealityKit cannot render FBX or glTF directly as an entity. Blender can export USDZ, but its USD workflow does not necessarily pack all separate character actions into a single named library. For that reason the repository contains a Blender exporter that creates **one USDZ for each selected clip**.

1. Install a current version of [Blender](https://www.blender.org/download/) if needed.
2. Extract your Quaternius ZIP to a convenient directory.
3. Open Terminal in your `PushNMoveProject` repository root (the folder containing `tools/`). Confirm `ls tools/export_quaternius_blender.py` finds the script. Fetch or merge the latest repository changes if the script isn't present locally.
4. Find the extracted model: `find "$HOME/Downloads" -name Casual2_Male.gltf -print`. Extract the original pack ZIP first if necessary.
5. Run Blender from its installed location. For example, with the custom Mac installation used for this project:

```bash
BLENDER="/Users/CSCswift/Desktop/Personal Apps/Blender.app/Contents/MacOS/Blender"
CHARACTER="$(find "$HOME/Downloads" -name 'Casual2_Male.gltf' -print -quit)"

if [[ ! -f "$PWD/tools/export_quaternius_blender.py" ]]; then
  echo "Run this from the PushNMoveProject repository root."
elif [[ ! -f "$CHARACTER" ]]; then
  echo "Extract the ZIP and locate Casual2_Male.gltf first."
else
  "$BLENDER" --background \
    --python "$PWD/tools/export_quaternius_blender.py" -- \
    "$CHARACTER" \
    "$PWD/PushNMove/PushNMove"
fi
```

**Avoid running the relative `tools/` path from `~`.** Blender interprets it relative to your current working directory, not the Xcode project. The sample above uses `$PWD` for absolute paths. Replace `BLENDER` with your installation's path if needed.

6. The exporter should create `QuaterniusHero_Idle.usdz`, `QuaterniusHero_Walk.usdz`, `QuaterniusHero_Jump.usdz`, `QuaterniusHero_PickUp.usdz`, **`QuaterniusHero_Shoot_OneHanded.usdz`**, `QuaterniusHero_Walk_Carry.usdz`, `QuaterniusHero_Run.usdz`, `QuaterniusHero_Run_Carry.usdz`, `QuaterniusHero_StandUp.usdz`, and `QuaterniusHero_Victory.usdz` in the app source folder.

   **Already exported the other clips?** Pull the updated `tools/export_quaternius_blender.py` and rerun the same command. The exporter will overwrite those variants and create the new `QuaterniusHero_Shoot_OneHanded.usdz` file. You don't need to download the character pack again.
7. Open `PushNMove/PushNMove.xcodeproj` and check that the generated USDZ files appear in the app target and are included in **Build Phases → Copy Bundle Resources**.
8. Press **Cmd + B**, then run the app on your iPhone. The code-generated fallback will be used if the USDZ assets aren't found.
9. Inspect the export in **Reality Composer Pro** if the character is invisible, incorrectly oriented, distorted, or missing animation. USD skeleton export compatibility varies with Blender and Xcode versions.

The generated USDZ files can be committed to this independent repo under the pack's CC0 terms after verifying the files on the iPhone. Check file sizes before committing. Don't commit the original 74 MB ZIP just to use one character.

**Conversion status (November 23, 2026):** The Blender export was successfully run on macOS with Blender 5.2.3, and the resulting USDZ files were placed in the local Xcode project. Rendering, skeletal playback, target membership, and on-device performance still need verification. A successful USDZ export alone does not guarantee animations work in RealityKit.

See Apple [RealityKit animation resources](https://developer.apple.com/documentation/realitykit/animationresource), [Loading entities from a file](https://developer.apple.com/documentation/realitykit/loading-entities-from-a-file), and [Creating USD files for Apple devices](https://developer.apple.com/documentation/usd/creating-usd-files-for-apple-devices).

## Device verification checklist

- [ ] Run the updated **146 declared Swift tests**; report compilation or test failures.
- [ ] The orange sphere is replaced by a humanoid, even without the USDZ files.
- [ ] After export, the Quaternius character appears on the board at reasonable scale.
- [ ] Walking left/right/forward/back rotates the model with the movement.
- [ ] Tap to jump; confirm the jump pose does not block the existing jump rules.
- [ ] Hold right to grab, drag left to push/pull, release to end the grip.
- [ ] Try a failed move; verify it does not play a walking/pushing success pose.
- [ ] Level reset/undo restores the correct position and character orientation.
- [ ] Winning switches to the celebration pose.
- [ ] Confirm only the selected CC0 game assets and required runtime files are bundled.

## Future movement and camera plans

- **360-degree character movement:** allow freely angled directional locomotion, rotate the model smoothly, adapt physics and collision to keep support and grabbing rules correct, and preserve the current reliable grid-based puzzle behavior until the new rules are tested.
- **Perspective / Camera View button:** let the player inspect ledge and depth alignment without changing movement direction or puzzle state.

These two features are separate from Checkpoint 24. The current invisible split-screen controls stay intact for this checkpoint.
