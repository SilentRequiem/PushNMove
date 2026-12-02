# PushNMove CSC 395 Live Demo Guide

## Recommended primary demo

Use **Demo Images → Solid Repair Demo** for a private, repeatable procedural fixture. Its original cardinal search exhausts at about 388 states, and Prioritize Playability produces an explicit verified alternative in about 0.11 seconds on the validation simulator. Heart is the recommended visual backup.

Recommended settings: 8×8, Fit, 5 colors, Transparent Is Empty, cleanup enabled. Select Quick search and Quick improvement.

Expected improved result: playability-focused 8×2 alternative, 9 solver actions, independent replay verified. Expected visual report: 48 removed cells and 25% silhouette overlap. Explain that the large difference is deliberately disclosed and requires acceptance.

## Primary workflow

1. Open Create → Create from Image.
2. Choose Demo Images → Solid Repair Demo. Point out the local-processing privacy message and that this uses the same generation pipeline as imported images.
3. Wait for “Image ready” and “Generating puzzle.”
4. Show the original and puzzle previews.
5. Select Quick and choose Check Solvability. Expected: no cardinal-model solution found; explicitly explain this is not proof of impossibility.
6. Select Prioritize Playability → Quick → Improve Puzzle.
7. Show the before/after comparison, fidelity report, significant-change warning, and verified 9-action result.
8. Select Accept Improvement.
9. Select Watch Solution. Demonstrate Play, Pause/Resume, Faster, Follow/Fixed camera, Restart, and completion.
10. Select Play Puzzle to launch an isolated normal playtest.
11. Repeat from the comparison and choose Open in Editor. Save with a presentation-specific name.
12. Open My Levels and show native/QR sharing through the existing saved-level workflow.

Target timing: image generation under 3 seconds, small analysis under 5 seconds, prepared repair under 15 seconds, and the complete narrated workflow under 3 minutes. Measured core compute is far below these targets; photo-picker and presentation time dominate.

## Backup images

- **Heart 8×8:** visually recognizable; measured generation 0.0023 s and analysis 0.116 s/612 states, cardinal model exhausted.
- In the targeted landscape simulator smoke test, Heart improvement with Prioritize Playability/Standard produced a replay-verified 9-action alternative in roughly 3–4 seconds. Watch Solution, Fixed/Follow camera selection, restart/stop, and opening the result in the editor were exercised without a crash.
- **Star 8×8:** measured generation 0.0002 s and analysis 0.099 s/612 states, cardinal model exhausted.
- **Pixel Gem 8×8:** multicolor comparison example.
- **Cat 5×5:** small silhouette for a quick editor discussion.
- **Landscape 12×8:** rectangular aspect-ratio demonstration.
- **Dense Maze 12×12:** deliberately difficult/inconclusive example; use only to discuss bounded search.

## Fallback saved-puzzle workflow

Before class, accept and save the verified solid-image improvement as “AI Demo — Verified.” If live import is unavailable:

1. Open My Levels and identify it as a previously saved result.
2. Play it or load it into the editor.
3. Run Check Solvability again to obtain a fresh verified solution.
4. Choose Watch Solution and demonstrate playback controls.
5. Show native and QR sharing.

Saved levels do not retain the original photo or comparison metadata. Keep a screenshot of the before/after comparison for the fallback presentation and clearly label it as a prior run.

## Troubleshooting

- If Photos is unavailable, use Choose File; neither path uploads data.
- If analysis reaches a limit, switch to Standard once or proceed to Prioritize Playability. Do not call the original unsolvable.
- If improvement is inconclusive, cancel, retain the editable original, and use the saved verified fallback.
- If Watch Solution reports divergence, stop and re-run solvability on the current draft; never continue with a stale solution.
- If projection space is tight, use landscape, collapse Technical Details, and keep the before/after cards visible.
- If a picker permission prompt delays the demo, use the file-import backup.

## Validation and capture checklist

Capture: source/puzzle preview, exhausted original result, before/after verified comparison, Watch Solution during a pull and jump, completion celebration, editor view, and sharing sheet/QR. A 20–30 second screen recording of Watch Solution is the best fallback media.

Still requiring classroom/device confirmation: projector legibility, physical-device Photos selection, full save/relaunch/reopen sequence, share-sheet destination availability, and playback animation timing on the presentation device.

## Technical talking points

- All processing and search are on-device; no account, network, API key, Apple Intelligence, or external model is required.
- Image generation, manual editing, imported files, and future text generation share one draft format.
- Repair candidates are bounded and scored for fidelity; the user sees and accepts changes.
- “Verified” means a fresh authoritative `GameState` replay completed legally.
- Search is a bounded cardinal model; failures are carefully classified as limited or inconclusive.
- Watch Solution dispatches the exact verified actions through normal rules and uses the existing RealityKit character/camera presentation.
