# Campaign Validation Manifest

Validation was run on 2026-12-07 from the Batch 5 baseline using the authoritative \`PuzzleSolvabilitySolver\`, \`PuzzleSolverStructuralValidator\`, and Quick preset (10,000 expanded-state / 2-second bound). Every required catalog entry passed structural validation and produced a solver result with authoritative replay verification.

| Chapter | Required level IDs | Measured outcome |
|---|---:|---|
| First Steps | 1, 2, 3 | 3/3 verified solvable |
| Around the Corner | 47–51 | 5/5 verified solvable |
| Hidden Passages | 32–36 | 5/5 verified solvable |
| Switch It Up | 37–41 | 5/5 verified solvable |
| Back to Zero | 42–46 | 5/5 verified solvable |

**Total:** 23/23 cataloged campaign levels verified solvable with the bounded Quick preset; each solver result independently replays through the authoritative simulation adapter. No level was promoted based on search exhaustion or catalog membership alone.

The manifest records solver verification separately from player completion. Stable IDs and existing progress storage are preserved. The content remains organized in five chapters; no new copyrighted or external level layouts were added.
