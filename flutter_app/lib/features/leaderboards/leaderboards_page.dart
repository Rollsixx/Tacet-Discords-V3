import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/api_client.dart';
import '../../core/data/app_data.dart';
import '../../core/data/data_controller.dart';
import '../../core/data/models.dart';
import '../../design/components.dart';
import '../../design/tacet_theme.dart';
import '../home/home_cards.dart';
import '../home/portrait.dart';
import '../shell/tacet_shell.dart';
import 'board_catalog.dart';
import 'leaderboard_rows.dart';

typedef BoardQuery=({String character,String search,int page});
BoardQuery parseBoardQuery(Uri uri){
  final search=(uri.queryParameters['search']??'').trim();
  return (character:boardKey(uri.queryParameters['character']??'Carlotta'),search:search.length>64?search.substring(0,64):search,page:(int.tryParse(uri.queryParameters['page']??'')??1).clamp(1,10000).toInt());
}
class LeaderboardsPage extends StatefulWidget {
  const LeaderboardsPage({super.key,required this.uri});
  final Uri uri;
  @override
  State<LeaderboardsPage> createState()=>_LeaderboardsPageState();
}
class _LeaderboardsPageState extends State<LeaderboardsPage> {
  late BoardQuery _query=parseBoardQuery(widget.uri);
  late final _search=TextEditingController(text:_query.search);
  final _board=DataController<({BoardQuery query,BuildPage result})>();
  final _catalog=DataController<List<CatalogItem>>();
  AppData? _data;
  Timer? _debounce;
  String _era='All',_element='All',_characterSearch='';
  String? _expanded,_reported;
  late List<String> _metrics=defaultMetrics(boardCharacters[_query.character]??boardCharacters['Carlotta']!);

  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    final data=AppDataScope.of(context);
    if(identical(data,_data))return;
    _data=data;
    if(data!=null){
      _load(false);
      _catalog.load((cancel)=>data.public.catalog(cancel:cancel));
    }
  }
  @override
  void didUpdateWidget(LeaderboardsPage oldWidget){
    super.didUpdateWidget(oldWidget);
    final next=parseBoardQuery(widget.uri);
    if(next==_query)return;
    _debounce?.cancel();
    if(next.character!=_query.character)_metrics=defaultMetrics(boardCharacters[next.character]??boardCharacters['Carlotta']!);
    _query=next;
    if(_search.text.trim()!=next.search)_search.text=next.search;
    _expanded=null;
    _load(false);
  }
  Future<void> _load(bool refresh) async {
    final data=_data;
    if(data==null)return;
    final query=_query;
    _reported=null;
    await _board.load((cancel) async{
      if(!boardCharacters.containsKey(query.character))throw const ApiException(ApiFailure.invalidRequest);
      final result=await data.public.leaderboard(character:query.character,search:query.search,page:query.page,cancel:cancel,refresh:refresh);
      // Trust server order and global ranks; fail closed on malformed rows.
      if(result.page!=query.page||result.rotationReady==null||result.totalBuilds==null||
        result.builds.length>20||result.builds.any((b)=>boardKey(b.character)!=query.character||b.rank==null||b.score==null||!b.identityVerified||b.status!='approved')||
        result.builds.map((b)=>b.uid).toSet().length!=result.builds.length||result.builds.any((b)=>b.rank!<1)||result.totalBuilds!<result.builds.length)throw const ApiException(ApiFailure.invalidResponse);
      return (query:query,result:result);
    });
  }
  void _navigate(String character,String search,int page,{bool replace=false}){
    _debounce?.cancel();
    final q=(character:character,search:search.trim(),page:page);
    if(q==_query)return;
    final route=homeRoute('/leaderboards',{'character':q.character,if(q.search.isNotEmpty)'search':q.search,if(q.page>1)'page':'${q.page}'});
    if(replace){context.replace(route);}else{context.go(route);}
  }
  void _searchChanged(String value){
    _debounce?.cancel();
    _debounce=Timer(const Duration(milliseconds:200),(){
      if(mounted)_navigate(_query.character,value,1,replace:true);
    });
  }
  void _report(BuildPage result,bool desktop){
    final firstRank=result.builds.isEmpty?0:result.builds.first.rank;
    final message='TACET_LEADERBOARD_FRAME:${_query.character}:${result.page}:${result.builds.length}:${firstRank??0}:${desktop?'desktop':'mobile'}';
    if(_reported==message)return;
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted||_board.state!=LoadState.ready||!identical(_board.value?.result,result)||_board.value?.query!=_query||_reported==message)return;
      _reported=message;debugPrint(message);
    });
  }
  @override
  void dispose(){_debounce?.cancel();_search.dispose();_board.dispose();_catalog.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>TacetPageFrame(child:ListenableBuilder(listenable:_board,builder:(context,child){
    final result=_board.value?.query==_query?_board.value?.result:null;
    final loading=_board.state==LoadState.loading;
    final failed=_board.state==LoadState.failed;
    final meta=boardCharacters[_query.character];
    final name=meta?.name??_query.character;
    final candidates=matchingBoards(era:_era,element:_element,query:_characterSearch);
    final eras=boardCharacters.values.map((b)=>b.patch.split('.').first).toSet().toList()..sort((a,b)=>int.parse(a).compareTo(int.parse(b)));
    final latest=boardCharacters.values.map((b)=>b.patch).reduce((a,b)=>comparePatch(a,b)>=0?a:b);
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const TacetHeading(eyebrow:'Competitive rankings',title:'Leaderboards',description:'Verified players. One best build per Resonator.'),
      Align(alignment:Alignment.centerLeft,child:OutlinedButton(onPressed:()=>context.go('/import'),child:Text('Import your $name build →'))),
      const SizedBox(height:16),
      TacetPanel(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const TacetEyebrow('Choose a Resonator leaderboard'),
        const SizedBox(height:8),
        Wrap(spacing:6,runSpacing:6,children:[
          for(final era in ['All',...eras]) ChoiceChip(label:Text(era=='All'?'All':'$era.x'),selected:_era==era,onSelected:(_)=>setState(()=>_era=era)),
        ]),
        Wrap(spacing:6,runSpacing:6,children:[
          for(final element in const ['All','Aero','Glacio','Fusion','Havoc','Spectro','Electro']) ChoiceChip(label:Text(element),selected:_element==element,onSelected:(_)=>setState(()=>_element=element)),
        ]),
        const SizedBox(height:8),
        TextField(key:const ValueKey('resonator-filter'),maxLength:64,onChanged:(v)=>setState(()=>_characterSearch=v),decoration:const InputDecoration(labelText:'Find a Resonator',prefixIcon:Icon(Icons.search))),
        if(candidates.isEmpty) const Text('No Resonators match these filters.')
        else SizedBox(height:174,child:ListView.separated(
          scrollDirection:Axis.horizontal,primary:false,itemCount:candidates.length,separatorBuilder:(context,index)=>const SizedBox(width:8),
          itemBuilder:(context,index){
            final b=candidates[index];
            final selected=b.key==_query.character;
            return SizedBox(width:174,child:OutlinedButton(key:ValueKey('board-${b.key}'),style:OutlinedButton.styleFrom(backgroundColor:selected?TacetTokens.accentSoft:null,padding:const EdgeInsets.all(8)),onPressed:(){
              setState(()=>_era=b.patch.split('.').first);
              _navigate(b.key,_search.text,1);
            },child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
              HomePortrait(name:b.key,size:44),
              Text(b.name,maxLines:2,overflow:TextOverflow.ellipsis,textAlign:TextAlign.center),
              Text('${b.element} · ${b.patch}${b.patch==latest?' · NEW':''}',style:Theme.of(context).textTheme.bodySmall),
              if(result!=null) Text(result.medalEligibility.contains(b.key)?'Medal eligible':'Leaderboard only',style:const TextStyle(fontSize:11),maxLines:1,overflow:TextOverflow.ellipsis),
            ])));
          },
        )),
      ])),
      const SizedBox(height:16),
      TacetPanel(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Row(children:[
          HomePortrait(name:_query.character,size:64),const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            TacetEyebrow('${meta?.element??'Resonator'} · Solo leaderboard'),
            Text(name,style:Theme.of(context).textTheme.headlineSmall),
            if(result!=null) TacetTag(result.medalEligibility.contains(_query.character)?'Medal eligible':'Leaderboard only'),
          ])),
        ]),
        const SizedBox(height:8),
        const Text('Expected benchmark damage · not DPS'),
        const Divider(),
        const Text('How rankings work',style:TextStyle(fontWeight:FontWeight.w700)),
        const Text('One verified build per player. Level 90, talents 10, S0, benchmark weapon R1. Permanent passives only; no team buffs. Level 90 enemy with 10% resistance. Top three count toward medals on eligible boards only. Movement compares leaderboard snapshots.'),
        const SizedBox(height:12),
        TextField(key:const ValueKey('leaderboard-search'),controller:_search,maxLength:64,textInputAction:TextInputAction.search,onChanged:_searchChanged,onSubmitted:(v)=>_navigate(_query.character,v,1),decoration:const InputDecoration(labelText:'Search player name or UID',prefixIcon:Icon(Icons.search))),
        Wrap(spacing:8,runSpacing:8,children:[
          TextButton(onPressed:(){_search.clear();_navigate(_query.character,'',1);},child:const Text('Clear search')),
          OutlinedButton(onPressed:_data==null||loading?null:()=>_load(true),child:const Text('Refresh rankings')),
        ]),
        if(_data==null) const TacetState(kind:TacetStateKind.empty,title:'Rankings not connected',message:'Connect to isolated staging to view rankings.')
        else ...[
          if(failed) TacetState(kind:TacetStateKind.error,title:'Rankings unavailable',message:result==null?(_board.error?.message??'Try again later.'):'Showing previously retrieved rankings; they may be outdated.',onRetry:()=>_load(true)),
          if(result==null&&loading) const TacetState(kind:TacetStateKind.loading,title:'Loading rankings',message:'Retrieving verified leaderboard data.'),
          if(result!=null) ...[
            if(loading) const LinearProgressIndicator(),
            Text('${result.totalBuilds} ${_query.search.isEmpty?'ranked':'matching'} players'),
            if(!result.scoring.enabled) Text('Scoring unavailable: ${result.scoring.reason}',style:const TextStyle(color:TacetTokens.attention)),
            if(result.rotationReady==false) Text('Rankings are awaiting the owner’s first published rotation for $name.',style:const TextStyle(color:TacetTokens.attention)),
            Text('Scoring engine: ${result.scoring.engineVersion} · Data: ${result.scoring.dataVersion}',style:Theme.of(context).textTheme.bodySmall),
            LayoutBuilder(builder:(context,c){
              if(_board.state==LoadState.ready)_report(result,c.maxWidth>=720);
              if(result.builds.isEmpty)return TacetState(kind:TacetStateKind.empty,title:_query.search.isNotEmpty?'No matching players':'No verified scores for $name yet',message:_query.search.isNotEmpty?'Try a different name or UID.':'Approved, identity-verified builds with current scoring evidence appear here.');
              return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                if(c.maxWidth>=720) Wrap(spacing:8,runSpacing:8,children:[
                  for(var i=0;i<_metrics.length;i++) SizedBox(width:170,child:_MetricSelect(index:i,value:_metrics[i],onChanged:(v)=>setState(()=>_metrics[i]=v))),
                ]),
                const SizedBox(height:8),
                LeaderboardRows(rows:result.builds,metrics:_metrics,expanded:_expanded,onToggle:(id)=>setState(()=>_expanded=_expanded==id?null:id)),
              ]);
            }),
            const SizedBox(height:8),
            Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
              OutlinedButton(onPressed:loading||_query.page<=1?null:()=>_navigate(_query.character,_query.search,_query.page-1),child:const Text('Previous')),
              Text('Page ${result.page}'),
              OutlinedButton(onPressed:loading||failed||!result.hasMore||_query.page>=10000?null:()=>_navigate(_query.character,_query.search,_query.page+1),child:const Text('Next')),
            ]),
          ],
        ],
      ])),
      ListenableBuilder(listenable:_catalog,builder:(context,child){
        final items=_catalog.value;
        if(items==null||items.isEmpty)return const SizedBox.shrink();
        return Padding(padding:const EdgeInsets.only(top:16),child:TacetPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('New game data',style:Theme.of(context).textTheme.titleLarge),
          const Text('Imported source details only. New Resonators are not available for rankings until scanner and scoring support are verified.'),
          for(final item in items) ListTile(contentPadding:EdgeInsets.zero,title:Text(item.name),subtitle:Text(item.kind),trailing:const Text('Catalog only')),
        ])));
      }),
    ]);
  }));
}
class _MetricSelect extends StatelessWidget {
  const _MetricSelect({required this.index,required this.value,required this.onChanged});
  final int index;
  final String value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context)=>DropdownButtonFormField<String>(
    key:ValueKey('metric-$index-$value'),initialValue:value,isExpanded:true,
    decoration:InputDecoration(labelText:'Metric ${index+1}'),
    items:[for(final item in boardMetrics.entries) DropdownMenuItem(value:item.key,child:Text(item.value.label,overflow:TextOverflow.ellipsis))],
    onChanged:(v){if(v!=null)onChanged(v);},
  );
}
