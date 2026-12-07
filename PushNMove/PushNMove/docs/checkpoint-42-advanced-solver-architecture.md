# CP42: Advanced Solver Improvements

The existing authoritative solver remains the only solver. `PuzzleSolverBenchmark` records its preset, movement model, expanded and visited states, elapsed time, and termination reason without claiming an optimization that was not measured. `PuzzleSearchCache` provides a typed invalidatable cache for topology or result reuse; it is intentionally not used to bypass authoritative replay.

No performance improvement is claimed until comparable benchmark runs are captured on the same levels and preset.
