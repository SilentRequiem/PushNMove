# AI-04: Foundation Models and Text-to-Puzzle Generation

AI-04 adds a local-first text creation pipeline:

Prompt -> validated TextPuzzleDesign -> semantic procedural artwork -> structural validation -> authoritative solver analysis -> editable preview.

## Generation methods

FoundationModelsAvailability reports framework availability, device eligibility, Apple Intelligence enablement, model readiness, and supported language. On iOS 26 and later, FoundationModelsTextInterpreter uses SystemLanguageModel.default, LanguageModelSession, and guided @Generable output. The generated structure is bounded again by TextPuzzleDesignValidator before it can reach the generator.

When the model is unavailable, refuses a prompt, or fails, TextPuzzlePromptParser provides deterministic extraction of supported subjects, named/HEX colors, size words, and difficulty. This is explicitly labeled Procedural Text Generation.

## Safety and gameplay

The model never edits Level or GameState. Only the procedural generator constructs an editor draft, and the existing solver independently reports solvability. Structural validity and verified solvability remain separate states. Generated drafts retain dynamic RGB palettes and round-trip through native and QR formats.

Supported subjects currently reuse AI-03 semantic families: flower, cat, dog, butterfly/winged insect, fruit, bicycle, mountain, and landscape. Unsupported prompts receive a revision message.

## UI

TextPuzzleGeneratorView provides prompt input, examples, size and difficulty controls, generation status, preview, variation, discard, accept-to-editor, and play actions. Existing drafts are not overwritten.

## Validation

AI-04 regression coverage includes availability abstraction, parser determinism, named and HEX colors, bounds validation, unsupported prompts, editor-compatible output, structural/solvability separation, and native/QR round trips.

Foundation Models availability is environment-dependent and must be reported from the simulator or device at runtime; the iPhone 14 Pro Max remains supported through the procedural fallback.
