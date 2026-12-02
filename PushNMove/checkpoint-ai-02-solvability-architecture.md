# Checkpoint AI-02: Puzzle Solvability Architecture

## Scope and guarantees

AI-02 adds an on-device, bounded puzzle search that accepts the same `Level`, `PlayerState`, and `LevelGoal` data used by authored, imported, manually edited, and image-generated puzzles. It does not use a network service or Apple Intelligence.

The search is approximate and restricted to a finite Classic Buttons action model. A search failure is never reported as proof that the puzzle is generally unsolvable. The only positive result is **Verified Solvable**, which requires an independent replay through a fresh authoritative `GameState`.

## Architecture

`PuzzleImmutableDefinition` stores the level once and precomputes edge-connected same-color groups, group membership, cell-to-group indices, gadgets, the starting player state, and the goal. Disconnected regions with the same color remain distinct groups. A stable FNV-1a fingerprint covers semantic puzzle data and the solver/action-model version; random gadget UUIDs are deliberately excluded.

`PuzzleSolverState` is the compact hashable search node. It records player column, depth, elevation and facing; grabbed group/contact face; one extension depth per movable group; the hidden raised-flag walking state; and completion. It excludes UI, camera, animation, haptics, rewind history, and preferences. No full level copy is stored per node.

`PuzzleGameplaySimulationAdapter` owns one isolated `GameState`, reconstructs each candidate state, dispatches the normal `PlayerAction`, and captures the resulting authoritative state. This preserves normal collision, support, connected-group, grab-face, push/pull, jump/fall, manhole, pullout-switch, reset-switch, and goal rules. Ineffective actions are rejected. Simulation does not update player saves, scores, campaign progress, haptics, animation, or camera state.

The limited `GameState` refactor exposes deterministic simulation snapshots and restoration. It does not change gameplay physics. Pure value-model declarations used by the background worker are explicitly nonisolated and Sendable where appropriate.

## Supported movement model

The `classicCardinalV1` action set is deterministic:

- cardinal move/turn: up, down, left, right;
- cardinal jump through the existing airborne simulation;
- grab through existing front/side contact selection;
- release;
- push and pull through existing connected-group and support restrictions.

Gadget interactions occur only as consequences of these normal actions. The solver cannot assign player coordinates or block depths directly. It does not search arbitrary analog trajectories or diagonal jumps. Therefore an inconclusive/exhausted result in this model does not rule out a solution using CP36/CP37 analog movement.

## Validation and search

`PuzzleSolverStructuralValidator` reuses the project limits and verifies dimensions, cell count, palette indices, pull depths, group-depth consistency, player bounds/footing/collision, attached goal geometry, and gadget metadata before search begins. Structural validity remains separate from gameplay solvability.

The main search is deterministic weighted A* with a stable action order and binary heap. The heuristic combines cardinal goal distance and elevation difference. It only prioritizes nodes; it never prunes moves that travel away from the goal, descend, retract blocks, or activate resets. Setting the heuristic weight to zero provides uniform-cost/breadth-first behavior for small correctness fixtures.

A transposition table retains the best action depth for each complete solver state. Parent links reconstruct a candidate solution without storing full paths in every node. Expected state fingerprints are stored with solution steps for later replay validation.

## Budgets and safeguards

| Preset | Time | Expanded states |
| --- | ---: | ---: |
| Quick | 2 seconds | 10,000 |
| Standard | 10 seconds | 50,000 |
| Extended | 30 seconds | 200,000 |

All presets additionally cap visited states at 250,000, frontier entries at 100,000, solution length at 300, and candidate actions to the fixed finite action list. Node-budget tests are independent of wall-clock timing. Search runs in a detached task, reports progress every 250 expansions, observes cancellation, and uses a generation token so stale results cannot replace newer analysis.

The UI keeps a bounded in-memory cache of eight verified results keyed by semantic puzzle fingerprint and solver version. Inconclusive results are not cached, so a later larger budget can search again. No persistence or serialization migration is introduced.

## Mandatory replay verification

Every candidate is replayed from the original level, player, and goal in a fresh `GameState`. Each action must make the expected transition, each intermediate solver-state fingerprint must match, and the final authoritative game must report completion. A mismatch returns internal verification failure rather than a solution. The active user game is never used or modified.

The reusable solution format records ordered `SolverAction` values, expected intermediate fingerprints, solver action count, and resulting displayed game move count. Human-readable instructions remain hidden in the UI until the player selects Reveal Solution.

## Gadget support

- Manholes use normal jump activation and retain exposure/destination-obstruction checks.
- Pullout switches activate atomically through normal landing/contact rules and matching-color behavior.
- Floor reset switches activate through normal jumping/landing behavior.
- Undo and UI Reset are not solver actions.

## UI integration and lifecycle

The image-generation result and level-editor settings column share `PuzzleSolvabilityPanel`. Analysis is explicit rather than automatic. The panel exposes effort, status, bounded progress, cancellation, result explanation, and an optional solution summary. VoiceOver receives descriptive labels and progress values; symbols accompany color; standard SwiftUI text/layout supports Dynamic Type; reduced-motion preferences are unaffected because analysis has no decorative animation.

Editor and image screens analyze value snapshots. Draft edits, regeneration, dismissal, and explicit cancellation invalidate the current token and cancel the worker. Unsaved drafts are not mutated, and structurally valid drafts remain editable/playable even when analysis is unchecked or inconclusive.

## Diagnostics and AI-03 preparation

Results include expanded/visited counts, elapsed time, configuration, action model, termination reason, highest elevation reached, best observed goal distance, ineffective-action count, and repeated-state count. These are observations from explored states, not reachability proofs. AI-03 can use the stable fingerprint, structural validator, solver result, verified partial evidence, and diagnostics to compare repair candidates without coupling repair logic to SwiftUI.

Recommended AI-03 additions are: retain a bounded best partial path, categorize authoritative transition failures (support, obstruction, reach, gadget exposure), compare candidates under identical deterministic node budgets, and require the same fresh replay verification for every repaired puzzle.

## Benchmark snapshot

Benchmarks ran with a 10,000-node/2-second budget on the iOS simulator build used for checkpoint validation.

| Fixture | Board | Groups | Expanded | Elapsed | Result | Verified actions |
| --- | ---: | ---: | ---: | ---: | --- | ---: |
| Training 1 | 5 × 2 | 10 | 63 | 0.027 s | Verified | 9 |
| Training 2 | 5 × 2 | 4 | 68 | 0.018 s | Verified | 9 |
| Training 3 | 5 × 2 | 2 | 72 | 0.017 s | Verified | 10 |
| Manhole 32 | 6 × 5 | 2 | 501 | 0.143 s | Verified | 13 |
| Pullout switch 37 | 7 × 3 | 2 | 31 | 0.008 s | Verified | 9 |
| Reset switch 42 | 7 × 3 | 2 | 31 | 0.008 s | Verified | 9 |
| Side interaction 47 | 6 × 2 | 2 | 20 | 0.005 s | Verified | 7 |
| Generated solid image | 8 × 8 | 1 | 388 | 0.187 s | Model exhausted | — |
| Synthetic maximum board | 16 × 16 | 1 | 3,078 | 2.000 s | Time limit | — |

Every reported solution above passed independent authoritative replay. The generated-image exhaustion is only for the finite cardinal model. The maximum board demonstrates time-bound termination; solving every maximum-sized puzzle is not an AI-02 guarantee.

## Known limitations

- Analog and arbitrary-angle inputs, diagonal jumps, and tap-navigation routes are outside the search model.
- The heuristic is intentionally inexpensive and does not establish optimality; verified solutions are reproducible but not claimed shortest.
- Search from arbitrary runtime states is architecturally possible through snapshots, but the checkpoint UI analyzes authored starts.
- Result caching is session-only.
- Full nonvisual puzzle comprehension is not yet available; VoiceOver exposes analysis controls and results, not the complete 3D board.
- The pre-existing Tap-to-Move HUD overlap remains an unrelated deferred issue.

