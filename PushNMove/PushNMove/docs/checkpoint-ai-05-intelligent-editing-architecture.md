# AI-05: Intelligent Puzzle Editing

AI-05 adds Smart Edit to the existing level editor. Every suggestion is represented by a typed IntelligentEditTransaction and is applied to a copied LevelEditorDraft only after validation.

Supported operations include recoloring cells or connected regions, adding/removing cells, replacing palette colors, moving the goal, and bounded horizontal symmetry. Goal cells and gadget cells are protected unless a future explicit approval flow is added. Dimensions, coordinates, colors, palette references, and operation emptiness are checked before application.

IntelligentEditRequestParser is the deterministic fallback for supported natural-language requests such as recoloring a region, moving the goal, removing isolated noise, and improving symmetry. Model output can be mapped to the same operations; it never executes arbitrary code or mutates GameState.

The editor shows original/proposed previews, changed-cell counts, plain-language summaries, and solver status. Accepting a candidate records the full draft in the existing EditorChangeHistory, making the edit one coherent undo/redo transaction. Rejecting it leaves the original untouched. Solver status is recalculated after acceptance and is never assumed from artistic intent.

AI-05 regression coverage includes invalid coordinates, goal/gadget protection, region recoloring, natural-language fallback, undo/redo history, solver independence, and native/QR sharing compatibility. The editor's existing manual tools, dynamic RGB palette, and save formats are preserved.
