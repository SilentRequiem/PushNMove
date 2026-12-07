# CP44 — Interactive Tutorials

Status: implemented and connected to gameplay.

TutorialCatalog provides eleven short objectives mapped to existing training/mechanic levels. TutorialProgress advances only on matching gameplay events: movement, grab, block extension, climbing, rewind, gadget use, and completion. ContentView presents the current objective, supports restart and skip, and keeps tutorial state separate from campaign completion.

The tutorial engine is deterministic and testable. Skipping ends the tutorial without recording a level completion. Additional physical/UI smoke checks remain subject to simulator availability.
