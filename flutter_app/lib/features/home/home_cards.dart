import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/models.dart';
import '../../design/components.dart';
import '../../design/tacet_theme.dart';
import 'portrait.dart';

String homeRoute(String path, Map<String,String> query) =>
  Uri(path:path,queryParameters:query).toString();

String damageLabel(double value) {
  final raw=value.round().toString();
  return raw.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>',');
}

String rotationLabel(DateTime? deadline,DateTime now) {
  if (deadline==null) return 'Rotation schedule unavailable';
  final left=deadline.difference(now);
  if (left.inSeconds<=0) return 'Awaiting server rotation';
  return '${left.inDays}d ${left.inHours.remainder(24)}h ${left.inMinutes.remainder(60)}m ${left.inSeconds.remainder(60)}s';
}

Color _tone(String tone)=>switch(tone) {
  'spectro'=>const Color(0xffc7aa54),
  'havoc'=>const Color(0xffa35eaa),
  'glacio'=>const Color(0xff4c9ac2),
  'aero'=>const Color(0xff4dba9b),
  _=>TacetTokens.accentMuted,
};

class HomeRank extends StatelessWidget {
  const HomeRank(this.rank,{super.key});
  final int rank;
  @override
  Widget build(BuildContext context) {
    final color=switch(rank) {1=>TacetTokens.gold,2=>TacetTokens.silver,3=>TacetTokens.bronze,_=>TacetTokens.muted};
    return TacetTag('#$rank',color:color);
  }
}

class HomeSpotlight extends StatelessWidget {
  const HomeSpotlight({super.key,required this.data,required this.index,required this.onSelect});
  final HomeData? data;
  final int index;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) {
    final value=data;
    final featured=value?.featured ?? const <FeaturedResonator>[];
    final item=featured.isEmpty?null:featured[index%featured.length];
    RankedPlayer? leader;
    if(item!=null&&value!=null) {
      for(final board in value.boards) {
        if(board.character==item.name&&board.players.isNotEmpty) {leader=board.players.first;break;}
      }
    }
    return TacetPanel(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      TacetEyebrow(item==null?'Community rankings':'In the spotlight'),
      const SizedBox(height:8),
      if(item==null) ...[
        const Text('Builds, ranked fairly.',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
        const SizedBox(height:8),
        const Text('Verified player builds. One best build per player. Standardized damage, not DPS.'),
      ] else ...[
        Row(children:[
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(item.displayName??item.name,style:Theme.of(context).textTheme.titleLarge),
            const SizedBox(height:8),
            if(leader!=null) ...[
              HomeRank(leader.rank), const SizedBox(height:4),
              Text(leader.ign,maxLines:2,overflow:TextOverflow.ellipsis),
              const Text('Top player',style:TextStyle(color:TacetTokens.muted,fontSize:12)),
            ] else const Text('No verified scores yet',style:TextStyle(color:TacetTokens.muted)),
          ])),
          HomePortrait(name:item.name,monogram:item.monogram,size:90),
        ]),
      ],
      TextButton(onPressed:()=>context.go(item==null?'/leaderboards':homeRoute('/leaderboards',{'character':item.name})),
        child:Text(item==null?'Explore leaderboards →':'View leaderboard →')),
      if(featured.length>1) Wrap(spacing:4,children:[
        for(var i=0;i<featured.length;i++) Semantics(selected:i==index%featured.length,child:IconButton(
          tooltip:'Show ${featured[i].displayName??featured[i].name} in spotlight',
          onPressed:()=>onSelect(i),icon:Icon(i==index%featured.length?Icons.circle:Icons.circle_outlined,size:12,color:TacetTokens.accent),
        )),
      ]),
    ]));
  }
}

class HomeBoardCard extends StatelessWidget {
  const HomeBoardCard({super.key,required this.character,required this.board});
  final FeaturedResonator character;
  final HomeBoard? board;
  @override
  Widget build(BuildContext context) {
    final players=board?.players.take(5).toList()??const <RankedPlayer>[];
    return TacetPanel(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('${character.element} · Solo',style:TextStyle(color:_tone(character.tone),fontSize:13)),
          Text(character.displayName??character.name,style:Theme.of(context).textTheme.titleLarge),
          const SizedBox(height:8),const TacetEyebrow('Top 5 players'),
        ])),
        HomePortrait(name:character.name,monogram:character.monogram,size:82),
      ]),
      const Divider(),
      const Row(children:[Expanded(child:Text('Rank / Player',style:TextStyle(fontSize:11,color:TacetTokens.muted))),Text('Benchmark damage',style:TextStyle(fontSize:11,color:TacetTokens.muted))]),
      if(board==null) const Padding(padding:EdgeInsets.symmetric(vertical:16),child:Text('Leaderboard data unavailable.'))
      else ...[
        if(players.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('No verified scores yet.')),
        for(final player in players) InkWell(
          key:ValueKey('home-rank-${player.id}'),
          onTap:()=>context.go(homeRoute('/profiles',{'uid':player.uid,'build':player.id})),
          child:Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Row(children:[
            HomeRank(player.rank),const SizedBox(width:8),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(player.ign,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),
              Text(player.uid,style:const TextStyle(color:TacetTokens.muted,fontSize:11)),
            ])),
            const SizedBox(width:6),
            Flexible(child:Text(damageLabel(player.score),textAlign:TextAlign.end,maxLines:2,style:const TextStyle(fontWeight:FontWeight.w700))),
          ])),
        ),
        for(var rank=players.length+1;rank<=5;rank++) InkWell(onTap:()=>context.go('/import'),child:Padding(
          padding:const EdgeInsets.symmetric(vertical:11),child:Row(children:[
            HomeRank(rank),const SizedBox(width:8),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('Open slot'),Text('Import a build to claim rank $rank',style:const TextStyle(color:TacetTokens.muted,fontSize:11)),
            ])),const Icon(Icons.add,size:16,color:TacetTokens.muted),
          ]),
        )),
      ],
      const Divider(),
      TextButton(onPressed:()=>context.go(homeRoute('/leaderboards',{'character':character.name})),child:const Text('View full leaderboard →')),
    ]));
  }
}

class HomeMedalCard extends StatelessWidget {
  const HomeMedalCard(this.player,{super.key});
  final MedalStanding player;
  @override
  Widget build(BuildContext context)=>TacetPanel(padding:const EdgeInsets.all(14),child:InkWell(
    key:ValueKey('home-medal-${player.uid}'),
    onTap:()=>context.go(homeRoute('/profiles',{'uid':player.uid})),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Wrap(spacing:8,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
        HomeRank(player.rank),
        Text('${player.points.toStringAsFixed(0)} PTS',style:const TextStyle(color:TacetTokens.accent,fontWeight:FontWeight.w800)),
        if(player.rank==1&&player.rankDays!=null) Text('Top 1 for ${player.rankDays}d'),
        if(player.rankMovement!=null&&player.rankMovement!=0) Text('${player.rankMovement!>0?'↑':'↓'} ${player.rankMovement!.abs()}'),
      ]),
      const SizedBox(height:12),
      Row(children:[
        HomePortrait(name:player.avatarCharacter??player.character??'Carlotta',size:54),
        const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(player.ign,style:Theme.of(context).textTheme.titleMedium,maxLines:2,overflow:TextOverflow.ellipsis),
          Text('UID ${player.uid}',style:const TextStyle(color:TacetTokens.muted,fontSize:12)),
        ])),
      ]),
      const SizedBox(height:10),
      Wrap(spacing:10,runSpacing:8,children:[
        Text('${player.gold} Gold',style:const TextStyle(color:TacetTokens.gold)),
        Text('${player.silver} Silver',style:const TextStyle(color:TacetTokens.silver)),
        Text('${player.bronze} Bronze',style:const TextStyle(color:TacetTokens.bronze)),
      ]),
    ]),
  ));
}

/// Width-constrained cards with natural height (no fixed aspect ratio).
class HomeCardGrid extends StatelessWidget {
  const HomeCardGrid({super.key,required this.cards});
  final List<Widget> cards;
  @override
  Widget build(BuildContext context)=>LayoutBuilder(builder:(context,constraints){
    final columns=constraints.maxWidth>=980?3:constraints.maxWidth>=640?2:1;
    final width=(constraints.maxWidth-(columns-1)*16)/columns;
    return Wrap(spacing:16,runSpacing:16,children:[
      for(final card in cards) SizedBox(width:width,child:card),
    ]);
  });
}
