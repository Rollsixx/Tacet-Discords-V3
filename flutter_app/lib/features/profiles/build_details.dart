import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/data/api_client.dart';
import '../../core/data/app_data.dart';
import '../../core/data/models.dart';
import '../../design/components.dart';
import '../../design/tacet_theme.dart';
import '../home/home_cards.dart';
import '../home/portrait.dart';
import 'profile_catalog.dart';

String readable(String value)=>value.replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'),(m)=>'${m[1]} ${m[2]}').replaceAllMapped(RegExp(r'([A-Z])([A-Z][a-z])'),(m)=>'${m[1]} ${m[2]}').replaceAll('_',' ').replaceAll('Wishesof','Wishes of');
String statLabel(double? value,{bool percent=false}) {
  if(value==null) return '—';
  return percent?'${(value*100).toStringAsFixed(1)}%':damageLabel(value);
}

const _maxMainStats=<String,Map<String,double>>{
  '1':{'HP':22.8,'ATK':18,'DEF':18},
  '3':{'HP':30,'ATK':30,'DEF':38,'Glacio':30,'Fusion':30,'Electro':30,'Aero':30,'Spectro':30,'Havoc':30,'EnergyRegen':32},
  '4':{'HP':33,'ATK':33,'DEF':41.8,'CritRate':22,'CritDMG':44,'HealingBonus':26},
};
String? referenceMainStat(EchoSlot slot){
  const keys={'Crit. Rate':'CritRate','Crit. DMG':'CritDMG','Energy Regen':'EnergyRegen','Healing Bonus':'HealingBonus'};
  final key=keys[slot.mainStat.value]??slot.mainStat.value.replaceAll(' DMG Bonus','');
  final value=_maxMainStats[slot.cost.value]?[key];
  return value==null?null:'${value.toStringAsFixed(value==value.roundToDouble()?0:1)}%';
}

/// Display-only CV from canonical, explicitly recorded percentage substats.
/// No OCR repair or scoring-engine calculations are performed here.
double recordedCritValue(List<ScanField> fields){
  var result=0.0;
  for(final field in fields){
    final m=RegExp(r'^Crit\. (Rate|DMG)\s+([+]?\d+(?:[.,]\d+)?)\s*%
  const ApprovedCrop({super.key,required this.id,required this.label,this.size=72});
  final String id,label;
  final double size;
  @override
  State<ApprovedCrop> createState()=>_ApprovedCropState();
}
class _ApprovedCropState extends State<ApprovedCrop> {
  AppData? _data;
  CancelToken? _cancel;
  Future<Uint8List>? _image;
  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    final data=AppDataScope.of(context);
    if(!identical(data,_data)){_data=data;_load();}
  }
  @override
  void didUpdateWidget(ApprovedCrop oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.id!=widget.id) _load();
  }
  void _load(){
    _cancel?.cancel();
    final data=_data;
    final cancel=CancelToken();
    _cancel=cancel;
    _image=data?.public.api.approvedImage(widget.id,cancel:cancel);
  }
  @override
  void dispose(){_cancel?.cancel();super.dispose();}
  @override
  Widget build(BuildContext context)=>SizedBox(width:widget.size,height:widget.size,child:FutureBuilder<Uint8List>(
    future:_image,builder:(context,snapshot){
      final bytes=snapshot.data;
      final fallback=Semantics(label:'${widget.label} unavailable',child:const Icon(Icons.image_not_supported_outlined,color:TacetTokens.muted));
      if(bytes==null) return fallback;
      return Image.memory(bytes,fit:BoxFit.contain,semanticLabel:widget.label,errorBuilder:(context,error,stack)=>fallback);
    },
  ));
}

class BuildDetailCard extends StatelessWidget {
  const BuildDetailCard({super.key,required this.build,required this.onClose});
  final BuildSummary build;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context){
    final d=build.details;
    final meta=characters[build.character];
    final weapon=weapons[d.weaponKey];
    final sprite=spritesArt[build.character];
    final splash=splashArt[build.character];
    final sets=<String,int>{};
    for(final identity in d.identities){sets.update(identity.set,(n)=>n+1,ifAbsent:()=>1);}
    return Container(
      key:ValueKey('build-details-${build.id}'),
      decoration:BoxDecoration(
        color:TacetTokens.deep,border:Border.all(color:TacetTokens.borderStrong),borderRadius:BorderRadius.circular(16),
        image:splash==null?null:DecorationImage(image:AssetImage(splash),fit:BoxFit.cover,colorFilter:const ColorFilter.mode(Color(0xe6090b0f),BlendMode.srcOver)),
      ),
      padding:const EdgeInsets.all(14),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const TacetEyebrow('Wuthering Waves · Resonator build'),
        Row(children:[
          Expanded(child:Text(characterName(build.character),style:Theme.of(context).textTheme.headlineMedium)),
          IconButton(onPressed:onClose,tooltip:'Collapse build',icon:const Icon(Icons.close)),
        ]),
        Text('${build.ign} · UID ${build.uid}'),
        Text('Submitted ${build.createdAt}',style:Theme.of(context).textTheme.bodySmall),
        const SizedBox(height:12),
        Wrap(spacing:8,runSpacing:8,children:[
          TacetTag('Current rank: ${build.rank==null?'Unranked':'#${build.rank}'}'),
          TacetTag('Best rank: ${build.bestRank==null?'—':'#${build.bestRank}'}'),
          if(build.bestTop1Days!=null&&build.bestRank==1) TacetTag('Best #1 tenure: ${build.bestTop1Days} days'),
          if(build.rankDays!=null) TacetTag('Current rank: ${build.rankDays} days'),
          if(build.rankMovement!=null&&build.rankMovement!=0) TacetTag('Movement: ${build.rankMovement!>0?'↑':'↓'} ${build.rankMovement!.abs()}'),
        ]),
        const SizedBox(height:12),
        if(build.score==null) Text(d.reason??(d.awaitingRotation?'Awaiting rotation':'This build has no verified ranking score.'),style:const TextStyle(color:TacetTokens.attention)),
        TacetPanel(padding:const EdgeInsets.all(12),child:LayoutBuilder(builder:(context,constraints){
          final art=sprite==null?HomePortrait(name:build.character,size:140):Image.asset(sprite,height:220,fit:BoxFit.contain,errorBuilder:(context,error,stack)=>HomePortrait(name:build.character,size:140));
          final info=Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(meta?.element??'Resonator',style:const TextStyle(color:TacetTokens.accent)),
            const SizedBox(height:8),
            const TacetEyebrow('Equipped weapon'),
            Row(children:[
              if(d.weaponKey=='Lullaby') Image.asset('assets/weapons/Lullaby.png',width:52,height:52)
              else ApprovedCrop(id:'${build.id}-weapon',label:'Equipped weapon',size:52),
              const SizedBox(width:8),
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(d.weapon??weapon?.name??'Not recorded',style:Theme.of(context).textTheme.titleMedium),
                Text([if(weapon!=null) '${weapon.rarity}★',d.weaponType??weapon?.type??meta?.weapon??'Type unavailable'].join(' · ')),
              ])),
            ]),
            const Text('Weapon level and refinement are not captured in profile data.'),
            if(d.benchmarkWeapon!=null) Text('Benchmark weapon: ${readable(d.benchmarkWeapon!)}'),
            const SizedBox(height:12),
            Text('Resonance Chain: ${d.chain==null?'Not recorded':'S${d.chain}'}'),
            Wrap(spacing:6,runSpacing:6,children:[
              for(var n=1;n<=6;n++) TacetTag('S$n',color:d.chain!=null&&n<=d.chain!?TacetTokens.accent:TacetTokens.muted),
            ]),
            const SizedBox(height:10),
            const TacetEyebrow('Skills'),
            Wrap(spacing:8,runSpacing:6,children:[
              for(final entry in const {'Normal':0,'Skill':1,'Forte':2,'Liberation':4,'Intro':3}.entries)
                TacetTag('${entry.key}: ${entry.value<d.talents.length&&d.talents[entry.value]!=null?'${d.talents[entry.value]}/10':'—'}'),
            ]),
          ]);
          return constraints.maxWidth>=620?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:art),const SizedBox(width:16),Expanded(flex:2,child:info)]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[art,info]);
        })),
        const SizedBox(height:12),
        TacetPanel(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const TacetEyebrow('Standardized benchmark stats'),
          const Text('Level 90 · S0 · benchmark weapon R1. Not actual equipped weapon damage.'),
          const SizedBox(height:8),
          Text('Benchmark score: ${build.score==null?'Unranked':build.score!.toStringAsFixed(2)}',style:Theme.of(context).textTheme.titleLarge),
          const SizedBox(height:8),
          if(build.score==null) const Text('Verified benchmark stats unavailable.')
          else Wrap(spacing:8,runSpacing:8,children:[
            for(final entry in const {'HP':'totalHp','ATK':'totalAtk','DEF':'totalDef','Crit. Rate':'totalCritRate','Crit. DMG':'totalCritDMG','Energy Regen':'energyRegen'}.entries)
              TacetTag('${entry.key}: ${statLabel(d.stats[entry.value],percent:entry.value=='totalCritRate'||entry.value=='totalCritDMG'||entry.value=='energyRegen')}'),
            for(final entry in d.stats.entries.where((e)=>e.key.endsWith('DMGBonus')))
              TacetTag('${readable(entry.key)}: ${statLabel(entry.value,percent:true)}'),
          ]),
          const SizedBox(height:12),
          Text('Recorded overall Echo CV: ${build.slots.fold<double>(0,(sum,slot)=>sum+recordedCritValue(slot.substats)).toStringAsFixed(1)}'),
          const TacetEyebrow('Sonata Effects'),
          if(sets.isEmpty) const Text('No server-recognized Sonata identities recorded.')
          else Wrap(spacing:8,runSpacing:8,children:[for(final set in sets.entries) TacetTag('${readable(set.key)} ×${set.value}')]),
        ])),
        const SizedBox(height:16),
        Text('Equipped Echoes',style:Theme.of(context).textTheme.titleLarge),
        const SizedBox(height:8),
        LayoutBuilder(builder:(context,c){
          final count=c.maxWidth>=1050?5:c.maxWidth>=620?3:c.maxWidth>=420?2:1;
          final width=(c.maxWidth-(count-1)*8)/count;
          return Wrap(spacing:8,runSpacing:8,children:[
            for(var i=0;i<build.slots.length;i++) SizedBox(width:width,child:_EchoCard(buildId:build.id,slot:build.slots[i],identity:i<d.identities.length?d.identities[i]:null)),
          ]);
        }),
        const SizedBox(height:8),
        Text('Build ID: ${build.id}',style:Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}

class _EchoCard extends StatelessWidget {
  const _EchoCard({required this.buildId,required this.slot,required this.identity});
  final String buildId;
  final EchoSlot slot;
  final EchoIdentity? identity;
  @override
  Widget build(BuildContext context)=>TacetPanel(padding:const EdgeInsets.all(10),child:Column(
    key:ValueKey('echo-slot-${slot.slot}'),crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Echo ${slot.slot} · ${slot.cost.value} cost',style:Theme.of(context).textTheme.labelLarge),
      Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
        ApprovedCrop(id:'$buildId-${slot.slot}-portrait',label:'Echo ${slot.slot} portrait'),
        ApprovedCrop(id:'$buildId-${slot.slot}-sonata',label:'Echo ${slot.slot} Sonata',size:36),
      ]),
      Text(identity==null?'Identity not recorded':readable(identity!.echo),style:Theme.of(context).textTheme.titleMedium),
      if(identity!=null) Text(readable(identity!.set),style:const TextStyle(color:TacetTokens.accentMuted)),
      const Divider(),
      const TacetEyebrow('Main stat'),
      Text(slot.mainStat.value),
      if(slot.mainStat.raw!=slot.mainStat.value) Text('Corrected · OCR: ${slot.mainStat.raw}',style:Theme.of(context).textTheme.bodySmall),
      const Divider(),
      if(referenceMainStat(slot)!=null) Text('5★ max-level reference: ${referenceMainStat(slot)}',style:Theme.of(context).textTheme.bodySmall),
      Text('Recorded Echo CV: ${recordedCritValue(slot.substats).toStringAsFixed(1)}'),
      const TacetEyebrow('Substats'),
      for(final field in slot.substats) Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(field.value,style:TextStyle(color:field.value.startsWith('Crit. Rate')||field.value.startsWith('Crit. DMG')?TacetTokens.gold:TacetTokens.text)),
        if(field.raw!=field.value) Text('Corrected · OCR: ${field.raw}',style:Theme.of(context).textTheme.bodySmall),
      ])),
    ],
  ));
}
).firstMatch(field.value.trim());
    if(m==null)continue;
    final n=double.tryParse(m[2]!.replaceAll(',','.'));
    if(n!=null&&n.isFinite&&n>0)result+=n*(m[1]=='Rate'?2:1);
  }
  return result;
}

class ApprovedCrop extends StatefulWidget {
  const ApprovedCrop({super.key,required this.id,required this.label,this.size=72});
  final String id,label;
  final double size;
  @override
  State<ApprovedCrop> createState()=>_ApprovedCropState();
}
class _ApprovedCropState extends State<ApprovedCrop> {
  AppData? _data;
  CancelToken? _cancel;
  Future<Uint8List>? _image;
  @override
  void didChangeDependencies(){
    super.didChangeDependencies();
    final data=AppDataScope.of(context);
    if(!identical(data,_data)){_data=data;_load();}
  }
  @override
  void didUpdateWidget(ApprovedCrop oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.id!=widget.id) _load();
  }
  void _load(){
    _cancel?.cancel();
    final data=_data;
    final cancel=CancelToken();
    _cancel=cancel;
    _image=data?.public.api.approvedImage(widget.id,cancel:cancel);
  }
  @override
  void dispose(){_cancel?.cancel();super.dispose();}
  @override
  Widget build(BuildContext context)=>SizedBox(width:widget.size,height:widget.size,child:FutureBuilder<Uint8List>(
    future:_image,builder:(context,snapshot){
      final bytes=snapshot.data;
      final fallback=Semantics(label:'${widget.label} unavailable',child:const Icon(Icons.image_not_supported_outlined,color:TacetTokens.muted));
      if(bytes==null) return fallback;
      return Image.memory(bytes,fit:BoxFit.contain,semanticLabel:widget.label,errorBuilder:(context,error,stack)=>fallback);
    },
  ));
}

class BuildDetailCard extends StatelessWidget {
  const BuildDetailCard({super.key,required this.build,required this.onClose});
  final BuildSummary build;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context){
    final d=build.details;
    final meta=characters[build.character];
    final weapon=weapons[d.weaponKey];
    final sprite=spritesArt[build.character];
    final splash=splashArt[build.character];
    final sets=<String,int>{};
    for(final identity in d.identities){sets.update(identity.set,(n)=>n+1,ifAbsent:()=>1);}
    return Container(
      key:ValueKey('build-details-${build.id}'),
      decoration:BoxDecoration(
        color:TacetTokens.deep,border:Border.all(color:TacetTokens.borderStrong),borderRadius:BorderRadius.circular(16),
        image:splash==null?null:DecorationImage(image:AssetImage(splash),fit:BoxFit.cover,colorFilter:const ColorFilter.mode(Color(0xe6090b0f),BlendMode.srcOver)),
      ),
      padding:const EdgeInsets.all(14),
      child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const TacetEyebrow('Wuthering Waves · Resonator build'),
        Row(children:[
          Expanded(child:Text(characterName(build.character),style:Theme.of(context).textTheme.headlineMedium)),
          IconButton(onPressed:onClose,tooltip:'Collapse build',icon:const Icon(Icons.close)),
        ]),
        Text('${build.ign} · UID ${build.uid}'),
        Text('Submitted ${build.createdAt}',style:Theme.of(context).textTheme.bodySmall),
        const SizedBox(height:12),
        Wrap(spacing:8,runSpacing:8,children:[
          TacetTag('Current rank: ${build.rank==null?'Unranked':'#${build.rank}'}'),
          TacetTag('Best rank: ${build.bestRank==null?'—':'#${build.bestRank}'}'),
          if(build.bestTop1Days!=null&&build.bestRank==1) TacetTag('Best #1 tenure: ${build.bestTop1Days} days'),
          if(build.rankDays!=null) TacetTag('Current rank: ${build.rankDays} days'),
          if(build.rankMovement!=null&&build.rankMovement!=0) TacetTag('Movement: ${build.rankMovement!>0?'↑':'↓'} ${build.rankMovement!.abs()}'),
        ]),
        const SizedBox(height:12),
        if(build.score==null) Text(d.reason??(d.awaitingRotation?'Awaiting rotation':'This build has no verified ranking score.'),style:const TextStyle(color:TacetTokens.attention)),
        TacetPanel(padding:const EdgeInsets.all(12),child:LayoutBuilder(builder:(context,constraints){
          final art=sprite==null?HomePortrait(name:build.character,size:140):Image.asset(sprite,height:220,fit:BoxFit.contain,errorBuilder:(context,error,stack)=>HomePortrait(name:build.character,size:140));
          final info=Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(meta?.element??'Resonator',style:const TextStyle(color:TacetTokens.accent)),
            const SizedBox(height:8),
            const TacetEyebrow('Equipped weapon'),
            Row(children:[
              if(d.weaponKey=='Lullaby') Image.asset('assets/weapons/Lullaby.png',width:52,height:52)
              else ApprovedCrop(id:'${build.id}-weapon',label:'Equipped weapon',size:52),
              const SizedBox(width:8),
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(d.weapon??weapon?.name??'Not recorded',style:Theme.of(context).textTheme.titleMedium),
                Text([if(weapon!=null) '${weapon.rarity}★',d.weaponType??weapon?.type??meta?.weapon??'Type unavailable'].join(' · ')),
              ])),
            ]),
            const Text('Weapon level and refinement are not captured in profile data.'),
            if(d.benchmarkWeapon!=null) Text('Benchmark weapon: ${readable(d.benchmarkWeapon!)}'),
            const SizedBox(height:12),
            Text('Resonance Chain: ${d.chain==null?'Not recorded':'S${d.chain}'}'),
            Wrap(spacing:6,runSpacing:6,children:[
              for(var n=1;n<=6;n++) TacetTag('S$n',color:d.chain!=null&&n<=d.chain!?TacetTokens.accent:TacetTokens.muted),
            ]),
            const SizedBox(height:10),
            const TacetEyebrow('Skills'),
            Wrap(spacing:8,runSpacing:6,children:[
              for(final entry in const {'Normal':0,'Skill':1,'Forte':2,'Liberation':4,'Intro':3}.entries)
                TacetTag('${entry.key}: ${entry.value<d.talents.length&&d.talents[entry.value]!=null?'${d.talents[entry.value]}/10':'—'}'),
            ]),
          ]);
          return constraints.maxWidth>=620?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:art),const SizedBox(width:16),Expanded(flex:2,child:info)]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[art,info]);
        })),
        const SizedBox(height:12),
        TacetPanel(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const TacetEyebrow('Standardized benchmark stats'),
          const Text('Level 90 · S0 · benchmark weapon R1. Not actual equipped weapon damage.'),
          const SizedBox(height:8),
          Text('Benchmark score: ${build.score==null?'Unranked':build.score!.toStringAsFixed(2)}',style:Theme.of(context).textTheme.titleLarge),
          const SizedBox(height:8),
          if(build.score==null) const Text('Verified benchmark stats unavailable.')
          else Wrap(spacing:8,runSpacing:8,children:[
            for(final entry in const {'HP':'totalHp','ATK':'totalAtk','DEF':'totalDef','Crit. Rate':'totalCritRate','Crit. DMG':'totalCritDMG','Energy Regen':'energyRegen'}.entries)
              TacetTag('${entry.key}: ${statLabel(d.stats[entry.value],percent:entry.value=='totalCritRate'||entry.value=='totalCritDMG'||entry.value=='energyRegen')}'),
            for(final entry in d.stats.entries.where((e)=>e.key.endsWith('DMGBonus')))
              TacetTag('${readable(entry.key)}: ${statLabel(entry.value,percent:true)}'),
          ]),
          const SizedBox(height:12),
          const TacetEyebrow('Sonata Effects'),
          if(sets.isEmpty) const Text('No server-recognized Sonata identities recorded.')
          else Wrap(spacing:8,runSpacing:8,children:[for(final set in sets.entries) TacetTag('${readable(set.key)} ×${set.value}')]),
        ])),
        const SizedBox(height:16),
        Text('Equipped Echoes',style:Theme.of(context).textTheme.titleLarge),
        const SizedBox(height:8),
        LayoutBuilder(builder:(context,c){
          final count=c.maxWidth>=1050?5:c.maxWidth>=620?3:c.maxWidth>=420?2:1;
          final width=(c.maxWidth-(count-1)*8)/count;
          return Wrap(spacing:8,runSpacing:8,children:[
            for(var i=0;i<build.slots.length;i++) SizedBox(width:width,child:_EchoCard(buildId:build.id,slot:build.slots[i],identity:i<d.identities.length?d.identities[i]:null)),
          ]);
        }),
        const SizedBox(height:8),
        Text('Build ID: ${build.id}',style:Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}

class _EchoCard extends StatelessWidget {
  const _EchoCard({required this.buildId,required this.slot,required this.identity});
  final String buildId;
  final EchoSlot slot;
  final EchoIdentity? identity;
  @override
  Widget build(BuildContext context)=>TacetPanel(padding:const EdgeInsets.all(10),child:Column(
    key:ValueKey('echo-slot-${slot.slot}'),crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Echo ${slot.slot} · ${slot.cost.value} cost',style:Theme.of(context).textTheme.labelLarge),
      Wrap(spacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
        ApprovedCrop(id:'$buildId-${slot.slot}-portrait',label:'Echo ${slot.slot} portrait'),
        ApprovedCrop(id:'$buildId-${slot.slot}-sonata',label:'Echo ${slot.slot} Sonata',size:36),
      ]),
      Text(identity==null?'Identity not recorded':readable(identity!.echo),style:Theme.of(context).textTheme.titleMedium),
      if(identity!=null) Text(readable(identity!.set),style:const TextStyle(color:TacetTokens.accentMuted)),
      const Divider(),
      const TacetEyebrow('Main stat'),
      Text(slot.mainStat.value),
      if(slot.mainStat.raw!=slot.mainStat.value) Text('Corrected · OCR: ${slot.mainStat.raw}',style:Theme.of(context).textTheme.bodySmall),
      const Divider(),
      const TacetEyebrow('Substats'),
      for(final field in slot.substats) Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(field.value,style:TextStyle(color:field.value.startsWith('Crit. Rate')||field.value.startsWith('Crit. DMG')?TacetTokens.gold:TacetTokens.text)),
        if(field.raw!=field.value) Text('Corrected · OCR: ${field.raw}',style:Theme.of(context).textTheme.bodySmall),
      ])),
    ],
  ));
}
