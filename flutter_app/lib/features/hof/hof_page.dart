
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/data/app_data.dart';
import '../../core/data/api_client.dart';
import '../../core/data/data_controller.dart';
import '../../core/data/hof_models.dart';
import '../../core/data/hof_repository.dart';
import '../../design/components.dart';
import '../home/portrait.dart';
import '../shell/tacet_shell.dart';
import 'hof_cards.dart';

class _HofData {
  const _HofData({this.overview,this.event,this.archive,this.participant});
  final HofOverview? overview;
  final HofEvent? event;
  final HofPage<HofEvent>? archive;
  final HofParticipant? participant;
}
class HofPageView extends StatefulWidget{
  const HofPageView({super.key,required this.uri});
  final Uri uri;
  @override
  State<HofPageView> createState()=>_HofPageViewState();
}
class _HofPageViewState extends State<HofPageView>{
  final _state=DataController<_HofData>();
  final _input=TextEditingController();
  HofRepository? _repo;
  Timer? _poll;
  String _q='',_sort='medals',_year='',_boss='',_direction='newest';
  String _matchRound='',_matchBoss='';
  int _page=1;
  String? _reported;
  String get _tab=>const ['overview','hologram','photography'].contains(widget.uri.queryParameters['tab'])?widget.uri.queryParameters['tab']!:'overview';
  String get _view=>widget.uri.queryParameters['view']??'';
  String get _slug=>widget.uri.queryParameters['slug']??'';
  String get _detail=>const ['overview','bracket','matches','participants','announcements'].contains(widget.uri.queryParameters['detail'])?widget.uri.queryParameters['detail']!:'overview';
  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    final data=AppDataScope.of(context);
    if(identical(data?.public.api,_repo?.api))return;
    _repo=data==null?null:HofRepository(data.public.api);
    _poll?.cancel();
    if(_repo!=null){
      _load(false);
      if(_view=='event'&&(_detail=='bracket'||_detail=='matches'))_poll=Timer.periodic(const Duration(seconds:5),(_){
        if(_state.state!=LoadState.loading&&_state.value?.event?.matchView==true)_load(true);
      });
    }
  }
  Future<void> _load(bool refresh,{bool clear=false}) async{
    final repo=_repo;if(repo==null)return;
    if(clear||const {ApiFailure.notFound,ApiFailure.forbidden,ApiFailure.unauthorized}.contains(_state.error?.kind))_state.value=null;
    final q=_q,page=_page,sort=_sort,year=_year,boss=_boss,direction=_direction;
    await _state.load((cancel)async{
      switch(_view){
        case 'event':return _HofData(event:await repo.event(_slug,_detail,cancel,refresh));
        case 'participant':return _HofData(participant:await repo.participant(widget.uri.queryParameters['id']??'',cancel,refresh));
        case 'archive':return _HofData(archive:await repo.archive(cancel,refresh,q:q,page:page,sort:direction,year:year,boss:boss));
        default:return _HofData(overview:await repo.overview(_tab=='hologram'?'hologram':'overview',cancel,refresh,q:q,page:page,sort:sort));
      }
    });
  }
  void _report(_HofData value){
    final e=value.event,o=value.overview,a=value.archive,p=value.participant;
    final msg=e!=null?'event:${e.matches.length}:${e.roster.length}':a!=null?'archive:${a.items.length}':p!=null?'participant:${p.history.length}':'${_tab}:${o?.medalists.length??0}:${o?.participants?.items.length??0}';
    if(_reported==msg)return;
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted||_state.state!=LoadState.ready||!identical(_state.value,value)||_reported==msg)return;
      _reported=msg;debugPrint('TACET_HOF_FRAME:$msg');
    });
  }
  @override
  void dispose(){_poll?.cancel();_input.dispose();_state.dispose();super.dispose();}
  void _changeTab(String tab)=>context.go(hofLink(tab=='overview'?{}:{'tab':tab}));
  void _changePage(int page){setState(()=>_page=page);_load(false,clear:true);}
  void _filter(String value){setState((){_q=value.trim();_page=1;});_load(false,clear:true);}
  Future<void> _invite(String value)async{
    final uri=Uri.tryParse(value);
    if(uri==null||uri.scheme!='https'||uri.userInfo.isNotEmpty||!(uri.host=='discord.gg'||uri.host=='discord.com'&&uri.path.startsWith('/invite/')))return;
    try{if(await launchUrl(uri,mode:LaunchMode.externalApplication))return;}catch(_){}
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Unable to open Discord invite.')));
  }
  Widget _paging(int page,bool more)=>Wrap(spacing:12,crossAxisAlignment:WrapCrossAlignment.center,children:[
    OutlinedButton(onPressed:page>1?()=>_changePage(page-1):null,child:const Text('Previous')),
    Text('Page $page'),
    OutlinedButton(onPressed:more&&page<10000?()=>_changePage(page+1):null,child:const Text('Next')),
  ]);
  Widget _search(String label)=>TextField(controller:_input,maxLength:50,onSubmitted:_filter,decoration:InputDecoration(labelText:label,prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:(){_input.clear();_filter('');},tooltip:'Clear filter',icon:const Icon(Icons.clear))));
  Widget _select(String label,String value,List<String> values,ValueChanged<String> update)=>SizedBox(width:210,child:DropdownButtonFormField<String>(
    key:ValueKey('$label-$value'),initialValue:value,isExpanded:true,decoration:InputDecoration(labelText:label),
    items:[for(final v in values)DropdownMenuItem(value:v,child:Text(v.isEmpty?'All':words(v),overflow:TextOverflow.ellipsis))],onChanged:(v){if(v!=null)update(v);},
  ));
  Widget _participant(HofParticipant p)=>TacetPanel(padding:const EdgeInsets.all(10),child:ListTile(contentPadding:EdgeInsets.zero,leading:HomePortrait(name:p.player.icon,size:42),title:Text(p.player.name),subtitle:Text('${p.contests} contests · ${p.gold} Gold · ${p.silver} Silver · ${p.bronze} Bronze'),onTap:()=>context.go(participantLink(p.player.id))));
  Widget _overview(HofOverview data)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(data.invite.isNotEmpty&&(_tab=='overview'||_tab=='photography'))Align(alignment:Alignment.centerLeft,child:FilledButton(onPressed:()=>_invite(data.invite),child:Text(data.current?.status=='registration_open'?'Join Contest':'Get Notified'))),
    if(_tab=='photography')const TacetPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[TacetEyebrow('Coming soon'),Text('Photography gallery'),Text('Player screenshots and favorite Wuthering Waves moments are coming here.')]))
    else ...[
      Text(_tab=='overview'?'Latest Community Contests':'Current Hologram Tournament',style:Theme.of(context).textTheme.titleLarge),
      if(data.current!=null)HofEventCard(data.current!) else const Text('No active Hologram tournament right now.'),
      if(data.current==null&&data.hasResults&&_tab=='overview')TextButton(onPressed:()=>_changeTab('hologram'),child:const Text('View Latest Results')),
      if(_tab=='overview') ...[
        TextButton(onPressed:()=>_changeTab('hologram'),child:const Text('View Hologram events →')),
        TextButton(onPressed:()=>_changeTab('photography'),child:const Text('Preview photography section')),
      ] else ...[
        const SizedBox(height:16),Text('Official Tournament Medalists',style:Theme.of(context).textTheme.titleLarge),
        if(data.medalists.isEmpty)const Text('Official medalists will appear after results are published.')
        else HofGrid(children:[for(final e in data.medalists)HofEventCard(e,showMedals:true)]),
        TextButton(onPressed:()=>context.go(hofLink({'tab':'hologram','view':'archive','slug':'all'})),child:const Text('Browse All Tournaments')),
        const SizedBox(height:16),Text('Tournament Participants',style:Theme.of(context).textTheme.titleLarge),
        const Text('Confirmed published rosters. Medal ties break by gold, silver, bronze, then name.'),
        if(data.participants!=null) ...[
          Text('${data.participants!.total} players'),
          for(final p in data.participants!.items)Padding(padding:const EdgeInsets.only(bottom:8),child:_participant(p)),
          if(data.participants!.items.isEmpty)const Text('No matching participants.'),
          _paging(data.participants!.page,data.participants!.hasMore),
        ],
      ],
    ],
  ]);
  Widget _event(HofEvent e)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    HofArtwork(slug:e.slug,height:200),
    Text(e.title,style:Theme.of(context).textTheme.headlineSmall),
    Wrap(spacing:8,runSpacing:6,children:[TacetTag(words(e.status)),TacetTag(words(e.format)),TacetTag(e.boss)]),
    Wrap(spacing:8,runSpacing:6,children:[for(final t in const ['overview','bracket','matches','participants','announcements'])ChoiceChip(label:Text(words(t)),selected:_detail==t,onSelected:(_)=>context.go(hofLink({'tab':'hologram','view':'event','slug':e.slug,'detail':t})))]),
    if(_detail=='overview') ...[
      if(e.date!=null)Text('Event date: ${e.date}'),
      if(e.timezone.isNotEmpty)Text('Timezone: ${e.timezone}'),
      if(e.deadline!=null)Text('Registration deadline: ${e.deadline}'),
      if(e.capacityMin!=null&&e.capacityMax!=null)Text('Capacity: ${e.capacityMin}–${e.capacityMax}'),
      if(e.headlineBoss.isNotEmpty)Text('Headline boss: ${e.headlineBoss}'),
      if(e.notice.isNotEmpty)Text(e.notice),
      if(e.rules.isNotEmpty) ...[const TacetEyebrow('Tournament rules'),Text(e.rules)],
      if(e.progress!=null)Text('${e.progress!.completed} of ${e.progress!.total} matches complete'),
      const TacetEyebrow('Official results'),HofMedals(medals:e.medalsPublished?e.medals:const []),
    ],
    if(_detail=='bracket'||_detail=='matches') ...[
      if(!e.bracketPublished)const Text('The bracket has not been published.')
      else ...[
        if(!e.matchView)const Text('Live match details are not enabled.'),
        if(e.matches.isEmpty)const Text('No published matches available.')
        else if(_detail=='bracket')HofBracket(matches:e.matches)
        else ...[
          Wrap(spacing:8,runSpacing:8,children:[
            _select('Round',_matchRound,['',...e.matches.map((m)=>m.label).toSet(),if(_matchRound.isNotEmpty&&!e.matches.any((m)=>m.label==_matchRound))_matchRound],(v)=>setState(()=>_matchRound=v)),
            if(e.matchView)_select('Match boss',_matchBoss,['',...e.matches.map((m)=>m.boss).where((b)=>b.isNotEmpty).toSet(),if(_matchBoss.isNotEmpty&&!e.matches.any((m)=>m.boss==_matchBoss))_matchBoss],(v)=>setState(()=>_matchBoss=v)),
          ]),
          for(final m in e.matches.where((m)=>(_matchRound.isEmpty||m.label==_matchRound)&&(_matchBoss.isEmpty||m.boss==_matchBoss)))Padding(padding:const EdgeInsets.only(bottom:8),child:HofMatchCard(m,details:e.matchView)),
        ],
        Wrap(spacing:8,children:[for(final layout in const ['landscape','vertical'])TextButton(onPressed:()=>context.go(Uri(path:'/hall-of-fame/overlay',queryParameters:{'slug':e.slug,'layout':layout}).toString()),child:Text('Open $layout overlay'))]),
      ],
    ],
    if(_detail=='participants') ...[
      if(!e.rosterPublished||e.roster.isEmpty)const Text('No published confirmed roster.')
      else for(final p in e.roster)ListTile(leading:HomePortrait(name:p.icon,size:40),title:Text(p.name),onTap:()=>context.go(participantLink(p.id))),
    ],
    if(_detail=='announcements') ...[
      if(e.announcements.isEmpty)const Text('No published announcements.')
      else for(final a in e.announcements)TacetPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[TacetEyebrow(a.category),Text(a.title,style:Theme.of(context).textTheme.titleMedium),Text(a.body),if(a.date!=null)Text(a.date!)])),
    ],
  ]);
  @override
  Widget build(BuildContext context)=>TacetPageFrame(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    if(_view.isEmpty) ...[
      ClipRRect(borderRadius:BorderRadius.circular(14),child:Stack(alignment:Alignment.centerLeft,children:[
        const HofArtwork(height:220),
        const Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(colors:[Color(0xeb090b0f),Color(0x50090b0f)])))),
        const Padding(padding:EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
          TacetEyebrow('Wuthering Waves · Community Legends'),Text('HALL OF FAME.',style:TextStyle(fontSize:29,fontWeight:FontWeight.w900)),
          Text('A place for unforgettable Hologram challenges and the players who rise above them.'),
        ])),
      ])),
      Wrap(spacing:8,runSpacing:6,children:[for(final tab in const ['overview','hologram','photography'])ChoiceChip(label:Text(tab=='photography'?'Photography · Soon':words(tab)),selected:_tab==tab,onSelected:(_)=>_changeTab(tab))]),
    ] else TextButton(onPressed:()=>_changeTab('hologram'),child:const Text('← Back to Hologram')),
    if(_view=='archive'||_view.isEmpty&&_tab=='hologram') ...[
      if(_view=='archive')Text('Tournament archive',style:Theme.of(context).textTheme.headlineSmall),
      _search(_view=='archive'?'Search tournament title or boss':'Search participant name'),
      Wrap(spacing:8,runSpacing:8,children:[
        if(_view=='archive')_select('Order',_direction,const ['newest','oldest'],(v){setState((){_direction=v;_page=1;});_load(false,clear:true);})
        else _select('Order',_sort,const ['medals','contests','name'],(v){setState((){_sort=v;_page=1;});_load(false,clear:true);}),
      ]),
    ],
    if(_repo==null)const TacetState(kind:TacetStateKind.empty,title:'Hall of Fame not connected',message:'Connect to isolated staging for tournament records.')
    else ListenableBuilder(listenable:_state,builder:(context,child){
      final hidden=const {ApiFailure.notFound,ApiFailure.forbidden,ApiFailure.unauthorized}.contains(_state.error?.kind);
      final value=hidden?null:_state.value,loading=_state.state==LoadState.loading;
      if(value!=null&&_state.state==LoadState.ready)_report(value);
      return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        if(loading)const LinearProgressIndicator(),
        if(_state.state==LoadState.failed)TacetState(kind:TacetStateKind.error,title:'Tournament data unavailable',message:value==null?(_state.error?.message??'Try again later.'):'Showing previous data; live updates may be outdated.',onRetry:()=>_load(true)),
        if(value!=null) ...[
          if(value.overview!=null)_overview(value.overview!),
          if(value.event!=null)_event(value.event!),
          if(value.participant!=null) ...[
            _participant(value.participant!),const TacetEyebrow('Tournament history'),
            if(value.participant!.history.isEmpty)const Text('No published tournament history.'),
            for(final h in value.participant!.history)ListTile(title:Text(h.title),subtitle:Text('${h.boss} · ${h.date??''} · ${h.medal??'Participated'}'),onTap:()=>context.go(eventLink(h.slug))),
          ],
          if(value.archive!=null) ...[
            Wrap(spacing:8,runSpacing:8,children:[
              _select('Year',_year,['',...value.archive!.years],(v){setState((){_year=v;_page=1;});_load(false,clear:true);}),
              _select('Boss',_boss,['',...value.archive!.bosses],(v){setState((){_boss=v;_page=1;});_load(false,clear:true);}),
            ]),
            Text('${value.archive!.total} tournaments'),
            if(value.archive!.items.isEmpty)const Text('No matching tournaments.')
            else HofGrid(children:[for(final e in value.archive!.items)HofEventCard(e,showMedals:true)]),
            _paging(value.archive!.page,value.archive!.hasMore),
          ],
        ],
        TextButton(onPressed:loading?null:()=>_load(true),child:const Text('Refresh tournament data')),
      ]);
    }),
  ]));
}
