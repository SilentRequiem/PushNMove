# CP47 — AR Surface Detection and Puzzle Placement

Status: implemented on `batch-cp47-through-cp50`.

The AR entry point is available from the active campaign/custom/generated puzzle in ContentView. `ARSessionView` uses `ARWorldTrackingConfiguration` with horizontal plane detection and horizontal raycasts. A successful raycast creates one anchored RealityKit board and preserves board-local coordinates.

The pure `ARPlacementStateMachine` owns scanning, surface detection, placement, adjustment, tracking-limited, interruption, removal, and unavailable states. `ARBoardTransform` clamps the initial physical scale to 0.12–1.0, with a 0.35 default. `ARCoordinateConverter` keeps logical puzzle coordinates independent from world rotation and scale.

The Simulator and unsupported devices show an explicitly labeled non-camera fallback. Camera permission text covers both image capture and AR placement. Physical surface tracking remains a device-only validation item.
