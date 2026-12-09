# Phase 00 legacy regression reconciliation

Initial isolated CI (run 48323826056): 447 tests, 427 passed, 4 failed, 16 skipped. SQLite recovery rehearsal passed. Browser checks skipped because the test suite failed.

The four failing assertions predate Flutter application changes. Source inspection identified changed contracts:
- Home featured uses a persisted three-day rotation rather than the removed resolveHomeFeatured helper. Test deterministic rotation, supported selection, and cycle exhaustion.
- Rescore exposes skippedReasons and a signature-based unchanged result. Keep score, version, and audit-event assertions; update exact returned object assertions.
- Rank history now refreshes dirty clocks and resolves the active policy inside ranked-board SQL. Test that a dirty board is refreshed once and a clean board reuses the snapshot, without separate policy reads.
- Home rankings use persisted random featured rotation. Seed a valid persisted rotation before asserting the five verified entries, stable comparison with leaderboard, and exclusion of unverified/pending entries.

Only tests and this document change; server, scoring, database and production deployment code remain untouched. These corrections are hypotheses until the next CI passes. Browser coverage, staging, production rollback rehearsal and permanent release gates are still pending. No additional APK is requested.
