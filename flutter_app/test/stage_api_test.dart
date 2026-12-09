import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tacet_discords_dev/core/build_environment.dart';
import 'package:tacet_discords_dev/core/stage_api.dart';

void main() {
  Uri? native(String origin) =>
      BuildEnvironment.resolve(web: false, page: Uri(), configured: origin);

  test('native permits only explicitly configured local staging origins', () {
    for (final allowed in ['http://127.0.0.1:3210', 'http://10.0.2.2:3210',
      'http://192.168.1.10:3210', 'http://172.16.0.1:3210']) {
      expect(native(allowed), isNotNull);
    }
    for (final denied in ['', 'https://tacet-discords-v3.vercel.app',
      'http://example.com:3210', 'http://8.8.8.8:3210',
      'http://localhost:3000', 'http://localhost:3210/api',
      'http://localhost:3210?x=1', 'http://user@localhost:3210']) {
      expect(native(denied), isNull, reason: denied);
    }
  });
  test('web uses current local origin, ignoring alternate configured URL', () {
    expect(BuildEnvironment.resolve(web: true,
      page: Uri.parse('http://localhost:3210/profile'),
      configured: 'https://tacet-discords-v3.vercel.app'),
      Uri.parse('http://localhost:3210'));
    expect(BuildEnvironment.resolve(web: true,
      page: Uri.parse('https://tacet-discords-v3.vercel.app'),
      configured: 'http://localhost:3210'), isNull);
  });
  test('health uses real contract and never follows redirects', () async {
    final client = MockClient((request) async {
      expect(request.url.toString(), 'http://127.0.0.1:3210/api/health');
      expect(request.followRedirects, isFalse);
      return http.Response('{"ok":true,"database":"ready"}', 200,
        headers: {'x-tacet-environment':'isolated-local','content-type':'application/json'});
    });
    addTearDown(client.close);
    expect(await StageApi(origin: native('http://127.0.0.1:3210')!, client: client).health(), isTrue);
  });
  test('missing staging marker or redirect fails closed', () async {
    for (final status in [200, 302, 503]) {
      final client = MockClient((_) async => http.Response('{"ok":true,"database":"ready"}', status));
      addTearDown(client.close);
      expect(await StageApi(origin: native('http://127.0.0.1:3210')!, client: client).health(), isFalse);
    }
  });
}
