# What is that color? — design review, round 3 (build 1.0.0 (6), TestFlight)

Thank you for round 2. All screens in `screens/` are from the running app: iPhone 17 Pro simulator, iOS 26, 1206 × 2622,
captured by UI tests. The simulator has no camera, so the café photo stands in for the live feed.

## Round 2 must-fix list: status

| # | Item | Status | Shots |
| --- | --- | --- | --- |
| 1 | Dark camera glass on all chrome over the feed/photo | Done. `.glassEffect(.regular.tint(.black.opacity(0.4)))` + dark scheme; pre-26 fallback black 46 % + ultraThinMaterial; Reduce Transparency → solid #1C1C1E | 02, 02b, 05, 06 |
| 2 | Photos / Switch-camera buttons | Done. Dark glass, 48 pt circles, 22 pt symbols | 02 |
| 3 | Frozen frame hidden by the sheet | Done. The image fits the area between the top bar and the sheet (the sheet overlaps it by 28 pt) and is recomputed as the sheet changes height. Zoom keeps the Spot target centred; a zoomed image narrower than the area stays centred | 05, 06, 06b |
| 4 | Enter HEX shows an untyped colour | Done. Dashed empty swatch + "Type a HEX or pick a color"; no closest name until the input is valid | 13 |
| 5 | Enter HEX sheet translucent | Done. Opaque grouped background | 13 |
| 6 | Scene/Spot tappable during crop | Done. The whole top bar hides while cropping; only Cancel / Apply act | 04 |
| 7 | Reset looks enabled | Done. The Reset chip appears only after a crop or zoom | 05 vs 05b, 06b |
| 8 | Invisible selection circles | Done. 26 pt, 1.5 pt white stroke, black 25 % fill, 0.5 pt dark hairline; selected = Ink + order number | 08b |

## Polish

- Welcome wordmark: this was already the `wordmark` vector asset (outlined paths) at 30 pt. No change; tell us if it
  should be bigger.
- Scene readout mini strip: added (top 4 scene colours, 110 × 8 pt). 02.
- Tone detail: header is 240 pt below the status bar; the camera note stays last before the button. Contrast tiles use
  footnote monospaced digits with "passes"/"fails". 07.
- Bottom inset 96 pt on Favorites, Palettes, Palette detail and Settings.
- Low-chroma merge: two neutrals (both C* < 12) now merge below ΔE 14; hue colours stay at 10. The café frame still
  shows "Two leading colors" (Warm Ivory / Bone) because those two are about ΔE 15 apart.

## Scanner top bar

Built as specified: one row. Left: torch, an empty 44 pt spacer, or Retake/Replace. Centre: Scene/Spot, 168 pt. Right:
Settings or Crop. Under it: the first-use tip (live) or "Full image"/"Selected area" on a dark-glass pill (so it reads
over the photo) with the Reset chip. Zoom + / − sit under Crop on frozen frames.

## Fill screen (V2 carry-over): built for 1.0

- Entry: dark-glass "Fill screen" chip on the Tone detail header (+ double-tap the header), and on the Palette detail
  strip (opens the highlighted band, or the first).
- The view: colour full screen, HEX SF Mono 44 semibold, name (· palette name), Copy / Save / Done, black or white text
  by contrast, centred "On-screen colour — screens aren't paint".
- Palettes: swipe left/right, neighbours peek 22 pt, page dots, "Sunday in Riga · 2 of 3" pill.
- Motion: pours from the top (V2 `FloodShape`, shape only, 0.9 s); Reduce Motion = 0.2 s fade. Swipe down or Done closes.
- Shots 19a (pour), 19b (tone), 19c / 19d (palette, then swiped to the 2nd band).

## The asks you made for round 3

| Ask | Shots |
| --- | --- |
| Dark mode | dark_05, dark_07, dark_08, dark_10 |
| Largest accessibility text (AX5) | ax_02, ax_05, ax_08. Camera chrome and the live readout are capped at AX1 so they never cover the photo; everything else scales fully |
| Camera permission not asked yet | 02c (our in-app explainer; the system prompt appears on top when "Allow camera" is tapped) |
| Camera denied | 02d |
| Real-device live preview, bright and dark scene | Not possible from CI. The owner will send phone screenshots separately |

## App Store screenshots

Rebuilt with your `render.py` / `store.html` from the new captures (02b, 05, 07, 11b Sunday in Riga, 16) in `AppStore/`.
Known issue in frame 4: the palette note's first letter is clipped by a few points. Fixed in the next build; we'll
recapture before upload.

## Questions

1. The café frame's "Two leading colors" (Warm Ivory / Bone): keep it, or merge neutrals even further?
2. Fill screen chip on the palette strip: OK there, or should it move into the Share / Copy All HEX row?
3. The App Store frames: approved as rendered, or any copy changes?
