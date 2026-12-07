# CP40: Physical Controller Support

The controller layer uses Apple's standard `GameController` extended-gamepad profile. It selects one compatible extended gamepad, observes connection and disconnection notifications, clears held input on disconnect, and exposes the current vendor/profile for settings UI.

Semantic mappings are normalized before gameplay consumes them: the left stick is preferred over the d-pad, the d-pad remains a cardinal fallback, radial dead zones are applied, and sensitivity is clamped to the existing accessibility range. A bottom face button maps to jump, left shoulder to grab, the secondary face button to interaction, Y/undo to undo plus held rewind, Menu to pause, Options to hint, and the right stick/shoulder to bounded camera commands.

Touch schemes remain independent. Controller input is single-player only, and deterministic `ControllerInputSnapshot` values are injected in tests. The simulator has no physical Bluetooth controller, so hardware connection, haptic feedback, and real-time gameplay action delivery remain manual checks.
