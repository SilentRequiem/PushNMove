# CP51 Music and Sound Effects

## Implementation

- Added a centralized \`AudioManager\` backed by AVFAudio's \`AVAudioPlayer\`.
- Generated all tones and the short looping music bed procedurally as in-memory PCM/WAV data.
- No commercial or third-party audio assets were imported; attribution is not required.
- Added semantic \`AudioEvent\` values for menu, movement, jump/land, block changes, gadgets, undo/rewind, rejection, and completion.
- Gameplay feedback is emitted after authoritative state changes, with repeat suppression for walking and rewind-like events.
- Added persisted master, music, effects, and mute settings with clamped values and a preview button.
- Audio session uses the ambient category with mixing, pauses during lifecycle interruptions, and cleans up on disappearance.

## Validation

- Full suite: 444 passed, 0 failed, 0 skipped.
- Build-for-testing: passed.
- Added three CP51 regression tests covering event mapping/suppression, persistence/clamping, and event catalog completeness.
- Physical loudness and speaker-mix checks remain manual; no device audio measurement was claimed.
