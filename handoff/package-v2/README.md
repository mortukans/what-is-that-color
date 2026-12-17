# What is that color? — V2 “Hold it up”

V2 changes the main way you read a colour: hold the object close to the front camera, the screen lights it (white → dark → white), and the object's own colour pours out of the camera until it fills the display. Everything else from package 1.0 (brand, tokens, favorites, palettes, export) stays.

- `V2-Hold-it-up-spec.pdf` — concept, flow and states, timings, the flash/no-flash maths, accessibility rules
- `Prototype/index.html` — playable; Space or the objects in the left panel = hold something up; “Use camera” tries the real webcam
- `Screens/` — 15 states (idle, 4 reading steps, 3 flood frames, 4 results, Today, 2 recovery states)
- `Motion/` — real-time recording of the flow, plus a Reduce Motion version
- `SwiftUI Handoff/WhatIsThatColor.swiftpm` — the full project with V2 added: `Screens/V2HoldItUp.swift` (ScreenFlashMath, ScreenFlashReader, FloodShape, HoldItUpView, TodayView). The Scan tab now opens on “Hold it up”; the ••• menu switches to the V1 “Point at it” scanner.
- `Editable design source/v2` — the design-file artboards (live in the design file, page “10 V2 · Hold it up”)

Not done yet: the AVFoundation front-camera capture is described and stubbed (the readings are simulated); screen-white calibration UI is specified but not drawn; the SwiftUI code is syntax-checked, not compiled.
