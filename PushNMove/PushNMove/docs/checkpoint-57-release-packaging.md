# CP57 — Release Packaging and Submission Readiness

## Packaging decision

The release candidate is the tracked PushNMove Xcode project plus required source and documentation. Pre-existing personal reports, evidence folders, and untracked USDZ files are excluded from the submission staging set unless their ownership, license, and target membership are separately confirmed.

The app has a code-generated character fallback and the clean tracked project does not list the USDZ files as target resources. This makes the USDZ files unnecessary for a self-contained build, but their provenance remains unresolved and they should not be redistributed by assumption.

## Release settings audited

- Display name: Push N Move.
- Version/build: 1.0 / 1.
- Deployment target: iOS 27.0 as configured by the project.
- Devices: iPhone and iPad families.
- Landscape orientations plus portrait-upside-down as currently configured.
- Camera usage description is present for image/QR workflows.
- No private signing identity, API key, or external service is required by source.
- No final release tag or App Store submission was created.

## Clean-copy procedure

A sanitized temporary submission folder was created at /private/tmp/PushNMove-Semester-Submission-20261207 and zipped to /private/tmp/PushNMove-Semester-Submission-20261207.zip. unzip -tq passed. The clean-copy command-line build reached Swift compilation but was blocked by the local Swift macro service returning a malformed ObservationMacros response; the Xcode MCP build-for-testing remained successful. No existing workspace files were deleted.
