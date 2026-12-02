# Checkpoint AI-01: Image-to-Puzzle Generation Architecture

## Scope and authoritative output

Image generation produces the existing `LevelEditorDraft`; it does not add a level format or alter native/QR serialization. Drafts remain 3–16 cells wide, 2–16 cells high, use palette indices 0–4, and contain fully retracted blocks. The existing editor remains authoritative for editing, undo/redo, playtesting, saving, and sharing.

The pipeline reports either **Invalid draft** with concrete structural issues or **Structurally valid, solvability not checked**. AI-01 never describes a generated silhouette as solvable. Complete reachability and solution verification remain AI-02 work.

## Pipeline

1. `ImagePuzzleImageProcessor` decodes local image data through ImageIO. Thumbnail decoding applies orientation metadata while bounding the longest decoded edge to 1,024 pixels, preserving alpha and avoiding a full-resolution bitmap allocation.
2. PhotosUI and the file importer acquire data. The original is not uploaded, saved in the level, or retained after the creation view closes.
3. `ImagePixelBuffer` is the framework-independent, top-left-origin preprocessing representation. Fit preserves aspect ratio with transparent padding; Crop fills the target without stretching.
4. Background handling supports keeping all pixels, alpha-based emptiness, a selected-color tolerance, and automatic foreground isolation. Automatic mode uses Vision foreground instance masking when available. If Vision fails or finds no instance, a deterministic border-color estimate is used and the UI identifies that fallback.
5. Each output cell samples its corresponding processed region deterministically. Optional cleanup removes isolated one-cell noise. Empty results receive one deterministic occupied seed so the draft remains editable.
6. Colors first map to the fixed editor palette using a weighted perceptual RGB distance. The most frequently represented fixed colors form the requested palette subset (one through five); cells are then remapped to the nearest chosen color. No arbitrary color enters serialized data.
7. Goal placement chooses the highest exposed occupied column, preferring the horizontal center on ties. Because the current editor represents its goal only on row zero and requires a floor-row approach block, the generator adds at most one top goal anchor and one floor support anchor when the sampled silhouette does not reach those rows. This is an explicit AI-01 structural approximation.
8. `GeneratedPuzzleStructuralValidator` independently checks dimensions, cell count, occupancy, palette, pull depths, top goal attachment, and floor support.

## UI and asynchronous behavior

The Create menu exposes Create from Image and Create Manually. The image workflow offers Photos and Files import, source and grid previews, 8×8/12×12/16×16 presets, independent dimensions, Fit/Crop, palette limit, background controls, thresholds, cleanup, Generate/Regenerate, cancellation, and Open in Editor.

Decode, Vision, and grid generation run off the main actor. Each request has an identity and cancellation task, preventing stale results from replacing newer settings. The bounded decoded source is reused for regeneration. A successful Vision mask is cached, so palette, dimensions, threshold, and aspect changes do not rerun segmentation. Preview uses SwiftUI Canvas rather than RealityKit.

## Privacy, accessibility, and performance

- All work is local; no network, account, API key, subscription, or Apple Intelligence is required.
- PhotosUI does not require broad photo-library access. File access is security-scoped only while data is read.
- The original image is not embedded in or required by a saved level.
- Controls use native SwiftUI components, Dynamic Type, VoiceOver labels/hints, readable progress/errors, and a non-color goal description.
- Decode is bounded to 1,024 pixels on the longest edge; grids and palette sizes inherit editor bounds; generation cost is therefore bounded.

## Future text-generation compatibility

Future text creation should produce occupied cells and palette candidates, then pass through the same draft construction and `GeneratedPuzzleStructuralValidator`. AI-02 can add a separate solution-verification result without changing image acquisition or editor serialization.

## Known limitations and deferred validation

- Vision selects all foreground instances rather than offering per-subject selection.
- The deterministic fallback assumes the dominant border resembles the background and can struggle with edge-touching subjects or complex photographic backgrounds.
- Cell sampling and one-cell cleanup prioritize deterministic, small-grid output over photographic detail.
- Structural anchors can add up to two cells to the source silhouette.
- Detailed visual quality, ergonomics, large-image memory behavior on older devices, VoiceOver traversal, and editor handoff quality remain manual CP40.1 checks.
