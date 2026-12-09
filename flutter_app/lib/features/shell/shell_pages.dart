import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/data/app_data.dart';
import '../../core/data/data_controller.dart';
import '../../core/data/models.dart';
import '../home/home_cards.dart';
import '../home/player_search.dart';
import 'package:go_router/go_router.dart';
import '../../core/destinations.dart';
import '../../design/components.dart';
import '../../design/tacet_theme.dart';
import 'tacet_shell.dart';

class HomeShellPage extends StatefulWidget {
  const HomeShellPage({super.key});
  @override
  State<HomeShellPage> createState() => _HomeShellPageState();
}

class _HomeShellPageState extends State<HomeShellPage> {
  final _search = TextEditingController();
  final _dashboard = DataController<HomeData>();
  AppData? _data;
  Timer? _tick;
  int _spotlight=0;
  int _seconds=0;
  bool _reduceMotion=false;
  String? _reported;
  DateTime? _nextRetry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion=MediaQuery.disableAnimationsOf(context);
    final data=AppDataScope.of(context);
    if(identical(data,_data)) return;
    _data=data;
    _tick?.cancel();
    if(data!=null) {
      _refresh(false);
      _tick=Timer.periodic(const Duration(seconds:1),(_){
        if(!mounted) return;
        final home=_dashboard.value;
        if(home==null) return;
        setState((){
          _seconds++;
          if(!_reduceMotion&&_seconds%7==0&&home.featured.length>1) {
            _spotlight=(_spotlight+1)%home.featured.length;
          }
        });
        final due=DateTime.tryParse(home.nextShuffleAt??'')?.add(const Duration(seconds:65));
        final now=DateTime.now();
        if(due!=null&&!now.isBefore(due)&&(_nextRetry==null||!now.isBefore(_nextRetry!))&&_dashboard.state!=LoadState.loading) {
          _nextRetry=now.add(const Duration(minutes:1));
          _refresh(true);
        }
      });
    }
  }
  Future<void> _refresh(bool force) async {
    final data=_data;
    if(data==null||_dashboard.state==LoadState.loading) return;
    await _dashboard.load((cancel)=>data.public.home(cancel:cancel,refresh:force));
    if(!mounted) return;
    setState((){_spotlight=0;_seconds=0;});
  }
  void _reportFrame(HomeData home) {
    final ranks=home.boards.fold<int>(0,(sum,b)=>sum+b.players.take(5).length);
    final message='TACET_HOME_FRAME:${home.featured.length}:$ranks:${home.topPlayers.take(3).length}';
    if(_reported==message) return;
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted||!identical(home,_dashboard.value)||_dashboard.state!=LoadState.ready||_reported==message) return;
      _reported=message;
      debugPrint(message);
    });
  }
  @override
  void dispose() { _tick?.cancel(); _dashboard.dispose(); _search.dispose(); super.dispose(); }
  void _submitSearch() {
    final query = _search.text.trim();
    if (query.isNotEmpty) context.go(Uri(path: '/profiles', queryParameters: {'search': query}).toString());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable:_dashboard,builder:(context,child){
    final home=_dashboard.value;
    if(home!=null&&_dashboard.state==LoadState.ready) _reportFrame(home);
    return TacetPageFrame(child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TacetPanel(child: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const TacetEyebrow('Wuthering Waves · Community build rankings'),
          const SizedBox(height: 12),
          Semantics(header: true, child: Text.rich(
            const TextSpan(text: 'See where your\n', children: [
              TextSpan(text: 'build stands.', style: TextStyle(color: TacetTokens.accentBright)),
            ]),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(fontSize: wide ? 56 : 38),
          )),
          const SizedBox(height: 10),
          const Text('Share your Echo build. Find your place in the rankings.', style: TextStyle(color: TacetTokens.muted, fontSize: 15)),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: () => context.go('/import'), icon: const Icon(Icons.file_upload_outlined), label: const Text('Import Build')),
          const SizedBox(height: 18),
          const Text('Looking for someone?', style: TextStyle(color: TacetTokens.muted, fontSize: 13)),
          const SizedBox(height: 6),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: TextField(
            key: const ValueKey('home-search'),
            controller: _search, maxLength: 64, textInputAction: TextInputAction.search,
            onSubmitted: (_) => _submitSearch(),
            decoration: InputDecoration(
              counterText: '', hintText: 'Search by player name or UID',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(onPressed: _submitSearch, tooltip: 'Search players', icon: const Icon(Icons.arrow_forward)),
            ),
          )),
        ]);
        final artwork = HomeSpotlight(data:home,index:_spotlight,onSelect:(index)=>setState((){_spotlight=index;_seconds=0;}));
        return wide ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(flex: 3, child: copy), const SizedBox(width: 24), Expanded(flex: 2, child: artwork),
        ]) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          copy, const SizedBox(height: 24), artwork,
        ]);
      })),
      const SizedBox(height: 24),
      const TacetPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TacetEyebrow('Your next step'),
        SizedBox(height: 8),
        Text('From screenshot to leaderboard.', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        SizedBox(height: 16),
        _Journey(),
      ])),
      const SizedBox(height: 32),
      const TacetHeading(eyebrow: 'The featured contenders', title: 'Featured Resonators', description: 'Three supported Resonators rotate every 3 days, without repeats until the roster cycles through.'),
      const SizedBox(height: 12),
      Wrap(spacing:8,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
        if(home!=null) ...[
          TacetTag(rotationLabel(DateTime.tryParse(home.nextShuffleAt??''),DateTime.now())),
          Text('${home.featuredThisCycle} of ${home.rotationPoolSize} featured this cycle'),
          if(home.nextShuffleAt!=null) Text('Next shuffle: ${DateTime.tryParse(home.nextShuffleAt!)?.toLocal()??home.nextShuffleAt}'),
        ],
        if(_data!=null) OutlinedButton(onPressed:_dashboard.state==LoadState.loading?null:()=>_refresh(true),child:const Text('Refresh rankings')),
        TextButton(onPressed:()=>context.go('/leaderboards'),child:const Text('All leaderboards →')),
      ]),
      const SizedBox(height:16),
      if(_data==null) const TacetState(kind:TacetStateKind.empty,title:'Rankings not connected',message:'Connect to isolated staging to view live rankings.')
      else if(home==null&&_dashboard.state==LoadState.failed) TacetState(kind:TacetStateKind.error,title:'Rankings temporarily unavailable',message:_dashboard.error?.message??'Try again later.',onRetry:()=>_refresh(true))
      else if(home==null) const TacetState(kind:TacetStateKind.loading,title:'Loading configured Resonators',message:'Retrieving rankings from the server.')
      else ...[
        if(_dashboard.state==LoadState.loading) const LinearProgressIndicator(),
        if(_dashboard.state==LoadState.failed) TacetState(kind:TacetStateKind.error,title:'Refresh failed',message:'Showing previously loaded rankings. They may be outdated.',onRetry:()=>_refresh(true)),
        if(home.featured.isEmpty) const TacetState(kind:TacetStateKind.empty,title:'No featured Resonators',message:'The server has no configured eligible rotation.')
        else HomeCardGrid(cards:[
          for(final character in home.featured) HomeBoardCard(character:character,board:_board(home,character.name)),
        ]),
      ],
      const SizedBox(height:12),
      const Text('Verified players · One best build per player · Standardized S0 / R1 damage, not DPS.',style:TextStyle(color:TacetTokens.muted,fontSize:12)),
      const SizedBox(height:32),
      const TacetHeading(eyebrow:'Community standings',title:'Top Players',description:'Gold 3 · Silver 2 · Bronze 1 across eligible Resonator leaderboards. Ties break by Gold, Silver, then Bronze; exact medal ties share a rank.'),
      TextButton(onPressed:()=>context.go('/profiles'),child:const Text('View all top players →')),
      if(home!=null) ...[
        Text('Updated: ${DateTime.tryParse(home.topPlayersUpdatedAt)?.toLocal()??home.topPlayersUpdatedAt}',style:const TextStyle(color:TacetTokens.muted,fontSize:12)),
        const SizedBox(height:12),
        if(home.topPlayers.isEmpty) const TacetState(kind:TacetStateKind.empty,title:'No medal standings yet',message:'No eligible ranked players.')
        else HomeCardGrid(cards:[for(final player in home.topPlayers.take(3)) HomeMedalCard(player)]),
      ] else Text(_data==null?'Connect to staging to view medal standings.':_dashboard.state==LoadState.failed?'Medal standings temporarily unavailable.':'Loading medal standings…'),
    ],
  ));
  });

  HomeBoard? _board(HomeData home,String name) {
    for(final board in home.boards) {if(board.character==name) return board;}
    return null;
  }
}

class _Journey extends StatelessWidget {
  const _Journey();
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    const cards = [
      _Step('01', 'Import your screenshot', 'Scan your character and five Echoes automatically.'),
      _Step('02', 'Moderator review', 'Your build becomes public after approval.'),
      _Step('03', 'Enter the rankings', 'Identity-verified, eligible builds receive a score.'),
    ];
    if (constraints.maxWidth < 680) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: card),
    ]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final card in cards) Expanded(child: Padding(padding: const EdgeInsets.only(right: 12), child: card)),
    ]);
  });
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.title, this.description);
  final String number, title, description;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    TacetTag(number),
    const SizedBox(width: 10),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 4),
      Text(description, style: Theme.of(context).textTheme.bodySmall),
    ])),
  ]);
}

class PlannedShellPage extends StatelessWidget {
  const PlannedShellPage({super.key, required this.content, required this.uri});
  final RouteContent content;
  final Uri uri;
  @override
  Widget build(BuildContext context) => TacetPageFrame(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      TacetHeading(eyebrow: content.eyebrow, title: content.title, description: content.description),
      const SizedBox(height: 20),
      if (uri.path == '/profiles' && (uri.queryParameters['search'] ?? '').isNotEmpty) ...[
        Text('Search context: ${uri.queryParameters['search']}', key: const ValueKey('search-context')),
        HomePlayerSearch(key:ValueKey(uri.queryParameters['search']),query:uri.queryParameters['search']!),
        const SizedBox(height: 12),
      ],
      if(uri.path=='/profiles'&&uri.queryParameters['uid']!=null) Text('Player UID: ${uri.queryParameters['uid']}'),
      if(uri.path=='/profiles'&&uri.queryParameters['build']!=null) Text('Build ID: ${uri.queryParameters['build']}'),
      if(uri.path=='/leaderboards'&&uri.queryParameters['character']!=null) Text('Resonator: ${uri.queryParameters['character']}'),
      TacetTag('Implementation planned · Phase ${content.phase}'),
      const SizedBox(height: 12),
      const TacetState(kind: TacetStateKind.planned, title: 'Application shell ready', message: 'This page is registered and responsive. Its real data and actions will be implemented in the corresponding phase.'),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: () => context.go('/'), child: const Text('Back to Home')),
    ],
  ));
}

class OverlayShellPage extends StatelessWidget {
  const OverlayShellPage({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: Center(child: Padding(
      padding: EdgeInsets.all(24),
      child: TacetState(kind: TacetStateKind.planned, title: 'Tournament overlay', message: 'Standalone overlay route. Tournament integration is planned for Phase 13.'),
    ))),
  );
}

class NotFoundShellPage extends StatelessWidget {
  const NotFoundShellPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 640),
    child: Padding(padding: const EdgeInsets.all(24), child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        const TacetState(kind: TacetStateKind.empty, title: 'Page not found', message: 'The requested Tacet Discords route does not exist.'),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => context.go('/'), child: const Text('Back to Home')),
      ],
    )),
  ))));
}
