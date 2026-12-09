import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tacet_discords_dev/core/data/api_client.dart';
import 'package:tacet_discords_dev/core/data/app_data.dart';
import 'package:tacet_discords_dev/features/home/home_cards.dart';
import 'package:tacet_discords_dev/features/home/player_search.dart';
import 'package:tacet_discords_dev/features/shell/shell_pages.dart';

const featured=<String,Object?>{'name':'Hiyuki','displayName':null,'element':'Glacio','weapon':'Sword','patchVersion':'3.3','tone':'glacio','monogram':'HY'};
const player=<String,Object?>{'id':'fixture-build','uid':'812345678','ign':'Ranked Fixture','rank':1,'score':123456.5};
const medal=<String,Object?>{'uid':'812345678','ign':'Ranked Fixture','rank':1,'gold':1,'silver':0,'bronze':0,'total':1,'points':3,'character':'Hiyuki','avatarCharacter':null,'rankDays':2,'rankMovement':1};
Json home()=>{'boards':[{'character':'Hiyuki','players':[player]}],'featured':[featured],'topPlayers':[medal],
  'topPlayersUpdatedAt':'2026-01-01T00:00:00Z','nextShuffleAt':DateTime.now().add(const Duration(days:2)).toUtc().toIso8601String(),'rotationCycle':1,'featuredThisCycle':1,'rotationPoolSize':3};

AppData mockData(Future<http.Response> Function(http.Request) handler)=>AppData(ApiClient(
  origin:Uri.parse('http://127.0.0.1:3210'),clientFactory:()=>MockClient(handler)));
http.Response response(Object body,{int status=200})=>http.Response(jsonEncode(body),status,headers:const {'x-tacet-environment':'isolated-local','content-type':'application/json'});

void main(){
  test('rotation countdown clamps expired and missing schedule',(){
    final now=DateTime.utc(2026,1,1);
    expect(rotationLabel(now.add(const Duration(days:1,hours:2,minutes:3,seconds:4)),now),'1d 2h 3m 4s');
    expect(rotationLabel(now,now),'Awaiting server rotation');
    expect(rotationLabel(null,now),'Rotation schedule unavailable');
    expect(damageLabel(123456.5),'123,457');
  });
  for(final size in [const Size(320,640),const Size(390,844),const Size(1440,900)]){
    testWidgets('Home renders real typed fixture at ${size.width}px',(tester) async{
      tester.view.devicePixelRatio=1;tester.view.physicalSize=size;
      addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
      var calls=0;
      final data=mockData((request)async{calls++;expect(request.url.path,'/api/public/home');return response(home());});
      addTearDown(data.dispose);
      await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:const Scaffold(body:HomeShellPage()))));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('home-rank-fixture-build')),findsOneWidget);
      expect(find.byKey(const ValueKey('home-medal-812345678')),findsOneWidget);
      expect(find.text('123,457'),findsOneWidget);
      expect(find.text('Open slot'),findsNWidgets(4));
      expect(find.text('3 PTS'),findsOneWidget);
      expect(find.text('Top 1 for 2d'),findsOneWidget);
      expect(find.text('↑ 1'),findsOneWidget);
      expect(calls,1);
      expect(tester.takeException(),isNull);
      await tester.ensureVisible(find.text('Refresh rankings'));
      await tester.tap(find.text('Refresh rankings'));
      await tester.pumpAndSettle();
      expect(calls,2);
      expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('Home rejects invalid payload then recovers on retry',(tester)async{
    var calls=0;
    final data=mockData((_)async{calls++;return response(calls==1?<String,Object?>{'boards':'bad'}:home());});
    addTearDown(data.dispose);
    await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:const Scaffold(body:HomeShellPage()))));
    await tester.pumpAndSettle();
    expect(find.text('Rankings temporarily unavailable'),findsOneWidget);
    expect(find.byKey(const ValueKey('home-rank-fixture-build')),findsNothing);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-rank-fixture-build')),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Home search uses decoded query and displays actual results',(tester)async{
    final data=mockData((request)async{
      expect(request.url.path,'/api/public/players');
      expect(request.url.queryParameters['search'],'Test Rover');
      return response(<String,Object?>{'players':[{'uid':'812345678','ign':'Test Rover','character':'Hiyuki','avatarCharacter':null,'builds':1,'characters':1,'updatedAt':'2026-01-01'}],'hasMore':true});
    });
    addTearDown(data.dispose);
    await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:const Scaffold(body:HomePlayerSearch(query:'Test Rover')))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('search-player-812345678')),findsOneWidget);
    expect(find.text('More results exist. Refine your search to narrow the list.'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
