# Human-Centered AI Evidence

This project treats AI assistance as optional and inspectable:

- Generated image/text puzzles remain editable through the manual editor.
- Procedural fallback is deterministic and available without Apple Intelligence or a network.
- Foundation Models availability is reported explicitly; no unsupported device is represented as having generated a response.
- Structural validity, solver success, independent replay, and difficulty are separate labels.
- Smart Edit separates a typed interpreted plan from execution, reports understood and unsupported instructions, previews before/after drafts, and requires explicit Apply.
- Cancellation and rejection preserve the original editor draft; acceptance is one undoable transaction.
- Offline Smart Edit supports a bounded catalog of operations and does not claim general-purpose reasoning. Named sprite-feature edits are declined when reliable metadata is unavailable.
- Solvability checks are cancellable and explicitly bounded. Unlimited Time is user-selected only and retains state/memory/action bounds.
- Hints and Watch Solution use verified solver actions; demonstrations do not award completion.
- Custom RGB palettes, non-color identifiers, control scaling, reduced motion, haptics, and VoiceOver labels keep assistance optional and accessible.
- Import errors and unsupported prompts return actionable revision guidance rather than silently accepting invalid output.
- Foundation Models output, when available, must still validate against supported operations and authoritative puzzle rules; the iPhone 14 Pro Max path remains fully offline.

These are source-level and automated-test observations, not formal HCAI certification.
