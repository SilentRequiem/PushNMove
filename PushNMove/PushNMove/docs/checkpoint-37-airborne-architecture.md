# Checkpoint 37 Airborne Architecture

## Verified behavior and approximations

The local reference teaches diagonal jumps, one-level climbs, one-square gap
crossings while climbing, longer crossings when landing lower, and failed
jumps caused by corners or overhangs. It also confirms that the Circle Pad can
be used with jumping. Exact acceleration, collision dimensions, and trajectory
constants are not available, so those values are original deterministic
approximations.

## Simulation

Airborne movement extends the CP36 hybrid coordinate model. Blocks and gadget
placements stay on the authored grid. The player retains precise horizontal
coordinates while a runtime `AirborneMovement` stores horizontal velocity,
vertical velocity, absolute foot height, phase, and elapsed time.

- Initial vertical velocity: 6.2 grid units per second.
- Gravity: 16 grid units per second squared.
- Maximum horizontal speed: 1.30 grid units per second.
- Air steering acceleration: 4 grid units per second squared.
- Maximum physics substep: 1/120 second.

Input magnitude is normalized by `DirectionalInput`, so diagonal launches do
not gain range. Releasing input accelerates horizontal velocity toward zero;
reversing direction is possible but bounded by the same acceleration.

## Collision and landing

The player uses CP36's horizontal collision radius and a 0.72-grid-unit body
height. Each substep checks grid-derived block prisms, stage bounds, block
fronts and sides, overhangs, and corners. A blocked diagonal tries its axes
independently for stable sliding. Rising contact with an underside cancels
upward velocity.

During descent, landing occurs only when the simulated foot height crosses a
valid support surface at the current precise horizontal position. This avoids
choosing a final grid landing before the trajectory has actually reached it.

## Compatibility

Classic Buttons retain the existing deterministic cardinal jump. Analog
control modes use continuous airborne movement unless the current jump is a
contextual manhole or reset-switch action. Midair jump and grab inputs are
ignored. Pullout and floor-reset switches are evaluated only after landing.

Airborne paths are sampled every 0.06 seconds and capped at 25 waypoints in one
undoable transaction. Waypoints include precise positions, facing, phase pose,
duration, and vertical offset, allowing rewind and Follow camera presentation
to use the actual simulated trajectory. Native level and QR formats are
unchanged because airborne state is runtime-only.

## Deferred validation

Checkpoint 40.1 should manually tune perceived jump height and steering,
inspect narrow overhangs and adjacent platform boundaries, verify every gadget
from arbitrary approach angles, and compare Fixed/Follow camera comfort during
forward and reverse flight.

## Checkpoint 38 preparation

Tap-to-move should issue contextual intentions into the same ground and
airborne controllers rather than directly setting player coordinates. A tap
target should select a ground approach point and optional contextual action;
it must not preselect an airborne landing that bypasses collision simulation.
