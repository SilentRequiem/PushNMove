# Checkpoint 36 Movement Architecture

## Reference findings

The local technical reference confirms that character movement accepts the
Circle Pad as well as cardinal buttons while puzzle blocks remain fixed to a
two-dimensional wall grid and move only along their depth axis. It also
confirms front and exposed-side grabbing, depth-constrained block movement,
top-side gadget activation, and action-based rewind.

The available reference material does not define exact analog acceleration,
character collision radius, frame simulation rate, or dead-zone constants.
Those values are therefore original implementation choices tuned to preserve
the approved block size and walking cadence.

## Runtime coordinate model

`PlayerState` retains its integer column, depth, elevation, and cardinal facing
as the compatibility projection used by authored levels and deterministic
puzzle rules. Runtime ground presentation adds precise column/depth coordinates
and a continuous facing angle. Level and QR formats are unchanged, and encoded
player state retains its legacy fields.

Classic buttons continue to execute the existing grid actions. Analog controls
run a deterministic ground simulation and update the integer projection to the
nearest cell for compatibility checks.

## Input and collision

Directional input preserves any angle, remaps a circular dead zone, and clamps
its magnitude to one. Walking uses the CP31 cadence of one grid unit per 0.35
seconds. Each update is split into steps no larger than 0.10 grid unit.

The character uses a 0.28-grid-unit collision radius against grid-derived block
rectangles. A blocked diagonal first tries its independent axes, producing wall
sliding without allowing diagonal corner cuts. The stage bounds are checked by
the same simulation. The presentation-only backboard is not involved.

## Compatibility behavior

- Classic movement, jumping, grabbing, pushing, and pulling remain discrete.
- A jump from a fractional position uses the nearest compatibility cell and
  returns to exact grid coordinates before the existing jump rule executes.
- Analog block movement while grabbing remains depth-axis-only and uses the
  existing block validation.
- Goal and top-side switch checks use forgiving local activation radii.
- Manhole and reset-switch jump activation continue through their existing
  rules.
- Follow camera input comes from the rendered precise player position.

## Rewind granularity

One uninterrupted analog press is one movement transaction and one counted
move. Waypoints are sampled by elapsed time and capped at 19 points per event,
so history remains bounded. Falling adds a ledge waypoint followed by a
vertical landing waypoint. Rewind uses those precise positions and continuous
angles, then reconciles to the authoritative snapshot.

## Checkpoint 37 preparation

Diagonal jumping should reuse precise ground coordinates, continuous angles,
the collision footprint, and time-based waypoints. It should add a dedicated
airborne state with a horizontal launch vector and swept landing checks rather
than broadening the ground simulator or changing block coordinates. The
existing compatibility jump should remain available to classic controls and
deterministic tests.
