import 'api_client.dart';
import 'models.dart';

class PublicRepository {
  PublicRepository(this.api);
  final ApiClient api;
  static const _ttl = Duration(seconds: 30);
  static const _catalogTtl = Duration(minutes: 2);
  String _filter(String input) {
    final value = input.trim();
    if (value.length > 64) throw const ApiException(ApiFailure.invalidRequest);
    return value;
  }
  String _page(int page) {
    if (page < 1 || page > 10000) throw const ApiException(ApiFailure.invalidRequest);
    return page.toString();
  }
  Future<Health> health({CancelToken? cancel}) async =>
    Health.fromJson(await api.get('/api/health',cancel:cancel));
  Future<HomeData> home({CancelToken? cancel,bool refresh=false}) async =>
    HomeData.fromJson(await api.get('/api/public/home',cancel:cancel,ttl:_ttl,refresh:refresh));
  Future<PlayerSearch> players({String search='',CancelToken? cancel,bool refresh=false}) async =>
    PlayerSearch.fromJson(await api.get('/api/public/players',query:{'search':_filter(search)},cancel:cancel,ttl:_ttl,refresh:refresh));
  Future<BuildPage> profile(String uid,{String patch='',int page=1,CancelToken? cancel,bool refresh=false}) async {
    if (!RegExp(r'^\d{8,12}$').hasMatch(uid) || (patch.isNotEmpty && !RegExp(r'^\d{1,2}$').hasMatch(patch))) {
      throw const ApiException(ApiFailure.invalidRequest);
    }
    return BuildPage.fromJson(await api.get('/api/public/players',query:{'uid':uid,'patch':patch,'page':_page(page)},cancel:cancel,ttl:_ttl,refresh:refresh));
  }
  Future<BuildPage> builds({String search='',String character='',String id='',int page=1,CancelToken? cancel,bool refresh=false}) async =>
    BuildPage.fromJson(await api.get('/api/public/builds',query:{'search':_filter(search),'character':_filter(character),'id':_filter(id),'page':_page(page)},cancel:cancel,ttl:_ttl,refresh:refresh));
  Future<BuildPage> leaderboard({String search='',String character='',int page=1,CancelToken? cancel,bool refresh=false}) async =>
    BuildPage.fromJson(await api.get('/api/public/leaderboards',query:{'search':_filter(search),'character':_filter(character),'page':_page(page)},cancel:cancel,ttl:_ttl,refresh:refresh));
  Future<List<CatalogItem>> catalog({CancelToken? cancel,bool refresh=false}) async =>
    rows(await api.get('/api/public/game-catalog',cancel:cancel,ttl:_catalogTtl,refresh:refresh),'items',CatalogItem.fromJson);
  Future<SubmissionStatus> status(String id,{CancelToken? cancel}) async {
    if (!RegExp(r'^[a-fA-F0-9-]{36}$').hasMatch(id)) throw const ApiException(ApiFailure.invalidRequest);
    return SubmissionStatus.fromJson(await api.get('/api/public/submission-status/$id',cancel:cancel));
  }
  void invalidate() => api.invalidatePublicCache();
}
