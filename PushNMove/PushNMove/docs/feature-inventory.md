# Release Feature Inventory

- 3D push/pull puzzle gameplay with connected pieces, rewind, collision recovery, manholes, pullout switches, and floor reset switches.
- Unlocked level catalog and compact tutorial HUD.
- Invisible Touch, Classic Buttons, and Animated Joystick control schemes.
- Landscape two-pane editor with painting, selection, safe transforms, undo/redo, flexible goals, gadget authoring, save/load, native sharing, and PNM1 QR/deep-link sharing.
- Version 6 persistence with migration for legacy top-row goals and older native/PNM1 payloads.
- Sprite and image puzzle generation through `PlayablePuzzleBuilder`, including independently replayed constructive solutions.
- Layered solvability analysis: supplied solution, verified cache, specialized staircase planner, weighted A*, and independent replay.
- Quick, Thorough, Extended, and explicit Unlimited Time analysis presets.
- Contextual hints, difficulty analysis, and Watch Solution.
- Smart Edit typed plans, supported multi-instruction parsing, before/after preview, cancellation, explicit acceptance, and one-step editor undo.
- Mac-exclusive typed descriptions use native Image Playground; explicit SpriteLibrary presets remain available. Artwork Only preserves the converted grid without claiming solvability.
- Mac uses asynchronous cached Quaternius Idle, Walk, Jump, PickUp, Shoot_OneHanded, Walk_Carry, StandUp, and Victory resources, with simpleFigure as the automatic fallback. Mobile retains its original skeletal path.

Not included: AR, controller support, Tap-to-Move, campaign locks, paid external AI services, unrestricted offline language-model reasoning, or a claim that Artwork Only drafts are solvable.
