# CP50.2 — Simplified AR Puzzle Preview and Physical-Device Regression Fixes

Status: implementation complete on the local repair branch; physical-device acceptance remains pending.

## Root cause

The AR screen constructed ARView(frame:) without explicitly selecting .ar, then manually ran an AR session. The view also did not explicitly request RealityKit's camera-feed environment background. That allowed a camera-authorized session and tracking callbacks while the rendered view remained black. The correction uses ARView cameraMode .ar, an explicit cameraFeed background, horizontal plane detection, and session pause/delegate cleanup during teardown.

The previous BoardRenderer.makeBoard was also inappropriate for a camera feed because it included the virtual garden stage and normal-mode lighting. makeARPreviewBoard reuses the existing backboard, RGB block materials, group renderer, and gadget renderers while excluding the garden and virtual background.

## Preview workflow

The exposed feature is labeled Preview in AR. It follows scanning, surface found, placement, and placed states. A horizontal raycast is required before surface-found messaging or placement. The preview is anchored at the raycast position, faces the device camera around the vertical axis, and uses a scale calculated from the puzzle's actual board width. Typical previews target approximately 38 cm wide, bounded for smaller and larger levels.

The preview interface contains only Done, Resize, Rotate, Reposition, and a compact Lock Placement action. Gameplay controls are not exposed. The prior playable implementation remains in ARGameplayView for future work.

## Data and compatibility

The preview receives the same Level used by campaign, saved, imported, image-generated, and text-generated workflows. It does not create or mutate GameState, progress, editor drafts, move counts, or saved level data. Custom RGB materials and authored gadget markers are rendered from the real level.

Simulator and unsupported-device states are explicitly labeled as non-camera fallback. Camera denial is explained. No LiDAR, Foundation Models, network service, or Apple Intelligence capability is required.

## Validation

The complete automated suite passes with 454 tests. Build-for-testing succeeds. Simulator installation/launch was previously observed, but simulator execution cannot validate camera passthrough or plane detection. The iPhone 14 Pro Max acceptance checklist remains pending: visible camera feed, tabletop raycast, upright practical-sized puzzle, anchoring, controls, custom/generated puzzle preview, and return to normal app.
