import 'package:flutter/foundation.dart';

/// Development endpoints are restricted to an explicit local/private IP and
/// the staging gateway port. Public and production origins fail closed.
abstract final class BuildEnvironment {
  static const name = 'Development';
  static const milestone = 'Phase 09 — Native Build Scanner';
  static const gatewayPort = 3210;
  static const nativeOrigin = String.fromEnvironment('TACET_STAGE_ORIGIN');

  static Uri? get origin => resolve(
        web: kIsWeb,
        page: Uri.base,
        configured: nativeOrigin,
      );

  static Uri? resolve({
    required bool web,
    required Uri page,
    required String configured,
  }) {
    final candidate = web ? page : Uri.tryParse(configured);
    if (candidate == null ||
        !candidate.hasAuthority ||
        candidate.userInfo.isNotEmpty ||
        candidate.scheme != 'http' ||
        candidate.port != gatewayPort ||
        !_localHost(candidate.host)) {
      return null;
    }
    if (!web &&
        ((candidate.path.isNotEmpty && candidate.path != '/') ||
            candidate.hasQuery ||
            candidate.hasFragment)) {
      return null;
    }
    return Uri(scheme: candidate.scheme, host: candidate.host, port: gatewayPort);
  }

  static bool _localHost(String host) {
    if (host == 'localhost' || host == '127.0.0.1') return true;
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final octets = parts.map(int.tryParse).toList();
    if (octets.any((n) => n == null || n < 0 || n > 255)) return false;
    if (parts.asMap().entries.any((e) => e.value != octets[e.key].toString())) {
      return false;
    }
    final a = octets[0]!;
    final b = octets[1]!;
    return a == 10 || (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168);
  }

  static bool isAllowed(Uri uri) =>
      resolve(web: false, page: Uri(), configured: uri.toString()) == uri;
}
