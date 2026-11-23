# Push N' Move development roadmap

Status is based on GitHub as of November 20, 2026. These are working milestones, not promises of a release date.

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
- Physical iPhone testing needed for the haptic timing and feel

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

## Later polish
- Better player model and game feel
- Level previews, animation, accessibility, contrast and performance optimizations
- Image-to-pixel-level import as a creator aid
- Further gameplay levels and playtesting

Every checkpoint should get a review branch, tests, real-device interaction checks where necessary, and a merge only after verification.
