# What is that color? — design review, round 4 (build 1.0.0 (7), TestFlight)

All screens are from the running app (iPhone 17 Pro simulator, iOS 26, 1206 × 2622, UI tests). The simulator has no
camera; the café photo stands in for the live feed.

## Round 3 must-fix

| # | Item | Fix | Shots |
| --- | --- | --- | --- |
| 1 | Tone detail button covers content | "Add to palette" pinned in a bottom bar (`.safeAreaInset(edge: .bottom)`, `.bar` material, top divider); scroll content stops above it, +16 pt bottom margin | 07, 07z, dark_07, dark_07z |
| 2 | Scene results truncate at AX sizes | At `dynamicTypeSize.isAccessibilitySize`: one row per colour (44 pt swatch, name / HEX / share stacked and wrapping), HEX never truncates, title wraps, the panel scrolls, Save palette / Pick a detail stack full width | ax_05, ax_05z |
| 3 | Palette note clipped ("Jld Town") | The note is now the strip section's header, on the list's own leading inset; no clip | 11b, 11bz |

## Polish

| Item | Status |
| --- | --- |
| Frozen frame: fill instead of fit | Done. Aspect-fill above the sheet, centred on the image (or the Spot target). While cropping it switches to fit so the whole image can be cropped. 05, 06, 04 |
| Fill screen pour recordings | `recordings/fill-screen-normal.mp4` (0.9 s pour, at ~13 s) and `fill-screen-reduce-motion.mp4` (0.2 s fade). Each: tone detail → Fill screen → Done, then Sunday in Riga → Fill screen → swipe through the bands |
| Camera not asked: hide Scene/Spot + settings | Done. 02c |
| Favorites at AX sizes: names wrap | Done, two lines. ax_08 |
| Welcome wordmark 36 pt | Done. 01 |
| Bottom inset on scrolling screens | Done; scrolled-to-bottom shots 07z, dark_07z, 11bz, 18z |

Nothing from Polish was left for 1.1.

## App Store frames (`AppStore/`)

Rebuilt with your `render.py` from the new captures: frame 2 (frozen frame now fills, no black bars), frame 3 (tone
detail scrolled so the header and the whole Darker and lighter row show), frame 4 (note intact), plus the promo.
Frames 1 and 5 unchanged. All five checked: 1290 × 2796, RGB, no alpha.

## Not in this zip

Real-device live preview captures (bright daylight and a dim room, Scene and Spot): Mārtiņš sends these separately.
