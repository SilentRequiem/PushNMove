# Proposed Release Manifest

Prepare only after owner approval, current Debug/Release builds, and a clean release checklist review.

- `PushNMove.xcodeproj`
- `PushNMove/` application source, required resources, asset catalogs, Image Playground integration, and approved documentation
- The eight production Quaternius resources: `QuaterniusHero_Idle.usdz`, `QuaterniusHero_Walk.usdz`, `QuaterniusHero_Jump.usdz`, `QuaterniusHero_PickUp.usdz`, `QuaterniusHero_Shoot_OneHanded.usdz`, `QuaterniusHero_Walk_Carry.usdz`, `QuaterniusHero_StandUp.usdz`, and `QuaterniusHero_Victory.usdz`, after export lineage is reviewed against `Docs/Character-Assets.md` and the CC0 source record
- `PushNMoveTests/` and the active test plan
- root `README.md`
- root `.gitignore`
- `PushNMove/docs/documentation-index.md` and approved current technical documentation
- `PushNMove_CP58-63_Progress.md`
- approved license/attribution files

Exclude generated build products, DerivedData, `.xcresult` bundles, personal evidence, technical-report source/output, presentation files, prior submission ZIPs, local `Run`/`Run_Carry` resources, local music until rights are recorded, and photographic fixtures whose attribution remains pending. Before packaging, review every currently untracked source/resource and intentionally decide whether it is required; the live app presently depends on untracked files, so `git archive` alone is insufficient.

Publication recommendation: create a private semester-submission checkpoint first. Do not label it a fully validated `v1.0.0` release while Release builds, complete test execution, long-idle Mac stability, and remaining media permissions are incomplete.
