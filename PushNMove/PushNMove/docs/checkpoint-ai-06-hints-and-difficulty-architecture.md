# AI-06: Intelligent Hints and Difficulty Estimation

Current gameplay assistance uses CurrentGameplaySnapshot, an immutable copy of the level, player state, goal, grabbed target, and a fingerprint. Analysis never mutates the live GameState. Fractional or airborne states can be marked unsupported and return a clear unavailable result.

CurrentStateHintAnalyzer runs the existing authoritative solver against the snapshot and exposes three progressive levels: directional guidance, a specific region/block reference, and an exact next SolverAction. Exact actions are only attached when the solver returns a verified route. HintFingerprintCache provides bounded state-keyed caching and callers can invalidate it on movement, reset, rewind, gadget changes, or level changes.

PuzzleDifficultyEstimator is deterministic and explainable. It uses verified action count, push/pull count, independent visual groups, jumps, elevation changes, expanded states, board area, and occupied cells. It returns Beginner through Expert or Unrated when no verified route exists. Ratings are estimates, not human difficulty measurements, and gadget presence alone is never treated as a required interaction.

GameplayHintPanel exposes request cancellation, progressive hint levels, unavailable/no-route states, and accessibility-readable instructional text. The existing gameplay state remains unchanged while hints are computed.

AI-06 regression coverage includes snapshot isolation, fractional-state handling, progressive verified hints, cache invalidation, deterministic estimates, explanations, and unrated levels.
