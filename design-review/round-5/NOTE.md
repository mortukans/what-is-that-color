# What is that color? — build 1.0.0 (8) note for the designer

Build 8 is on TestFlight with the four round-4 "Still open" items.

1. **Fill screen chip on tone detail**: fades from 1 to 0 over the first 48 pt of scroll and can't be tapped while
   hidden (`onGeometryChange` on the header's frame in scroll space; works on iOS 17, `onScrollGeometryChange` needs
   18). See `07z` and `dark_07z`: scrolled to the bottom, no chip under the heart/share.
2. **Scene results at AX5**: the panel's scroll content now has a 50 pt bottom margin (home indicator 34 + 16).
   `ax_05z` shows both buttons; the UI test's single drag may stop just short of the very end, so the last pixels of
   "Pick a detail" still touch the edge in this capture. On device, scrolling to the end shows it whole.
3. **Version in Settings**: already read from `Bundle.main` (`CFBundleShortVersionString` + `CFBundleVersion`). The
   "1.0.0 (1)" in `18z` comes from the CI test build, which always has build number 1. TestFlight builds show their
   real number (this one: 1.0.0 (8)).
4. **Pour duration**: the animation was already 0.9 s easeInOut in code, but the shape overshot (`base` travelled
   H + 180 pt), so the screen was full at about 0.55 s. Now it travels H + 48 pt, so the edge reaches the bottom at the
   end of the 0.9 s. Shape and curve unchanged. Reduce Motion (0.2 s fade) unchanged.

No App Store frame changed. Real-device captures come separately from Mārtiņš.
