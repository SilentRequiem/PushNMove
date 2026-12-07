# CP50 — AR Accessibility and Device Compatibility

Status: implemented in the integration branch; checkpoint commit is recorded in the batch progress document.

AR runtime capability is checked with `ARWorldTrackingConfiguration.isSupported`, with an explicit Simulator fallback. Tracking normal, limited, unavailable, interrupted, and session-failure messages are surfaced in the AR HUD. Leaving AR pauses the session and cancels held movement/airborne input.

Controls have labels and 44-point minimum action targets. Placement guidance is exposed as accessible text, and normal 3D gameplay remains available. The implementation does not claim nonvisual AR gameplay, LiDAR support, battery improvements, or physical-controller validation without device evidence.
