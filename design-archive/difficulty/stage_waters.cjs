// Applies to the private staging tree only. Fail if the main game has changed.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto')
module.exports=function stageWaters(dst,release){
function edit(file,changes){
 const target=path.join(dst,file)
 let source=fs.readFileSync(target,'utf8').replaceAll('\r','')
 for(const [before,after] of changes){
   const updated=source.replace(before,after)
   if(updated===source)throw Error('Review '+file+' '+before)
   source=updated
 }
 fs.writeFileSync(target,source)
}
const grids=['sandy-01','waters-01'].flatMap(name=>require('./'+name+'.json').cases.map(x=>x.grid))
if(grids.length!==250 || new Set(grids).size!==250)throw Error('Invalid catalog')
const version=crypto.createHash('sha256').update(JSON.stringify(grids)).digest('hex').slice(0,16)
const sets=['sandyCove','seaGlass','coralGarden','silkFjord','amberForest']
const tables=sets.map((name,i)=>'const _'+name+'Boards = <List<String>>'+JSON.stringify(grids.slice(i*50,i*50+50).map(g=>g.split('/')))+';')
edit('lib/levels.dart',[
 [/const _sandyCoveBoards = \[[\s\S]+$/,tables.join('\n')+'\n'],
 ['  );\n\n  const LevelPack',`  ),
  silkFjord('Шёлковый фьорд', OceanBackdrop.silkFjord, 'silk-fjord', _silkFjordBoards, 'silk-fjord', [1,2,3,4,5]),
  amberForest('Янтарный лес', OceanBackdrop.amberForest, 'amber-forest', _amberForestBoards, 'amber-forest', [1,2,3,4,5]);

  const LevelPack`],
 ["'assets/backgrounds/start-", "index>=3 ? 'assets/level_picker/$_startArtwork-${wide ? \"wide\" : \"portrait\"}.webp' : 'assets/backgrounds/start-"],
 ["'assets/level_picker/$name-", "'assets/level_picker/${index>=3 ? _backgroundPrefix : name}-"]
])
edit('lib/level_picker.dart',[
 ['final depths = mode == GameMode.depths;', 'final depths = mode == GameMode.depths;\n      if ((depths || study != null) && pack.index>=3) continue;'],
 ['LevelPack.coralGarden => (gardenStart, games!.length),', '$&\n              _ => throw StateError("Unknown depth pack"),'],
 ['background: pack.backdrop.image,', "background: pack.index>=3 ? AssetImage(_PreviewBay.values[pack.index-3].image('picker')) : pack.backdrop.image,"],
 ['shellPrefix: pack.name,', 'shellPrefix: pack.index>=3 ? _packArt(pack).id : pack.name,'],
 ['(LevelPack.values.length + bay.index)', '(3 + bay.index)'],
 ['if (study == null)\n                    for (final bay', 'if (study == null && mode == GameMode.depths)\n                    for (final bay'],
 ['LevelPack.sandyCove => const _TankArt(', 'LevelPack.silkFjord => _PreviewBay.silk.art,\n  LevelPack.amberForest => _PreviewBay.amber.art,\n  $&']
])
edit('lib/victory_panel.dart', [['final (tint, ink) = switch (pack) {',`$&
      LevelPack.silkFjord => (const Color(0xffbec5e3), const Color(0xff384576)),
      LevelPack.amberForest => (const Color(0xffe4c48d), const Color(0xff503015)),`]])
edit('lib/ocean_board.dart', [["AssetImage('assets/backgrounds/$file')", "index < 2 ? AssetImage('assets/level_picker/$_asset-picker.webp') : AssetImage('assets/backgrounds/$file')"]])
edit('lib/progress_storage_web.dart', [["'jellyfish-friends.progress.v1'", "'jellyfish-friends.waters-"+version+"'"]])
edit('lib/tutorial_progress_web.dart', [["'jellyfish-friends.tutorial-seen'", "'jellyfish-friends.waters-tutorial-"+version+"'"]])
if(!release){
edit('web/index.html', [['<script src="flutter_bootstrap.js"', '<script src="waters-start.js"></script>\n  $&']])
fs.writeFileSync(path.join(dst,'web/waters-start.js'),'// Local server may provide a one-time import.\n')
}
console.log('Waters version',version)
}
