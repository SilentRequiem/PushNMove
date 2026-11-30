# Checkpoint 34.1 Rewind Presentation Recommendations

The logical undo stack already restores a complete `Level`, `PlayerState`, move count,
and goal state. A presentation rewind should supplement each snapshot with a typed event;
the snapshot remains the final authority if an animation is interrupted.

## Common event envelope

Record the action kind, logical start and end states, facing before and after, affected
cells with their start and end depths, ordered waypoints, and whether character and block
motion are simultaneous. Store durations as presentation hints rather than game rules.
Reverse playback should lock input, cancel pending forward presentation tasks, play the
waypoints in reverse, then reconcile every entity to the restored snapshot.

## Event ordering

1. Capture the pre-action snapshot and presentation state.
2. Resolve the complete logical action.
3. Record one event containing all intermediate waypoints and simultaneous changes.
4. During undo, restore the logical snapshot first but hold visuals at the current state.
5. Play the reversed event and finish by snapping visuals to the restored logical state.

## Action-specific information

- **Walking:** start/end grid positions, facing change, and step cadence. Reverse with a
  normal walk clip facing the direction of travel; restore the original facing at the end.
- **Jumping:** launch, apex, and landing positions. Reverse the same arc instead of using
  a straight interpolation.
- **Falling:** unsupported ledge waypoint, vertical landing position, and landing pose.
  Reverse landing first, rise vertically to the ledge, then reverse any preceding step.
- **Grab/release:** target cell, side of contact, and facing. These are input-state events
  with no move-count change and should bracket block movement events.
- **Push/pull:** character and every connected block's start/end depth. Animate the group
  and character simultaneously with identical timing.
- **Manhole traversal:** source/destination gadgets plus approach, enter, hidden transfer,
  emerge, and recovery waypoints. Reverse emergence into the destination and emerge from
  the original source; never interpolate across the open board.
- **Pullout switch:** switch ID, depressed/released timing, affected cells, and any player
  support movement. Reverse all affected groups together while maintaining player contact.
- **Reset switch:** switch ID, character landing position, and every retracted cell's prior
  depth. Reverse all groups together; keep the character on the floor switch throughout.

Suggested nominal timing is 0.18 seconds for block depth transitions, 0.30 seconds for a
walk step, 0.35 seconds for jump or fall segments, and the existing staged portal timing
for manholes. Playback should scale these values consistently when a rewind speed changes.

## Implemented architecture

`GameActionEvent` is compact metadata attached to the existing 100-entry snapshot stack.
It records the action kind, player and grab states, ordered waypoints, block depth deltas,
gadget metadata, simultaneous movement, and completion state. `GameState.rewindOne()`
restores the authoritative snapshot without executing gameplay rules and returns a
`RewindTransaction` for presentation.

`RewindPresentationController` owns reverse playback and cancellation. It holds visuals at
the action's after-state while the logical snapshot is restored, then plays waypoints in
reverse. Portal transfer occurs only while the character is hidden. Cancellation tokens
prevent stale forward or reverse tasks from changing a reconciled state.

The reference control is hold-to-rewind. Push N Move additionally supports a short tap for
one event. A 0.32-second threshold separates the gestures, so a hold cannot also produce a
tap. Releasing a hold finishes the active event and stops at that safe boundary. Reverse
presentation uses 72 percent of forward segment durations plus 60 milliseconds between
continuous events; forward gameplay timing is unchanged.

## Extension points

Waypoints contain complete `PlayerState` values plus a presentation offset rather than
assuming a four-direction straight line. Future diagonal jumps can add horizontal launch,
apex, and landing waypoints, and future free movement can store sampled or authored path
points without changing snapshot restoration, gadget transactions, or controller ordering.
