
import 'api_client.dart';
import 'models.dart';

T? nullable<T>(Json j,String key,T Function(Json) parse)=>j[key]==null?null:parse(jsonObject(j[key]));
List<T> optionalRows<T>(Json j,String key,T Function(Json) parse)=>j[key]==null?const []:rows(j,key,parse);
String optionalText(Json j,String key)=>optionalString(j,key)??'';
class HofPlayer {
  const HofPlayer(this.id,this.name,this.icon);
  factory HofPlayer.fromJson(Json j)=>HofPlayer(str(j,'id'),str(j,'name'),optionalText(j,'resonatorIcon'));
  final String id,name,icon;
}
class HofMedal {
  const HofMedal(this.kind,this.player);
  factory HofMedal.fromJson(Json j)=>HofMedal(str(j,'medal'),HofPlayer(str(j,'participantId'),str(j,'name'),str(j,'resonatorIcon')));
  final String kind;
  final HofPlayer player;
}
class HofHistory {
  const HofHistory(this.slug,this.title,this.boss,this.date,this.medal);
  factory HofHistory.fromJson(Json j)=>HofHistory(str(j,'slug'),str(j,'title'),str(j,'boss'),optionalString(j,'date'),optionalString(j,'medal'));
  final String slug,title,boss;
  final String? date,medal;
}
class HofParticipant {
  const HofParticipant(this.player,this.gold,this.silver,this.bronze,this.contests,this.history);
  factory HofParticipant.fromJson(Json j)=>HofParticipant(HofPlayer.fromJson(j),integer(j,'gold'),integer(j,'silver'),integer(j,'bronze'),integer(j,'contestsJoined'),optionalRows(j,'history',HofHistory.fromJson));
  final HofPlayer player;
  final int gold,silver,bronze,contests;
  final List<HofHistory> history;
}
class HofProgress {
  const HofProgress(this.total,this.completed,this.nextRound);
  factory HofProgress.fromJson(Json j)=>HofProgress(integer(j,'total'),integer(j,'completed'),optionalInt(j,'nextRound'));
  final int total,completed;
  final int? nextRound;
}
class HofDraft {
  const HofDraft(this.step,this.slot,this.action,this.resonator);
  factory HofDraft.fromJson(Json j)=>HofDraft(integer(j,'stepNumber'),str(j,'actorSlot'),str(j,'action'),str(j,'resonator'));
  factory HofDraft.overlay(Json j)=>HofDraft(integer(j,'step'),str(j,'slot'),str(j,'action'),str(j,'resonator'));
  final int step;
  final String slot,action,resonator;
}
class HofDependency {
  const HofDependency(this.source,this.type,this.slot);
  factory HofDependency.fromJson(Json j)=>HofDependency(str(j,'dependsOnMatchId'),str(j,'dependencyType'),str(j,'targetSlot'));
  factory HofDependency.overlay(Json j)=>HofDependency(str(j,'source'),str(j,'type'),str(j,'slot'));
  final String source,type,slot;
}
class HofMatch {
  const HofMatch({required this.id,required this.round,required this.label,required this.order,required this.side,required this.state,required this.phase,required this.a,required this.b,required this.winnerId,required this.outcome,required this.boss,required this.draft,required this.dependencies,this.scheduled,this.clearTime,this.holdNote='',this.bossMethod='',this.bossIcon=''});
  factory HofMatch.fromJson(Json j)=>HofMatch(id:str(j,'id'),round:integer(j,'round'),label:str(j,'roundLabel'),order:integer(j,'order'),side:str(j,'side'),state:str(j,'state'),phase:str(j,'phaseState'),a:nullable(j,'participantA',HofPlayer.fromJson),b:nullable(j,'participantB',HofPlayer.fromJson),winnerId:nullable(j,'winner',HofPlayer.fromJson)?.id,outcome:str(j,'outcome'),boss:str(j,'boss'),scheduled:optionalString(j,'scheduledAt'),clearTime:optionalInt(j,'clearTimeSeconds'),holdNote:optionalText(j,'holdNote'),bossMethod:optionalText(j,'bossMethod'),bossIcon:optionalText(j,'bossIcon'),draft:rows(j,'draftSteps',HofDraft.fromJson),dependencies:rows(j,'dependencies',HofDependency.fromJson));
  factory HofMatch.overlay(Json j)=>HofMatch(id:str(j,'id'),round:integer(j,'round'),label:str(j,'roundLabel'),order:integer(j,'order'),side:str(j,'side'),state:str(j,'state'),phase:str(j,'phase'),a:nullable(j,'a',HofPlayer.fromJson),b:nullable(j,'b',HofPlayer.fromJson),winnerId:optionalString(j,'winnerId'),outcome:'',boss:str(j,'boss'),bossIcon:optionalText(j,'bossIcon'),draft:const [],dependencies:rows(j,'dependencies',HofDependency.overlay));
  final String id,label,side,state,phase,outcome,boss,holdNote,bossMethod,bossIcon;
  final int round,order;
  final HofPlayer? a,b;
  final String? winnerId,scheduled;
  final int? clearTime;
  final List<HofDraft> draft;
  final List<HofDependency> dependencies;
}
class HofAnnouncement {
  const HofAnnouncement(this.title,this.body,this.category,this.date);
  factory HofAnnouncement.fromJson(Json j)=>HofAnnouncement(str(j,'title'),str(j,'body'),str(j,'category'),optionalString(j,'publishedAt'));
  final String title,body,category;
  final String? date;
}
class HofEvent {
  const HofEvent({required this.slug,required this.title,required this.boss,required this.format,required this.status,required this.medals,required this.bracketPublished,required this.rosterPublished,required this.medalsPublished,required this.matchView,required this.roster,required this.matches,required this.announcements,this.date,this.progress,this.rules='',this.notice='',this.timezone='',this.deadline,this.capacityMin,this.capacityMax,this.headlineBoss=''});
  factory HofEvent.fromJson(Json j)=>HofEvent(slug:str(j,'slug'),title:str(j,'title'),boss:str(j,'boss'),format:str(j,'format'),status:str(j,'status'),date:optionalString(j,'eventDate'),progress:nullable(j,'matchProgress',HofProgress.fromJson),medals:optionalRows(j,'medals',HofMedal.fromJson),bracketPublished:j['bracketPublished']==null?false:boolean(j,'bracketPublished'),rosterPublished:j['rosterPublished']==null?false:boolean(j,'rosterPublished'),medalsPublished:j['medalsPublished']==null?false:boolean(j,'medalsPublished'),matchView:j['publicMatchViewEnabled']==null?false:boolean(j,'publicMatchViewEnabled'),roster:optionalRows(j,'roster',HofPlayer.fromJson),matches:optionalRows(j,'matches',HofMatch.fromJson),announcements:optionalRows(j,'announcements',HofAnnouncement.fromJson),rules:optionalText(j,'rules'),notice:optionalText(j,'publicNotice'),timezone:optionalText(j,'timezone'),deadline:optionalString(j,'registrationDeadline'),capacityMin:optionalInt(j,'capacityMin'),capacityMax:optionalInt(j,'capacityMax'),headlineBoss:optionalText(j,'headlineBoss'));
  final String slug,title,boss,format,status,rules,notice,timezone,headlineBoss;
  final String? date,deadline;
  final int? capacityMin,capacityMax;
  final bool bracketPublished,rosterPublished,medalsPublished,matchView;
  final HofProgress? progress;
  final List<HofMedal> medals;
  final List<HofPlayer> roster;
  final List<HofMatch> matches;
  final List<HofAnnouncement> announcements;
}
class HofPage<T> {
  const HofPage(this.items,this.total,this.page,this.hasMore,this.years,this.bosses);
  factory HofPage.fromJson(Json j,T Function(Json) decode)=>HofPage(rows(j,'items',decode),integer(j,'total'),integer(j,'page'),boolean(j,'hasMore'),j['years']==null?const []:strings(j,'years'),j['bosses']==null?const []:strings(j,'bosses'));
  final List<T> items;
  final int total,page;
  final bool hasMore;
  final List<String> years,bosses;
}
class HofOverview {
  const HofOverview(this.current,this.medalists,this.participants,this.invite,this.hasResults);
  factory HofOverview.fromJson(Json j)=>HofOverview(nullable(j,'current',HofEvent.fromJson),rows(j,'medalists',HofEvent.fromJson),nullable(j,'participants',(v)=>HofPage<HofParticipant>.fromJson(v,HofParticipant.fromJson)),optionalText(j,'joinContestUrl'),j['hasResults']==null?false:boolean(j,'hasResults'));
  final HofEvent? current;
  final List<HofEvent> medalists;
  final HofPage<HofParticipant>? participants;
  final String invite;
  final bool hasResults;
}
class HofOverlay {
  const HofOverlay(this.title,this.slug,this.scene,this.activeId,this.matches,this.draft,this.enabled);
  factory HofOverlay.fromJson(Json j)=>HofOverlay(str(j,'title'),str(j,'slug'),str(j,'scene'),optionalString(j,'activeMatchId'),rows(j,'matches',HofMatch.overlay),rows(j,'draft',HofDraft.overlay),boolean(j,'matchViewEnabled'));
  final String title,slug,scene;
  final String? activeId;
  final List<HofMatch> matches;
  final List<HofDraft> draft;
  final bool enabled;
}
