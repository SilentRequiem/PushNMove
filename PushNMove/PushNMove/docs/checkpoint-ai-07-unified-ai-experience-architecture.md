# AI-07: Unified AI Experience and Integration Testing

The unified creation menu now exposes Create Manually, Create from Image, and Create from Text. Text generation and image generation both land in the same editable LevelEditorDraft flow, while Smart Edit, solver analysis, Watch Solution, saving, and sharing remain shared capabilities.

UnifiedAIWorkflow provides common provenance labels, verification classifications, difficulty metadata, and local compatibility information without rewriting the existing gameplay systems. Provenance distinguishes Pixel Art, Vision-assisted Smart Generation, Procedural Text Generation, Foundation Models-assisted Generation, and AI-assisted Editing.

Foundation Models is optional. On supported systems, the guarded interpreter uses SystemLanguageModel and guided Generable output. The simulator used for this batch reported the fallback path; no unsupported Apple Intelligence capability is claimed. Procedural text parsing, typed editing, local hints, local solving, difficulty estimates, native files, and QR sharing work without accounts, network access, external APIs, telemetry, or source-image uploads.

Verification is always authoritative: verified solvable, search in progress, search limit reached, no solution found, invalid puzzle, analysis unavailable, and cancelled are distinct states. Artistic drafts may remain editable without being called playable.

## Compatibility matrix

| Feature | Apple Intelligence required | Local fallback |
| --- | --- | --- |
| Text-to-puzzle | No | Procedural concept/color parser |
| Intelligent editing | No | Typed operations and command parser |
| Hints | No | Authoritative solver |
| Difficulty | No | Deterministic metrics |
| Optional explanation rewriting | Yes | Deterministic verified explanations |

AI-07 regression coverage exercises image semantics, text generation, intelligent editing, verification separation, hints, difficulty, player-state isolation, and native/QR round trips. The complete suite passed 417 tests with no skipped or unexplained tests.

Known limitations: real-photo Vision validation and physical-device Apple Intelligence availability require a connected eligible device; the available validation for this session is simulator-based, with bundled deterministic image fixtures and the documented local fallback.
