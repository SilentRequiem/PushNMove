# AI-03.3 Semantic Generation Quality and RGB Palette

## Scope

AI-03.3 keeps the AI-01 direct image-to-grid workflow as Pixel Art Mode and improves Smart Generation for photographs. Smart Generation is computer-vision-guided procedural composition; it is not unrestricted image synthesis and does not require Apple Intelligence, a server, or a paid API.

## Orientation

Image decoding applies ImageIO's EXIF transform once when creating the canonical thumbnail. Pixel extraction uses a single top-left row convention. Vision requests receive .up, and previews, foreground masks, color analysis, and grid conversion consume the same canonical buffer. The orientation regression fixture writes all eight EXIF orientations to an asymmetric image.

## Recognition and subject choice

SemanticImageAnalyzer uses VNClassifyImageRequest and, when available, VNRecognizeAnimalsRequest plus foreground instance summaries. Classification labels and confidence values are retained as returned by Vision. A foreground mask is treated as a region, not as an object label. SemanticConceptNormalizer maps related labels into reusable families while preserving the original label for display. The player can choose a candidate, provide a manual concept, use a foreground region, or switch to Pixel Art Mode.

## Procedural artwork

SemanticPuzzleGenerator composes reusable feature primitives for flowers, cats, dogs, winged insects, fruit, bicycles, mountains, and landscapes. The Smart UI defaults to 12×12 while the existing maximum remains 16×16. Variation seeds affect composition. Semantic colors are chosen from observed image pixels and feature expectations; bright source colors are preserved as RGB palette entries.

The generated draft is structurally checked before it is presented. Full solver verification remains an explicit result and must not be inferred from visual similarity. Candidate search and repair must preserve important features before considering a high-change fallback.

## RGB palette

A level owns a deduplicated dynamic palette of up to 255 simultaneous entries. Each entry stores canonical 24-bit RGB components. Existing identifiers 0–4 retain their legacy appearances and remain the default palette for old levels. Connected groups continue to compare palette references, so identical canonical colors group together and near-identical colors remain separate when intentionally assigned separate entries.

The editor uses the system ColorPicker and supports custom opaque colors. LevelColor.parse(hex:) validates six-digit #RRGGBB input. Rendering, gadgets, validation, editor previews, and solver fingerprints read the same level palette.

## Serialization

Native files use version 5 when a level contains a non-legacy palette; old native files without a palette decode with the five legacy colors. QR version 5 stores a palette table before the four-bit cell stream. Values 0–14 refer to palette entries and 15 remains the empty-cell sentinel. QR versions 1–4 continue to decode. Invalid references, duplicate palette entries, malformed payloads, bad checksums, and unsupported versions are rejected.

Detailed levels may exceed the existing compact QR text limit. Native .pnm sharing remains the lossless fallback; no custom colors are silently reduced during export.

## Photographic fixtures

The Demo Images menu preserves seven procedural fixtures and adds six bundled photographic fixtures: red apple, butterfly on flower, cat in garden, flower garden, mountain lake, and sunflower. They are loaded from local assets, so the demonstration works offline. Attribution and provenance status are recorded in photo-fixture-attributions.md. User-provided attachments whose original source/license was not supplied are explicitly marked pending rather than presented as independently licensed.

## Validation status

Automated tests cover the baseline suite plus RGB/HEX behavior, native and QR dynamic palettes, 12×12 semantic flower generation, and all eight EXIF orientation values. Real Vision confidence values, physical-device performance, solver action counts, and presentation screenshots require execution on the intended device; simulator runs are not reported as physical-device results.
