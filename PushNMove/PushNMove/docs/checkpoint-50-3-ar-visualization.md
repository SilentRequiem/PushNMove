# CP50.3 AR visualization diagnostic gate

## Status

The CP50.3 camera diagnostic is prepared and builds successfully. Solution playback has intentionally not started because the required physical-camera gate is not yet satisfied.

## Diagnostic surface

`ARDiagnosticView` is an isolated ARKit/RealityKit view. It contains no puzzle renderer, garden environment, gameplay HUD, or gameplay state. It creates one `ARView`, starts an `ARWorldTrackingConfiguration` with horizontal plane detection, and allows a tap-driven horizontal raycast to place one blue cube in an `AnchorEntity`.

The diagnostic displays textual frame telemetry: received frame count, captured-image dimensions, and current-frame availability. It reads only the pixel-buffer dimensions and does not log, copy, or retain camera image data. The session pauses, clears its delegate, and removes its cube anchor when dismissed.

In DEBUG builds, ContentView exposes `AR Camera Diagnostic` beside the AR preview entry point. Release builds do not expose this temporary diagnostic control.

## Camera finding

The reported physical black background is not established as resolved. The previous CP50.2 configuration remains in the preview, but CP50.3 now provides a minimal isolated view to distinguish camera/session delivery from puzzle rendering, view hierarchy, and scene ownership. Physical frame telemetry and visible passthrough must be inspected on the iPhone 14 Pro Max before adding Watch Solution in AR.

## Validation

- Build-for-testing: successful.
- Automated suite: 454/454 passed.
- Physical iPhone: pending; no claim of camera-feed or plane-detection success.
- Simulator: not evidence of real camera passthrough.

## Next step

Install the diagnostic on the iPhone 14 Pro Max. Record whether the live camera feed is visible and whether the diagnostic reports advancing frames with a nonzero captured-image size. If it fails, preserve the diagnostic report and defer AR visualization/playback. If it succeeds, implement only the isolated verified-solution playback layer.
