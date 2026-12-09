import 'api_client.dart';
import 'hof_models.dart';

class HofRepository {
  const HofRepository(this.api);
  final ApiClient api;
  static const ttl=Duration(seconds:30);
  Future<Json> _get(Map<String,String> query,CancelToken cancel,bool refresh,{bool live=false})=>api.get('/api/hall-of-fame',query:query,cancel:cancel,ttl:live?Duration.zero:ttl,refresh:refresh);
  String _slug(String slug){
    if(slug.length>80||!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug))throw const ApiException(ApiFailure.invalidRequest);
    return slug;
  }
  Future<HofOverview> overview(String tab,CancelToken cancel,bool refresh,{String q='',int page=1,String sort='medals'}) async=>HofOverview.fromJson(await _get({'section':tab,'q':q,'page':'$page','sort':sort},cancel,refresh));
  Future<HofPage<HofEvent>> archive(CancelToken cancel,bool refresh,{String q='',int page=1,String sort='newest',String year='',String boss=''})async=>HofPage<HofEvent>.fromJson(await _get({'section':'archive','q':q,'page':'$page','sort':sort,'year':year,'boss':boss},cancel,refresh),HofEvent.fromJson);
  Future<HofEvent> event(String slug,String tab,CancelToken cancel,bool refresh)async{
    final bracket=tab=='bracket'||tab=='matches';
    final j=await _get({'section':'event','slug':_slug(slug),'tab':tab,if(bracket)'includeBracket':'1'},cancel,refresh,live:bracket);
    final value=nullable(j,'event',HofEvent.fromJson);
    if(value==null)throw const ApiException(ApiFailure.notFound);
    if(value.slug!=slug)throw const ApiException(ApiFailure.invalidResponse);
    return value;
  }
  Future<HofParticipant> participant(String id,CancelToken cancel,bool refresh)async{
    if(id.isEmpty||id.length>80)throw const ApiException(ApiFailure.invalidRequest);
    final value=nullable(await _get({'section':'participant','id':id},cancel,refresh),'participant',HofParticipant.fromJson);
    if(value==null)throw const ApiException(ApiFailure.notFound);
    if(value.player.id!=id)throw const ApiException(ApiFailure.invalidResponse);
    return value;
  }
  Future<HofOverlay> overlay(String slug,CancelToken cancel)async{
    final value=HofOverlay.fromJson(await api.get('/api/hall-of-fame/overlay',query:{'slug':_slug(slug)},cancel:cancel,refresh:true));
    if(value.slug!=slug)throw const ApiException(ApiFailure.invalidResponse);
    return value;
  }
}
