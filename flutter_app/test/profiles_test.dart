import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tacet_discords_dev/core/data/api_client.dart';
import 'package:tacet_discords_dev/core/data/app_data.dart';
import 'package:tacet_discords_dev/core/data/models.dart';
import 'package:tacet_discords_dev/features/profiles/build_details.dart';
import 'package:tacet_discords_dev/features/profiles/profiles_page.dart';

const fixtureId='12345678-1234-1234-1234-123456789abc';
const fixtureUid='812345678';
const scoring=<String,Object?>{'enabled':true,'reason':'test','engineVersion':'test','dataVersion':'test','policyId':'test','metric':'damage','supportedCharacters':['Jinhsi']};
Json field(String value)=>{'raw':value,'value':value};
Json buildJson()=>{'id':fixtureId,'uid':fixtureUid,'ign':'Profile fixture','character':'Jinhsi','status':'approved','createdAt':'2026-01-01','identityVerified':true,'score':1000,'rank':1,'bestRank':1,'rankDays':2,'bestTop1Days':2,
  'data':<String,Object?>{
    'slots':[for(var i=1;i<=5;i++) <String,Object?>{'slot':i,'cost':field('4'),'mainStat':field('Crit. DMG'),'substats':[field('Crit. Rate 10.5%'),field('Crit. DMG 21%'),field('ATK 9.4%'),field('HP 10.1%'),field('Energy Regen 10%')]}],
    'manualProfileDetails':<String,Object?>{'weapon':'Ages Of Harvest','weaponKey':'AgesOfHarvest','resonanceChain':2,'talents':[10,9,8,null,10]},
    'assessment':<String,Object?>{'calculation':<String,Object?>{'weapon':'Benchmark','displayStats':<String,Object?>{'totalAtk':2200,'totalCritRate':0.7},'identities':[for(var i=0;i<5;i++) <String,Object?>{'echo':'TestEcho','set':'TestSonata'}]}},
  }};
Json page({bool empty=false,int number=1,bool more=false})=>{'builds':empty?<Json>[]:[buildJson()],'page':number,'hasMore':more,'totalBuilds':empty?0:1,'scoring':scoring,'medals':<String,Object?>{'top1':1,'top2':0,'top3':0,'total':1},'rankHistory':<Json>[{'id':1,'character':'Jinhsi','type':'moved','oldRank':2,'newRank':1,'oldScore':900,'newScore':1000,'buildId':fixtureId,'changedAt':'2026-01-01'}]};
http.Response jsonResponse(Object value)=>http.Response(jsonEncode(value),200,headers:const {'content-type':'application/json','x-tacet-environment':'isolated-local'});
void main(){
  test('typed profile fields, history and recorded stats',(){
    final result=BuildPage.fromJson(page());
    final b=result.builds.single;
    expect(b.details.weapon,'Ages Of Harvest');
    expect(b.details.benchmarkWeapon,'Benchmark');
    expect(b.details.talents,[10,9,8,null,10]);
    expect(b.details.identities.length,5);
    expect(b.details.stats['totalAtk'],2200);
    expect(result.medals?.gold,1);
    expect(result.rankHistory.single.oldRank,2);
    expect(referenceMainStat(b.slots.first),'44%');
    expect(recordedCritValue(b.slots.first.substats),42);
    expect(b.bestRank,1);
  });
  test('image transport rejects arbitrary paths and non-PNG bodies',()async{
    final api=ApiClient(origin:Uri.parse('http://127.0.0.1:3210'),clientFactory:()=>MockClient((request)async{
      expect(request.headers['Accept'],'image/png');
      expect(request.followRedirects,isFalse);
      expect(request.headers.containsKey('Authorization'),isFalse);
      return http.Response('bad png',200,headers:const {'content-type':'image/png','x-tacet-environment':'isolated-local'});
    }));
    addTearDown(api.close);
    await expectLater(api.approvedImage('../health'),throwsA(isA<ApiException>().having((e)=>e.kind,'kind',ApiFailure.unsafeEndpoint)));
    await expectLater(api.approvedImage('$fixtureId-1-portrait'),throwsA(isA<ApiException>().having((e)=>e.kind,'kind',ApiFailure.invalidResponse)));
  });
  for(final width in [320.0,390.0,1440.0]){
    testWidgets('direct profile build link renders five Echoes at ${width}px',(tester)async{
      tester.view.devicePixelRatio=1;tester.view.physicalSize=Size(width,900);
      addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
      final api=ApiClient(origin:Uri.parse('http://127.0.0.1:3210'),clientFactory:()=>MockClient((request)async{
        if(request.url.path.startsWith('/api/assets/'))return http.Response('',404,headers:const {'x-tacet-environment':'isolated-local'});
        if(request.url.path=='/api/public/builds')expect(request.url.queryParameters['id'],fixtureId);
        if(request.url.path=='/api/public/players')expect(request.url.queryParameters['uid'],fixtureUid);
        return jsonResponse(page());
      }));
      final data=AppData(api);addTearDown(data.dispose);
      await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:Scaffold(body:ProfilesPage(uri:Uri.parse('/profiles?uid=$fixtureUid&build=$fixtureId'))))));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('build-details-$fixtureId')),findsOneWidget);
      expect(find.text('Ages Of Harvest'),findsOneWidget);
      expect(find.text('Test Sonata ×5'),findsOneWidget);
      expect(find.text('Benchmark score: 1000.00'),findsOneWidget);
      for(var i=1;i<=5;i++)expect(find.byKey(ValueKey('echo-slot-$i')),findsOneWidget);
      expect(find.text('#2 → #1'),findsOneWidget);
      expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('mismatched UID and build link fails closed',(tester)async{
    final data=AppData(ApiClient(origin:Uri.parse('http://127.0.0.1:3210'),clientFactory:()=>MockClient((_)async=>jsonResponse(page()))));
    addTearDown(data.dispose);
    await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:Scaffold(body:ProfilesPage(uri:Uri.parse('/profiles?uid=999999999&build=$fixtureId'))))));
    await tester.pumpAndSettle();
    expect(find.text('Could not load profile'),findsOneWidget);
    expect(find.byKey(const ValueKey('build-details-$fixtureId')),findsNothing);
    expect(tester.takeException(),isNull);
  });
}
