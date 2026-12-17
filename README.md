# What is that color?

Native SwiftUI iPhone app (iOS 17+). Point the camera (live Scene and Spot readings, freeze, crop) or choose a
photo to read its colours (`Screens/ScannerView.swift`, `Camera/LiveCamera.swift`, `Core/ScanSession.swift`).
The V2 "Hold it up" front-camera reading was built for build 1 and removed in build 2 (not reliable on device).

Favorites, palettes (editor, HEX entry, PNG/HEX export) are stored on device only. No accounts, no network, no ads.

- Design package (source of truth): `handoff/package-v2`, original brief `handoff/brief`.
- Build: XcodeGen spec `app/project.yml`, generated on the GitHub macOS runner (`.github/workflows/ios-ci.yml` runs unit
  + UI tests and saves screenshots; `testflight.yml` uploads a signed build). Bundle id `lv.whatcolor.app`.
