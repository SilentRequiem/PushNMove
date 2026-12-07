# CP45.1 Campaign Content Validation

## Result

Completed on 2026-12-07 from baseline \`8a79138b94da5087d00e8930523cf5233903760d\`.

- Cataloged levels audited: 23
- Required chapters: 5
- Structural validation: 23/23 passed
- Authoritative Quick solver: 23/23 verified solvable
- Independent replay: performed by \`PuzzleGameplaySimulationAdapter\` for each verified result
- New regression tests: 2
- Full suite at checkpoint: 441 passed, 0 failed, 0 skipped
- Build-for-testing: passed

## Scope

The existing stable level IDs and content were retained. The validation covers the movement, connected-group, side-interaction, manhole, pullout-switch, and reset-switch chapters already represented by the catalog. The solver bound is recorded explicitly: Quick uses 10,000 expanded states and a 2-second duration limit. A result is counted only when the authoritative adapter verifies the candidate action sequence.

No level was silently rewritten, and no development fixture was relabeled based only on appearance in the catalog. Existing campaign navigation and tutorial progression remain covered by the Batch 4 tests.
