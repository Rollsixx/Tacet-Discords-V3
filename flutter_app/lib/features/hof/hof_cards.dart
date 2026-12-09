
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/api_client.dart';
import '../../core/data/app_data.dart';
import '../../core/data/hof_models.dart';
import '../../design/components.dart';
import '../../design/tacet_theme.dart';
import '../home/portrait.dart';

String hofLink(Map<String,String> q)=>Uri(path:'/hall-of-fame',queryParameters:q.isEmpty?null:q).toString();
String eventLink(String slug)=>hofLink({'tab':'hologram','view':'event','slug':slug});
String participantLink(String id)=>hofLink({'tab':'hologram','view':'participant','id':id});
String words(String value)=>value.replaceAll('_',' ');
String medalTitle(String kind)=>switch(kind){'gold'=>'Champion','silver'=>'Runner-up','bronze'=>'Third place',_=>kind};
Color medalColor(String kind)=>switch(kind){'gold'=>TacetTokens.gold,'silver'=>TacetTokens.silver,'bronze'=>TacetTokens.bronze,_=>TacetTokens.muted};

class HofArtwork extends StatefulWidget {
  const HofArtwork({super.key,this.slug,this.height=160});
  final String? slug;
  final double height;
  @override
  State<HofArtwork> createState()=>_HofArtworkState();
}
class _HofArtworkState extends State<HofArtwork>{
  AppData? _data;
  CancelToken? _cancel;
  Future<Uint8List>? _future;
  @override
  void didChangeDependencies(){super.didChangeDependencies();final data=AppDataScope.of(context);if(!identical(data,_data)){_data=data;_load();}}
  @override
  void didUpdateWidget(HofArtwork oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.slug!=widget.slug)_load();}
  void _load(){_cancel?.cancel();final token=CancelToken();_cancel=token;_future=_data?.public.api.tournamentArtwork(slug:widget.slug,cancel:token);}
  @override
  void dispose(){_cancel?.cancel();super.dispose();}
  @override
  Widget build(BuildContext context)=>SizedBox(height:widget.height,width:double.infinity,child:FutureBuilder<Uint8List>(future:_future,builder:(context,snapshot){
    final fallback=const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[Color(0xff101923),Color(0xff18373a)])),child:Center(child:Icon(Icons.emoji_events_outlined,size:48,color:TacetTokens.accentMuted)));
    final bytes=snapshot.data;
    return bytes==null?fallback:Image.memory(bytes,fit:BoxFit.cover,errorBuilder:(context,error,stack)=>fallback,semanticLabel:'Tournament artwork');
  }));
}
class HofMedals extends StatelessWidget {
  const HofMedals({super.key,required this.medals});
  final List<HofMedal> medals;
  @override
  Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(medals.isEmpty) const Text('Official medalists have not been published.'),
    for(final m in medals) ListTile(contentPadding:EdgeInsets.zero,
      leading:HomePortrait(name:m.player.icon,size:42),
      title:Text(m.player.name),subtitle:Text(medalTitle(m.kind),style:TextStyle(color:medalColor(m.kind))),
      trailing:Icon(Icons.emoji_events,color:medalColor(m.kind)),onTap:()=>context.go(participantLink(m.player.id))),
  ]);
}
class HofEventCard extends StatelessWidget {
  const HofEventCard(this.event,{super.key,this.showMedals=false});
  final HofEvent event;
  final bool showMedals;
  @override
  Widget build(BuildContext context)=>TacetPanel(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    ClipRRect(borderRadius:BorderRadius.circular(10),child:HofArtwork(slug:event.slug)),
    const SizedBox(height:8),
    TacetEyebrow(words(event.status)),
    Text(event.title,style:Theme.of(context).textTheme.titleLarge),
    Text(event.boss),
    Wrap(spacing:8,runSpacing:6,children:[TacetTag(words(event.format)),if(event.date!=null)TacetTag(event.date!),if(event.progress!=null)TacetTag('${event.progress!.completed} of ${event.progress!.total} matches complete')]),
    if(showMedals)HofMedals(medals:event.medals),
    TextButton(onPressed:()=>context.go(eventLink(event.slug)),child:Text(event.bracketPublished?'View bracket / event →':'View tournament details →')),
  ]));
}
class HofGrid extends StatelessWidget{
  const HofGrid({super.key,required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context)=>LayoutBuilder(builder:(context,c){
    final count=c.maxWidth>=900?3:c.maxWidth>=560?2:1;
    final width=(c.maxWidth-(count-1)*12)/count;
    return Wrap(spacing:12,runSpacing:12,children:[for(final child in children)SizedBox(width:width,child:child)]);
  });
}
class HofDraftPanel extends StatelessWidget{
  const HofDraftPanel({super.key,required this.draft,required this.slot,required this.player});
  final List<HofDraft> draft;
  final String slot;
  final HofPlayer? player;
  @override
  Widget build(BuildContext context)=>TacetPanel(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    TacetEyebrow(slot=='a'?'Player 01':'Player 02'),
    Text(player?.name??'Awaiting player',style:Theme.of(context).textTheme.titleMedium),
    for(final action in const ['pick','ban']) ...[
      const SizedBox(height:8),Text(action=='pick'?'Picks / team':'Bans',style:TextStyle(color:action=='ban'?TacetTokens.attention:TacetTokens.accent)),
      if(!draft.any((d)=>d.slot==slot&&d.action==action))const Text('Not published'),
      Wrap(spacing:8,runSpacing:8,children:[for(final d in draft.where((d)=>d.slot==slot&&d.action==action))SizedBox(width:76,child:Column(children:[
        HomePortrait(name:d.resonator,size:44),Text(d.resonator,textAlign:TextAlign.center,maxLines:2,overflow:TextOverflow.ellipsis),
      ]))]),
    ],
  ]));
}
const _bossIcons=<String>{
  '/hologram-bosses/calamity/Tactical_Hologram_Crownless_Icon.webp',
  '/hologram-bosses/calamity/Tactical_Hologram_Feilian_Beringal_Icon.webp',
  '/hologram-bosses/calamity/Tactical_Hologram_Impermanence_Heron_Icon.webp',
  '/hologram-bosses/calamity/Tactical_Hologram_Inferno_Rider_Icon.webp',
  '/hologram-bosses/calamity/Tactical_Hologram_Mourning_Aix_Icon.webp',
  '/hologram-bosses/calamity/Tactical_Hologram_Tempest_Mephis_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Dragon_of_Dirge_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Fallacy_of_No_Return_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Fleurdelys_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Hecate_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Kelpie_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Lady_of_the_Sea_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Lioness_of_Glory_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Lorelei_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_Sentry_Construct_Icon.webp',
  '/hologram-bosses/phantom-pain/Tactical_Hologram_The_False_Sovereign_Icon.webp',
  '/hologram-bosses/sparring/Calamity_Effigy_Icon.webp',
  '/hologram-bosses/sparring/Denia_Icon.webp',
  '/hologram-bosses/sparring/Myriad_Snare_Rustfire_Chassis_Icon.webp',
  '/hologram-bosses/synchronization/Dreamless_Icon.webp',
  '/hologram-bosses/synchronization/Hyvatia_Icon.webp',
  '/hologram-bosses/synchronization/Nameless_Explorer_Icon.webp',
  '/hologram-bosses/synchronization/Reactor_Husk_Icon.webp',
  '/hologram-bosses/synchronization/Sigillum_Icon.webp',
};
class HofBossIcon extends StatelessWidget {
  const HofBossIcon({super.key,required this.path,this.size=64});
  final String path;
  final double size;
  @override
  Widget build(BuildContext context)=>_bossIcons.contains(path)?Image.asset('assets$path',width:size,height:size,fit:BoxFit.contain,errorBuilder:(context,error,stack)=>const Icon(Icons.image_not_supported_outlined)):const Icon(Icons.image_not_supported_outlined);
}
class HofMatchCard extends StatelessWidget {
  const HofMatchCard(this.match,{super.key,this.details=false});
  final HofMatch match;
  final bool details;
  @override
  Widget build(BuildContext context)=>TacetPanel(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    TacetEyebrow('${match.label} · Match ${match.order}'),
    Text(words(match.side)),Text(words(match.state)),
    for(final player in [match.a,match.b]) Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[
      if(player!=null&&player.icon.isNotEmpty)HomePortrait(name:player.icon,size:32),
      const SizedBox(width:6),Expanded(child:Text(player?.name??'To be decided')),
      if(player!=null&&player.id==match.winnerId)const TacetTag('Winner',color:TacetTokens.gold),
    ])),
    if(match.outcome.isNotEmpty)Text(words(match.outcome)),
    if(match.scheduled!=null)Text('Scheduled: ${match.scheduled}'),
    if(match.dependencies.isNotEmpty) ...[
      const Divider(),for(final d in match.dependencies)Text('Slot ${d.slot}: ${d.type} of ${d.source}',style:Theme.of(context).textTheme.bodySmall),
    ],
    if(details) ...[
      if(match.phase.isNotEmpty)Text(words(match.phase)),
      if(match.bossIcon.isNotEmpty)Align(alignment:Alignment.centerLeft,child:HofBossIcon(path:match.bossIcon)),
      if(match.boss.isNotEmpty)Text('Boss: ${match.boss}'),
      if(match.bossMethod.isNotEmpty)Text('Selection: ${match.bossMethod}'),
      if(match.clearTime!=null)Text('Clear time: ${match.clearTime}s'),
      if(match.holdNote.isNotEmpty)Text(match.holdNote),
      if(match.draft.isNotEmpty) ...[
        HofDraftPanel(draft:match.draft,slot:'a',player:match.a),
        const SizedBox(height:8),HofDraftPanel(draft:match.draft,slot:'b',player:match.b),
      ],
    ],
  ]));
}
class HofBracket extends StatelessWidget {
  const HofBracket({super.key,required this.matches});
  final List<HofMatch> matches;
  @override
  Widget build(BuildContext context){
    final groups=<String,List<HofMatch>>{};
    for(final match in matches){groups.putIfAbsent('${words(match.side)} · ${match.label}',()=>[]).add(match);}
    return LayoutBuilder(builder:(context,c){
      final columns=[for(final group in groups.entries) SizedBox(width:c.maxWidth<600?c.maxWidth:260,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(group.key,style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:8),
        for(final match in group.value)Padding(padding:const EdgeInsets.only(bottom:8),child:HofMatchCard(match)),
      ]))];
      return c.maxWidth<600?Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:columns):SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[for(final col in columns)Padding(padding:const EdgeInsets.only(right:12),child:col)]));
    });
  }
}
