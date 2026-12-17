# What is that color? — design review, round 1 (build 1.0.0 (1), TestFlight)

All screens in `screens/` are real screenshots from the running app (iPhone 17 Pro simulator, iOS 26), taken by UI tests.
The simulator has no camera: **Hold it up** returns the package's fixture colours in order, and **Point at it** shows the
bundled café photo instead of the live feed. On a real iPhone both use the cameras.

## What was built from package V2

| Shot | Design frame | Notes |
| --- | --- | --- |
| V2-01_idle | 01 idle | As designed, plus a small ••• menu (top right) and a "Calibrate for true colors" link while not calibrated. Tab bar visible (see open questions). |
| V2-02 / V2-03 | 02–05 reading steps | White → near-black → white with the hairline. Status bar, tab bar and halo hide during reading; halo is off during "Reading the room" so the screen is truly dark. |
| V2-09 … V2-12 | 09–12 results | HEX in SF Mono 44, name · time · "held up". **Material label dropped** (owner decision: nothing can detect fabric/linen). "not calibrated" is appended when no screen-white reference exists. |
| V2-10 / V2-12 right edge | earlier colours | Today's earlier colours stack on the right edge; tap floods back to one. |
| V2-12b_saved_toast | — | Save → favourite + toast. |
| V2-13_today | 13 Today | Persisted for the day. Clear + Make palette. Tap a band → tone detail. |
| V2-menu | — | New: ••• → Point at it, Today's colors, Calibrate, Settings. |
| V2-calibrate | spec "Settings › Calibrate" (not drawn) | **New screen, please design.** Full-screen; during the run the whole screen becomes the light. Offered once on first use, skippable. |
| 01_welcome | 01 Welcome | Copy updated for V2: "Hold something up to your iPhone, point the camera, or choose a photo…". |
| 02 / 02b / 04 / 05 / 05b / 06 | V1 scanner (now "Point at it") | Top left is now "Hold it up" (Recents removed for 1.0). Torch button appears on real devices with the rear camera. |
| 07, 08, 08b, 10, 11, 12, 16, 18 | V1 collections + tools | As package. Settings regrouped: Hold it up (calibration), Point at it, Appearance, Privacy, tips. |

Hidden for 1.0 (next release): Pairings, Compare, Recent scans, CSS/SwiftUI export. The app starts empty (no seeded favourites/palettes).

Not shown: Recovery states "Bring it closer" / "Too much light around it" (only reachable with a real camera; same layout as idle with the package copy), camera-denied state.

## Open questions for the designer

1. **Tab bar on Hold it up.** Frames show none. We kept the tab bar on idle and results (hidden while reading and during the flood) so Favorites/Palettes stay one tap away. OK, or should Hold it up be full-screen with another route to the library?
2. **Calibration screen** needs a proper design (currently a plain text screen with a paper icon).
3. **Idle chrome**: the ••• button is our addition; please place it properly or suggest another home for Point at it / Calibrate / Settings.
4. App icon / wordmark used as delivered in the package.
