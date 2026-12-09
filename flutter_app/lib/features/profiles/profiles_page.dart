import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/api_client.dart';
import '../../core/data/app_data.dart';
import '../../core/data/data_controller.dart';
import '../../core/data/models.dart';
import '../../design/components.dart';
import '../../design/tacet_theme.dart';
import '../home/home_cards.dart';
import '../home/player_search.dart';
import '../home/portrait.dart';
import '../shell/tacet_shell.dart';
import 'build_details.dart';
import 'profile_catalog.dart';

class ProfilesPage extends StatelessWidget {
  const ProfilesPage({super.key,required this.uri});
  final Uri uri;
  @override
  Widget build(BuildContext context){
    final uid=uri.queryParameters['uid']??'';
    final id=uri.queryParameters['build']??'';
    return TacetPageFrame(child:uid.isEmpty&&id.isEmpty
      ?_Directory(query:uri.queryParameters['search']??'')
      :_PlayerProfile(uid:uid,id:id));
  }
}

class _Directory extends StatefulWidget {
  const _Directory({required this.query});
  final String query;
  @override
  State<_Directory> createState()=>_DirectoryState();
}
class _DirectoryState extends State<_Directory> {
  late final _input=TextEditingController(text:widget.query);
  AppData? _data;
  final _standings=DataController<PlayerSearch>();
  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    final data=AppDataScope.of(context);
    if(identical(data,_data))return;
    _data=data;
    if(data!=null&&widget.query.trim().isEmpty) _load(false);
  }
  Future<void> _load(bool refresh) async {
    final data=_data;
    if(data!=null) await _standings.load((cancel)=>data.public.players(cancel:cancel,refresh:refresh));
  }
  void _search(){final q=_input.text.trim();context.go(q.isEmpty?'/profiles':homeRoute('/profiles',{'search':q}));}
  @override
  void dispose(){_input.dispose();_standings.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const TacetHeading(eyebrow:'Player profiles',title:'Find a player',description:'Search approved builds by UID or in-game name.'),
    Align(alignment:Alignment.centerLeft,child:OutlinedButton(onPressed:()=>context.go('/import'),child:const Text('Import your build ↑'))),
    const SizedBox(height:16),
    Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:920),child:TacetPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const TacetEyebrow('Browse the community'),
      const SizedBox(height:8),
      TextField(key:const ValueKey('profile-search'),controller:_input,maxLength:64,textInputAction:TextInputAction.search,onSubmitted:(_)=>_search(),
        decoration:InputDecoration(labelText:'Player name or UID',hintText:'Enter a UID or in-game name…',prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:_search,tooltip:'Search players',icon:const Icon(Icons.arrow_forward)))),
      Wrap(spacing:8,children:[
        FilledButton(onPressed:_search,child:const Text('Search')),
        TextButton(onPressed:(){_input.clear();context.go('/profiles');},child:const Text('Clear search')),
      ]),
      const Text('Results include approved builds. Select a player to view Resonator rankings and details.'),
      const Divider(),
      if(widget.query.trim().isNotEmpty) ...[
        Text('Search context: ${widget.query}',key:const ValueKey('search-context')),
        HomePlayerSearch(query:widget.query),
      ] else ...[
        Text('Top Players',style:Theme.of(context).textTheme.titleLarge),
        const Text('Gold 3 · Silver 2 · Bronze 1 across eligible leaderboards. Exact medal ties share a rank.'),
        ListenableBuilder(listenable:_standings,builder:(context,child){
          if(_data==null)return const Text('Connect to isolated staging to view standings.');
          if(_standings.state==LoadState.failed)return TacetState(kind:TacetStateKind.error,title:'Could not load profiles',message:_standings.error?.message??'Try again later.',onRetry:()=>_load(true));
          final data=_standings.value;
          if(data==null)return const TacetState(kind:TacetStateKind.loading,title:'Loading players',message:'Retrieving medal standings.');
          return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            if(_standings.state==LoadState.loading) const LinearProgressIndicator(),
            if(data.updatedAt!=null) Text('Updated: ${data.updatedAt}'),
            if(data.topPlayers.isEmpty) const Text('No medal placements yet.'),
            for(final player in data.topPlayers) Padding(padding:const EdgeInsets.only(top:8),child:HomeMedalCard(player)),
            TextButton(onPressed:_standings.state==LoadState.loading?null:()=>_load(true),child:const Text('Refresh standings')),
          ]);
        }),
      ],
    ])))),
  ]);
}

class _ProfileView {
  const _ProfileView(this.page,this.identity,this.selected);
  final BuildPage page;
  final BuildSummary? identity,selected;
}

class _PlayerProfile extends StatefulWidget {
  const _PlayerProfile({required this.uid,required this.id});
  final String uid,id;
  @override
  State<_PlayerProfile> createState()=>_PlayerProfileState();
}
class _PlayerProfileState extends State<_PlayerProfile> {
  AppData? _data;
  final _profile=DataController<_ProfileView>();
  String _patch='',_filter='';
  int _page=1;
  String? _expanded;
  String? _reported;
  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    final data=AppDataScope.of(context);
    if(identical(data,_data))return;
    _data=data;
    _expanded=widget.id.isEmpty?null:widget.id;
    if(data!=null)_load(false);
  }
  Future<void> _load(bool refresh) async {
    final data=_data;
    if(data==null)return;
    final patch=_patch,page=_page;
    final selectedId=_expanded;
    _reported=null;
    await _profile.load((cancel) async {
      var uid=widget.uid;
      if(uid.isNotEmpty&&!RegExp(r'^\d{8,12}$').hasMatch(uid))throw const ApiException(ApiFailure.invalidRequest);
      BuildSummary? selected;
      if(selectedId!=null){
        if(!RegExp(r'^[a-f0-9-]{36}$').hasMatch(selectedId))throw const ApiException(ApiFailure.invalidRequest);
        final result=await data.public.builds(id:selectedId,cancel:cancel,refresh:refresh);
        if(result.builds.length!=1||result.builds.single.id!=selectedId)throw const ApiException(ApiFailure.notFound);
        selected=result.builds.single;
        if(uid.isNotEmpty&&uid!=selected.uid)throw const ApiException(ApiFailure.notFound);
        uid=selected.uid;
      }
      if(uid.isEmpty)throw const ApiException(ApiFailure.invalidRequest);
      final result=await data.public.profile(uid,patch:patch,page:page,cancel:cancel,refresh:refresh);
      if(result.page!=page||result.builds.any((b)=>b.uid!=uid))throw const ApiException(ApiFailure.invalidResponse);
      final first=result.builds.isNotEmpty?result.builds.first:null;
      BuildSummary? identity=first??selected;
      if(identity==null&&(patch.isNotEmpty||page>1)){
        final all=await data.public.profile(uid,cancel:cancel,refresh:refresh);
        identity=all.builds.isEmpty?null:all.builds.first;
      }
      return _ProfileView(result,identity,selected);
    });
  }
  void _changePage(int page){setState((){_page=page;_expanded=null;});_load(false);}
  void _changePatch(String patch){setState((){_patch=patch;_page=1;_expanded=null;});_load(false);}
  void _report(_ProfileView view,BuildSummary? expanded){
    final message='TACET_PROFILE_FRAME:${view.page.builds.length}:${expanded?.slots.length??0}';
    if(_reported==message)return;
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted||!identical(view,_profile.value)||_profile.state!=LoadState.ready||_reported==message)return;
      _reported=message;debugPrint(message);
    });
  }
  @override
  void dispose(){_profile.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>ListenableBuilder(listenable:_profile,builder:(context,child){
    final view=_profile.value;
    final identity=view?.identity;
    final result=view?.page;
    final visible=result?.builds.where((b)=>characterName(b.character).toLowerCase().contains(_filter.toLowerCase())).toList()??const <BuildSummary>[];
    BuildSummary? expanded;
    for(final build in visible){if(build.id==_expanded)expanded=build;}
    if(expanded==null&&view?.selected?.id==_expanded&&_expanded!=null)expanded=view?.selected;
    final detail=expanded;
    if(view!=null&&_profile.state==LoadState.ready)_report(view,detail);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const TacetHeading(eyebrow:'Player profiles',title:'Player builds',description:'Approved Resonator builds and leaderboard history.'),
      Align(alignment:Alignment.centerLeft,child:TextButton(onPressed:()=>context.go('/profiles'),child:const Text('← Find another player'))),
      if(_data==null) const TacetState(kind:TacetStateKind.empty,title:'Profile not connected',message:'Connect to isolated staging to view player builds.')
      else if(_profile.state==LoadState.loading) const TacetState(kind:TacetStateKind.loading,title:'Loading player builds',message:'Retrieving approved builds.')
      else if(_profile.state==LoadState.failed) TacetState(kind:TacetStateKind.error,title:'Could not load profile',message:_profile.error?.message??'Try again later.',onRetry:()=>_load(true))
      else if(identity==null||result==null) const TacetState(kind:TacetStateKind.empty,title:'No approved builds for this player',message:'Check the UID or search for another player.')
      else ...[
        TacetPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[
            HomePortrait(name:identity.avatarCharacter??identity.character,size:66),
            const SizedBox(width:12),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              TacetEyebrow(identity.identityVerified?'Verified player profile':'Player profile'),
              Text(identity.ign,style:Theme.of(context).textTheme.headlineSmall),
              Text('UID ${identity.uid}'),
              Text(identity.identityVerified?'Identity verified':'Identity unverified'),
            ])),
          ]),
          const Divider(),
          Wrap(spacing:8,runSpacing:8,children:[
            if(result.medals!=null) ...[
              TacetTag('${result.medals!.gold} Gold',color:TacetTokens.gold),
              TacetTag('${result.medals!.silver} Silver',color:TacetTokens.silver),
              TacetTag('${result.medals!.bronze} Bronze',color:TacetTokens.bronze),
              TacetTag('${result.medals!.total} total medals'),
            ],
            if(result.medalStanding!=null) ...[
              TacetTag('Current rank #${result.medalStanding!.rank}'),
              if(result.medalStanding!.bestRank!=null) TacetTag('Best rank #${result.medalStanding!.bestRank}'),
              if(result.medalStanding!.bestTop1Days!=null&&result.medalStanding!.bestRank==1) TacetTag('Top-one tenure ${result.medalStanding!.bestTop1Days} days'),
            ],
          ]),
        ])),
        const SizedBox(height:20),
        const TacetHeading(eyebrow:'Build library',title:'Resonator builds',description:'Ranked by current leaderboard position. Unranked builds appear last.'),
        const SizedBox(height:10),
        DropdownButtonFormField<String>(
          initialValue:_patch,isExpanded:true,decoration:const InputDecoration(labelText:'Character version'),
          items:[const DropdownMenuItem(value:'',child:Text('All versions')),for(final major in (characters.values.map((c)=>c.patch.split('.').first).toSet().toList()..sort())) DropdownMenuItem(value:major,child:Text('$major.x Characters'))],
          onChanged:(v){if(v!=null)_changePatch(v);},
        ),
        const SizedBox(height:8),
        TextField(key:const ValueKey('character-filter'),onChanged:(v)=>setState(()=>_filter=v),decoration:const InputDecoration(labelText:'Filter Resonator builds on this page',prefixIcon:Icon(Icons.search))),
        const SizedBox(height:8),
        const Text('Standardized benchmark stats · Level 90, S0, benchmark weapon R1.'),
        const SizedBox(height:12),
        if(visible.isEmpty) const Text('No Resonators match this filter on this page.'),
        for(final build in visible) ...[
          TacetPanel(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Row(children:[
              HomePortrait(name:build.character,size:50),const SizedBox(width:10),
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(characterName(build.character),style:Theme.of(context).textTheme.titleMedium),
                Text(build.rank==null?'Unranked':'Rank #${build.rank}'),
                Text(build.score==null?'No verified score':'Score: ${damageLabel(build.score!)}'),
                Text('Recorded Echo CV: ${build.slots.fold<double>(0,(sum,slot)=>sum+recordedCritValue(slot.substats)).toStringAsFixed(1)}'),
              ])),
              IconButton(tooltip:'View ${characterName(build.character)} stats',onPressed:()=>setState(()=>_expanded=_expanded==build.id?null:build.id),icon:Icon(_expanded==build.id?Icons.expand_less:Icons.expand_more)),
            ]),
            if(build.details.identities.isNotEmpty) Wrap(spacing:8,children:[for(final set in build.details.identities.map((i)=>i.set).toSet()) TacetTag(readable(set))]),
            TextButton(onPressed:()=>context.go(homeRoute('/profiles',{'uid':build.uid,'build':build.id})),child:const Text('Open build link')),
          ])),
          const SizedBox(height:8),
          if(detail?.id==build.id) ...[
            BuildDetailCard(build:build,onClose:()=>setState(()=>_expanded=null)),
            const SizedBox(height:12),
          ],
        ],
        if(detail!=null&&!visible.any((b)=>b.id==detail.id)) BuildDetailCard(build:detail,onClose:()=>setState(()=>_expanded=null)),
        Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
          OutlinedButton(onPressed:_page>1?()=>_changePage(_page-1):null,child:const Text('Previous')),
          Text('Page ${result.page} · ${result.totalBuilds??result.builds.length} builds'),
          OutlinedButton(onPressed:result.hasMore?()=>_changePage(_page+1):null,child:const Text('Next')),
          TextButton(onPressed:()=>_load(true),child:const Text('Refresh builds')),
        ]),
        const SizedBox(height:24),
        TacetPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const TacetEyebrow('Leaderboard activity'),
          Text('Recent rank history',style:Theme.of(context).textTheme.titleLarge),
          const Text('Latest 8 changes'),
          if(result.rankHistory.isEmpty) const Text('No rank changes yet. The first snapshot establishes a baseline.'),
          for(final event in result.rankHistory.take(8)) Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(children:[
            HomePortrait(name:event.character,size:38),const SizedBox(width:8),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(characterName(event.character)),
              Text(event.type=='entered'?'Entered at #${event.newRank}':event.type=='left'?'Left from #${event.oldRank}':'#${event.oldRank} → #${event.newRank}'),
              Text(event.changedAt,style:Theme.of(context).textTheme.bodySmall),
            ])),
          ])),
        ])),
        const SizedBox(height:16),
        const TacetPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          TacetEyebrow('Profile details'),
          Text('What does Identity verified mean?'),
          Text('A moderator checked that the player name and UID match the game account. Submit a clear build card for review.'),
        ])),
      ],
    ]);
  });
}
