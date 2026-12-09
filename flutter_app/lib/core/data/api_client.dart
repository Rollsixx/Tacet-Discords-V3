import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../build_environment.dart';

typedef Json = Map<String, Object?>;
typedef ClientFactory = http.Client Function();

enum ApiFailure { cancelled, timeout, network, invalidResponse, unsafeEndpoint,
  unauthorized, forbidden, notFound, conflict, invalidRequest, rateLimited, unavailable }

class ApiException implements Exception {
  const ApiException(this.kind, {this.status});
  final ApiFailure kind;
  final int? status;
  String get message => switch (kind) {
    ApiFailure.cancelled => 'Request cancelled.',
    ApiFailure.timeout => 'Request timed out.',
    ApiFailure.network => 'Could not reach the isolated backend.',
    ApiFailure.invalidResponse => 'Unexpected server response.',
    ApiFailure.unsafeEndpoint => 'Only the isolated staging gateway is permitted.',
    ApiFailure.unauthorized => 'Session invalid or expired.',
    ApiFailure.forbidden => 'Access denied.',
    ApiFailure.notFound => 'Record not found.',
    ApiFailure.conflict => 'The record has changed or already exists.',
    ApiFailure.invalidRequest => 'The request is invalid.',
    ApiFailure.rateLimited => 'Too many requests. Try again later.',
    ApiFailure.unavailable => 'Service temporarily unavailable.',
  };
  @override
  String toString() => 'ApiException(${kind.name}, status: $status)';
}

class CancelToken {
  bool _cancelled = false;
  final Set<void Function()> _listeners = {};
  bool get isCancelled => _cancelled;
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final listener in _listeners.toList()) { listener(); }
    _listeners.clear();
  }
  void check() {
    if (_cancelled) throw const ApiException(ApiFailure.cancelled);
  }
  void Function() subscribe(void Function() listener) {
    if (_cancelled) { listener(); return () {}; }
    _listeners.add(listener);
    return () { _listeners.remove(listener); };
  }
}

Json jsonObject(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const ApiException(ApiFailure.invalidResponse);
  }
  return value;
}

class _CacheEntry {
  const _CacheEntry(this.value, this.expires);
  final String value;
  final DateTime expires;
}

/// Only known read endpoints. No arbitrary URLs or public/production fallback.
class ApiClient {
  ApiClient({required this.origin, ClientFactory? clientFactory,
    this.timeout = const Duration(seconds: 15),
    this.retryDelay = const Duration(milliseconds: 250),
    DateTime Function()? clock})
    : _factory = clientFactory ?? http.Client.new, _clock = clock ?? DateTime.now {
    if (!BuildEnvironment.isAllowed(origin)) {
      throw const ApiException(ApiFailure.unsafeEndpoint);
    }
  }
  final Uri origin;
  final ClientFactory _factory;
  final DateTime Function() _clock;
  final Duration timeout, retryDelay;
  final Map<Uri, _CacheEntry> _cache = {};
  int _cacheEpoch = 0;
  http.Client? _client;
  bool _closed = false;
  static const _public = {
    '/api/public/home', '/api/public/players', '/api/public/builds',
    '/api/public/leaderboards', '/api/public/game-catalog',
    '/api/hall-of-fame', '/api/hall-of-fame/overlay',
  };
  static const _cacheLimit = 64;

  bool get permitsStaff => origin.host == '127.0.0.1' || origin.host == 'localhost';

  void invalidatePublicCache() {
    _cacheEpoch++;
    _cache.clear();
  }

  /// One transport per API scope. Do not abort completed browser fetches.
  void close() {
    if (_closed) return;
    _closed = true;
    invalidatePublicCache();
    _client?.close();
    _client = null;
  }

  void _checkOpen() {
    if (_closed) throw const ApiException(ApiFailure.cancelled);
  }

  Future<Json> get(String path, {Map<String, String> query = const {},
    CancelToken? cancel, Duration ttl = Duration.zero, bool refresh = false}) {
    if (!_public.contains(path) && path != '/api/health' &&
        !RegExp(r'^/api/public/submission-status/[a-fA-F0-9-]{36}$').hasMatch(path)) {
      throw const ApiException(ApiFailure.unsafeEndpoint);
    }
    return _get(path, query: query, cancel: cancel,
      ttl: _public.contains(path) ? ttl : Duration.zero, refresh: refresh);
  }

  Future<Json> staffSummary(String token, {CancelToken? cancel}) {
    // Never transmit credentials on cleartext LAN. Only local synthetic
    // staging credentials may be used over loopback HTTP.
    if (!permitsStaff || token.isEmpty || RegExp(r'\s').hasMatch(token)) {
      throw const ApiException(ApiFailure.unsafeEndpoint);
    }
    return _get('/api/moderation', query: const {'view':'summary'},
      token: token, cancel: cancel, ttl: Duration.zero, refresh: true);
  }

  Future<Json> _get(String path, {required Map<String, String> query,
    required Duration ttl, required bool refresh, CancelToken? cancel,
    String? token}) async {
    _checkOpen();
    cancel?.check();
    final keys = query.keys.toList()..sort();
    final uri = origin.replace(path: path, queryParameters:
      keys.isEmpty ? null : {for (final key in keys) key: query[key]!});
    final epoch = _cacheEpoch;
    final cached = _cache[uri];
    if (!refresh && ttl > Duration.zero && cached != null &&
        _clock().isBefore(cached.expires)) {
      return jsonObject(jsonDecode(cached.value));
    }
    _cache.remove(uri);
    for (var attempt = 0; ; attempt++) {
      _checkOpen();
      cancel?.check();
      try {
        final body = utf8.decode(await _request(uri, token, cancel));
        _checkOpen();
        cancel?.check();
        final value = jsonObject(jsonDecode(body));
        if (ttl > Duration.zero && epoch == _cacheEpoch) {
          if (_cache.length >= _cacheLimit) _cache.remove(_cache.keys.first);
          _cache[uri] = _CacheEntry(body, _clock().add(ttl));
        }
        return value;
      } on FormatException {
        throw const ApiException(ApiFailure.invalidResponse);
      } on ApiException catch (e) {
        final retryable = e.kind == ApiFailure.timeout || e.kind == ApiFailure.network ||
          (e.kind == ApiFailure.unavailable && [502, 503, 504].contains(e.status));
        if (token != null || attempt >= 1 || !retryable) rethrow;
        await _cancellableDelay(cancel);
      }
    }
  }

  Future<void> _cancellableDelay(CancelToken? cancel) async {
    cancel?.check();
    final done = Completer<void>();
    final timer = Timer(retryDelay, () { if (!done.isCompleted) done.complete(); });
    final unsubscribe = cancel?.subscribe(() {
      if (!done.isCompleted) done.completeError(const ApiException(ApiFailure.cancelled));
    });
    try { await done.future; } finally { timer.cancel(); unsubscribe?.call(); }
  }

  Future<Uint8List> approvedImage(String id,{CancelToken? cancel}) async {
    _checkOpen();
    if(!RegExp(r'^[a-f0-9-]{36}-(?:[1-5]-(?:portrait|sonata)|weapon)$').hasMatch(id)) {
      throw const ApiException(ApiFailure.unsafeEndpoint);
    }
    cancel?.check();
    final bytes=await _request(origin.replace(path:'/api/assets/$id'),null,cancel,image:true);
    _checkOpen();
    cancel?.check();
    if(bytes.length<8||bytes[0]!=137||bytes[1]!=80||bytes[2]!=78||bytes[3]!=71||bytes[4]!=13||bytes[5]!=10||bytes[6]!=26||bytes[7]!=10) {
      throw const ApiException(ApiFailure.invalidResponse);
    }
    return bytes;
  }

  Future<Uint8List> tournamentArtwork({String? slug,CancelToken? cancel}) async {
    if(slug!=null&&(slug.length>80||!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug))) {
      throw const ApiException(ApiFailure.invalidRequest);
    }
    cancel?.check();
    final path=slug==null?'/api/hall-of-fame/hero-banner':'/api/hall-of-fame/artwork/$slug';
    final bytes=await _request(origin.replace(path:path),null,cancel,image:true,tournamentImage:true);
    _checkOpen();
    cancel?.check();
    return bytes;
  }

  Future<Uint8List> _request(Uri uri, String? token, CancelToken? cancel,{bool image=false,bool tournamentImage=false}) async {
    _checkOpen();
    final client = _client ??= _factory();
    final stop = Completer<Uint8List>();
    final abort = Completer<void>();
    var completed = false;
    // Abort only this request on cancellation or timeout, not other calls
    // sharing the transport. A successful body read must not trigger abort.
    void stopRequest(ApiFailure kind) {
      if (!stop.isCompleted) stop.completeError(ApiException(kind));
      if (!abort.isCompleted) abort.complete();
    }
    final unsubscribe = cancel?.subscribe(() => stopRequest(ApiFailure.cancelled));
    final timer = Timer(timeout, () => stopRequest(ApiFailure.timeout));
    Future<Uint8List> send() async {
      final request = http.AbortableRequest('GET', uri, abortTrigger: abort.future)
        ..followRedirects = false;
      request.headers['Accept'] = tournamentImage?'image/png, image/jpeg, image/webp':image?'image/png':'application/json';
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      final response = await client.send(request);
      if (response.headers['x-tacet-environment'] != 'isolated-local' ||
          (response.statusCode >= 300 && response.statusCode < 400)) {
        throw const ApiException(ApiFailure.unsafeEndpoint);
      }
      if (response.statusCode != 200) {
        final status = response.statusCode;
        final kind = switch (status) {
          401 => ApiFailure.unauthorized,
          403 => ApiFailure.forbidden,
          404 => ApiFailure.notFound,
          409 => ApiFailure.conflict,
          429 => ApiFailure.rateLimited,
          >= 500 => ApiFailure.unavailable,
          _ => ApiFailure.invalidRequest,
        };
        throw ApiException(kind, status: status);
      }
      final mime=(response.headers['content-type']??'').split(';').first.trim().toLowerCase();
      if (!(tournamentImage?const {'image/png','image/jpeg','image/webp'}.contains(mime):mime==(image?'image/png':'application/json'))) {
        throw const ApiException(ApiFailure.invalidResponse);
      }
      final bytes = <int>[];
      await for (final chunk in response.stream) {
        if (bytes.length + chunk.length > (tournamentImage?8:image?2:8) * 1024 * 1024) {
          throw const ApiException(ApiFailure.invalidResponse);
        }
        bytes.addAll(chunk);
      }
      return Uint8List.fromList(bytes);
    }
    try {
      final body = await Future.any<Uint8List>([stop.future, send()]);
      completed = true;
      return body;
    } on http.ClientException {
      _checkOpen();
      cancel?.check();
      throw const ApiException(ApiFailure.network);
    } on FormatException {
      throw const ApiException(ApiFailure.invalidResponse);
    } finally {
      timer.cancel();
      unsubscribe?.call();
      if (!completed && !abort.isCompleted) abort.complete();
    }
  }
}
