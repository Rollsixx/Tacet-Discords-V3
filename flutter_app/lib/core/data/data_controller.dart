import 'package:flutter/foundation.dart';
import 'api_client.dart';
import 'models.dart';

enum LoadState { idle, loading, ready, failed }

/// Latest request wins. Retain existing value on load/refresh, cancel on dispose.
class DataController<T> extends ChangeNotifier {
  T? value;
  ApiException? error;
  LoadState state = LoadState.idle;
  CancelToken? _pending;
  bool _disposed = false;
  Future<void> load(Future<T> Function(CancelToken) operation) async {
    if (_disposed) return;
    _pending?.cancel();
    final token = CancelToken();
    _pending = token;
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      final result = await operation(token);
      if (_disposed || !identical(_pending,token)) return;
      value = result;
      state = LoadState.ready;
    } on ApiException catch (e) {
      if (_disposed || !identical(_pending,token)) return;
      error = e;
      state = LoadState.failed;
    } finally {
      if (!_disposed && identical(_pending,token)) {
        _pending = null;
        notifyListeners();
      }
    }
  }
  @override
  void dispose() {
    _disposed = true;
    _pending?.cancel();
    super.dispose();
  }
}

typedef BuildPageLoader = Future<BuildPage> Function(int page, CancelToken cancel, bool refresh);

/// A new filter creates/replaces the loader; stale pages cannot append.
class BuildPager extends ChangeNotifier {
  BuildPager(this._loader);
  BuildPageLoader _loader;
  List<BuildSummary> items = const [];
  int page = 0;
  bool hasMore = true;
  bool loading = false;
  ApiException? error;
  CancelToken? _pending;
  bool _disposed = false;

  Future<void> reset(BuildPageLoader loader) async {
    if (_disposed) return;
    _pending?.cancel();
    _pending = null;
    loading = false;
    _loader = loader;
    items = const [];
    page = 0;
    hasMore = true;
    error = null;
    await next(refresh:true);
  }
  Future<void> next({bool refresh=false}) async {
    if (_disposed || loading || !hasMore) return;
    final token = CancelToken();
    _pending = token;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final wanted = page+1;
      final result = await _loader(wanted,token,refresh);
      if (_disposed || !identical(_pending,token)) return;
      if (result.page != wanted) throw const ApiException(ApiFailure.invalidResponse);
      final distinct = {for (final item in items) item.id:item};
      for (final item in result.builds) { distinct[item.id] = item; }
      items = List.unmodifiable(distinct.values);
      page = result.page;
      hasMore = result.hasMore && page < 10000;
    } on ApiException catch (e) {
      if (_disposed || !identical(_pending,token)) return;
      error = e;
    } finally {
      if (!_disposed && identical(_pending,token)) {
        _pending = null;
        loading = false;
        notifyListeners();
      }
    }
  }
  @override
  void dispose() {
    _disposed = true;
    _pending?.cancel();
    super.dispose();
  }
}
