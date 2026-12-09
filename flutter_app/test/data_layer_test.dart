import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tacet_discords_dev/core/data/api_client.dart';
import 'package:tacet_discords_dev/core/data/models.dart';
import 'package:tacet_discords_dev/core/data/repositories.dart';
import 'package:tacet_discords_dev/core/data/data_controller.dart';
import 'package:tacet_discords_dev/core/data/staff_session.dart';

final origin = Uri.parse('http://127.0.0.1:3210');
const stageHeaders = {'x-tacet-environment':'isolated-local','content-type':'application/json'};
http.Response response(Object body,{int status=200,Map<String,String> headers=stageHeaders}) =>
  http.Response(jsonEncode(body),status,headers:headers);
Matcher failure(ApiFailure kind) => isA<ApiException>().having((e)=>e.kind,'kind',kind);

ApiClient api(Future<http.Response> Function(http.Request) handler,{DateTime Function()? clock,Duration timeout=const Duration(seconds:2)}) {
  final client = ApiClient(origin:origin,clientFactory:()=>MockClient(handler),clock:clock,timeout:timeout,retryDelay:Duration.zero);
  addTearDown(client.close);
  return client;
}

class TrackingTransport extends http.BaseClient {
  int closeCount = 0;
  final List<http.AbortableRequest> requests = [];
  final List<bool> aborted = [];
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final abortable = request as http.AbortableRequest;
    final index = requests.length;
    requests.add(abortable);
    aborted.add(false);
    final signal = abortable.abortTrigger!;
    signal.then<void>((_) { aborted[index] = true; });
    if (request.url.path == '/api/public/home') {
      await signal;
      throw http.ClientException('Cancelled',request.url);
    }
    return http.StreamedResponse(
      Stream.value(utf8.encode('{"ok":true,"database":"ready"}')),
      200,headers:stageHeaders,
    );
  }
  @override
  void close() { closeCount++; }
}

const overview = {'overview':{'pending':1,'approved':2,'unverified':0,'players':2,'oldestPendingAgeHours':null}};
const scoring = ScoringInfo(true,'reason','engine','data','policy','damage',[]);
BuildSummary build(String id) => BuildSummary(id,'812345678','Test Rover','Jinhsi','approved','2026-01-01',true,null,null,const [],null,null);

void main() {
  test('successful requests reuse transport and cancellation is request-scoped',() async {
    final transport = TrackingTransport();
    var creations = 0;
    final client = ApiClient(origin:origin,clientFactory:() {
      creations++;
      return transport;
    });
    addTearDown(client.close);
    expect((await PublicRepository(client).health()).ready,isTrue);
    final token = CancelToken();
    final pending = client.get('/api/public/home',cancel:token);
    final expected = expectLater(pending,throwsA(failure(ApiFailure.cancelled)));
    expect((await PublicRepository(client).health()).ready,isTrue);
    token.cancel();
    await expected;
    await Future<void>.delayed(Duration.zero);
    expect(creations,1);
    expect(transport.aborted,[false,true,false]);
    expect(transport.closeCount,0);
    expect((await PublicRepository(client).health()).ready,isTrue);
    client.close();
    client.close();
    expect(transport.closeCount,1);
    await expectLater(client.get('/api/health'),throwsA(failure(ApiFailure.cancelled)));
  });

  test('public cache TTL, refresh, invalidation and query isolation',() async {
    var count=0;
    var now=DateTime.utc(2026);
    final client=api((request) async {
      count++;
      expect(request.followRedirects,isFalse);
      expect(request.headers.containsKey('Authorization'),isFalse);
      return response({'players':<Json>[],'hasMore':false});
    },clock:()=>now);
    final repository=PublicRepository(client);
    await repository.players(search:'Test Rover');
    await repository.players(search:'Test Rover');
    expect(count,1);
    await repository.players(search:'Other');
    expect(count,2);
    await repository.players(search:'Test Rover',refresh:true);
    expect(count,3);
    now=now.add(const Duration(seconds:31));
    await repository.players(search:'Test Rover');
    expect(count,4);
    repository.invalidate();
    await repository.players(search:'Test Rover');
    expect(count,5);
  });

  test('only transient public GET failures retry once',() async {
    var count=0;
    final client=api((_) async {
      count++;
      return count==1?response({},status:503):response({'ok':true,'database':'ready'});
    });
    expect((await PublicRepository(client).health()).ready,isTrue);
    expect(count,2);
    for(final status in [400,401,403,404,409,429]) {
      var calls=0;
      final denied=api((_) async { calls++; return response({},status:status); });
      await expectLater(denied.get('/api/health'),throwsA(isA<ApiException>()));
      expect(calls,1);
    }
  });

  test('cancellation and timeout are bounded',() async {
    final pending=Completer<http.Response>();
    final client=api((_)=>pending.future);
    final token=CancelToken();
    final result=client.get('/api/health',cancel:token);
    final expected=expectLater(result,throwsA(failure(ApiFailure.cancelled)));
    token.cancel();
    await expected;
    pending.complete(response({'ok':true,'database':'ready'}));
    var calls=0;
    final slow=api((_) async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds:50));
      return response({});
    },timeout:const Duration(milliseconds:5));
    await expectLater(slow.get('/api/health'),throwsA(failure(ApiFailure.timeout)));
    expect(calls,2);
  });

  test('unsafe routes, environment marker and malformed responses fail closed',() async {
    expect(()=>ApiClient(origin:Uri.parse('https://tacet-discords-v3.vercel.app')),throwsA(failure(ApiFailure.unsafeEndpoint)));
    final client=api((_) async=>response({},headers:const {'content-type':'application/json'}));
    expect(()=>client.get('/api/moderation'),throwsA(failure(ApiFailure.unsafeEndpoint)));
    expect(()=>client.get('https://example.com/api/health'),throwsA(failure(ApiFailure.unsafeEndpoint)));
    await expectLater(client.get('/api/health'),throwsA(failure(ApiFailure.unsafeEndpoint)));
    final malformed=api((_) async=>http.Response('not JSON',200,headers:stageHeaders));
    await expectLater(malformed.get('/api/health'),throwsA(failure(ApiFailure.invalidResponse)));
    final redirect=api((_) async=>response({},status:302));
    await expectLater(redirect.get('/api/health'),throwsA(failure(ApiFailure.unsafeEndpoint)));
    expect(()=>Health.fromJson({'ok':'true','database':'ready'}),throwsA(failure(ApiFailure.invalidResponse)));
  });

  test('invalid filters fail locally, score null stays unranked',() async {
    final client=api((_) async=>throw StateError('Must not send'));
    final repository=PublicRepository(client);
    await expectLater(repository.profile('bad'),throwsA(failure(ApiFailure.invalidRequest)));
    await expectLater(repository.builds(page:0),throwsA(failure(ApiFailure.invalidRequest)));
    expect(build('x').score,isNull);
  });

  test('latest result wins and disposed controller ignores completion',() async {
    final controller=DataController<String>();
    addTearDown(controller.dispose);
    final old=Completer<String>();
    final first=controller.load((_)=>old.future);
    await controller.load((_) async=>'new');
    old.complete('old');
    await first;
    expect(controller.value,'new');
    expect(controller.state,LoadState.ready);
    await controller.load((_) async=>throw const ApiException(ApiFailure.unavailable));
    expect(controller.state,LoadState.failed);
    expect(controller.value,'new');
  });

  test('pagination deduplicates IDs and stops at server end',() async {
    final pager=BuildPager((page,cancel,refresh) async =>
      BuildPage(page==1?[build('a'),build('b')]:[build('b'),build('c')],page,page==1,3,scoring,null,const []));
    addTearDown(pager.dispose);
    await pager.next();
    await pager.next();
    await pager.next();
    expect(pager.items.map((b)=>b.id),['a','b','c']);
    expect(pager.page,2);
    expect(pager.hasMore,isFalse);
    await pager.reset((page,cancel,refresh) async=>BuildPage([build('d')],page,false,1,scoring,null,const []));
    expect(pager.items.single.id,'d');
  });

  test('staff session server validates each access, no caching, revoke clears token',() async {
    var calls=0;
    var revoked=false;
    final client=api((request) async {
      calls++;
      expect(request.url.path,'/api/moderation');
      expect(request.url.queryParameters['view'],'summary');
      expect(request.headers['Authorization'],'Bearer test-token');
      return revoked?response({},status:401):response(overview);
    });
    final session=StaffSession(client);
    addTearDown(session.dispose);
    expect((await session.signIn('test-token')).approved,2);
    expect(session.signedIn,isTrue);
    await session.summary();
    expect(calls,2);
    revoked=true;
    await expectLater(session.summary(),throwsA(failure(ApiFailure.unauthorized)));
    expect(session.signedIn,isFalse);
    expect(calls,3);
    await expectLater(session.summary(),throwsA(failure(ApiFailure.unauthorized)));
    expect(calls,3);
  });

  test('staff rejects cleartext LAN and logout cancels stale sign-in',() async {
    final lan=ApiClient(origin:Uri.parse('http://192.168.1.10:3210'));
    expect(()=>lan.staffSummary('test-token'),throwsA(failure(ApiFailure.unsafeEndpoint)));
    final pending=Completer<http.Response>();
    final session=StaffSession(api((_)=>pending.future));
    addTearDown(session.dispose);
    final login=session.signIn('test-token');
    final expected=expectLater(login,throwsA(failure(ApiFailure.cancelled)));
    session.logout();
    await expected;
    pending.complete(response(overview));
    expect(session.signedIn,isFalse);
  });
}
