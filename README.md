<p align="center"><img src="docs/icon.png" width="96" alt=""></p>
<h1 align="center">MouseSail</h1>
<p align="center">Hold a side button and drag to scroll, switch desktops, or open Mission Control.</p>
<p align="center"><a href="https://github.com/ukzshd/mouse-sail/releases/latest">Download for Apple silicon</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="LICENSE">MIT</a></p>

<p align="center"><img src="docs/settings.png" width="520" alt="MouseSail settings for side buttons, drag direction and wheel speed"></p>

## Get started

Requires **macOS 27 or later**. Tested on Apple silicon with macOS 27.3. The interface supports English and Simplified Chinese.

1. Download the **arm64 ZIP** from [Releases](https://github.com/ukzshd/mouse-sail/releases/latest), unzip it, and move MouseSail to Applications. Quit other mouse remappers first.
2. Open MouseSail, click **Grant Access**, and allow it in **System Settings → Privacy & Security → Accessibility**. Return to MouseSail and click **Enable**.
3. Use the mouse icon in the menu bar to reopen settings, pause, or quit. MouseSail stays out of the Dock.

The download is ad hoc signed and has no Apple notarization. macOS may block it. You can [build locally](#build-locally) instead.

## Default controls

| Button | Click | Hold and drag |
| --- | --- | --- |
| 4 | Paste | Scroll in any direction or navigate in supported browsers |
| 5 | Copy | Drag sideways to switch Spaces, up for Mission Control, down for App Exposé |
| Middle | Native behavior | Native behavior |

Button numbers vary by mouse. Swap either mapping in Settings. **Auto** follows wheel reversal for scrolling and keeps desktop gestures unchanged. Adjust speed, smoothing, and drag sensitivity independently.

## Build locally

Install Xcode Command Line Tools, then run from the repository root.

```sh
./build.sh
open .build/MouseSail.app
```

The script builds the app and runs tests without injecting input. No package downloads or signing account required. See [development notes](docs/development.md) for packaging and hardware checks.

## Privacy and compatibility

MouseSail listens for mouse events and sends shortcuts for click actions. It does not capture keystrokes, read the clipboard, or send telemetry. macOS may display a keyboard and mouse access indicator.

Trackpad-style continuous scrolling passes through, including some high-resolution wheels. Desktop gestures use private macOS APIs and may break after system updates.

Built with SwiftUI and Core Graphics. Gesture work adapted from [Mac Mouse Fix 2.2.6](NOTICE.md).
