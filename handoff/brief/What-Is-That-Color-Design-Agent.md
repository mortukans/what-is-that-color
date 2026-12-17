# What is that color?
## Graphic design agent · iPhone UI and interactive prototype

You are the creative director, brand designer, motion designer and lead iOS product designer. Own the complete design package from the first brand concept through SwiftUI handoff. Create the finished, editable interface for **What is that color?** Use the design tools available to you. Deliver actual screen designs, reusable components and a linked prototype. A written proposal or a single concept image is insufficient.

If you work in SwiftUI, deliver previewable views with local fixtures and working navigation. Simulate camera, photo selection, analysis and saving for this design pass. If you work in a visual design tool, deliver editable frames, components, variants and interaction links with SwiftUI handoff notes. Keep text and controls editable. Use the same café photo across all related states.

### Required package · Brand, product and motion

Deliver one cohesive identity across the logo, app icon, all 18 screen experiences, animated prototype and shared palette cards. Design for a person who wants an immediate answer in a shop and a creative professional who needs precise, reusable values. Aim for a distinctive, beautifully finished product that feels recognizable even with the wordmark hidden.

#### A. Establish an original visual idea

Develop three genuinely different identity concepts. Show each as a monochrome mark, small app icon, live scanner and exported palette card. One direction should explore how the circular sampling lens can reveal a band of color. Give the other two different silhouettes and visual ideas. Compare recognition at small sizes, originality, legibility on photography and potential for motion. Select and refine the strongest direction independently. Explain your choice in a short creative rationale.

Carry one signature detail from the winning mark into the scanner, transitions and shared cards. For example, the outline of the sampling lens could open into the palette strip when a frame freezes. Keep measured colors unchanged throughout. Avoid generic rainbow wheels, decorative glass on every surface and stock camera symbols as the entire identity.

#### B. Deliver the logo suite and app icon

- Draw an original vector symbol, custom wordmark using the exact title “What is that color?”, horizontal and stacked lockups, standalone mark, monochrome and reversed versions. Include full-color versions for light and dark backgrounds.
- Design the iPhone app icon as a dedicated composition. Supply editable layers, a 1024 × 1024 master PNG and previews in standard, dark, clear and tinted appearances. Inspect at 60, 40 and 29 pt beside other icons.
- Provide editable vector originals, outlined SVG and PDF artwork, and transparent PNG logo exports at 1×, 2× and 3×. Include minimum size, clear space measured from the mark, approved backgrounds and examples of incorrect use. Verify all exported files open correctly.

#### C. Make a strategic color decision

Compare two candidate brand palettes on the same screens and choose one. Show how each performs over a neutral café scene, saturated flowers, a dark night photo and a photo dominated by the proposed accent. Explain how your chosen palette supports recognition, reading order, trust in the sample and legibility. The café colors below are test content. Choose brand colors independently.

| Color role | Required decision |
| --- | --- |
| Brand | Pick a primary signature color, supporting neutrals and any justified secondary accent. Identify where each appears and where to avoid it. |
| Interface | Define light and dark backgrounds, elevated surfaces, primary and secondary text, controls, borders, focus, selection and disabled states. |
| Feedback | Specify success, warning and error colors with icons and text. Make a red sample visually distinct from an error. |
| Measured content | Preserve actual sample values in chips, strips and exports. Keep brand tint and glass effects outside those surfaces. |
| Camera overlays | Design a fallback backing for busy images, plus a two-tone target and selection marks that survive white, black and matching hues. |

For every fixed token, deliver a semantic name, light and dark sRGB HEX and RGB values, usage example and SwiftUI mapping. For system colors and materials, document the native role and fallback. Supply editable design variables and a matching JSON token file. Record measured contrast ratios for approved foreground/background pairs. Target at least 4.5 to 1 for normal text and 3 to 1 for large text and meaningful control boundaries. Demonstrate corrections for any failed combination.

#### D. Produce a complete brand book

Deliver an editable source and a polished, self-contained PDF with a contents page. Make it usable by a designer who has never seen this prompt. Include actual finished artwork and annotated examples in every applicable chapter.

1. Brand promise, audience, personality, naming, capitalization and tone of voice. Show sample welcome, success and error messages.
2. Creative concept, selected logo construction, variants, spacing, minimum sizes and misuse.
3. App icon construction, layers, background treatments and small-size tests.
4. Color strategy, final specifications, proportion of accent use, accessibility results and rules for separating brand color from measured content.
5. Typography hierarchy, numeral alignment, long names, font licensing and fallback choices.
6. Photography, composition, cropping, iconography, grid, spacing, glass, depth and motion principles.
7. Applied examples across the live scanner, Favorites, palette detail, shared PNG card and one App Store promotional layout.
8. Asset index, file naming, export formats and guidance for adding future screens.

#### E. Animate the experience

Deliver a playable prototype and short MP4 recordings of all three journeys in section 05. Include a screen-by-screen motion sheet covering all 18 experiences. For each, specify trigger, starting and ending state, duration, easing or spring, interruption behavior, haptic feedback if appropriate, Reduce Motion behavior and SwiftUI implementation suggestion. Identify where the native transition is sufficient. Keep the camera immediately usable.

| Moment | Motion to demonstrate | Starting timing |
| --- | --- | --- |
| First use | Let the identity resolve into the working scanner controls without delaying input | 300 ms |
| Scene to Spot | Center the target on the tap and lift the loupe above the finger. Track dragging directly | 160 ms entry |
| Live reading | Replace name, code and chip together. Keep the layout steady as names change | 120 ms label fade, instant chip |
| Freeze and analyze | Stop the frame immediately. Reveal coverage bands and raise the results sheet | 280–350 ms |
| Save a tone | Fill the heart, give a restrained scale pulse and confirm the save | 180 ms |
| Open a tone | Expand the selected chip into the detail sample, keeping its exact color | 260 ms |
| Reorder a palette | Lift the held band and move neighboring bands into their new positions | 180 ms settling |
| Undo or recover | Restore the previous position or value with clear feedback | 160 ms |
| Export | Resolve the editable bands into the final card before opening native Share | 240 ms |

Treat timings as starting points. Test repeated taps, interrupted navigation and rapid sampling. Keep direct manipulation immediate. Use short fades or instant updates for Reduce Motion. Include a playable reduced-motion example. Never interpolate, blur or tint a measured color during a transition.

#### F. Package and verify

Deliver a single organized ZIP with a README and folders for Brand Book, Logo, App Icon, Color Tokens, UI Screens, Components, Motion, Prototype and SwiftUI Handoff. Include the editable design source or a working project link with an exported backup, individual screen previews, asset licenses and a manifest of every deliverable. Place concept explorations in a separate appendix so production files are unambiguous.

Open the exported PDF, inspect the smallest logo, compare the token file to the design variables, play the recordings and walk through each prototype route. In the delivery summary, link the finished files and list anything that could not be produced or verified. Do not mark missing, static or placeholder assets as completed animations or editable designs.

### 01 / Creative direction

Make it feel like opening the Camera app and leaving with a pocketful of paint samples. A person should be able to point at something, read its color in plain English, and save it with one hand. A designer should be able to turn the same scene into an editable palette with reproducible digital values.

Design for iOS 26+ with native Liquid Glass, light and dark appearances, offline analysis and local storage. Assume English for the first release. Keep strings localizable. Skip accounts, tutorial slides, social feeds and paywalls. Use a single welcome screen that doubles as source selection.

**Design around this moment.** Someone spots a tiny red espresso cup on a pale café table. Scene answers “Warm Ivory, about 62%.” They touch the cup. A magnifier rises above their finger and the readout becomes “Tomato Red · #C54B36.” They tap the heart. Later they combine that red with two blues from a holiday photo and share a palette called “Sunday in Riga.”

### 02 / Navigation and behavior

Design around a TabView with an independent NavigationStack per tab. Start in Scan. Keep tab labels visible at the roots. Hide the tab bar for focused review and editing.

| Tab | Purpose | Destinations |
| --- | --- | --- |
| Scan | Live color readout and photo import | Welcome, camera, photo picker, frozen review, scene results, tone detail, recent scans, settings |
| Favorites | Individual saved colors | Search, multi-select, tone detail, add to palette |
| Palettes | Named, ordered collections | Palette detail, editor, manual color entry, pairing suggestions, share |

Treat Scene and Spot as modes within Scan. Camera and Photos are sources. A heart saves one tone. “Save palette” starts an editable draft with the scene colors. “Add to palette” places one or more tones in a chosen collection. A tone can belong to several palettes without being a favorite.

Keep the selected frame in memory while navigating its details. Back always returns to the previous crop, mode, scroll position and sample point. Returning from a picker without selecting anything changes nothing. Stop the camera while offscreen. Never overwrite an unsaved draft when changing tabs.

### 03 / Art direction

Give the interface the stillness of a photography tool. Use San Francisco fog, water and bridge enamel as sample content and branding cues. Let the user's actual colors take over once scanning starts.

- **Material.** Use native glass for navigation and floating controls. Group nearby custom controls with GlassEffectContainer where appropriate. Leave the image, swatches, palette strips and exported colors fully opaque with no blur, tint, gradient or opacity adjustment. Keep shadows off sample interiors.
- **Type.** Use SF Pro via system text styles. Large Title for library screens, Title 1 semibold for the color name, monospaced Body for codes and Caption for coverage. Let names wrap. Keep technical values selectable and easy to copy.
- **Spacing.** Start with 20 pt horizontal margins, 8 pt internal gaps, 16 pt between related groups and 24 pt between sections. Use 20 pt corners on large samples and 12 pt on small chips. Use system shapes for controls. Give every button at least a 44 × 44 pt hit area.
- **Surfaces.** Use semantic system backgrounds, labels and separators. Add a hairline boundary to white, black and near-background swatches. Use a black-and-white double ring for the sample target. Use a checkmark plus outline for selection. Choose black or white by higher contrast for text on solid colors. Place camera text on a stable, legible backing.
- **Motion.** On freeze, hold the photographed frame still while the result sheet rises. On heart tap, give one soft haptic and briefly show “Saved to Favorites.” On swatch selection, change the name and values together. Never animate through invented intermediate HEX values.
- **Identity.** For one of the three concepts, explore an icon with a clear circular lens over three opaque bands of fog, bay blue and vermilion. Keep the silhouette recognizable at small sizes. No lettering or detailed bridge illustration.

#### Linked sample content

Use these exact fixtures in previews so the same tone can be followed across screens. Percentages describe a staged example, not measured photography.

| Name | sRGB HEX | RGB | Café scene |
| --- | --- | --- | --- |
| Warm Ivory | #F3E9D7 | 243, 233, 215 | 62% |
| Bay Blue | #426B83 | 66, 107, 131 | 21% |
| Tomato Red | #C54B36 | 197, 75, 54 | 12% |
| Espresso | #372923 | 55, 41, 35 | 5% |
| Morning Mist | #A9C6D3 | 169, 198, 211 | Saved separately |

“Sunday in Riga” contains Tomato Red, Bay Blue and Morning Mist in that order. “Café Window” contains all four scene colors. Include additional fixtures for pure white, near black, a long color name, a flat monochrome image and two nearly equal fields.

### 04 / Screen specifications

#### 01. Welcome and first use · WelcomeView

Show the app title above a single editorial photograph of the café. Below it, place a connected strip of the four sample colors. Headline “Find the colors around you.” Supporting line “Point your camera or choose a photo. Color analysis happens on your iPhone.” Primary button “Use camera” and secondary “Choose photo.” Allow access to the other tabs. Request camera access only after the person chooses it. Remember completed first use. If the person only imports photos, reopen Scan with an import option and a deliberate camera button.

#### 02. Live scanner · ScannerView

Full-bleed rear preview by default. Top left opens Recents. Top right holds Settings and a torch control only when available. Put the Scene / Spot control just below the top safe area. Anchor the following above the tab bar, from top to bottom.

1. Compact glass readout with a large opaque chip, plain color name, tappable HEX and heart. Scene adds approximate frame share and up to four tiny secondary chips. Spot shows the sampled area size.
2. A Photos button on the left, unmistakable round freeze button in the center and switch-camera button on the right. Label the center button “Freeze frame” for VoiceOver. It never writes to the camera roll.

Scene starts without a crosshair. Tapping the image activates Spot at that coordinate. Show the tip “Tap any detail to sample it” on first use. Drag to move the target. Raise a magnified loupe above the fingertip, shifting it below near the top edge. A heart or copy action must use the value visible at touch time. Switching lenses preserves the mode, resets the target to center and removes stale readings. Use a mirrored front preview with matching touch coordinates.

#### 03. Choose a photo · PhotosPicker

Present the system single-image picker. Support photographs and screenshots. Show an inline loading state with Cancel if the asset must download. On failure show “Couldn’t open this photo” with Try Again and Choose Another. Open the selected image directly in review. Do not request broad photo access for this flow.

#### 04. Frozen frame and photo review · FrameReviewView

Use the same workspace for both sources. Top left reads Retake or Replace depending on source. Top right offers Crop and Reset. Fit the full image at first for imports. For camera freezes preserve the exact visible framing. Show Scene / Spot above a resizable results sheet. Allow pinch to zoom and two-finger pan. In Spot, one finger moves the target. Provide zoom buttons for accessibility. Zoom only changes inspection scale. Crop changes the analyzed region after Apply. Label the scope “Full image” or “Selected area.” Reset restores the original region. Keep taps outside the photo inactive.

#### 05. Scene results · SceneResultsSheet

At medium height, show “Main color,” a generous solid swatch, Warm Ivory, #F3E9D7, a heart and “About 62% of the image.” Below, show a single horizontal strip sized by coverage. Expand for labeled rows with swatch, name, HEX and percentage. Tap a row to inspect that tone without changing the coverage ranking. Keep “Save palette” reachable at the bottom. Offer “Pick a detail” to enter Spot.

For one clear tone, show “One main color found” with Save Color and Add to Palette. For a close tie show “Two leading colors” with both shares. Avoid forcing extra colors into the list. If the sheet covers the target, collapse it or reposition the visible image without changing the analysis region.

#### 06. Spot results · SpotInspector

Use a compact bottom panel with the selected color, heart, Copy HEX and Add to Palette. Offer Fine, Standard and Wide sampling. Explain “Wider samples smooth out grain and texture.” Show a real sample boundary inside the magnifier. On a still image add one-pixel directional nudges for precise screenshot sampling. Include “Show scene colors.” Never show a scene percentage for a spot.

#### 07. Tone detail · ToneDetailView

Fill the top third with the opaque tone. Show a heart and Share in the toolbar. Below it, show the user's optional nickname, closest plain-English color name, basic family and copyable HEX, RGB and HSL rows. Add a small black/white text preview and five lighter and darker variations. Tapping a variation opens its own detail. Primary action “Add to palette.” Secondary “Find pairings.” Use “Closest name” for approximate labels. For camera readings, show “Lighting and camera processing can change the color.” Never claim an exact paint or print match.

#### 08. Favorites · FavoritesView

Large title, search field and sort menu for Newest, Hue or Name. Use a two-column LazyVGrid with solid swatches and names and HEX beneath. Switch to a list at accessibility sizes. Search by nickname, name, family or HEX. Select mode displays a count and “Create palette.” Carry selection order into the draft. Removing a favorite offers Undo and preserves all palette entries. Empty copy “Keep a color you love. Tap the heart while scanning.” Include Open Scanner. For no matches offer Clear Search.

#### 09. Add to palette · PalettePickerSheet

Show a compact preview of the chosen tones followed by “New palette” and existing palette rows with names, color strips and counts. Check already included values. If all are present, show “Already added.” For mixed selections add only missing values. Announce “Added to Café Window” with View and Undo. Keep the originating scan intact.

#### 10. Palettes · PalettesView

Use a large title, plus button, search and full-width rows with edge-to-edge equal-width tone bands, name and color count. The first screenful should show at least two collections at standard text size. Long press offers Rename, Duplicate, Share and Delete, also accessible via a menu. Empty state “Start with a photo or your favorite colors.” Offer Choose Photo and New Palette.

#### 11. Palette detail · PaletteDetailView

Make the palette strip the hero. Tap a segment to highlight its matching row. Each row has an order number, chip, name and copy button. Offer Edit, Share and Copy All HEX. Show the optional note below the name. Include a small preview of the palette used as a background, heading and button. Let users swap these roles without reordering saved tones. For two or more tones offer Compare. Confirm destructive deletion by name and explain that favorites are preserved.

#### 12. Create and edit · PaletteEditorView

Present a full-screen draft with Cancel and Save, editable name, optional note, live preview strip and reorderable rows. Allow Add from Favorites, Sample Photo, Scan and Enter HEX. Nested sampling returns chosen colors to the same draft. Allow replace, remove and reorder using drag handles or Move Up / Down actions. Use equal bands here because the user controls this order. Generate a default editable name such as “Warm Ivory & Bay Blue.” Require a nonblank name and at least one tone. Allow a single-tone collection. Confirm before discarding changes. A failed save keeps the draft intact.

#### 13. Manual tone · ManualToneSheet

Show a live solid sample, native ColorPicker without opacity, HEX entry and Add. Accept three or six hex digits with an optional leading #. Normalize to six uppercase digits. For invalid input keep the last valid preview and say “Enter a color like #C54B36.” Editing a palette entry only changes that entry.

#### 14. Pairings · HarmonyView

Start with the selected tone locked. Offer Complementary, Analogous, Monochrome and Triadic with one-line plain-language descriptions. Show a preview strip and a sample design using the proposed tones. Allow locking another tone and regenerating the remainder. For a neutral base offer a lightness scale or a user-selected accent. Label generated colors “Suggested.” Save as a new draft. Preserve the source.

#### 15. Compare · CompareView

Place two samples side by side with names and values. Summarize the difference in words, such as “Bay Blue is darker and less vivid.” Offer Swap and Replace. Add a live text-on-background preview with contrast ratio and an AA normal-text indicator using the unrounded 4.5 to 1 threshold. Support picking a second tone from Favorites or a new sample. Explain that this check applies to the two solid colors shown.

#### 16. Export and share · ExportSheet

Show a preview above options for a labeled PNG card, plain HEX list and CSS variables. Provide a SwiftUI snippet as an advanced option using explicit sRGB components. For a single tone export its chip, name and values. For palettes preserve order. Default to a neutral background, opaque samples and readable adjacent labels. Offer Show Names and Show Codes for PNG. Include Copy and system Share. Never include the source image, date or private notes by default. Long palettes should extend vertically without cropping.

#### 17. Recents · RecentScansView

Offer opt-in history in Settings. When off, explain “Recent scans are off. Favorites and palettes still work.” When on, store the last 30 completed freezes or imports as color strips, time and source type. Exclude live frames and original photos. Reopen stored color results with Save Color and Save Palette. Omit crop and resampling actions when pixels are unavailable. Support deleting one entry and confirming Clear All.

#### 18. Settings, help and access · SettingsView

Group default scan mode, default sample size, preferred code format, appearance, haptics, history and privacy. Provide “How to get a better reading” with examples of glare, shadows and mixed lighting. Explain local storage and the loss of unsaved frames. Show app version and a route to system camera settings. Keep photo import available when camera access is denied. For restricted hardware or an interrupted session offer Choose Photo and Retry when meaningful.

### 05 / Build the design file

Organize the deliverable in this order. Complete all 18 numbered experiences, including the later-release designs. Label later-release features separately so the developer can hide them for launch.

| Page | Contents |
| --- | --- |
| 00 Cover | App icon, wordmark and three linked hero screens at equal scale |
| 01 Foundations | Light and dark tokens, type ramp, grid, material samples, icon choices and spacing |
| 02 Components | Editable variants, interactions, accessibility labels and sizing |
| 03 Scan | Screens 01–07 with live, still, imported and permission states |
| 04 Collections | Screens 08–13 with filled, empty, editing and confirmation states |
| 05 Tools | Screens 14–18 with export preview, sharing, history and recovery |
| 06 Prototype | The three complete journeys below, each with a labeled starting point |
| 07 Handoff | Asset inventory, SwiftUI mappings, transitions and adaptive layouts |
| 08 Brand | Concept comparison, final logo suite, app icon, strategic color tests and brand book |
| 09 Motion | Playable transitions, screen-by-screen timing, reduced motion and recordings |

**After choosing the identity, build three hero frames.** Show the live scanner sampling the cup, the frozen scene identifying the table, and the saved Sunday in Riga palette. Check the hierarchy side by side before applying it to the remaining screens. The last section gives a visual reference prompt for this trio.

**Frame naming.** Use names like “02 / Scan / Spot / Dark” and “05 / Scene / Single color / Light.” Include all 18 base experiences in both appearances. A system picker or share sheet can be a labeled native placeholder with accurate entry and exit behavior.

**Prototype journeys**

1. Welcome → Use Camera → Scene → tap cup → Spot → save Tomato Red → Favorites → open Tomato Red. The heart must stay filled throughout.
2. Choose Photo → Review → Crop → Apply → Scene Results → Save Palette → name it Café Window → Save → Share PNG. Change the displayed percentages when the crop changes.
3. Favorites → select three colors → Create Palette → reorder → save Sunday in Riga → remove one favorite → reopen palette. Show that all three bands remain.

**Behavior for sample results.** Show one leading tone and zero to four additional distinct tones. For two shares within five percentage points, show two leaders. Account for small omitted shares with a neutral labeled “Other” segment. Keep all displayed shares consistent. Use a single 100% band for a flat screenshot. If the photo is fully transparent, show “No visible colors in this image” and Choose Another. Show a gentle low-light hint only when appropriate.

**Handoff details.** Map each custom component to its SwiftUI view name, input data, actions and relevant state variants. Identify system controls, SF Symbols and custom assets separately. Supply editable icon artwork and any original illustration assets. List the source and usage rights of the sample photograph. Annotate safe areas, sheet heights, scrolling, keyboard avoidance and dismissal. Include one compact iPhone and one large-text example for the scanner, results and editor.

### 06 / Design delivery and quality checks

Deliver a numbered screen map, reusable component variants, light and dark key screens, interactive prototypes and SwiftUI preview fixtures. Start at 393 × 852 pt. Verify compact and large iPhones, landscape camera use and accessibility text sizes. Keep spacing adaptive. Annotate each action with its destination, dismissal behavior and changed state.

**Component set** — LiveReadout, SampleLoupe, ToneChip, ToneRow, CoverageStrip, PaletteStrip, FavoriteButton, CopyValueButton, PalettePreview, EmptyState and AccessNotice. Show default, selected, disabled, loading and error states where relevant. Keep CoverageStrip proportional and PaletteStrip evenly divided.

**Accessibility** — Announce a tone as “Tomato Red, red family, 12 percent, favorite” when applicable. Make the code separately accessible. Give VoiceOver a Read Current Color action to avoid constant announcements. Support non-drag alternatives, Dynamic Type, Increase Contrast, Reduce Motion and Reduce Transparency. Test against white walls, black clothing and busy patterned scenes.

**Prototype and test these flows**

- Deny camera access, choose a photo, crop the table out, save the resulting palette and reopen it after relaunch.
- Aim at the café scene, tap the cup, heart Tomato Red, tap again to undo, then save it again. Verify only one favorite exists.
- Switch to the front camera and touch an off-center colored object. Confirm the same object is sampled before and after freezing and rotating.
- Import a flat #C54B36 sRGB PNG. Expect one color at 100% and a matching copied HEX. Test a half-blue, half-white image for the tie state.
- Combine three favorites, reorder, rename, save, unfavorite one and verify the collection stays intact. Share a PNG and inspect the centers of its bands.
- Cancel a nested photo picker and a palette edit. Confirm the previous state survives both. Simulate a storage failure and retry.
- Check low light, camera interruption, offline photo download, a transparent PNG, long names and large type.

### 07 / Release order and additional ideas

**First usable build** — Welcome, rear and front scanning, import, Scene and Spot, review and crop, tone detail, favorites, palette creation and editing, HEX entry, PNG and text sharing, settings and recovery states. Hide unfinished routes.

**Next release** — Pairings, Compare, recent scans, advanced exports and the design preview. These can use the same stored tones.

**Ideas worth prototyping later**

- **Find this color.** Choose a favorite, then point the camera at fabrics or objects. Display a relative “Closer” or “Further away” reading and a side-by-side comparison. Useful when shopping for a matching cushion.
- **Palette from a walk.** Keep one palette open across multiple captures. Each shutter tap adds just one sampled tone. Finish with a dated strip of the walk.
- **Color diary widget.** Rotate through saved palettes with a tap into the corresponding collection.
- **Share extension.** Send a screenshot directly from Photos or Safari into review.
- **Speak color.** On request, read “Dark, muted blue” aloud without requiring the user to read a code.
- **Project previews.** Apply a palette to a poster, room illustration or app theme. Keep original values available beside every preview.

### 08 / Optional visual reference prompt for the cover

Create a polished landscape 16:10 iOS product-design presentation for “What is that color?” Show exactly three equally sized, fully visible, front-facing iPhone screens aligned on a pale fog-gray studio background. Minimal device frames, no perspective, no decorative props, no external marketing text. Use authentic iOS typography, restrained native Liquid Glass controls, realistic safe areas and generous spacing. All measured swatches are solid and opaque.

Left screen — Live Spot scanner. Full-bleed editorial photograph of a small vermilion espresso cup on a large warm ivory café table beside a blue window, soft daylight. Place a fine black-and-white target on the red ceramic, a Scene / Spot selector with Spot selected, a floating readout “Tomato Red” and “#C54B36” with a heart, then Photos, shutter and camera flip above a native Scan / Favorites / Palettes tab bar.

Center screen — The same photograph frozen in Scene mode. Show a medium-height light results sheet titled “Main color” with a large Warm Ivory sample, #F3E9D7 and 62%. Below it show a precise proportional strip of ivory 62%, blue 21%, tomato red 12% and espresso brown 5%. Include a prominent “Save palette” button.

Right screen — A light palette detail screen titled “Sunday in Riga” with three equal opaque bands in Tomato Red #C54B36, Bay Blue #426B83 and Morning Mist #A9C6D3. Repeat each name and code in its own tidy row with a copy icon. Include Edit and Share. Keep all three screens consistent, practical and readable. Avoid rainbow gradients, frosted swatches, oversized decorative titles, fake analytics and invented controls. Treat the board as art direction. Verify exact text, proportions and colors in the editable frames.
