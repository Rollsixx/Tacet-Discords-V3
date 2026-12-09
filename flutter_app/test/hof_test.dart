
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tacet_discords_dev/core/data/api_client.dart';
import 'package:tacet_discords_dev/core/data/app_data.dart';
import 'package:tacet_discords_dev/core/data/hof_models.dart';
import 'package:tacet_discords_dev/core/data/hof_repository.dart';
import 'package:tacet_discords_dev/features/hof/hof_page.dart';
import 'package:tacet_discords_dev/features/hof/hof_overlay.dart';

const player=<String,Object?>{'id':'qa-a','name':'QA Champion','resonatorIcon':'Hiyuki'};
const other=<String,Object?>{'id':'qa-b','name':'QA Challenger','resonatorIcon':'Aemeath'};
const event=<String,Object?>{'slug':'qa-live','title':'QA Live Tournament','boss':'Crownless','format':'single_elimination','status':'in_progress','rosterPublished':true,'bracketPublished':true,'medalsPublished':false,'publicMatchViewEnabled':true};
const draft=<String,Object?>{'stepNumber':1,'actorSlot':'a','action':'pick','resonator':'Hiyuki'};
Json match()=>{'id':'qa-match','round':1,'roundLabel':'Semifinal','order':1,'side':'main','state':'in_progress','phaseState':'live','participantA':player,'participantB':other,'winner':null,'outcome':'','boss':'Crownless','draftSteps':[draft],'dependencies':<Json>[]};
Json overview()=>{'current':event,'medalists':<Json>[],'participants':<String,Object?>{'items':[<String,Object?>{...player,'gold':1,'silver':0,'bronze':0,'contestsJoined':2}],'total':1,'page':1,'hasMore':false}};
Json overlay()=>{'title':'QA Live Tournament','slug':'qa-live','scene':'match','activeMatchId':'qa-match','matchViewEnabled':true,'matches':<Json>[{'id':'qa-match','round':1,'roundLabel':'Semifinal','order':1,'side':'main','state':'in_progress','phase':'live','a':player,'b':other,'winnerId':null,'boss':'Crownless','dependencies':<Json>[]}],'draft':<Json>[{'step':1,'slot':'a','action':'pick','resonator':'Hiyuki'}]};
http.Response reply(Object body,{int status=200})=>http.Response(jsonEncode(body),status,headers:const {'content-type':'application/json','x-tacet-environment':'isolated-local'});
AppData makeData(Future<http.Response> Function(http.Request) handler){
  final data=AppData(ApiClient(origin:Uri.parse('http://127.0.0.1:3210'),clientFactory:()=>MockClient(handler)));
  addTearDown(data.dispose);
  return data;
}
void main(){
  test('public tournament payloads preserve hidden winners and drafts',(){
    final m=HofMatch.fromJson(match());
    expect(m.winnerId,isNull);
    expect(m.draft.single.resonator,'Hiyuki');
    expect(HofOverview.fromJson(overview()).participants?.items.single.gold,1);
    expect(HofOverlay.fromJson(overlay()).draft.single.slot,'a');
    expect(()=>HofMatch.fromJson(match()..['draftSteps']='invalid'),throwsA(isA<ApiException>()));
  });
  test('guarded repository caches public lists but not live overlay',()async{
    var lists=0,live=0;
    final data=makeData((r)async{
      expect(r.followRedirects,isFalse);
      expect(r.headers.containsKey('Authorization'),isFalse);
      if(r.url.path.endsWith('/overlay')){live++;return reply(overlay());}
      lists++;return reply(overview());
    });
    final repo=HofRepository(data.public.api);
    await repo.overview('hologram',CancelToken(),false);
    await repo.overview('hologram',CancelToken(),false);
    expect(lists,1);
    await repo.overview('hologram',CancelToken(),true);
    expect(lists,2);
    await repo.overlay('qa-live',CancelToken());await repo.overlay('qa-live',CancelToken());
    expect(live,2);
    await expectLater(repo.overlay('../admin',CancelToken()),throwsA(isA<ApiException>()));
    expect(live,2);
  });
  for(final width in [320.0,1440.0]){
    testWidgets('responsive Hall of Fame overview at ${width}px',(tester)async{
      tester.view.devicePixelRatio=1;tester.view.physicalSize=Size(width,900);
      addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
      final data=makeData((r)async=>r.url.path=='/api/hall-of-fame'?reply(overview()):reply({},status:404));
      await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:Scaffold(body:HofPageView(uri:Uri.parse('/hall-of-fame?tab=hologram'))))));
      await tester.pumpAndSettle();
      expect(find.text('QA Live Tournament'),findsOneWidget);
      expect(find.text('QA Champion'),findsOneWidget);
      expect(find.text('Official Tournament Medalists'),findsOneWidget);
      expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('event shows only published draft, handles denied refresh',(tester)async{
    var calls=0;
    final data=makeData((r)async{
      if(r.url.path!='/api/hall-of-fame')return reply({},status:404);
      calls++;
      return reply(<String,Object?>{'event':calls==1?<String,Object?>{...event,'matches':[match()]}:null});
    });
    await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:Scaffold(body:HofPageView(uri:Uri.parse('/hall-of-fame?view=event&slug=qa-live&detail=matches'))))));
    await tester.pumpAndSettle();
    expect(find.text('QA Champion'),findsWidgets);
    expect(find.text('Hiyuki'),findsOneWidget);
    expect(find.text('Winner'),findsNothing);
    await tester.ensureVisible(find.text('Refresh tournament data'));
    await tester.tap(find.text('Refresh tournament data'));await tester.pumpAndSettle();
    expect(find.text('Tournament data unavailable'),findsOneWidget);
    expect(find.text('QA Champion'),findsNothing);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('standalone live overlay polls and hides revoked bracket',(tester)async{
    var calls=0;
    final data=makeData((r)async{calls++;return calls==1?reply(overlay()):reply({},status:404);});
    await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:HofOverlayView(uri:Uri.parse('/hall-of-fame/overlay?slug=qa-live&layout=vertical')))));
    await tester.pumpAndSettle();
    expect(find.text('QA Live Tournament'),findsOneWidget);
    expect(find.text('Hiyuki'),findsOneWidget);
    await tester.pump(const Duration(milliseconds:1200));await tester.pumpAndSettle();
    expect(find.text('QA Live Tournament'),findsNothing);
    expect(find.text('Tournament overlay'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
