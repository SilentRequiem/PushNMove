# Push N Move

**A 3D puzzle game and intelligent puzzle editor for iPhone, iPad, and Mac.**

Push N Move is my Hampton University CSC 395 semester project. Players pull and push blocks to create a path through a 3D puzzle, use gadgets to reach goals, and rewind their actions when a move goes wrong. The editor turns original artwork or a user's own image into a puzzle that can be modified, tested, saved, and shared.

The project combines Swift, SwiftUI, RealityKit, Vision, and native Apple media services. It demonstrates software architecture, state management, collision handling, asynchronous resource loading, search algorithms, automated testing, and accessible interface design.

![Push N Move gameplay showing extended blocks and the player character](docs/screenshots/gameplay.png)

*Gameplay captured on December 7, 2026, during development.*

## What it does

- **3D gameplay:** connected blocks, jumping and falling, manholes, pullout and reset switches, flexible goals, camera controls, and action-based rewind.
- **Custom level editor:** paint, select, transform, mirror, assign colors and gadgets, undo/redo, save, and playtest a draft.
- **Image-to-puzzle creation:** import a photo or choose an original procedural sample. Convert the artwork to a grid and evaluate candidate layouts.
- **Create from Text (Mac):** generate artwork with Apple's native Image Playground, then use the same puzzle-construction pipeline.
- **Smart Edit and verification:** preview supported editing requests before accepting them; run bounded solvability analysis, replay verified routes, and request hints.
- **Accessibility and sharing:** three touch-control layouts, remappable Mac keyboard controls, reduced-motion options, non-color identifiers, native level files, and QR sharing.

## Screenshots

<table>
  <tr>
    <th>Home screen</th>
    <th>Level editor</th>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshots/home-screen.png" alt="Home screen with puzzle selection and creation tools" width="100%"></td>
    <td width="50%"><img src="docs/screenshots/level-editor.png" alt="Custom puzzle editing workspace" width="100%"></td>
  </tr>
  <tr>
    <th>Text-to-puzzle preview</th>
    <th>Verified puzzle preview</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/text-to-puzzle-preview.png" alt="Generated tree artwork converted to an unverified puzzle draft" width="100%"></td>
    <td><img src="docs/screenshots/verified-puzzle-preview.png" alt="Puzzle preview with a verified solvable result" width="100%"></td>
  </tr>
</table>

### Solution playback

<img src="docs/screenshots/solution-playback.png" alt="Playback of an independently verified puzzle solution" width="420">

These screenshots were recovered from my December 11, 2026 final project materials. They show development builds and are not evidence of a new validation run on this repository revision.

## Engineering highlights

| Component | Approach |
| --- | --- |
| Game engine | Authoritative grid-based simulation; visual animation follows logical state. |
| Puzzle construction | Artwork conversion with separate fidelity and playability goals. |
| Solvability | Layered planning, cached verified routes, bounded weighted A*, and independent replay validation. |
| Rewind | Recorded actions and reverse presentation rather than reversing rendered frames. |
| Character loading | Cached animation resources and asynchronous Mac preparation with a lightweight fallback. |
| Input | Shared movement logic, normalized keyboard direction, custom bindings, and cancellation on focus loss. |

### Architecture

```mermaid
flowchart TD
    A[SwiftUI views and controls] --> B[GameState]
    B --> C[RealityKit presentation]
    B --> D[Action history and rewind]
    E[Photo or Image Playground artwork] --> F[Artwork conversion]
    F --> G[Puzzle builder]
    G --> H[Solver and independent replay]
    H --> I[Level editor and playtest]
    I --> B
    I --> J[Save and share]
```

The game rules remain separate from RealityKit presentation. Generated artwork passes through a deterministic conversion and construction pipeline. A puzzle receives a verified result only when a solution successfully replays against the game rules.

### Construction modes

| Mode | Behavior |
| --- | --- |
| Automatic / Prioritize Playability | May change the converted artwork to construct and verify a playable layout. |
| Preserve Artwork | Prioritizes visual fidelity and may return an unverified result. |
| Artwork Only | Preserves the converted grid and opens an editable, unverified draft. |

AI assistance is optional. Unsupported requests are reported rather than silently replaced. Native Image Playground generates artwork, not a guaranteed solution; the application performs its own conversion and verification.

## Run locally

1. Clone or download the repository.
2. Open [PushNMove.xcodeproj](PushNMove/PushNMove.xcodeproj) in Xcode with an SDK that supports the project's deployment target.
3. Select the `PushNMove` scheme and an eligible iPhone/iPad simulator or **My Mac (Designed for iPad)**.
4. Build and run.

The application is a Designed for iPad app on Mac, not Mac Catalyst. Native Image Playground text generation is Mac-only and requires supported Apple Intelligence hardware and system-service availability. Photo import, original procedural samples, and manual editing do not require the six optional photographic fixtures.

Background music is optional and is not included in the public source. Missing music does not prevent gameplay. ARKit is not included in the final application.

## Controls

| Action | Mac default |
| --- | --- |
| Move | WASD / arrow keys |
| Jump | Space |
| Grab | Return |
| Rewind | R |
| Pause | Escape |

Touch controls include Invisible Touch, Classic Buttons, and Animated Joystick. Keyboard bindings, touch handedness, control size and opacity, feedback, and accessibility preferences are configurable.

## Testing and limitations

The last confirmed complete automated regression result during development was **486/486**. Debug builds passed on an iPhone simulator and Mac Designed for iPad. This is historical evidence, not a newly executed result for the latest portfolio revision.

Release-build verification and the latest focused test run were blocked by Xcode/CoreSimulator infrastructure issues. Long-duration Mac stability, repeated level transitions, and physical-device acceptance remain incomplete. An intermittent Mac signal-9 termination has not been attributed to a confirmed cause.

Bounded solver exhaustion is inconclusive, and Artwork Only does not guarantee a playable result. Native image generation also depends on Apple system services.

See [validation evidence](PushNMove/PushNMove/docs/final-validation-report.md) and [known limitations](PushNMove/PushNMove/docs/known-limitations.md).

## Project layout

| Path | Contents |
| --- | --- |
| `PushNMove/PushNMove.xcodeproj` | Xcode project |
| `PushNMove/PushNMove/` | Application views, gameplay, models, and resources |
| `PushNMove/PushNMoveTests/` | Regression and algorithm tests |
| `PushNMove/PushNMove/docs/` | Architecture, API audit, validation, and checkpoint documentation |
| `Docs/` | Character assets and technical references |

## Documentation

- [Architecture](PushNMove/PushNMove/docs/architecture-guide.md)
- [Feature inventory](PushNMove/PushNMove/docs/feature-inventory.md)
- [Apple API audit](PushNMove/PushNMove/docs/apple-api-audit.md)
- [Human-centered AI decisions](PushNMove/PushNMove/docs/human-centered-ai-evidence.md)
- [Documentation index](PushNMove/PushNMove/docs/documentation-index.md)
- [Release-readiness notes](RELEASE_NOTES.md)

## Credits and usage

Inspired by the block-pushing puzzle genre, including Pushmo. This is an independent educational project, not an official Nintendo product.

Character artwork: Casual2_Male from Quaternius's [Ultimate Animated Character Pack](https://quaternius.com/packs/ultimatedanimatedcharacter.html), distributed under CC0 1.0. See [character asset provenance](Docs/Character-Assets.md).

The public source excludes local music and optional photographic samples with incomplete or restricted standalone redistribution rights. See [photo fixture attributions](PushNMove/PushNMove/docs/photo-fixture-attributions.md) and [LICENSE.md](LICENSE.md). Public visibility does not grant an open-source license.

Built by Michael Amoo as a computer science semester project.
