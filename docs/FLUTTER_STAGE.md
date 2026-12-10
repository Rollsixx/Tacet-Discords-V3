# Phase 02 — Isolated local staging

No APK build, Vercel deployment or production change in this phase. Flutter Web and the future Android build use the same HTTP client; Phase 02 client only checks health. Android network testing is deferred to a later selected milestone.

## Run locally (clean development checkout)
Node 24, Flutter 3.47.1, Bash for platform generation, no production credentials or dotenv files. From the repository root:
1. npm ci
2. npm run build
3. bash scripts/bootstrap-flutter-platforms.sh
4. cd flutter_app && flutter pub get && flutter build web --release --no-web-resources-cdn --pwa-strategy=none
5. From repository root: node scripts/flutter-stage.mjs
6. Open http://127.0.0.1:3210; the web app should report Staging database ready.

The gateway serves compiled Flutter assets and audited API routes on one origin; Next.js binds only loopback on a dynamic internal port. It creates a fresh temporary SQLite file, migrates it, generates a separate random moderator token and passes only allowlisted environment variables to the child. Existing production dotenv files and DB/moderator env variables are rejected. The test database is deleted on orderly shutdown. No real account data is imported. Gateway blocks unreviewed APIs including Discord sync, external proxy destinations, redirects and nonlocal Host values. It is not a production security boundary or public hosting service.

Default loopback only. For future LAN testing on a trusted private network, set TACET_STAGE_HOST to the machine's actual private IPv4 and launch with --allow-lan. Never expose/forward this port on the internet; HTTP is for synthetic data only. For future Android debug builds, compile with --dart-define=TACET_STAGE_ORIGIN=http://<private-ip>:3210 (or emulator 10.0.2.2 with appropriate local routing). Debug manifest permits cleartext only for development; production requires HTTPS and separate approved configuration. Phase 01 APK stays disconnected. Native URI guard rejects public hosts, redirects and wrong ports; Flutter Web uses its local page origin, never an override. Both require staging marker on health.

## Automated verification
Flutter workflow analyzes and tests the client, builds web, builds existing backend with Node 24, and runs tests/flutter-stage/smoke.mjs using actual APIs and Chromium. It verifies environment guards, migrated DB, public routes, unauthorized moderation, rejected malformed scanner/submission requests, cross-origin denial, and an authorized medal-eligibility change persisted only to temporary DB. Browser smoke observes the real compiled Flutter Web health request at mobile/desktop sizes. Does not claim full OCR/scoring parity or manual Android connectivity. APK step remains conditional on milestone marker or explicit approved dispatch; this commit does not request one.

Permanent cloud staging is not provisioned; local and CI staging are implemented. An approved reachable isolated host is needed for manual phone testing without the laptop running a backend. Existing legacy production deployment and Git main are unchanged. Permanent protected recovery tag/approval controls and production-provider backup rehearsal remain pending.

## Phase 02 verification correction
Run 48326786142 passed Flutter analysis, widget tests, web compilation and the real isolated API/database checks, but the headless browser never sent the expected health request within 90 seconds. The exact browser startup cause was not captured in that run. Flutter defaults to CDN-hosted web resources, so the staging web build now packages renderer resources locally and disables the service worker. Browser tests explicitly block external HTTP resources, report console/page/network errors, and save screenshots/logs on failure. The real backend connectivity assertion remains mandatory. No APK or deployment is requested. The correction is pending CI confirmation.

## Phase 02 browser locale correction
Run 48328216714 confirmed the real backend checks again. The new diagnostics captured the first actual browser startup exception: RangeError: Incorrect locale information provided, thrown by JavaScript Intl.Locale during Flutter initialization, before the app could send /api/health. The precise invalid input string was not logged in that run. Chromium contexts now explicitly use valid BCP 47 locales en-US (desktop) and en-PH (mobile); the test records navigator languages and verifies they are canonicalizable before navigation. Uncaught page errors now fail the startup race immediately rather than wasting the full timeout. Existing self-contained rendering and external network restrictions remain; actual Flutter health requests are still required for both sizes. This is a CI browser-locale correction, not yet proof of a general Flutter engine fix for arbitrary malformed browser locales. No backend, production data or deployment changes, and no APK requested. Verification pending.

## Phase 09.1 — Android-only staging (supersedes the Web setup above)
The original Next.js production website is retained. From a clean development checkout: npm ci; npm run build; bash scripts/bootstrap-flutter-platforms.sh; node scripts/prepare-flutter-scanner.mjs; node scripts/flutter-stage.mjs. No flutter build web. The gateway serves only the exact packaged scanner resources at /scanner-engine/index.html and /ocr/... plus the same audited API routes; root and Flutter Web assets return 404. The standalone browser scanner is a QA harness, not a replacement website. For native Android tests configure an isolated private IP (or 10.0.2.2 in emulator with appropriate routing). Existing temporary DB, secret/environment guards and route permissions remain unchanged. Live Dart contract tests and standalone OCR tests retain the previous seeded data and assertions; previous Flutter Web rendering cases are discontinued, not represented as Android tests.
