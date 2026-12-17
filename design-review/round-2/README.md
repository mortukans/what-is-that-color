# What is that color? — design review, round 2 (build 1.0.0 (2), TestFlight)

## Direction change: V2 "Hold it up" is dropped

Build 1 shipped V2 exactly as designed: the front camera with the screen flashing white → dark → white, the colour
flooding the display, calibration with white paper, and the Today list. The owner tested it on a real iPhone and the
colour readings were **not reliable**, so V2 has been **removed completely** (reading screens, flood, Today, calibration,
the ••• menu).

**The product is now V1 from the original brief:** the Scan tab opens on the live rear-camera scanner ("Point at it" in
V2 terms). Everything else from package 1.0 stays: Scene/Spot, freeze, crop, photo import, tone detail, favorites,
palettes, HEX entry, PNG/HEX export. Brand, icon and tokens unchanged.

Still hidden for 1.0 (next release, as the brief allows): Pairings, Compare, Recent scans, CSS/SwiftUI export.
No accounts, no ads, no network, English only. The app starts empty (no sample favorites/palettes).

## Screens (all real, from the running app)

Taken by UI tests on the iPhone 17 Pro simulator (iOS 26). The simulator has no camera, so the bundled café photo stands
in for the live feed. On a phone it's the real camera preview.

| Shot | Brief screen | Notes |
| --- | --- | --- |
| 01_welcome | 01 Welcome | Copy as the brief. Use camera asks for camera access, then opens Scan. |
| 02_scan_scene_live | 02 Live scanner | Top left: torch (real device, rear camera only). Recents button removed for 1.0 → top left is empty in the simulator. |
| 02b_scan_spot_live | 02 Spot | Tap sets the target; drag shows the loupe. |
| 04_crop | 04 Frame review / crop | |
| 05_scene_results, 05b_…_cropped | 05 Scene results | Café photo gives the "Two leading colors" state. |
| 06_spot_inspector_frozen | 06 Spot inspector | |
| 07_tone_detail | 07 Tone detail | "Find pairings" hidden (next release). |
| 08_favorites, 08b_…_select | 08 Favorites | Seeded by the test with the brief's fixtures. |
| 10_palettes, 11_palette_detail | 10, 11 | "Compare" hidden (next release). |
| 12_palette_editor, 13_enter_hex | 12, 13 | |
| 16_export_card | 16 Export | Only PNG Card and HEX List for 1.0. |
| 18_settings | 18 Settings | Scanning, Appearance, Privacy, tips, version. History section hidden with Recents. |

Not shown (needs a real camera): live preview itself, camera permission prompt, camera denied/interrupted states.

## What we'd like from you

1. **A review of the V1 screens as built**: spacing, type, glass on the camera chrome over light photos (e.g. Settings and
   Retake/Crop/Reset over the pale sky in 02/06 are low-contrast).
2. **Scanner top bar for 1.0**: with Recents hidden, the top left has only the torch on a real device. Rebalance it
   (torch + settings on one side? something else in the free spot?).
3. **App Store screenshots and promo layout** for the listing (6.9" iPhone), now that V2 is out. The brief's three hero
   frames (live Spot on the cup, frozen Scene results, Sunday in Riga palette) still fit.
4. Anything in the V2 package that should carry over to V1 (for example the full-screen colour result as a tone detail
   style) is welcome as a proposal, but **without** the front-camera reading.
