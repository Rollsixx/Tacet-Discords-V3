import 'package:flutter/foundation.dart';
import 'api_client.dart';
import 'models.dart';

/// Memory-only credential. No localStorage, preferences, logs or APK secrets.
/// Server authorizes every protected read; a successful summary is not a role.
class StaffSession extends ChangeNotifier {
  StaffSession(this._api);
  final ApiClient _api;
  String? _token;
  CancelToken? _pending;
  bool _disposed = false;
  bool get signedIn => _token != null;

  Future<StaffOverview> signIn(String credential) async {
    logout();
    final token = credential.trim();
    if (_disposed || token.isEmpty || RegExp(r'\s').hasMatch(token)) {
      throw const ApiException(ApiFailure.invalidRequest);
    }
    final request = CancelToken();
    _pending = request;
    try {
      final result = StaffOverview.fromJson(jsonObject(
        (await _api.staffSummary(token,cancel:request))['overview']));
      if (_disposed || !identical(_pending,request)) throw const ApiException(ApiFailure.cancelled);
      _token = token;
      notifyListeners();
      return result;
    } finally {
      if (identical(_pending,request)) _pending = null;
    }
  }

  Future<StaffOverview> summary() async {
    final token = _token;
    if (token == null || _disposed) throw const ApiException(ApiFailure.unauthorized);
    _pending?.cancel();
    final request = CancelToken();
    _pending = request;
    try {
      final result = StaffOverview.fromJson(jsonObject(
        (await _api.staffSummary(token,cancel:request))['overview']));
      if (_disposed || !identical(_pending,request)) throw const ApiException(ApiFailure.cancelled);
      return result;
    } on ApiException catch (e) {
      if (e.kind == ApiFailure.unauthorized && identical(_pending,request)) logout();
      rethrow;
    } finally {
      if (identical(_pending,request)) _pending = null;
    }
  }

  void logout() {
    _pending?.cancel();
    _pending = null;
    _token = null;
    if (!_disposed) notifyListeners();
  }
  @override
  void dispose() {
    _disposed = true;
    logout();
    super.dispose();
  }
}
