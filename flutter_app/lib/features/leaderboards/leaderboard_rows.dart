import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/models.dart';
import '../../design/components.dart';
import '../../design/tacet_theme.dart';
import '../home/home_cards.dart';
import '../home/portrait.dart';
import '../profiles/build_details.dart';
import 'board_catalog.dart';

String _cv(BuildSummary b)=>b.slots.fold<double>(0,(sum,slot)=>sum+recordedCritValue(slot.substats)).toStringAsFixed(1);
String _sets(BuildSummary b){
  final groups=<String,int>{};
  for(final item in b.details.identities){groups.update(item.set,(v)=>v+1,ifAbsent:()=>1);}
  return groups.isEmpty?'—':groups.entries.map((e)=>'${readable(e.key)} ×${e.value}').join('\n');
}
Widget _rank(BuildSummary b)=>Wrap(spacing:4,runSpacing:4,crossAxisAlignment:WrapCrossAlignment.center,children:[
  if(b.rank!=null) HomeRank(b.rank!) else const Text('—'),
  if(b.rank==1&&b.rankDays!=null) Text('${b.rankDays}d'),
  if(b.rankNewSince!=null) Tooltip(message:'New since ${b.rankNewSince}',child:const TacetTag('NEW')),
  if(b.rankTrackingSince!=null&&b.rankHasHistory==false&&b.rankNewSince==null) const TacetTag('Tracking'),
  if(b.rankMovement!=null&&b.rankMovement!=0) Tooltip(
    message:'${b.rankMovement!>0?'Up':'Down'} ${b.rankMovement!.abs()} places since ${b.rankMovementSince??'latest update'}',
    child:Text('${b.rankMovement!>0?'↑':'↓'} ${b.rankMovement!.abs()}',style:TextStyle(color:b.rankMovement!>0?TacetTokens.success:TacetTokens.error)),
  ),
]);
Widget _player(BuildContext context,BuildSummary b,VoidCallback toggle)=>TextButton(
  key:ValueKey('leaderboard-player-${b.id}'),onPressed:toggle,
  child:Row(mainAxisSize:MainAxisSize.min,children:[
    HomePortrait(name:b.avatarCharacter??b.character,size:38),
    const SizedBox(width:8),
    Flexible(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(b.ign,maxLines:2,overflow:TextOverflow.ellipsis),Text(b.uid,style:Theme.of(context).textTheme.bodySmall),
    ])),
  ]),
);
class LeaderboardRows extends StatelessWidget {
  const LeaderboardRows({super.key,required this.rows,required this.metrics,required this.expanded,required this.onToggle});
  final List<BuildSummary> rows;
  final List<String> metrics;
  final String? expanded;
  final ValueChanged<String> onToggle;
  @override
  Widget build(BuildContext context)=>LayoutBuilder(builder:(context,c){
    final desktop=c.maxWidth>=720;
    if(!desktop)return Column(key:const ValueKey('leaderboard-mobile'),crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      for(final b in rows) ...[
        TacetPanel(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Wrap(spacing:8,runSpacing:6,crossAxisAlignment:WrapCrossAlignment.center,children:[_rank(b),Text('Score: ${b.score==null?'—':damageLabel(b.score!)}',style:const TextStyle(color:TacetTokens.accent,fontWeight:FontWeight.w700))]),
          Align(alignment:Alignment.centerLeft,child:_player(context,b,()=>onToggle(b.id))),
          TextButton(onPressed:()=>context.go(homeRoute('/profiles',{'uid':b.uid,'build':b.id})),child:const Text('Open player build →')),
        ])),
        if(expanded==b.id) BuildDetailCard(build:b,onClose:()=>onToggle(b.id)),
        const SizedBox(height:8),
      ],
    ]);
    return Column(key:const ValueKey('leaderboard-desktop'),crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Text('Scroll horizontally to see every metric. Select a player to inspect their Echoes.'),
      SingleChildScrollView(scrollDirection:Axis.horizontal,primary:false,child:DataTable(
        columnSpacing:18,dataRowMinHeight:78,dataRowMaxHeight:148,sortColumnIndex:9,sortAscending:false,
        columns:[
          const DataColumn(label:Text('#')),
          const DataColumn(label:Text('Player')),
          const DataColumn(label:Text('Sonatas')),
          const DataColumn(label:Text('Crit. Rate / DMG')),
          const DataColumn(label:Text('Recorded Echo CV'),numeric:true),
          for(final key in metrics) DataColumn(label:Row(children:[
            Image.asset('assets/stat-icons/${boardMetrics[key]!.icon}',width:17,height:17,errorBuilder:(context,error,stack)=>const SizedBox(width:17)),
            const SizedBox(width:4),Text(boardMetrics[key]!.label),
          ]),numeric:true),
          const DataColumn(label:Text('Score'),numeric:true),
        ],
        rows:[
          for(final b in rows) DataRow(cells:[
            DataCell(SizedBox(width:105,child:_rank(b))),
            DataCell(SizedBox(width:190,child:_player(context,b,()=>onToggle(b.id)))),
            DataCell(SizedBox(width:145,child:Text(_sets(b),maxLines:4,overflow:TextOverflow.ellipsis))),
            DataCell(Text('${metricValue(b.details.stats,'totalCritRate')} / ${metricValue(b.details.stats,'totalCritDMG')}')),
            DataCell(Text(_cv(b))),
            for(final key in metrics) DataCell(Text(metricValue(b.details.stats,key))),
            DataCell(Text(b.score==null?'—':damageLabel(b.score!),style:const TextStyle(color:TacetTokens.accent,fontWeight:FontWeight.w700))),
          ]),
        ],
      )),
      for(final b in rows.where((b)=>b.id==expanded)) ...[
        const SizedBox(height:12),
        TextButton(onPressed:()=>context.go(homeRoute('/profiles',{'uid':b.uid,'build':b.id})),child:const Text('Open player build →')),
        BuildDetailCard(build:b,onClose:()=>onToggle(b.id)),
      ],
    ]);
  });
}
