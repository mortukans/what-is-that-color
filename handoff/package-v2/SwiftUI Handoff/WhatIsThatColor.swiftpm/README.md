# What is that color? — SwiftUI project

Open `WhatIsThatColor.swiftpm` in Xcode 16 or newer (File › Open…) or Swift Playgrounds 4.5+. iOS 17 minimum, no dependencies.
Liquid Glass (`.glassEffect`) is used automatically when built with the iOS 26 SDK; older SDKs fall back to `.regularMaterial`.

**Status: design-pass code. It was syntax-checked but not compiled or run on a device in this pass.** Expect a short round of compiler fixes.

## What is simulated

| Area | Design pass | Production |
| --- | --- | --- |
| Camera | `SimulatedCamera` returns the café photo (`Resources/Samples/cafe.jpg`); front camera is the same frame mirrored | AVCaptureSession feed (sRGB, ~12 Hz) behind `CameraFeed` |
| Permission | Welcome shows the alert and sets `ScanSession.cameraState` | `AVCaptureDevice.requestAccess` |
| Photo import | `PhotoPickerSheet` grid of bundled fixtures + a real `PhotosPicker` button (item not yet loaded) | Load `PhotosPickerItem` data → `ScanSession.open` |
| iCloud download | 1.2 s delay on the “holiday” fixture | Real download progress |
| Analysis | Real: `Analyzer` (k-means in Lab, ΔE merge, Other, largest remainder). The untouched café frame uses the staged 62/21/12/5 shares | Same code |
| Saving | Real JSON store in Application Support; `simulateSaveFailure` flag for the retry state | Same, or SwiftData |

## Map

- `App/WhatIsThatColorApp.swift` — App, `RootView` (TabView + NavigationStack per tab), `Route`, `Router`, sheets
- `Core/` — `ColorMath` (HEX/RGB/HSL/Lab, ΔE, WCAG contrast, harmony), `Models` (Tone, Palette, naming, VoiceOver phrasing), `Analyzer`, `ScanSession`, `Store` (AppStore, fixtures, toasts, undo), `Theme` (tokens, motion, glass)
- `UI/Components.swift` — LensMark, TwoToneTarget, SampleLoupe, LiveReadout, ToneChip, ToneRow, CoverageStrip, PaletteStrip, FavoriteButton, CopyValueButton, PalettePreview, EmptyState, AccessNotice, buttons, ToastView
- `Screens/` — Scanner (02–06), Welcome + ToneDetail (01, 07), Collections (08–13), Tools (14–18)
- `Resources/Assets.xcassets` — AppIcon (default/dark/tinted), wordmark + mark (vector), 15 colour sets = `Color Tokens/tokens.json`

Every screen has `#Preview`s named like the design frames (“05 / Scene / Results / Dark”).

## Rules that must survive implementation

1. Measured colours are created only through `Color(RGB)` (explicit sRGB) and drawn with `SampleFill` — flat, opaque, no animation.
2. Only outlines, positions and chrome opacity animate. The freeze transition morphs the lens outline into the coverage strip; the strip is already final.
3. Favourites are keyed by HEX: heart → unheart → heart leaves one favourite. Palettes store copies of tones, so removing a favourite never changes a palette.
4. Later-release screens (Pairings, Compare, Recents, CSS/SwiftUI export) carry `NextReleaseBadge` and can be hidden by removing their routes.
