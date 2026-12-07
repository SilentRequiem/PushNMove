# CP45 — Campaign Progression and Puzzle Content

Status: implemented as a data-driven campaign organization over existing levels.

The campaign contains five themed chapters and reuses stable LevelCatalog identifiers:
- First Steps: 1–3
- Around the Corner: 47–51
- Hidden Passages: 32–36
- Switch It Up: 37–41
- Back to Zero: 42–46

The first chapter is available initially; later chapters and levels unlock only after preceding campaign content is completed. Development levels are not silently relabeled or rewritten. Solver verification remains the source of truth; levels without an existing verified result remain available only after progression unlocks and are documented as requiring further validation. Existing UserDefaults completion and best-move data remain compatible.
