# What is that color?

Native SwiftUI iPhone app (iOS 17+). Two ways to read a colour:

- **Hold it up** (default) — hold an object close to the front camera; the screen lights it white → dark → white and
  the difference removes the room's light. The measured colour floods the screen. (`app/WhatColor/Screens/V2HoldItUp.swift`,
  `app/WhatColor/Camera/FrontLightMeter.swift`)
- **Point at it** — live rear/front camera or an imported photo, Scene (main colours + shares) and Spot readings,
  freeze and crop. (`Screens/ScannerView.swift`, `Camera/LiveCamera.swift`, `Core/ScanSession.swift`)

Favorites, palettes (editor, HEX entry, PNG/HEX export) are stored on device only. No accounts, no network, no ads.

- Design package (source of truth): `handoff/package-v2`, original brief `handoff/brief`.
- Build: XcodeGen spec `app/project.yml`, generated on the GitHub macOS runner (`.github/workflows/ios-ci.yml` runs unit
  + UI tests and saves screenshots; `testflight.yml` uploads a signed build). Bundle id `lv.whatcolor.app`.
