# AI-03.2 Semantic Image Generation Architecture

Branch: checkpoint-ai-03-2-semantic-image-generation
Base: AI-03 ca5d575

## Outcome

Smart Generation is the recommended mode for new image sessions. It uses on-device Vision observations to choose a concept, then constructs a small, editable, five-color puzzle with procedural primitives. Pixel Art Mode remains the original direct image-to-grid converter and its regression behavior is unchanged.

This is computer-vision-guided procedural generation, not unrestricted image synthesis.

## Recognition

SemanticImageAnalyzer uses VNClassifyImageRequest for confidence-scored classifications and, on iOS 17 or later, VNRecognizeAnimalsRequest for animal labels. VNGenerateForegroundInstanceMaskRequest is used only for foreground regions; its instances are intentionally not presented as classified objects. Dominant colors are sampled from decoded pixels and remain advisory.

The result records concepts, confidence values when Vision supplies them, primary and secondary candidates, scene labels, foreground-instance summaries, color observations, shape hints, method, duration, and limitations. No label or score is fabricated.

## Normalization and generation

SemanticConceptNormalizer maps related labels to reusable families: flower, cat, dog, winged insect, fruit, bicycle, mountain, landscape, and unknown. The selected family is passed to SemanticPuzzleGenerator, which composes reusable primitives (petal/center/stem, ears/face/tail, symmetric wings/body, fruit/stem, wheels/frame, and peak/foreground). A seed changes bounded variations, so photographs in the same family need not produce identical artwork.

Semantic colors map to the existing five-color palette. The serialized Level format and palette are unchanged.

## Puzzle-first constraints

Every candidate uses retracted blocks, an attached goal, and lower-row support, then passes the existing structural validator. Existing AI-02 solver panels remain the authoritative solvability check and Watch Solution path. The generator does not alter physics or claim a solution merely from structural validity. Candidate search and localized repair remain follow-up work for the next refinement; a no-solution result must remain visible and editable.

## User flow

Camera capture, Photos Library, and file import all feed the same decoder. Smart Generation exposes detected concepts, confidence where available, a user-selected concept, foreground-based generation, board size, variation, and existing solver/editor/play workflows. Pixel Art Mode exposes the previous controls. Camera use requires NSCameraUsageDescription and is unavailable on simulator/macOS hosts without a camera.

## Foundation Models preparation

The semantic result is a stable boundary for a future structured description provider. Foundation Models is not required, not invoked, and no cloud service is used. A future provider can enrich concepts and shape hints while retaining Vision as the iPhone 14 Pro Max fallback.

## Limitations

Vision classification is not general image understanding. Recognition can be low-confidence, absent, or biased toward scene labels. Foreground segmentation does not classify an instance. Procedural silhouettes simplify scenes and should be reviewed in the editor. Real-photo confidence and duration must be recorded from actual device runs; unit tests use mocks only.

## Fixture licensing

The initial candidate source pages were checked on 2026-12-02. The Pexels pages expose a named photographer and a Free license link. No external image is bundled in this checkpoint, avoiding unclear asset provenance. For classroom fixtures, download only through the source page, record photographer, URL, license, retrieval date, and resize/crop edits in the benchmark sheet, and do not commit watermarked or unverified replacements.

Candidate pages:
- Red apple — Evgeniy Alekseyev — https://www.pexels.com/photo/red-apple-on-white-surface-7333141/
- Sunflower — Laura Paredis — https://www.pexels.com/photo/close-up-shot-of-a-sunflower-13008775/
- Cat — Eve R — https://www.pexels.com/photo/tabby-cat-sitting-on-green-grass-in-sunlight-40610939/
- Butterfly/flower — Debadutta — https://www.pexels.com/photo/close-up-photo-of-monarch-butterfly-on-top-of-flower-1046287/

The remaining bicycle, field, garden, and mountain pages should be verified and recorded before bundling.

## Validation

AI-03 baseline: 373 passing tests. New deterministic semantic tests cover normalization, unknown labels, user overrides, shape features, variation, dimensions, palette bounds, and Pixel Art compatibility. Build and test totals are recorded in the checkpoint handoff.
# Superseded by AI-03.3

AI-03.3 extends this architecture with canonical EXIF orientation, per-level RGB palettes, QR/native version 5 support, and bundled photographic fixtures. See `checkpoint-ai-03-3-real-photo-validation-architecture.md` for the current design and validation status.
