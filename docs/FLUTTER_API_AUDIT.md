# Phase 00 — Flutter API source audit

Baseline: 23348697c8e8c7eee5e57929647ced50a5dddb13. Static source inspection only; no HTTP requests to production, runtime tests, migration or deployment.

## Priority contracts
| Route | Method | Observed requirements |
|---|---|---|
| /api/health | GET | 200 only when schema version current and moderator token configured; otherwise 503 |
| /api/public/home | GET | Public home rankings, CDN cache 45s / stale 60s |
| /api/public/players | GET | search or uid (8–12 digits); optional page, patch (1–2 digits) |
| /api/public/builds | GET | search, character, id, page |
| /api/public/leaderboards | GET | character, search, page |
| /api/public/game-catalog | GET | Published items, limit 250; not necessarily entire scanner catalog; rankingReady false |
| /api/scan/identities | POST | JSON up to 2,100,000 bytes; exactly five ordered slots, cost 1/3/4, PNG portrait 192x182, Sonata 56x56; returns report/readiness/provisional |
| /api/submissions | POST | JSON up to 2,200,000 bytes; UID 8–12 digits, IGN, character, confirmed true; five ordered equipped slots each with five substats, main stat, cost and exact crops; original evidence optional in schema but necessary for authoritative verification; sourceImage PNG/JPEG/WebP base64 data URL up to 1,500,000 characters. 201 on acceptance, deferred profile detail extraction. |
| /api/public/submission-status/[id] | GET | UUID-like ID, no-store; public status and rankReady or rejection reason |
| /api/profile/avatar | POST | Same submission validator plus supported avatarCharacter, source UID verification |
| /api/moderation | GET/POST/PATCH/DELETE | Workspace bearer authorization; view, paging and search for read operations; server-derived reviewer identity; role restrictions; mutation validation, audit and ranking refresh |
| /api/hall-of-fame | GET | Public tournament status and published roster/medal data; detailed response variants still to map |
| /api/hall-of-fame/overlay | GET | Valid slug, public bracket required; match state, dependencies, draft, event, roll; respects feature gates |

## Architecture decisions
- Flutter Web should be served on the same origin as the API via an approved routing arrangement. Existing readJson rejects cross-origin writes (403); do not remove that protection to make the app work. Android uses HTTPS native requests. Test both platform adapters.
- Retain server OCR, legal roll checks, scoring, rate limits, and exact image evidence. Existing /api/scan/identities is only a provisional visual crop diagnostic, not a complete screenshot OCR endpoint. Port browser extraction to a cross-platform adapter or add isolated server-side extraction only after evaluating parity, request limits and runtime cost. Do not treat accepted submission as proof of rank eligibility.
- Workspace roles include Arbiter, Chief Steward, Astral Modulator, Bloom Bearer and Consultant. Server decides permissions; never embed MODERATOR_TOKEN or staff tokens in code or artifacts. Preserve consultant read-only and other role restrictions. Avoid persistent browser token storage.
- HTTP errors can use {ok:false,error}; some public endpoints return {error} instead. Handle status codes, caching, and asynchronous profile extraction.
- CI/local staging: explicit file: database path scoped to temporary storage, independent generated moderator credential, no production token; for production-mode local SQLite, ALLOW_LOCAL_DATABASE=true is required. APP_ORIGIN must match test browser origin. Run migrations and health check before real API tests. Do not use production URL in test config. Remote manual staging hosting remains undecided.
- Remaining: inspect full admin/tournament routes, response schemas and scanner client preprocessing, build fixture contracts, run isolated integration/rollback tests; permanent recovery tag and production approval gate are not yet established. No production changes or deployment approved.

## Acceptance
Identical real screenshots through legacy and Flutter paths, exact crop geometry, identity and legal stat parity, score parity, unsupported and ambiguous evidence stays unranked, test-only submission and moderation, role-denial checks, web same-origin checks, production write prevention, and original frontend fallback.
