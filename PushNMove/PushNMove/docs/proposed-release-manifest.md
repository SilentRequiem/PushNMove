# Portfolio Source Manifest

The public-facing source tree includes the Xcode project, Swift sources, required resources, eight production Quaternius character clips, automated tests, and technical documentation.

## Included

- `PushNMove/PushNMove.xcodeproj` and the application source tree.
- `PushNMove/PushNMoveTests/` and the active test plan.
- Idle, Walk, Jump, PickUp, Shoot_OneHanded, Walk_Carry, StandUp, and Victory USDZ files.
- Root README, copyright notice, release-readiness notes, and technical documentation.

## Local only

- Academic documents, slide decks, original recordings, evidence folders, and generated submission packages.
- Music tracks whose distribution rights have not been established.
- Run and Run_Carry USDZ variants, which are not needed by production gameplay.
- Six optional photographic fixtures. Four have unresolved source provenance; the two Pexels samples are excluded because of standalone redistribution restrictions.
- Xcode user data, credentials, signing files, DerivedData, and test outputs.

The optional media are not required for the default gameplay, original procedural samples, or photo importing. This is a source-tree cleanup, not a history rewrite. Earlier revisions may still expose excluded files; review history and public branches before certifying redistribution clearance.

## Release gate

The last confirmed full regression is 486/486, and historical Debug builds passed. Release configuration, latest tests, clean-checkout execution, extended Mac stability, and physical-device acceptance remain outstanding. Do not tag or advertise a fully validated production release until these checks are recorded. A source-only portfolio snapshot may be described as such, with the validation limitations stated explicitly.
