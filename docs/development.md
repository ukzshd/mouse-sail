# Development

Build with `./build.sh`. Run `./scripts/package.sh` to produce an architecture-specific ZIP and SHA-256 checksum in `.build/`. Packaging verifies the signature and runs the test suite again on the extracted app.

The default build uses ad hoc signing. Set `MOUSESAIL_SIGN_IDENTITY` to a local code signing identity to reuse it across builds. Changing signatures may require granting Accessibility access again. The build never creates keys or changes trust settings.

## Code map

- `Sources/App.swift` manages the menu, settings, and permission state.
- `Sources/Engine.swift` distinguishes clicks from drags and transforms wheel events.
- `Sources/Bridge.m` creates gesture events. Keep private API changes isolated here.
- `Sources/Tests.swift` checks movement, direction, wheel deltas, and HID payload creation.

## Before a release

1. Check both languages, first launch, reopening from the menu bar, and login startup.
2. Test both button assignments with wheel reversal on and off. A completed drag must never send a click.
3. Use a long page in Safari, two or more Spaces, and a trackpad. Verify pause, resume, and native middle click.
4. Run the packaging script on the target architecture. Upload the ZIP and checksum together.

To regenerate the icon, run `swift scripts/icon.swift` followed by `iconutil -c icns .build/MouseSail.iconset -o Resources/MouseSail.icns`.

When reporting a bug, include the macOS version, mouse model, assigned actions, and expected and actual behavior. Keep private settings and signing material out of reports.
