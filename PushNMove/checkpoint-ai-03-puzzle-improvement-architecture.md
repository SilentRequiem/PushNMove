# Checkpoint AI-03: Puzzle Improvement Architecture

## Objective

AI-03 completes a local image-to-verified-puzzle presentation path. It reuses AI-01 `LevelEditorDraft` generation and AI-02 weighted A* plus authoritative replay. It does not alter physics, serialization, saved progress, or the solver's restricted movement-model claims.

## Improvement pipeline

`PuzzleImprovementEngine` validates and analyzes the original first. A verified original is returned unchanged. Otherwise it deterministically creates bounded candidates:

1. occupancy-preserving recoloring to split oversized connected groups;
2. nearby goal alternatives on existing exposed top cells;
3. a narrow climbing-route overlay for Balanced and Playability modes;
4. an explicit constructive fallback for Prioritize Playability.

Every candidate uses normal editor data, begins fully retracted, passes structural validation, and is searched by AI-02. A result becomes **Improved Verified** only after AI-02 independently replays the entire solution in a fresh `GameState`.

The constructive fallback deliberately builds a compact two-row checker-color climbing puzzle at the source width. It does not embed a solution: the ordinary solver must discover and replay one. Because it can substantially change the artwork and dimensions, it is labeled “Playability-focused alternative,” its low silhouette score is shown, and acceptance is required. It is never used by Preserve Image.

## Fidelity and presets

The comparison score records added/removed cells, recolors, goal displacement, connected-group delta, and occupied-cell intersection-over-union. Candidate fingerprints deduplicate layouts.

| Preset | Geometry policy | Constructive fallback |
| --- | --- | --- |
| Preserve Image | At most 2 occupancy changes; silhouette-first | Never |
| Balanced | At most 6 ordinary geometry changes | Route overlay only |
| Prioritize Playability | Up to 16 ordinary geometry changes | Yes, explicitly labeled |

Verified candidates are ranked by weighted geometry, color, goal, and group changes. Significant changes are displayed rather than hidden.

## Bounds and concurrency

| Effort | Candidates | Total nodes | Wall time | Nodes/candidate |
| --- | ---: | ---: | ---: | ---: |
| Quick | 8 | 30,000 | 15 s | 8,000 |
| Standard | 18 | 150,000 | 35 s | 25,000 |
| Extended | 36 | 500,000 | 75 s | 60,000 |

Only one detached improvement task is owned by a view model. Cancellation and request UUIDs prevent stale completion. AI-02 fingerprinting deduplicates candidates. Progress reports actual stages and candidates, with no artificial percentage.

## Comparison and acceptance

The image workflow presents original and improved 2D previews, verification state, action count, fidelity summary, fallback warning, technical details, and explicit Accept/Reject controls. Acceptance changes the working draft only; the original generated result is retained. The accepted draft can be analyzed again, opened in the editor, played, saved, and shared using existing codecs.

## Verified solution demonstration

`SolutionDemonstrationModel` owns an isolated `GameState`. It dispatches each recorded `SolverAction` through `GameState.handle`, compares the resulting complete solver state with the recorded expected state, and stops on divergence. It never writes progress or scores.

`SolutionDemonstrationView` uses the existing RealityKit board, connected-group synchronization, Quaternius `CharacterActor`, `CharacterMotion` poses, goal renderer, and camera. It waits between authoritative actions so walk, turn, grab, pull/push, jump, gadget and celebration presentation can complete. Play, Pause, Resume, Restart, Stop, Normal/Faster speed, and Fixed/Follow camera controls are available. Input is isolated because the demonstration is a modal session with its own game.

## Prepared fixtures and measurements

Original procedural fixtures are generated in code: 5×5 cat, 8×8 heart/star/pixel gem, 12×8 landscape, and 12×12 dense difficult art. They enter through `ImagePuzzleGenerator`, not a solver shortcut.

Simulator benchmark (Xcode-selected iOS Simulator, Quick budgets):

| Fixture | Generation | Initial analysis | Expanded | Result |
| --- | ---: | ---: | ---: | --- |
| Heart 8×8 | 0.0023 s | 0.116 s | 612 | Cardinal model exhausted |
| Star 8×8 | 0.0002 s | 0.099 s | 612 | Cardinal model exhausted |
| Solid 8×8 | 0.0003 s | 0.093 s | 388 | Cardinal model exhausted |
| Solid improvement | — | 0.107 s total | 451 total | Verified, 9 actions |

The repaired solid fixture changed 48 occupied cells by reducing the 8×8 art to a 8×2 playability alternative, retained 25% silhouette overlap, evaluated one candidate, and passed fresh authoritative replay. This is intentionally a fallback example, not a claim of subtle repair.

## Presentation blocker fix

Tap-to-Move contextual controls now reserve bottom space above the persistent moves/status HUD, including the mirrored left-handed layout. No navigation or physics behavior changed.

## Limitations and AI-04 recommendations

- Preserve/Balanced search may remain inconclusive even when analog play is possible.
- The constructive fallback favors demo reliability over visual fidelity and requires explicit acceptance.
- Demonstration playback uses discrete AI-02 actions; arbitrary analog solutions are not represented.
- Original source images are not serialized with saved levels; the comparison exists during the creation session.
- Full physical-device classroom projection remains a targeted manual check.
- Targeted landscape simulator validation completed the built-in Heart workflow through generation, analysis, verified improvement, Watch Solution, and editor opening without a crash. The repaired Tap-to-Move HUD no longer overlaps the move/status panel. Photos import, export/share sheets, relaunch persistence, mirrored controls, and physical-device projection remain manual checks.

AI-04 should retain multiple verified candidates, learn obstruction categories from transition diagnostics, add a bounded best-partial-path repair signal, and improve constructive routes that retain more silhouette while preserving the same independent replay requirement.
