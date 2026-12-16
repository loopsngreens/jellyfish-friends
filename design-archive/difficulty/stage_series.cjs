// Generate a private Flutter project. Only runtime sources and approved art.
const fs = require('node:fs'), path = require('node:path');
const amberPairs=process.argv.includes('--amber-pairs');
const release=process.argv.includes('--release');
const waters=release || process.argv.includes('--waters');
const localFaces=waters || amberPairs || process.argv.includes('--local-faces');
const root = path.resolve(__dirname,'../..'), dst=path.join(root,release?'build/waters-release':waters?'build/waters-app':amberPairs?'build/pairs-amber':localFaces?'build/bays-five':'build/series-app');
const read = file=>fs.readFileSync(path.join(root,file),'utf8').replaceAll('\r','');
function save(file,data){
  const out=path.join(dst,file);
  fs.mkdirSync(path.dirname(out),{recursive:true});
  fs.writeFileSync(out,data);
}
function copy(file){fs.cpSync(path.join(root,file),path.join(dst,file),{recursive:true});}
for(const f of ['lib','web','pubspec.lock']) copy(f);
const dir='design-archive/difficulty/';
if(!release){
copy(dir+'selection/series_app_test.dart');
copy(dir+'selection/navigation_test.dart');
copy(dir+'selection/analysis.dart');
for(const f of ['boards','pilot','portrait_boards','wide_boards','zoom_boards','questions','rating_guide','series','series_01',
  ...['main','screen','dialogs','history','zoom','recorder','series_history','series_store','question_codes','series_main','series_recorder','themes'].map(f=>'study/'+f)]) copy(dir+f+'.dart');
}
let spec=read('pubspec.yaml');
if(release) spec=spec.replace(/^version: .+$/m,'version: 0.3.1+3');
for (const [,file] of spec.matchAll(/^ +- (?:asset: )?(assets\/.+)$/gm)) copy(file);
function adapt(file,changes){
  let s=read(file);
  for(const [from,to] of changes){
    const out=s.replace(from,to);
    if(out===s) throw Error(file+' needs review: '+from);
    s=out;
  }
  save(file,s);
}
let assets='';
for(const [bay,style] of [['silk-fjord','silk'],['amber-forest','amber']]){
  function art(name,target){
    const file='assets/'+target+'.webp';
    const localSilk=localFaces && target.startsWith('faces/silk-');
    save(file,fs.readFileSync(localSilk
      ? path.join(root,'design-archive/bay-faces/silk','silk-'+name+'.webp')
      : path.join(root,'design-archive',bay,'art',name+'.webp')));
    assets+='    - '+file+'\n';
  }
  for(const n of ['picker','closed','ajar','open']) art(n,'level_picker/'+bay+'-'+n);
  for(const n of ['sad','calm','confused','joyful']) art(n,'faces/'+style+'-'+n);
  for(const n of ['dome','tentacle','compact']) art(n,'jellyfish/'+bay+'-'+n);
  for(const [i,n] of ['dawn','stems','meadow','shade','evening'].entries()) art(n,'design/pack-backgrounds/'+bay+'-0'+(i+1));
}
save('pubspec.yaml',spec.replace('  assets:\n','  assets:\n'+assets));
adapt('lib/ocean_board.dart',[
 ...localFaces?[]:[
   ['    _JellyFaceStyle.ceramic,', '    _JellyFaceStyle.puppet,'],
   ['    _JellyFaceStyle.lagoon,', '    _JellyFaceStyle.glass,'],
   ['    _JellyFaceStyle.honey,', '    _JellyFaceStyle.paper,'],
 ],
 ['Size get size => switch (this) {', '$&\n    silk => const Size('+(localFaces?'100,70':'55,33')+'),'],
 ['  paper;', '  paper, silk, amber;'],
 ['  sunnyCove(', "  silkFjord('silk-fjord',70,.50,.56,.60,Color(0xffbefdfb),Color(0xff384576),_JellyFaceStyle.silk),\n  amberForest('amber-forest',70,.515,.55,.63,Color(0xfffff0af),Color(0xff256461),_JellyFaceStyle.amber),\n  sunnyCove("],
]);
const silk='OceanBackdrop.silkFjord', amber='OceanBackdrop.amberForest';
adapt('lib/ocean_motion.dart',[
 ['OceanBackdrop.sunnyCove => .63',silk+' => .63, '+amber+' => .68, OceanBackdrop.sunnyCove => .63'],
 ['? 15.0 : 17.0','? 15.0 : backdrop == '+amber+' ? 8.0 : 17.0'],
 ['_JellyFaceStyle.paper => .32,', '$& _JellyFaceStyle.amber => .353,'+(localFaces?'':' _JellyFaceStyle.silk => .423,')],
 ['    // These sprites', (localFaces?`    (_JellyFaceStyle.silk, JellyEmotion.calm) => (280, const Rect.fromLTRB(57,134,188,201), const Rect.fromLTRB(216,137,344,201)),
    (_JellyFaceStyle.silk, JellyEmotion.sad) => (280, const Rect.fromLTRB(57,135,187,204), const Rect.fromLTRB(213,136,343,205)),
    (_JellyFaceStyle.silk, JellyEmotion.confused) => (280, const Rect.fromLTRB(58,140,187,206), const Rect.fromLTRB(217,131,344,204)),`
 :`    (_JellyFaceStyle.silk, JellyEmotion.calm) => (79, const Rect.fromLTRB(10,19,86,62), const Rect.fromLTRB(103,19,172,62)),
    (_JellyFaceStyle.silk, JellyEmotion.sad) => (80, const Rect.fromLTRB(10,26,86,61), const Rect.fromLTRB(103,26,170,61)),
    (_JellyFaceStyle.silk, JellyEmotion.confused) => (91, const Rect.fromLTRB(10,33,87,66), const Rect.fromLTRB(107,28,165,65)),`)+`
    (_JellyFaceStyle.amber, JellyEmotion.calm) => (106, const Rect.fromLTRB(1,28,79,80), const Rect.fromLTRB(113,28,189,80)),
    (_JellyFaceStyle.amber, JellyEmotion.sad) => (114, const Rect.fromLTRB(1,30,83,86), const Rect.fromLTRB(112,30,189,86)),
    (_JellyFaceStyle.amber, JellyEmotion.confused) => (110, const Rect.fromLTRB(1,36,81,89), const Rect.fromLTRB(111,41,189,89)),
    // These sprites`],
 ['OceanBackdrop.sunnyCove => const',amber+' => const [.55,.61,.60,.42,.30,.55], '+silk+' || OceanBackdrop.sunnyCove => const'],
]);
function layer(theme,file){
  return 'if(backdrop == '+theme+'){\n'+read('design-archive/'+file+'.txt')+'\n}\n';
}
adapt('lib/ocean_connections.dart',[
 ['OceanBackdrop.sunnyCove => joint',silk+' || '+amber+' => joint, OceanBackdrop.sunnyCove => joint'],
 ['case OceanBackdrop.sunnyCove:', 'case '+silk+': case '+amber+': case OceanBackdrop.sunnyCove:'],
 ['OceanBackdrop.sunnyCove => 3.28',amber+' => 1.2, '+silk+' || OceanBackdrop.sunnyCove => 3.28'],
 ['OceanBackdrop.sunnyCove => _sandy',amber+' => _acrossRows(const [.5,.5]), '+silk+' || OceanBackdrop.sunnyCove => _sandy'],
 ['    final rows = _TextureSection.forBackdrop(backdrop);',layer(silk,'silk-fjord/ribbon')+layer(amber,'amber-forest/ribbon')+'$&'],
 ['    final gleam =',layer(silk,'silk-fjord/twist')+layer(amber,'amber-forest/sprout')+'$&'],
]);
if(localFaces && !release) adapt(dir+'selection/series_app_test.dart',[
  ["'puppet', 'glass', 'paper'", "'ceramic', 'lagoon', 'honey'"],
]);
console.log('Prepared '+dst);

if(amberPairs) {
  adapt(dir+'six/main.dart',[
    ['sandy-cove-02.webp','amber-forest-03.webp'],
    ['OceanBackdrop.sunnyCove','OceanBackdrop.amberForest'],
    ['JellyMark(size: 82, free: 0)', 'JellyMark(size: 82, free: 0, backdrop: OceanBackdrop.amberForest)'],
    ['0xff163e46','0xff503015'],
    ['0xff11665d','0xff256461'],
    ['0xffd8f3ee','0xffe4c48d'],
    ["'Двенадцать полей'", "'Янтарный лес'"],
  ])
}

if(waters) require('./stage_waters.cjs')(dst,release);
