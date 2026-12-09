import 'package:http/http.dart' as http;
import 'data/api_client.dart';
import 'data/repositories.dart';

/// Compatibility adapter for the Phase 02 API. The app uses AppData directly.
class StageApi {
  StageApi({required Uri origin, required http.Client client})
    : _repository = PublicRepository(ApiClient(origin:origin,clientFactory:()=>client));
  final PublicRepository _repository;
  Future<bool> health() async {
    try { return (await _repository.health()).ready; }
    on ApiException { return false; }
  }
}
