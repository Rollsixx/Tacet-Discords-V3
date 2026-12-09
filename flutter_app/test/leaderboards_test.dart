import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tacet_discords_dev/core/data/api_client.dart';
import 'package:tacet_discords_dev/core/data/app_data.dart';
import 'package:tacet_discords_dev/features/leaderboards/board_catalog.dart';
import 'package:tacet_discords_dev/features/leaderboards/leaderboards_page.dart';
import 'profiles_test.dart' as fixture;

Json responsePage({int page=1,String character='Jinhsi',bool empty=false,bool ready=true,bool eligible=true}){
  final row=fixture.buildJson()..addAll(<String,Object?>{
    'character':character,'rank':page==1?1:21,'rankMovement':2,
    'rankMovementSince':'2026-01-01','rankHasHistory':true,
  });
  return <String,Object?>{
    'builds':empty?<Json>[]:[row],
    'page':page,'hasMore':page==1&&!empty,'totalBuilds':empty?0:21,
    'scoring':fixture.scoring,'rotationReady':ready,
    'medalEligibility':eligible?<String>[character]:<String>[],
  };
}
AppData mockData(Future<http.Response> Function(http.Request) handler){
  final data=AppData(ApiClient(origin:Uri.parse('http://127.0.0.1:3210'),clientFactory:()=>MockClient(handler)));
  addTearDown(data.dispose);
  return data;
}
Future<GoRouter> mount(WidgetTester tester,AppData data,String location) async {
  final router=GoRouter(initialLocation:location,overridePlatformDefaultLocation:true,routes:[
    GoRoute(path:'/leaderboards',builder:(context,state)=>Scaffold(body:LeaderboardsPage(uri:state.uri))),
    GoRoute(path:'/profiles',builder:(context,state)=>Scaffold(body:Text(state.uri.toString()))),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig:router,builder:(context,child)=>AppDataScope(data:data,child:child!)));
  await tester.pumpAndSettle();
  return router;
}
void main(){
  test('original board roster, combined Rover and release filters',(){
    expect(boardCharacters.length,61);
    expect(boardKey('Roverelectromale'),'RoverElectro');
    expect(boardKey('RoverAeroFemale'),'RoverAero');
    expect(boardCharacters.containsKey('RoverAeroFemale'),isFalse);
    expect(matchingBoards(era:'3',element:'Glacio',query:'Hiyuki').single.key,'Hiyuki');
    expect(matchingBoards(query:'no match'),isEmpty);
    expect(comparePatch('3.10','3.9'),greaterThan(0));
    expect(defaultMetrics(boardCharacters['Hiyuki']!),['atk','glacio','energyRegen','resonanceLiberationDMGBonus']);
  });
  test('metric units match original fraction and percentage-point behavior',(){
    const stats=<String,double>{'totalAtk':2200,'energyRegen':2.862,'totalCritDMG':2.6,'glacio':12,'aero':0.3};
    expect(metricValue(stats,'atk'),'2,200');
    expect(metricValue(stats,'energyRegen'),'286.2%');
    expect(metricValue(stats,'totalCritDMG'),'260%');
    expect(metricValue(stats,'glacio'),'12%');
    expect(metricValue(stats,'aero'),'30%');
    expect(metricValue(stats,'hp'),'—');
    expect(parseBoardQuery(Uri.parse('/leaderboards?character=RoverAeroMale&page=-2&search=Test%20Rover')),(character:'RoverAero',search:'Test Rover',page:1));
  });
  for(final width in [320.0,390.0,1440.0]){
    testWidgets('rankings render at ${width}px with server global rank',(tester)async{
      tester.view.devicePixelRatio=1;tester.view.physicalSize=Size(width,900);
      addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
      final data=mockData((r)async{
        if(r.url.path=='/api/public/game-catalog')return fixture.jsonResponse(<String,Object?>{'items':<Json>[]});
        expect(r.url.path,'/api/public/leaderboards');
        expect(r.url.queryParameters['character'],'Jinhsi');
        expect(r.url.queryParameters['page'],'2');
        return fixture.jsonResponse(responsePage(page:2));
      });
      await mount(tester,data,'/leaderboards?character=Jinhsi&page=2');
      expect(find.byKey(ValueKey(width>=1024?'leaderboard-desktop':'leaderboard-mobile')),findsOneWidget);
      expect(find.text('#21'),findsOneWidget);
      expect(find.text('↑ 2'),findsOneWidget);
      expect(find.text('Page 2'),findsOneWidget);
      expect(find.byKey(const ValueKey('leaderboard-player-${fixture.fixtureId}')),findsOneWidget);
      expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('pagination, debounced search, refresh and deep link preserve query',(tester)async{
    tester.view.devicePixelRatio=1;tester.view.physicalSize=const Size(390,844);
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    final calls=<Uri>[];
    final data=mockData((r)async{
      if(r.url.path=='/api/public/game-catalog')return fixture.jsonResponse(<String,Object?>{'items':<Json>[]});
      calls.add(r.url);
      return fixture.jsonResponse(responsePage(page:int.parse(r.url.queryParameters['page']!)));
    });
    final router=await mount(tester,data,'/leaderboards?character=Jinhsi');
    await tester.ensureVisible(find.text('Next'));
    await tester.tap(find.text('Next'));await tester.pumpAndSettle();
    expect(calls.last.queryParameters['page'],'2');
    await tester.ensureVisible(find.byKey(const ValueKey('leaderboard-search')));
    await tester.enterText(find.byKey(const ValueKey('leaderboard-search')),'Test Rover');
    await tester.pump(const Duration(milliseconds:250));await tester.pumpAndSettle();
    expect(calls.last.queryParameters['page'],'1');
    expect(calls.last.queryParameters['search'],'Test Rover');
    final count=calls.length;
    await tester.ensureVisible(find.text('Refresh rankings'));
    await tester.tap(find.text('Refresh rankings'));await tester.pumpAndSettle();
    expect(calls.length,count+1);
    await tester.ensureVisible(find.text('Open player build →'));
    await tester.tap(find.text('Open player build →'));await tester.pumpAndSettle();
    final uri=router.routeInformationProvider.value.uri;
    expect(uri.path,'/profiles');expect(uri.queryParameters['uid'],fixture.fixtureUid);expect(uri.queryParameters['build'],fixture.fixtureId);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('malformed ranked row rejected, retry renders genuine empty state',(tester)async{
    var calls=0;
    final data=mockData((r)async{
      if(r.url.path=='/api/public/game-catalog')return fixture.jsonResponse(<String,Object?>{'items':<Json>[]});
      calls++;
      return fixture.jsonResponse(calls==1?responsePage(character:'Hiyuki'):responsePage(empty:true,ready:false,eligible:false));
    });
    await mount(tester,data,'/leaderboards?character=Jinhsi');
    expect(find.text('Rankings unavailable'),findsOneWidget);
    expect(find.byKey(const ValueKey('leaderboard-player-${fixture.fixtureId}')),findsNothing);
    await tester.ensureVisible(find.text('Try again'));
    await tester.tap(find.text('Try again'));await tester.pumpAndSettle();
    expect(find.text('No verified scores for Jinhsi yet'),findsOneWidget);
    expect(find.text('Leaderboard only'),findsWidgets);
    expect(find.text('Rankings are awaiting the owner’s first published rotation for Jinhsi.'),findsOneWidget);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
