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
- **Google sign-in** (`lib/core/auth`, `lib/core/state/auth.dart`, `lib/features/auth`): Google ID token to our server,
  15-minute access token plus a rotating refresh token kept in secure storage (never SharedPreferences). The refresh is
  single-flight: refresh tokens rotate and reusing one revokes the whole account, so concurrent requests share ONE refresh.
  A dead connection never signs anyone out; only the server refusing the refresh does.
- **Consent** (blocking screen after first sign-in, bilingual). The wording is a plain-language draft and **must be
  reviewed by a lawyer before launch**. The version string `consentVersion` in `auth.dart` re-asks everyone when changed.
- **Birth details** form (date, exact time, place via the city search) creates the person's profile; Today then shows
  their **personal card** (`/v1/me/horoscope`) instead of the Moon-sign card. Language and home city are saved to the
  account and adopted on sign-in from another phone. Sign out and "Delete my account" (with confirmation) are on Me.
- **Chart** shows the saved birth details (the chart view itself is next). **Ask** is a placeholder.
- Fonts (Manrope, Noto Sans Devanagari, and the 12 zodiac signs cut from Noto Sans Symbols; all SIL OFL) are bundled in `assets/fonts`, so nothing is fetched at runtime.

## Notes

- Application id `com.consumers.astrodaily` (Android and iOS). A Firebase Android app, when we add push, must use the same id.
- Release builds need the INTERNET permission in the main `AndroidManifest.xml`; Flutter only adds it for debug and
  profile, so it is declared explicitly. Verified in the built release APK.
- `google_fonts` is deliberately not used: version 9 targets Flutter's new `material_ui` package and clashes with
  `package:flutter/material.dart`, and bundled fonts avoid the network anyway.
- Hindi needs `flutter_localizations` (already wired): without it Material widgets crash under the `hi` locale.
- Suggestion lines show the library wording when the server has it, otherwise the engine's English. In Hindi the
  card says so. Wording appears once the reviewed content is imported on the server.

## Making Google sign-in work on a device

The code is done and tested against fakes; the real Google handshake needs settings in Google Cloud (project of the
web client id the backend already trusts):

1. **Android OAuth client** in APIs and Services, Credentials: type Android, package `com.consumers.astrodaily`, and the
   SHA-1 of the key the app is signed with. Debug builds on this Mac use SHA-1
   `D4:3B:CC:ED:31:46:6C:4C:98:8A:0F:E4:71:3C:62:A2:BF:6E:BA:A2` (from `~/.android/debug.keystore`). A Play Store release
   needs its own signing key's SHA-1 (or Play App Signing's) added too.
2. The app asks Google for tokens for the **web client id** (`AppConfig.googleServerClientId`, overridable with
   `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`), which is exactly what the backend's `GOOGLE_CLIENT_IDS` accepts.
3. No `google-services.json` is needed for sign-in. It is needed later for push notifications (Firebase).
4. **iOS** additionally needs an iOS OAuth client: its id in `Info.plist` as `GIDClientID` and the reversed id as a URL
   scheme. Not done yet.

## Release signing

The release keystore is created once, kept outside the repo, and backed up (losing it can mean never being able to
update the app). Generate it yourself so the passwords stay with you:

```
mkdir -p ~/keystores
keytool -genkeypair -v -keystore ~/keystores/astrodaily-release.jks -alias astrodaily \
  -keyalg RSA -keysize 2048 -validity 10000 -storetype PKCS12
```

Then create `android/key.properties` (git-ignored) with:

```
storeFile=/Users/<you>/keystores/astrodaily-release.jks
storePassword=<the password you chose>
keyAlias=astrodaily
keyPassword=<the same password, for PKCS12>
```

`flutter build apk --release` (or `appbundle`) then signs with it; without `key.properties` it signs with the debug key
and prints a warning. Read the certificate fingerprints (public, safe to share) with
`keytool -list -v -keystore ~/keystores/astrodaily-release.jks -alias astrodaily` and register the **SHA-1** in an
Android OAuth client for `com.consumers.astrodaily` in Google Cloud. With **Play App Signing** (recommended), Google
re-signs the app for users: also register the *App signing key* SHA-1 shown in Play Console, Setup, App signing.
