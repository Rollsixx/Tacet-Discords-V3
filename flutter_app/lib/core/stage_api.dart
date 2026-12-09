import 'dart:convert';
import 'package:http/http.dart' as http;
import 'build_environment.dart';

class StageApi {
  StageApi({required this.origin, required http.Client client}) : _client = client {
    if (!BuildEnvironment.isAllowed(origin)) {
      throw ArgumentError('Only the isolated staging gateway is permitted.');
    }
  }

  final Uri origin;
  final http.Client _client;

  Future<bool> health() async {
    final request = http.Request('GET', origin.resolve('/api/health'))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';
    final response = await _client.send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200 ||
        response.headers['x-tacet-environment'] != 'isolated-local') {
      return false;
    }
    final Object? value = jsonDecode(response.body);
    return value is Map<String, dynamic> &&
        value['ok'] == true && value['database'] == 'ready';
  }
}
