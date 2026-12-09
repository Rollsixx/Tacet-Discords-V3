import 'package:flutter/material.dart';
import '../../design/tacet_theme.dart';

const _portraits = <String>{
  'Aalto',
  'Aemeath',
  'Augusta',
  'Baizhi',
  'Brant',
  'Buling',
  'Calcharo',
  'Camellya',
  'Cantarella',
  'Carlotta',
  'Cartethyia',
  'Changli',
  'Chisa',
  'Chixia',
  'Ciaccona',
  'Danjin',
  'Denia',
  'Encore',
  'Galbrena',
  'Hiyuki',
  'Hsin',
  'Iuno',
  'Jianxin',
  'Jingran',
  'Jinhsi',
  'Jiyan',
  'Lily',
  'Lingyang',
  'Lucilla',
  'Lucy',
  'Lumi',
  'Lupa',
  'LuukHerssen',
  'Lynae',
  'Mornye',
  'Mortefi',
  'Phoebe',
  'Phrolova',
  'Qingxiao',
  'Qiuyuan',
  'Rebecca',
  'Roccia',
  'Rover',
  'RoverAeroFemale',
  'RoverAeroMale',
  'RoverHavocFemale',
  'RoverHavocMale',
  'RoverSpectroFemale',
  'RoverSpectroMale',
  'Roverelectrofemale',
  'Roverelectromale',
  'Sanhua',
  'Shorekeeper',
  'Sigrika',
  'Suisui',
  'Suoming',
  'Taoqi',
  'Verina',
  'XiangliYao',
  'Yangyang',
  'YangyangXuanling',
  'Yinlin',
  'Youhu',
  'Yuanwu',
  'Zani',
  'Zhezhi',
};

class HomePortrait extends StatelessWidget {
  const HomePortrait({super.key,required this.name,this.monogram,this.size=100});
  final String name;
  final String? monogram;
  final double size;
  @override
  Widget build(BuildContext context) {
    final key = const {'RoverAero','RoverElectro','RoverHavoc','RoverSpectro'}.contains(name) ? 'Rover' : name;
    final fallback = SizedBox(width:size,height:size,child: Center(child: Text(
      monogram ?? String.fromCharCodes(name.runes.take(2)).toUpperCase(),
      style: const TextStyle(color:TacetTokens.accentMuted,fontSize:24,fontWeight:FontWeight.w800),
    )));
    if (!_portraits.contains(key)) return fallback;
    return Image.asset('assets/resonators/$key.png',width:size,height:size,fit:BoxFit.contain,
      semanticLabel:'$name portrait',errorBuilder:(context,error,stack)=>fallback);
  }
}
