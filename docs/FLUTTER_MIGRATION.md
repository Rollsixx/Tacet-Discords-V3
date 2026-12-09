# Flutter Web + Android migration — Phase 00

## Recovery baseline
- Original production source: 23348697c8e8c7eee5e57929647ced50a5dddb13 (main at audit).
- Vercel READY production deployment: dpl_3cQauV5HXdqd953ZAocQNyhd9WoV; its Git SHA matches the baseline.
- Production domain: https://tacet-discords-v3.vercel.app.
- Do not alter main, merge, deploy, migrate production data, or change production credentials during development. The baseline commit is an exact Git recovery reference; a protected permanent tag/backup ref is still to be established without triggering deployment. No database backup or recovery rehearsal has yet been performed.
- All migration work stays on development/flutter. Branch configuration disables ALL automatic Git-triggered Vercel deployments. Do not remove that guard, manually deploy, or open a production merge until explicitly approved. Existing main configuration is unchanged and its existing triggers still apply to unrelated main changes.

## Target
One native Flutter/Dart frontend for both web and Android, with responsive desktop/mobile layouts. New frontend in flutter_app/ (proposed). Keep original Next.js/React frontend intact through acceptance; preserve Next.js/TypeScript API, server OCR, Sharp processing, scoring, Turso/libSQL, migrations and existing test coverage. No WebView wrapper. Plan eventual static Flutter web hosting and same-origin API routing or narrowly scoped CORS; validate asset URLs, deep links, caching and browser security. Existing web frontend is fallback, not deleted. Final hosting/routing changes need separate approval.

## API inventory at baseline (source tree audit, not verified contracts)
- Public: /api/public/home, players, builds, leaderboards, game-catalog, submission-status/[id].
- Scanner/submission: /api/scan/identities, /api/submissions; server OCR/recognition remains authoritative; audit actual request schemas, limits and upload encodings, browser OCR preprocessing, cookie/origin checks and parity fixtures before implementation.
- Profile/assets: /api/profile/avatar, /api/assets/[id].
- Hall of Fame: /api/hall-of-fame, admin, artwork/[slug], discord-sync, hero-banner, overlay. Audit tournament workflows and overlay separately.
- Moderation: /api/moderation; /api/admin/{game-data,home-featured,identities,medal-eligibility,profile-details,rotations,source-evidence}. Keep authorization, rate limits, audit trail and pending asset restrictions. No embedded server secrets.
- Health: /api/health. Validate each method/schema and authorization in later contract tests.
- Web parity includes Home, Import, Profiles, Leaderboards, Hall of Fame, overlay, BlackShores staff/moderation, changelog, submission status, privacy and terms.

## Staging/testing
No Vercel deployment during development. Run existing Node 24 backend against an isolated SQLite database in CI; use seeded or authorized sanitized test data, never production credentials. Build Flutter Web and test via local CI HTTP server and browser integration tests; downloadable web bundle for local serving where needed. Manual real-device end-to-end OCR/submission/moderation requires a reachable isolated backend (local LAN or separately approved nonproduction host). Hosting provider not selected; zero-budget target subject to actual capacity. Never connect development APK to production for write tests. Check exact screenshot recognition, server verification, damage scoring, moderation, duplicate prevention, approved rankings, catalog regression and web/mobile parity. Existing workflows inspected: production-reliability.yml and prepare-game-data.yml; don't dispatch production smoke or upstream import from migration work.

## Revised milestones
00 protection & audit; 01 Flutter project/CI; 02 isolated backend; 03 shared responsive UI shell; 04 API/data; 05 Home; 06 Profiles; 07 Leaderboards; 08 Hall of Fame; 09 scanner; 10 verification/scoring; 11 submission; 12 administration; 13 remaining feature parity/overlays; 14 platform enhancements; 15 regression/security/performance; 16 user acceptance; 17 approved release.
Build APK only at milestone 01 (installation smoke), 08 (read-only feature milestone), 11 (scanner + complete submission), 13 (feature parity/admin), 16 (release candidate), and 17 (signed production, approval required). Extra APK only for a specific device defect/explicit request. Flutter Web builds and automated tests at relevant phases, not production deployments. Exact Flutter dependency versions to be audited before implementation. CI APKs should be downloadable artifacts, with a stable development application ID/signing strategy; production signing separate.
Release gate: explicit approval, verified isolated tests, tested rollback, backup and compatible database changes, reviewed frontend routing/API changes. Restore original Next.js frontend/source or Vercel deployment if needed; Vercel rollback does not revert database writes. Prefer forward-compatible migrations, avoid destructive schema changes. GitHub main branch protection/manual deployment approval enforcement and staging provisioning are pending. No production mutations authorized.
