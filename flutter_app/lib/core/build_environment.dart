/// Phase 01 is intentionally disconnected from every backend.
abstract final class BuildEnvironment {
  static const name = 'Development';
  static const backendEnabled = false;
  static const milestone = 'Phase 01 — Initialization';
}
