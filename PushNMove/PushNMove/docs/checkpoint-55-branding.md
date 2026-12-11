# CP55 — App Icon, Branding, and Launch Experience

## Implemented

- Added PushNMoveIcon.png to Assets.xcassets/AppIcon.appiconset.
- The icon is original project artwork: colorful rounded puzzle blocks, a visible extended block, and a goal flag. It contains no commercial logo, character, or text.
- Added CFBundleDisplayName and CFBundleName values of Push N Move.
- Added AboutView, reachable from the gameplay options menu, with version/build, technology, privacy, AI limitations, and credits language.
- Existing project settings use version 1.0 and build 1; no artificial launch delay was introduced.

## Attribution boundary

The new icon is generated project artwork and has no third-party asset attribution. The pre-existing untracked Quaternius USDZ files remain outside the release staging set because the current project does not show them as target resources and their exact redistribution/license evidence was not available in the repository. The app has a code-generated character fallback, so those files are not required for a clean source build.

## Validation

The AppIcon catalog is wired to the existing ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon setting. Final install-level icon appearance still requires a device or simulator check.
