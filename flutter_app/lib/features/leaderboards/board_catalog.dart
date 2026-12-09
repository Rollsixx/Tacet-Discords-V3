// Source: src/lib/resonators.ts and src/lib/leaderboards/metrics.mjs at d2f6bafdb4f52bc9614704dde16db5737cb60844.
class BoardCharacter {
  const BoardCharacter(this.key,this.name,this.element,this.weapon,this.patch,this.release,this.damage);
  final String key,name,element,weapon,patch,release,damage;
}
const boardCharacters=<String,BoardCharacter>{
  'Carlotta':BoardCharacter('Carlotta','Carlotta','Glacio','Pistols','2.0','2025-01-02','resonanceSkillDMGBonus'),
  'Cartethyia':BoardCharacter('Cartethyia','Cartethyia','Aero','Sword','2.4','2025-06-12','basicAttackDMGBonus'),
  'Aemeath':BoardCharacter('Aemeath','Aemeath','Fusion','Sword','3.1','2026-02-05','resonanceLiberationDMGBonus'),
  'Hiyuki':BoardCharacter('Hiyuki','Hiyuki','Glacio','Sword','3.3','2026-04-30','resonanceLiberationDMGBonus'),
  'Chisa':BoardCharacter('Chisa','Chisa','Havoc','Broadblade','2.8','2025-11-20','resonanceLiberationDMGBonus'),
  'Suoming':BoardCharacter('Suoming','Suoming','Electro','Sword','3.7','','basicAttackDMGBonus'),
  'Jingran':BoardCharacter('Jingran','Jingran','Fusion','Broadblade','3.6','','heavyAttackDMGBonus'),
  'Hsin':BoardCharacter('Hsin','Hsin','Electro','Rectifier','3.7','','resonanceSkillDMGBonus'),
  'Qingxiao':BoardCharacter('Qingxiao','Qingxiao','Aero','Sword','3.6','','heavyAttackDMGBonus'),
  'Suisui':BoardCharacter('Suisui','Suisui','Glacio','Rectifier','3.5','','basicAttackDMGBonus'),
  'Lucy':BoardCharacter('Lucy','Lucy','Spectro','Pistols','3.4','','heavyAttackDMGBonus'),
  'Lucilla':BoardCharacter('Lucilla','Lucilla','Glacio','Rectifier','3.4','','basicAttackDMGBonus'),
  'Rebecca':BoardCharacter('Rebecca','Rebecca','Electro','Pistols','3.4','','basicAttackDMGBonus'),
  'Denia':BoardCharacter('Denia','Denia','Fusion','Rectifier','3.3','','resonanceLiberationDMGBonus'),
  'Sigrika':BoardCharacter('Sigrika','Sigrika','Aero','Gauntlets','3.2','','resonanceLiberationDMGBonus'),
  'YangyangXuanling':BoardCharacter('YangyangXuanling','Yangyang: Xuanling','Havoc','Sword','3.5','','heavyAttackDMGBonus'),
  'LuukHerssen':BoardCharacter('LuukHerssen','Luuk Herssen','Spectro','Gauntlets','3.1','','basicAttackDMGBonus'),
  'Mornye':BoardCharacter('Mornye','Mornye','Fusion','Broadblade','3.0','','resonanceLiberationDMGBonus'),
  'Lynae':BoardCharacter('Lynae','Lynae','Spectro','Pistols','3.0','','basicAttackDMGBonus'),
  'Qiuyuan':BoardCharacter('Qiuyuan','Qiuyuan','Aero','Sword','2.7','','heavyAttackDMGBonus'),
  'Galbrena':BoardCharacter('Galbrena','Galbrena','Fusion','Pistols','2.7','','heavyAttackDMGBonus'),
  'Iuno':BoardCharacter('Iuno','Iuno','Aero','Gauntlets','2.6','','resonanceLiberationDMGBonus'),
  'Augusta':BoardCharacter('Augusta','Augusta','Electro','Broadblade','2.6','','heavyAttackDMGBonus'),
  'Phrolova':BoardCharacter('Phrolova','Phrolova','Havoc','Rectifier','2.5','','resonanceSkillDMGBonus'),
  'Lupa':BoardCharacter('Lupa','Lupa','Fusion','Broadblade','2.4','','resonanceLiberationDMGBonus'),
  'Zani':BoardCharacter('Zani','Zani','Spectro','Gauntlets','2.3','','heavyAttackDMGBonus'),
  'Ciaccona':BoardCharacter('Ciaccona','Ciaccona','Aero','Pistols','2.3','','resonanceLiberationDMGBonus'),
  'Cantarella':BoardCharacter('Cantarella','Cantarella','Havoc','Rectifier','2.2','','resonanceSkillDMGBonus'),
  'Phoebe':BoardCharacter('Phoebe','Phoebe','Spectro','Rectifier','2.1','','heavyAttackDMGBonus'),
  'Brant':BoardCharacter('Brant','Brant','Fusion','Sword','2.1','','basicAttackDMGBonus'),
  'Roccia':BoardCharacter('Roccia','Roccia','Havoc','Gauntlets','2.0','','heavyAttackDMGBonus'),
  'Shorekeeper':BoardCharacter('Shorekeeper','Shorekeeper','Spectro','Rectifier','1.3','','resonanceLiberationDMGBonus'),
  'Zhezhi':BoardCharacter('Zhezhi','Zhezhi','Glacio','Rectifier','1.2','','basicAttackDMGBonus'),
  'Changli':BoardCharacter('Changli','Changli','Fusion','Sword','1.1','','resonanceSkillDMGBonus'),
  'XiangliYao':BoardCharacter('XiangliYao','Xiangli Yao','Electro','Gauntlets','1.2','','resonanceLiberationDMGBonus'),
  'Jinhsi':BoardCharacter('Jinhsi','Jinhsi','Spectro','Broadblade','1.1','','resonanceSkillDMGBonus'),
  'Yinlin':BoardCharacter('Yinlin','Yinlin','Electro','Rectifier','1.0','','resonanceSkillDMGBonus'),
  'Camellya':BoardCharacter('Camellya','Camellya','Havoc','Sword','1.4','','basicAttackDMGBonus'),
  'Jiyan':BoardCharacter('Jiyan','Jiyan','Aero','Broadblade','1.0','','heavyAttackDMGBonus'),
  'Aalto':BoardCharacter('Aalto','Aalto','Aero','Pistols','1.0','','basicAttackDMGBonus'),
  'Baizhi':BoardCharacter('Baizhi','Baizhi','Glacio','Rectifier','1.0','','resonanceSkillDMGBonus'),
  'Buling':BoardCharacter('Buling','Buling','Electro','Rectifier','2.8','','resonanceLiberationDMGBonus'),
  'Calcharo':BoardCharacter('Calcharo','Calcharo','Electro','Broadblade','1.0','','resonanceLiberationDMGBonus'),
  'Chixia':BoardCharacter('Chixia','Chixia','Fusion','Pistols','1.0','','resonanceSkillDMGBonus'),
  'Danjin':BoardCharacter('Danjin','Danjin','Havoc','Sword','1.0','','heavyAttackDMGBonus'),
  'Encore':BoardCharacter('Encore','Encore','Fusion','Rectifier','1.0','','basicAttackDMGBonus'),
  'Jianxin':BoardCharacter('Jianxin','Jianxin','Aero','Gauntlets','1.0','','heavyAttackDMGBonus'),
  'Lily':BoardCharacter('Lily','Lily','Spectro','Pistols','3.8','2026-11-12','heavyAttackDMGBonus'),
  'Lingyang':BoardCharacter('Lingyang','Lingyang','Glacio','Gauntlets','1.0','','basicAttackDMGBonus'),
  'Lumi':BoardCharacter('Lumi','Lumi','Electro','Broadblade','1.4','','resonanceSkillDMGBonus'),
  'Mortefi':BoardCharacter('Mortefi','Mortefi','Fusion','Pistols','1.0','','resonanceLiberationDMGBonus'),
  'RoverAero':BoardCharacter('RoverAero','Rover: Aero','Aero','Sword','2.2','','resonanceSkillDMGBonus'),
  'RoverElectro':BoardCharacter('RoverElectro','Rover: Electro','Electro','Sword','3.5','','resonanceSkillDMGBonus'),
  'RoverHavoc':BoardCharacter('RoverHavoc','Rover: Havoc','Havoc','Sword','1.0','','resonanceLiberationDMGBonus'),
  'RoverSpectro':BoardCharacter('RoverSpectro','Rover: Spectro','Spectro','Sword','1.0','','resonanceSkillDMGBonus'),
  'Sanhua':BoardCharacter('Sanhua','Sanhua','Glacio','Sword','1.0','','heavyAttackDMGBonus'),
  'Taoqi':BoardCharacter('Taoqi','Taoqi','Havoc','Broadblade','1.0','','heavyAttackDMGBonus'),
  'Verina':BoardCharacter('Verina','Verina','Spectro','Rectifier','1.0','','resonanceLiberationDMGBonus'),
  'Yangyang':BoardCharacter('Yangyang','Yangyang','Aero','Sword','1.0','','resonanceLiberationDMGBonus'),
  'Youhu':BoardCharacter('Youhu','Youhu','Glacio','Gauntlets','1.3','','resonanceSkillDMGBonus'),
  'Yuanwu':BoardCharacter('Yuanwu','Yuanwu','Electro','Gauntlets','1.0','','resonanceSkillDMGBonus'),
};
const _variants=<String,String>{
  'RoverAeroFemale':'RoverAero',
  'RoverAeroMale':'RoverAero',
  'Roverelectrofemale':'RoverElectro',
  'Roverelectromale':'RoverElectro',
  'RoverHavocFemale':'RoverHavoc',
  'RoverHavocMale':'RoverHavoc',
  'RoverSpectroFemale':'RoverSpectro',
  'RoverSpectroMale':'RoverSpectro',
};
String boardKey(String value)=>_variants[value]??value;
int comparePatch(String a,String b){
  final x=a.split('.').map(int.parse).toList(),y=b.split('.').map(int.parse).toList();
  final major=x.first.compareTo(y.first);
  return major!=0?major:x.last.compareTo(y.last);
}
List<BoardCharacter> matchingBoards({String era='All',String element='All',String query=''}) {
  final q=query.trim().toLowerCase();
  return boardCharacters.values.where((b)=>(era=='All'||b.patch.split('.').first==era)&&(element=='All'||b.element==element)&&'${b.name} ${b.element} ${b.patch}'.toLowerCase().contains(q)).toList()
    ..sort((a,b){
      final version=comparePatch(a.patch,b.patch);
      if(version!=0)return version;
      final date=(a.release.isEmpty?'9999':a.release).compareTo(b.release.isEmpty?'9999':b.release);
      return date!=0?date:a.name.compareTo(b.name);
    });
}
class BoardMetric {
  const BoardMetric(this.label,this.icon,this.percent);
  final String label,icon;
  final bool percent;
}
const boardMetrics=<String,BoardMetric>{
  'atk':BoardMetric('ATK','atk.webp',false),
  'hp':BoardMetric('HP','hp.webp',false),
  'def':BoardMetric('DEF','def.webp',false),
  'energyRegen':BoardMetric('Energy Regen','energyregen.webp',true),
  'totalCritRate':BoardMetric('Crit. Rate','critrate.webp',true),
  'totalCritDMG':BoardMetric('Crit. DMG','critdamage.webp',true),
  'aero':BoardMetric('Aero DMG','aero.webp',true),
  'glacio':BoardMetric('Glacio DMG','glacio.webp',true),
  'fusion':BoardMetric('Fusion DMG','fusion.webp',true),
  'electro':BoardMetric('Electro DMG','electro.webp',true),
  'havoc':BoardMetric('Havoc DMG','havoc.webp',true),
  'spectro':BoardMetric('Spectro DMG','spectro.webp',true),
  'basicAttackDMGBonus':BoardMetric('Basic ATK','basicatkdmgbonus.webp',true),
  'heavyAttackDMGBonus':BoardMetric('Heavy ATK','heavyatkdmgbonus.webp',true),
  'resonanceSkillDMGBonus':BoardMetric('RES. Skill','skilldmgbonus.webp',true),
  'resonanceLiberationDMGBonus':BoardMetric('RES. Lib','liberationdmgbonus.webp',true),
  'healingBonus':BoardMetric('Healing Bonus','healingbonus.webp',true),
};
List<String> defaultMetrics(BoardCharacter b)=>['atk',b.element.toLowerCase(),'energyRegen',b.damage];
String metricValue(Map<String,double> stats,String key){
  final field=switch(key){'atk'=>'totalAtk','hp'=>'totalHp','def'=>'totalDef',_=>key};
  final value=stats[field];
  if(value==null||!value.isFinite)return '—';
  if(!boardMetrics[key]!.percent)return value.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_)=>',');
  final fraction=const {'energyRegen','totalCritRate','totalCritDMG','healingBonus'}.contains(key)||value.abs()<=2;
  final normalized=fraction?value*100:value;
  final formatted=normalized.toStringAsFixed(1);
  return '${formatted.endsWith('.0')?formatted.substring(0,formatted.length-2):formatted}%';
}
