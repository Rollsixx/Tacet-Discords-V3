import 'api_client.dart';

Never _bad() => throw const ApiException(ApiFailure.invalidResponse);
String str(Json j, String key) => j[key] is String ? j[key]! as String : _bad();
String? optionalString(Json j, String key) => j[key] == null ? null : str(j,key);
int integer(Json j, String key) {
  final v = j[key];
  if (v is num && v.isFinite && v == v.roundToDouble()) return v.toInt();
  return _bad();
}
int? optionalInt(Json j, String key) => j[key] == null ? null : integer(j,key);
double number(Json j, String key) {
  final v = j[key];
  return v is num && v.isFinite ? v.toDouble() : _bad();
}
bool boolean(Json j, String key) => j[key] is bool ? j[key]! as bool : _bad();
List<T> rows<T>(Json j, String key, T Function(Json) decode) {
  final value = j[key];
  if (value is! List<Object?>) return _bad();
  return List.unmodifiable(value.map((v) => decode(jsonObject(v))));
}
List<String> strings(Json j, String key) {
  final value = j[key];
  if (value is! List<Object?> || value.any((v) => v is! String)) return _bad();
  return List.unmodifiable(value.cast<String>());
}

class Health {
  const Health(this.ok, this.database);
  factory Health.fromJson(Json j) => Health(boolean(j,'ok'),str(j,'database'));
  final bool ok;
  final String database;
  bool get ready => ok && database == 'ready';
}

class RankedPlayer {
  const RankedPlayer(this.id,this.uid,this.ign,this.rank,this.score);
  factory RankedPlayer.fromJson(Json j) => RankedPlayer(str(j,'id'),str(j,'uid'),str(j,'ign'),integer(j,'rank'),number(j,'score'));
  final String id,uid,ign;
  final int rank;
  final double score;
}

class FeaturedResonator {
  const FeaturedResonator(this.name,this.displayName,this.element,this.weapon,this.patchVersion,this.tone,this.monogram);
  factory FeaturedResonator.fromJson(Json j) => FeaturedResonator(str(j,'name'),optionalString(j,'displayName'),str(j,'element'),str(j,'weapon'),str(j,'patchVersion'),str(j,'tone'),str(j,'monogram'));
  final String name,element,weapon,patchVersion,tone,monogram;
  final String? displayName;
}

class HomeBoard {
  const HomeBoard(this.character,this.players);
  factory HomeBoard.fromJson(Json j) => HomeBoard(str(j,'character'),rows(j,'players',RankedPlayer.fromJson));
  final String character;
  final List<RankedPlayer> players;
}

class MedalStanding {
  const MedalStanding(this.uid,this.ign,this.rank,this.gold,this.silver,this.bronze,this.total,this.points,{this.avatarCharacter,this.character,this.rankDays,this.rankMovement,this.bestRank,this.bestTop1Days});
  factory MedalStanding.fromJson(Json j) => MedalStanding(str(j,'uid'),str(j,'ign'),integer(j,'rank'),integer(j,'gold'),integer(j,'silver'),integer(j,'bronze'),integer(j,'total'),number(j,'points'),avatarCharacter:optionalString(j,'avatarCharacter'),character:optionalString(j,'character'),rankDays:optionalInt(j,'rankDays'),rankMovement:optionalInt(j,'rankMovement'),bestRank:optionalInt(j,'bestRank'),bestTop1Days:optionalInt(j,'bestTop1Days'));
  final String uid,ign;
  final int rank,gold,silver,bronze,total;
  final double points;
  final String? avatarCharacter,character;
  final int? rankDays,rankMovement,bestRank,bestTop1Days;
}

class HomeData {
  const HomeData(this.boards,this.featured,this.topPlayers,this.topPlayersUpdatedAt,this.nextShuffleAt,this.rotationCycle,this.featuredThisCycle,this.rotationPoolSize);
  factory HomeData.fromJson(Json j) => HomeData(rows(j,'boards',HomeBoard.fromJson),rows(j,'featured',FeaturedResonator.fromJson),rows(j,'topPlayers',MedalStanding.fromJson),str(j,'topPlayersUpdatedAt'),optionalString(j,'nextShuffleAt'),integer(j,'rotationCycle'),integer(j,'featuredThisCycle'),integer(j,'rotationPoolSize'));
  final List<HomeBoard> boards;
  final List<FeaturedResonator> featured;
  final List<MedalStanding> topPlayers;
  final String topPlayersUpdatedAt;
  final String? nextShuffleAt;
  final int rotationCycle,featuredThisCycle,rotationPoolSize;
}

class PlayerSummary {
  const PlayerSummary(this.uid,this.ign,this.character,this.avatarCharacter,this.builds,this.characters,this.updatedAt);
  factory PlayerSummary.fromJson(Json j) => PlayerSummary(str(j,'uid'),str(j,'ign'),optionalString(j,'character'),optionalString(j,'avatarCharacter'),integer(j,'builds'),integer(j,'characters'),str(j,'updatedAt'));
  final String uid,ign,updatedAt;
  final String? character,avatarCharacter;
  final int builds,characters;
}

class PlayerSearch {
  const PlayerSearch(this.players,this.hasMore,this.topPlayers,{this.updatedAt});
  factory PlayerSearch.fromJson(Json j) => PlayerSearch(rows(j,'players',PlayerSummary.fromJson),boolean(j,'hasMore'),j['topPlayers']==null?const []:rows(j,'topPlayers',MedalStanding.fromJson),updatedAt:optionalString(j,'topPlayersUpdatedAt'));
  final String? updatedAt;
  final List<PlayerSummary> players;
  // Server search is capped, not paginated. Do not invent next pages.
  final bool hasMore;
  final List<MedalStanding> topPlayers;
}

class ScanField {
  const ScanField(this.raw,this.value);
  factory ScanField.fromJson(Json j) => ScanField(str(j,'raw'),str(j,'value'));
  final String raw,value;
}
class EchoSlot {
  const EchoSlot(this.slot,this.cost,this.mainStat,this.substats);
  factory EchoSlot.fromJson(Json j) => EchoSlot(integer(j,'slot'),ScanField.fromJson(jsonObject(j['cost'])),ScanField.fromJson(jsonObject(j['mainStat'])),rows(j,'substats',ScanField.fromJson));
  final int slot;
  final ScanField cost,mainStat;
  final List<ScanField> substats;
}

class BuildSummary {
  const BuildSummary(this.id,this.uid,this.ign,this.character,this.status,this.createdAt,this.identityVerified,this.score,this.rank,this.slots,this.avatarCharacter,this.rankMovement,{this.details=const BuildDetails(),this.rankDays,this.bestRank,this.bestTop1Days,this.rankSince,this.rankTrackingSince,this.rankMovementSince,this.rankNewSince,this.rankHasHistory});
  factory BuildSummary.fromJson(Json j) => BuildSummary(str(j,'id'),str(j,'uid'),str(j,'ign'),str(j,'character'),str(j,'status'),str(j,'createdAt'),boolean(j,'identityVerified'),j['score']==null?null:number(j,'score'),optionalInt(j,'rank'),rows(jsonObject(j['data']),'slots',EchoSlot.fromJson),optionalString(j,'avatarCharacter'),optionalInt(j,'rankMovement'),details:BuildDetails.fromJson(jsonObject(j['data'])),rankDays:optionalInt(j,'rankDays'),bestRank:optionalInt(j,'bestRank'),bestTop1Days:optionalInt(j,'bestTop1Days'),rankSince:optionalString(j,'rankSince'),rankTrackingSince:optionalString(j,'rankTrackingSince'),rankMovementSince:optionalString(j,'rankMovementSince'),rankNewSince:optionalString(j,'rankNewSince'),rankHasHistory:j['rankHasHistory']==null?null:boolean(j,'rankHasHistory'));
  final BuildDetails details;
  final int? rankDays,bestRank,bestTop1Days;
  final String? rankSince,rankTrackingSince,rankMovementSince,rankNewSince;
  final bool? rankHasHistory;
  final String id,uid,ign,character,status,createdAt;
  final bool identityVerified;
  final double? score;
  final int? rank,rankMovement;
  final String? avatarCharacter;
  final List<EchoSlot> slots;
}

class ScoringInfo {
  const ScoringInfo(this.enabled,this.reason,this.engineVersion,this.dataVersion,this.policyId,this.metric,this.supportedCharacters);
  factory ScoringInfo.fromJson(Json j) => ScoringInfo(boolean(j,'enabled'),str(j,'reason'),str(j,'engineVersion'),str(j,'dataVersion'),str(j,'policyId'),str(j,'metric'),strings(j,'supportedCharacters'));
  final bool enabled;
  final String reason,engineVersion,dataVersion,policyId,metric;
  final List<String> supportedCharacters;
}

class BuildPage {
  const BuildPage(this.builds,this.page,this.hasMore,this.totalBuilds,this.scoring,this.rotationReady,this.medalEligibility,{this.medals,this.medalStanding,this.rankHistory=const []});
  factory BuildPage.fromJson(Json j) => BuildPage(rows(j,'builds',BuildSummary.fromJson),integer(j,'page'),boolean(j,'hasMore'),optionalInt(j,'totalBuilds'),ScoringInfo.fromJson(jsonObject(j['scoring'])),j['rotationReady']==null?null:boolean(j,'rotationReady'),j['medalEligibility']==null?const []:strings(j,'medalEligibility'),medals:j['medals']==null?null:ProfileMedals.fromJson(jsonObject(j['medals'])),medalStanding:j['medalStanding']==null?null:MedalStanding.fromJson(jsonObject(j['medalStanding'])),rankHistory:j['rankHistory']==null?const []:rows(j,'rankHistory',RankEvent.fromJson));
  final ProfileMedals? medals;
  final MedalStanding? medalStanding;
  final List<RankEvent> rankHistory;
  final List<BuildSummary> builds;
  final int page;
  final bool hasMore;
  final int? totalBuilds;
  final ScoringInfo scoring;
  final bool? rotationReady;
  final List<String> medalEligibility;
}

class CatalogItem {
  const CatalogItem(this.kind,this.key,this.name,this.image,this.importedAt,this.rankingReady);
  factory CatalogItem.fromJson(Json j) => CatalogItem(str(j,'kind'),str(j,'key'),str(j,'name'),optionalString(j,'image'),optionalString(j,'importedAt'),boolean(j,'rankingReady'));
  final String kind,key,name;
  final String? image,importedAt;
  final bool rankingReady;
}

class SubmissionStatus {
  const SubmissionStatus(this.status,this.rankReady,this.reason);
  factory SubmissionStatus.fromJson(Json j) => SubmissionStatus(str(j,'status'),j['rankReady']==null?null:boolean(j,'rankReady'),optionalString(j,'reason'));
  final String status;
  final bool? rankReady;
  final String? reason;
}

class StaffOverview {
  const StaffOverview(this.pending,this.approved,this.unverified,this.players,this.oldestPendingAgeHours);
  factory StaffOverview.fromJson(Json j) => StaffOverview(integer(j,'pending'),integer(j,'approved'),integer(j,'unverified'),integer(j,'players'),optionalInt(j,'oldestPendingAgeHours'));
  final int pending,approved,unverified,players;
  final int? oldestPendingAgeHours;
}

Json _optionalObject(Object? value) => value==null ? const <String,Object?>{} : jsonObject(value);

class EchoIdentity {
  const EchoIdentity(this.echo,this.set);
  factory EchoIdentity.fromJson(Json j)=>EchoIdentity(str(j,'echo'),str(j,'set'));
  final String echo,set;
}

class BuildDetails {
  const BuildDetails({this.weapon,this.weaponKey,this.weaponType,this.benchmarkWeapon,this.reason,this.chain,this.talents=const [],this.stats=const {},this.identities=const [],this.awaitingRotation=false});
  factory BuildDetails.fromJson(Json data) {
    final assessment=_optionalObject(data['assessment']);
    final calculation=_optionalObject(assessment['calculation']);
    final actual={..._optionalObject(assessment['profileDetails']),..._optionalObject(data['manualProfileDetails'])};
    final stats=_optionalObject(calculation['displayStats']??calculation['finalStats']);
    final talents=actual['talents'];
    if(talents!=null&&talents is! List<Object?>) return _bad();
    return BuildDetails(
      weapon:optionalString(actual,'weapon'),weaponKey:optionalString(actual,'weaponKey'),
      weaponType:optionalString(actual,'weaponType'),benchmarkWeapon:optionalString(calculation,'weapon'),
      reason:optionalString(assessment,'reason'),chain:optionalInt(actual,'resonanceChain'),
      talents:talents is List<Object?>?List<int?>.unmodifiable(talents.map((v)=>v==null?null:integer({'v':v},'v'))):const [],
      stats:Map<String,double>.unmodifiable({for(final k in stats.keys) k:number(stats,k)}),
      identities:calculation['identities']==null?const []:rows(calculation,'identities',EchoIdentity.fromJson),
      awaitingRotation:assessment['awaitingRotation']==null?false:boolean(assessment,'awaitingRotation'),
    );
  }
  final String? weapon,weaponKey,weaponType,benchmarkWeapon,reason;
  final int? chain;
  final List<int?> talents;
  final Map<String,double> stats;
  final List<EchoIdentity> identities;
  final bool awaitingRotation;
}

class ProfileMedals {
  const ProfileMedals(this.gold,this.silver,this.bronze,this.total);
  factory ProfileMedals.fromJson(Json j)=>ProfileMedals(integer(j,'top1'),integer(j,'top2'),integer(j,'top3'),integer(j,'total'));
  final int gold,silver,bronze,total;
}

class RankEvent {
  const RankEvent(this.id,this.character,this.type,this.oldRank,this.newRank,this.oldScore,this.newScore,this.buildId,this.changedAt);
  factory RankEvent.fromJson(Json j)=>RankEvent(integer(j,'id'),str(j,'character'),str(j,'type'),optionalInt(j,'oldRank'),optionalInt(j,'newRank'),j['oldScore']==null?null:number(j,'oldScore'),j['newScore']==null?null:number(j,'newScore'),str(j,'buildId'),str(j,'changedAt'));
  final int id;
  final String character,type,buildId,changedAt;
  final int? oldRank,newRank;
  final double? oldScore,newScore;
}
