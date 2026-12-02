# Checkpoint 39 Control Customization Architecture

## Preference model

`ControlPreferences` is the single observable, testable owner of touch-control
customization. It accepts an injected `UserDefaults`, validates every stored
value, and persists each setting under a versioned key. The existing
`PushNMove.controlMode.v1` raw values remain unchanged, so prior selections are
retained. Camera tracking continues to use `PushNMove.cameraTrackingMode.v1`.

Defaults reproduce the approved controls: Invisible Touch, right-handed layout,
100% size and opacity, 1.0 sensitivity, 25% normalized dead zone, hold-to-grab,
haptics enabled, and guides, reduced decorative motion, and non-color identifiers
disabled. Size is clamped to 80–130%, opacity to 40–100%, sensitivity to 0.6–1.6,
and dead zone to 5–45%. Restore Defaults changes only these preferences.

## Layout and input mapping

Handedness changes interface placement, never world axes. Invisible Touch swaps
the actual movement and action halves. Animated Joystick mirrors the joystick and
action group. Classic Buttons mirrors its directional and primary-action sides.
Tap-to-Move keeps scene selection unchanged and moves its contextual action tray
to the preferred side.

Sensitivity scales physical gesture displacement before `DirectionalInput`
normalization. Dead zone is applied in the same normalized input constructor.
The output remains capped at magnitude 1, so walking speed, jump range, airborne
steering limits, physics, and navigation rules are unchanged. Input changes and
settings presentation close active continuous movement, navigation, rewind, and
grab transactions through existing cancellation paths.

Invisible Touch retains hold-to-grab by default and optionally maps a completed
hold to the authoritative Grab/Release actions as a toggle. Other modes retain
their explicit buttons and Tap-to-Move retains contextual actions.

## Feedback and accessibility

`HapticFeedbackRouter` is the sole gateway for gameplay haptics. It covers block
contact, gadget activation, invalid interaction, destination arrival, and goal
completion. Disabling it does not change logical actions or recorded events.

Effective reduced motion is the union of the system Reduce Motion setting and the
game preference. It removes the joystick return spring and optional interface
animation. Essential character travel, jumps, falls, block extension, camera
tracking, and rewind trajectories are intentionally retained because they convey
game state.

Optional presentation-only symbols provide redundant identification for colors
used by manholes and pullout switches. Matching gadget and block colors share a
stable symbol. The generated entities have no collision or input components and
do not alter serialization or matching rules. Rendering is signature-cached so
labels rebuild only when relevant board geometry changes.

Settings use a scrollable native Form, semantic text styles, labeled sliders,
and mode-specific sections. Gameplay buttons expose stateful labels and hints;
rewind has a direct accessibility action in addition to its hold gesture;
Invisible Touch supplies accessible cardinal, Jump, Grab, and Release actions;
and decorative RealityKit entities are hidden from VoiceOver. Full nonvisual
puzzle inspection and scene target exploration are not implemented, so this is
not a claim of complete VoiceOver accessibility.

## CP40 preparation

Touch controls continue to dispatch the same `PlayerAction` and normalized
`DirectionalInput` values. A physical controller can therefore map buttons to
`PlayerAction`, map sticks through the preference dead-zone/sensitivity function,
and use the existing begin/change/end cancellation phases without another player
movement controller. Controller-specific mappings should be stored separately
from these presentation preferences while sharing the haptic and action dispatch
boundaries.

## Deferred CP40.1 validation

Manual validation should cover mirrored layouts on small phones and iPads,
portrait/landscape safe areas, all Dynamic Type accessibility sizes, VoiceOver
focus order and custom actions, Switch Control, sensitivity comfort, toggle-grab
cancellation, optional guide visibility, symbol legibility from every camera
angle and block depth, haptic comfort, and effective Reduce Motion behavior.
