import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:tacet_discords_dev/core/data/api_client.dart';
import 'package:tacet_discords_dev/core/data/repositories.dart';
import 'package:tacet_discords_dev/core/data/staff_session.dart';

void main() {
  final endpoint=Platform.environment['TACET_LIVE_TEST_ORIGIN'];
  final credential=Platform.environment['TACET_LIVE_TEST_TOKEN'];
  final fixtureId=Platform.environment['TACET_LIVE_TEST_BUILD'];
  test('real isolated API contracts through Dart data layer',() async {
    final rankedId=Platform.environment['TACET_LIVE_RANKED_BUILD'];
    final api=ApiClient(origin:Uri.parse(endpoint!));
    addTearDown(api.close);
    final repo=PublicRepository(api);
    expect((await repo.health()).ready,isTrue);
    final home=await repo.home();
    expect(home.featured,isNotEmpty);
    expect(home.boards.map((b)=>b.character),home.featured.map((r)=>r.name));
    expect(home.featured.map((r)=>r.name),['Hiyuki','Aemeath','Chisa']);
    expect(home.boards.first.players.map((p)=>p.rank),[1,2,3,4,5]);
    expect(home.topPlayers.map((p)=>p.points),[3,2,1]);
    final players=await repo.players(search:'Test Rover');
    expect(players.players.any((p)=>p.uid=='812345678'),isTrue);
    if(rankedId!=null){
      final ranked=await repo.profile('887766550');
      final build=ranked.builds.single;
      expect(build.id,rankedId);
      expect(build.score,1000);
      expect(build.details.stats['totalAtk'],2200);
      expect(build.details.identities.length,5);
      expect(ranked.medals?.gold,1);
      expect((await repo.profile('887766550',patch:'1')).builds,isEmpty);
      expect((await api.approvedImage('$rankedId-1-portrait')).take(8),[137,80,78,71,13,10,26,10]);
    }
    final profile=await repo.profile('812345678');
    expect(profile.page,1);
    expect(profile.builds.any((b)=>b.id==fixtureId),isTrue);
    final build=profile.builds.firstWhere((b)=>b.id==fixtureId);
    expect(build.slots.length,5);
    expect(build.slots.first.substats.length,5);
    expect(build.score,isNull);
    final filtered=await repo.builds(id:fixtureId!);
    expect(filtered.builds.single.id,fixtureId);
    final next=await repo.builds(id:fixtureId,page:2);
    expect(next.page,2);
    expect(next.builds,isEmpty);
    final leaderboard=await repo.leaderboard(character:'Jinhsi');
    expect(leaderboard.page,1);
    expect(leaderboard.scoring.enabled,isTrue);
    await repo.catalog();
    final submission=await repo.status(fixtureId);
    expect(submission.status,'approved');
    expect(submission.rankReady,isFalse);
    final staff=StaffSession(api);
    addTearDown(staff.dispose);
    await expectLater(staff.signIn('invalid-staging-token'),
      throwsA(isA<ApiException>().having((e)=>e.kind,'kind',ApiFailure.unauthorized)));
    expect(staff.signedIn,isFalse);
    expect((await staff.signIn(credential!)).approved,greaterThanOrEqualTo(1));
    expect(staff.signedIn,isTrue);
    await staff.summary();
    staff.logout();
    expect(staff.signedIn,isFalse);
  },skip:endpoint==null||credential==null||fixtureId==null? 'Requires isolated staging runner':false);
}
