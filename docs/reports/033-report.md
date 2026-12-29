# Report 033: ready for Google Play

David, 2026-12-29: "guide me on how I can release this to google play". The game had only a web export.

- **Android export:** two presets. "Android" makes an APK to try on a phone (no Android build tools beyond the SDK needed). "Google Play" makes the
  AAB that Play Console takes. Both target Android 16 (API 36) and ask for no permissions. Package name: `com.henouji.asok`. It can never change after the
  first upload.
- **`.github/workflows/android.yml`** builds both on GitHub. The AAB is kept only when the upload key's two secrets are set. Each run gets a higher
  version code.
- **Back button:** it does what Esc does. On an end screen it goes to the main menu, and from there out of the game. Without this, back closed the game from anywhere.
- **Icon:** the big cannon, rendered from the game's model by `scripts/make_icon.gd`.
- **Privacy policy:** `PRIVACY.md`, with a button in the options. Google wants the link on the store page and inside the game. If the game ever sends
  data, shows ads or sells something, change that page and the forms in Play Console first.

## Checks
- 250 unit tests, `smoke_menu` and the new `scripts/smoke_back.gd` pass.
- The APK builds and its signature verifies. **Not tried on a real phone.**
