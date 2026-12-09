
import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/data/app_data.dart';
import '../../core/data/api_client.dart';
import '../../core/data/data_controller.dart';
import '../../core/data/hof_models.dart';
import '../../core/data/hof_repository.dart';
import '../../design/components.dart';
import 'hof_cards.dart';

class HofOverlayView extends StatefulWidget{
  const HofOverlayView({super.key,required this.uri});
  final Uri uri;
  @override
  State<HofOverlayView> createState()=>_HofOverlayViewState();
}
class _HofOverlayViewState extends State<HofOverlayView>{
  final _state=DataController<HofOverlay>();
  HofRepository? _repo;
  Timer? _timer;
  String? _reported;
  String get _slug=>widget.uri.queryParameters['slug']??'';
  bool get _landscape=>widget.uri.queryParameters['layout']=='landscape';
  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    final data=AppDataScope.of(context);
    if(identical(data?.public.api,_repo?.api))return;
    _repo=data==null?null:HofRepository(data.public.api);
    _timer?.cancel();
    if(_repo!=null&&_slug.isNotEmpty){
      _load();
      _timer=Timer.periodic(const Duration(milliseconds:1200),(_){if(_state.state!=LoadState.loading)_load();});
    }
  }
  Future<void> _load()async{
    final repo=_repo;if(repo==null)return;
    if(const {ApiFailure.notFound,ApiFailure.forbidden,ApiFailure.unauthorized}.contains(_state.error?.kind))_state.value=null;
    await _state.load((cancel)=>repo.overlay(_slug,cancel));
  }
  @override
  void dispose(){_timer?.cancel();_state.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:ListenableBuilder(listenable:_state,builder:(context,child){
    final hidden=const {ApiFailure.notFound,ApiFailure.forbidden,ApiFailure.unauthorized}.contains(_state.error?.kind);
    final data=hidden?null:_state.value;
    if(data==null)return Center(child:Padding(padding:const EdgeInsets.all(20),child:TacetState(
      kind:_repo==null||_slug.isEmpty?TacetStateKind.empty:_state.state==LoadState.failed?TacetStateKind.error:TacetStateKind.loading,
      title:'Tournament overlay',message:_slug.isEmpty?'Select a public tournament slug.':_repo==null?'Connect to isolated staging.':_state.error?.message??'Connecting to tournament…',onRetry:_repo!=null&&_slug.isNotEmpty?_load:null,
    )));
    HofMatch? active;
    for(final match in data.matches){if(match.id==data.activeId)active=match;}
    final current=active;
    final live=data.enabled&&data.scene=='match'&&current!=null;
    final msg='TACET_HOF_OVERLAY_FRAME:${live?'match':'bracket'}:${data.matches.length}:${live?data.draft.length:0}';
    if(_state.state==LoadState.ready&&_reported!=msg)WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted||!identical(data,_state.value)||_state.state!=LoadState.ready||_reported==msg)return;
      _reported=msg;debugPrint(msg);
    });
    return SingleChildScrollView(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const TacetEyebrow('Tacet Discords · World Tournament'),
      Text(data.title,textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineMedium),
      if(_state.state==LoadState.failed)const Text('Reconnecting to live updates…',textAlign:TextAlign.center),
      if(data.enabled&&data.scene=='match'&&current!=null) ...[
        Text('${current.label} · Match ${current.order}',textAlign:TextAlign.center),
        if(current.bossIcon.isNotEmpty)Center(child:HofBossIcon(path:current.bossIcon,size:96)),
        Text(current.boss.isEmpty?'Boss selection':current.boss,textAlign:TextAlign.center,style:Theme.of(context).textTheme.titleLarge),
        Text(words(current.phase),textAlign:TextAlign.center),
        LayoutBuilder(builder:(context,c){
          final panels=[HofDraftPanel(draft:data.draft,slot:'a',player:current.a),HofDraftPanel(draft:data.draft,slot:'b',player:current.b)];
          return _landscape&&c.maxWidth>=640?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:panels[0]),const SizedBox(width:12),Expanded(child:panels[1])]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[panels[0],const SizedBox(height:12),panels[1]]);
        }),
      ] else ...[
        const Text('Official bracket',textAlign:TextAlign.center),
        HofBracket(matches:data.matches.where((m)=>m.side!='third_place').toList()),
      ],
    ]));
  })));
}
