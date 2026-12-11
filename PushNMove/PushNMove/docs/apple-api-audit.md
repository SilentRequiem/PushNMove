# Apple API Audit

| Framework/API | Actual source | User-facing use | Implementation | Validation |
| --- | --- | --- | --- | --- |
| SwiftUI | ContentView.swift, LevelEditorView.swift, generator/settings views | Gameplay HUD, unlocked level navigation, editor, settings, creation workflows | Implemented | Xcode Debug builds pass; latest confirmed full regression baseline is 486/486; current test execution remains environment-limited |
| RealityKit | Game/BoardRenderer.swift, Game/CharacterActor.swift, ContentView.swift | 3D board, character, blocks, camera | Implemented | Build and model tests; device visual checks remain manual |
| AVFoundation | Models/MusicPlayer.swift, Audio/ | Music and sound effects | Implemented | Automated state coverage; physical audio pending |
| Vision | Models/ImagePuzzleImageProcessor.swift | Subject/foreground recognition for image puzzles | Implemented | Image fixture tests |
| PhotosUI/UIKit | ImagePuzzleGeneratorView.swift | Photo selection/capture and orientation handling | Implemented | Image generation tests; camera UI pending |
| ImageIO/Core Image | Models/ImagePuzzleImageProcessor.swift, LevelShareView.swift | Image decode/orientation and QR generation | Implemented | Round-trip tests; device scanner pending |
| Foundation Models | Models/FoundationModelsAvailability.swift, FoundationModelsTextInterpreter.swift | Optional structured interpretation | Implemented conditionally; offline parser remains authoritative fallback | Availability/fallback tests; no unobserved model response claimed |
| Foundation/Observation | Puzzle models, GameState.swift, persistence | Authoritative state, save data, solver/editor models | Implemented | Covered by the 486-test plan; current full rerun remains environment-limited |
| CoreTransferable/UniformTypeIdentifiers | LevelShareView.swift, LevelFileCodec.swift | Native level sharing/import | Implemented | Native/QR round-trip tests |

## Final device warning audit

- `AVAudioSession` activation on the main thread is attributable to `MusicPlayer.configureSessionIfNeeded()` because `MusicPlayer` is intentionally `@MainActor`. No change was made during release cleanup because moving session setup without changing the actor-owned player lifecycle would add audio-state risk; recheck with Instruments/console on a physical device.
- No source call site uses the deprecated RealityKit `EnvironmentResource` API. The environment-resource and repeated bind-point messages appear to be framework/runtime diagnostics; unresolved.
- The current SwiftUI `.onChange` handlers use the two-value form. No source location was confirmed for the reported repeated `Int` callback or state-during-view-update warning; unresolved.
- A device capture reproduced one `SystemGestureGate` timeout, but no app crash or incorrect interaction was observed. Coordinate-conversion and gesture-timeout messages remain unresolved framework/device diagnostics pending a reproducible app interaction.
| ARKit | Archived AR branch only | Experimental AR placement/preview | Not in stable release | Deferred; physical camera feed was not conclusively resolved |

GameController/controller support and Tap-to-Move were intentionally removed and are not release features.
