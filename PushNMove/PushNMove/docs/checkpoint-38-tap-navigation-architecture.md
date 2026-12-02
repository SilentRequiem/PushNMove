# Checkpoint 38 Tap Navigation Architecture

## Input and scene selection

Tap-to-Move + Contextual Actions is a fourth persisted control mode. Invisible
Touch remains the default, and the three earlier modes retain their existing
identifiers. Changing modes cancels current touch and navigation state.

The board builds a presentation-only selection layer alongside its rendered
geometry. Ground and occupied block cells receive RealityKit input targets with
collision filters that have empty physics groups and masks. They participate in
the nearest visible tap hit test but never in gameplay collision. Scenery,
lighting, the backboard, and character do not receive selection targets.

The selected hit is converted once into scene coordinates. Its entity category,
hit position, authored cell, current extension depth, and elevation produce a
stable `SceneSelectionTarget`. Camera movement never reinterprets that target.
This works with all camera perspectives and Fixed or Follow tracking because the
system hit test uses the active camera.

## Route planning

`TapRoutePlanner` first samples the direct segment at 0.05-grid intervals. When
blocked, it performs bounded A* over a quarter-grid lattice with eight-way
neighbors. Every node and segment uses the CP36 collision radius, stage bounds,
block depth rectangles, and continuous support rules. Diagonal edges are
sampled, preventing corner cuts. The search visits at most 2,500 nodes and emits
at most 48 simplified waypoints.

Planning is performed only when a destination is selected or replaced, not each
rendering frame. Automatic routes remain on the player's current elevation and
reject unsupported surfaces, unsafe ledges, other elevations, and unreachable
approach positions.

## Movement and arrival

Waypoints are executed by feeding normalized directional intentions to the
existing CP36 `beginContinuousMovement`, `updateContinuousMovement`, and
`endContinuousMovement` transaction. Walking speed, turning, collision,
animation, camera tracking, goal checks, gadget rules, move counting, and rewind
sampling therefore remain authoritative in `GameState`. Navigation never
assigns player coordinates or performs visual-only interpolation.

Arrival tolerance is 0.08 grid units. Each route is revalidated against the
level before and during execution, and stops after a bounded sequence of
stationary updates. One executed route is one continuous movement history event.
Rewind uses the recorded path and never regenerates or resumes a destination.

## Contextual targets and actions

Block hits distinguish exposed tops, front faces, and extended side faces. Face
selection resolves a safe approach position and navigates there when reachable.
Selection never moves puzzle geometry. Grab, Push, Pull, Release, and Jump remain
explicit actions, and their enabled states come from the existing CP35 rules.
Selecting while already grabbing is rejected until Release is chosen.

Gadget and goal selections resolve to their physical locations but do not
activate them. Existing exposure, contact, landing, obstruction, and completion
rules must still be satisfied by actual movement or an explicit Jump.

## Airborne integration

Jump uses the most recent navigation direction as the CP37 launch intention.
Tapping during flight updates only the bounded airborne steering intention. It
does not select a landing, chain another jump, or resume ground navigation after
landing. Contextual manhole and reset-switch jumps continue through their
existing action rules.

## Cancellation and lifecycle

Navigation is cancelled by destination replacement, manual directional input,
Reset, rewind, level changes, control-mode changes, geometry changes, goal
completion, app interruption, and view dismissal. Cancellation closes the
continuous movement transaction and clears stale tasks and directional input.

## Presentation and deferred validation

A small presentation-only marker identifies the selected destination. Invalid
targets use reduced opacity and a compact unreachable message. Contextual action
buttons are separate from the scene gesture, so interface taps do not issue
movement targets.

Checkpoint 40.1 should manually evaluate hit areas at oblique camera angles,
occlusion along connected-block seams, route comfort on narrow platforms,
contextual button ergonomics, retargeting animation continuity, and airborne tap
steering. These behaviors have automated and smoke-test coverage but are not yet
manually approved.

## Checkpoint 39 preparation

Control customization should keep the stable `GameControlMode` identifiers and
route all remapped actions through the shared `PlayerAction` dispatch. It can
customize layout, scale, opacity, or handedness without changing navigation,
selection, movement, or puzzle rules.
