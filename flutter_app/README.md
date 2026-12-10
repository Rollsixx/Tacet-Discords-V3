# Tacet Discords V3 — Android (Phase 09.1)

Flutter Android companion for the original Next.js website. The production web frontend, backend, scoring, database and Vercel configuration are preserved. Flutter Web development and compilation are discontinued; previous source/history remain available for recovery. The Android scanner uses a local WebView with the original OCR engine, not the Flutter Web frontend.

SDK: Flutter 3.47.1 / Dart 3.13.x, Node 24. From a clean development checkout without production environment files:
```sh
npm ci
bash scripts/bootstrap-flutter-platforms.sh
node scripts/prepare-flutter-scanner.mjs
cd flutter_app
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

The APK has offline OCR; the optional identity preview requires a configured isolated gateway (`--dart-define=TACET_STAGE_ORIGIN=http://<private-ip>:3210`). See docs/FLUTTER_STAGE.md (Phase 09.1 update) and docs/FLUTTER_SCANNER.md. No permanent staging or production connectivity is implied.

CI on development/flutter runs strict analysis, widget tests, the original scanner/backend regression suite, live typed API contracts and standalone OCR browser tests against a disposable database. Milestone APK requests ([apk] commit marker or explicit dispatch) additionally run legacy backend checks and actual offline Android WebView tests before uploading an APK. No Flutter Web artifact or Vercel deployment. Physical device/gallery acceptance remains mandatory for Phase 09.1.
