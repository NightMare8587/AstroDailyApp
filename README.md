# AstroDaily app

Flutter app for AstroDaily: daily Vedic guidance in English and Hindi. It only talks to the AstroDaily API;
every astrological calculation happens on the server.

Backend and engine: `AstroDailyAGPL` (separate repo). Wording: `AstroDailyContent` (private).

## Run

```
flutter pub get
flutter run                                        # talks to the production API
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000   # a local backend from the Android emulator
flutter test
SCREENSHOTS=1 flutter test test/screens_test.dart --update-goldens   # PNGs in test/screens/ for a visual check
```

## What exists

- **Night theme** (`lib/core/theme`): the approved dark indigo palette, signature glow, starry background.
- **Today** (`lib/features/today`): the card for a chosen Moon sign, today or tomorrow, from the public API.
- **Home city** (`lib/features/me/city_picker.dart`): asked once after the Moon sign (skippable, falls back to New
  Delhi), changeable from the city chip on Today or from Me. Search as you type (English or Hindi, two letters
  minimum, 350 ms debounce, slow stale answers ignored). No location permission. The server works out sunrise,
  sunset and the good and avoid times for it. Place data is GeoNames (CC BY 4.0), credited in the picker.
- **Me**: language (English, Hindi), home city and Moon sign. All are remembered on the phone. Once sign-in
  exists, the home city also goes to the account (`PATCH /v1/me`).
- **Chart** and **Ask**: placeholders until sign-in exists.
- Fonts (Manrope, Noto Sans Devanagari, SIL OFL) are bundled in `assets/fonts`, so nothing is fetched at runtime.

## Notes

- Application id `com.astrodaily.astrodaily`. The Firebase Android app must use the same id.
- `google_fonts` is deliberately not used: version 9 targets Flutter's new `material_ui` package and clashes with
  `package:flutter/material.dart`, and bundled fonts avoid the network anyway.
- Hindi needs `flutter_localizations` (already wired): without it Material widgets crash under the `hi` locale.
- Suggestion lines show the library wording when the server has it, otherwise the engine's English. In Hindi the
  card says so. Wording appears once the reviewed content is imported on the server.
