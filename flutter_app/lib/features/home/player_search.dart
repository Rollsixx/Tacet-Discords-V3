import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/app_data.dart';
import '../../core/data/data_controller.dart';
import '../../core/data/models.dart';
import '../../design/components.dart';
import 'home_cards.dart';
import 'portrait.dart';

class HomePlayerSearch extends StatefulWidget {
  const HomePlayerSearch({super.key,required this.query});
  final String query;
  @override
  State<HomePlayerSearch> createState()=>_HomePlayerSearchState();
}
class _HomePlayerSearchState extends State<HomePlayerSearch> {
  AppData? _data;
  final _search=DataController<PlayerSearch>();
  bool _reported=false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final data=AppDataScope.of(context);
    if(identical(data,_data)) return;
    _data=data;
    if(data!=null) _load(false);
  }
  Future<void> _load(bool refresh) async {
    final data=_data;
    if(data==null) return;
    _reported=false;
    await _search.load((cancel)=>data.public.players(search:widget.query,cancel:cancel,refresh:refresh));
  }
  @override
  void dispose(){_search.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>ListenableBuilder(listenable:_search,builder:(context,child){
    if(_data==null) return const Text('Connect to isolated staging to search players.');
    if(_search.state==LoadState.loading) return const TacetState(kind:TacetStateKind.loading,title:'Searching players',message:'Retrieving approved public profiles.');
    if(_search.state==LoadState.failed) return TacetState(kind:TacetStateKind.error,title:'Player search unavailable',message:_search.error?.message??'Try again later.',onRetry:()=>_load(true));
    final result=_search.value;
    if(result==null) return const SizedBox.shrink();
    if(!_reported) WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted||_reported||!identical(result,_search.value)||_search.state!=LoadState.ready) return;
      _reported=true;
      debugPrint('TACET_PLAYER_SEARCH_FRAME:${result.players.length}');
    });
    if(result.players.isEmpty) return const TacetState(kind:TacetStateKind.empty,title:'No matching players',message:'Try another player name or UID.');
    return TacetPanel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('${result.players.length} matching players',style:Theme.of(context).textTheme.titleMedium),
      for(final player in result.players) ListTile(
        key:ValueKey('search-player-${player.uid}'),
        contentPadding:EdgeInsets.zero,
        leading:HomePortrait(name:player.avatarCharacter??player.character??'Rover',size:40),
        title:Text(player.ign),subtitle:Text('UID ${player.uid} · ${player.builds} builds'),
        onTap:()=>context.go(homeRoute('/profiles',{'uid':player.uid})),
      ),
      if(result.hasMore) const Text('More results exist. Refine your search to narrow the list.'),
      TextButton(onPressed:()=>_load(true),child:const Text('Refresh search')),
    ]));
  });
}
