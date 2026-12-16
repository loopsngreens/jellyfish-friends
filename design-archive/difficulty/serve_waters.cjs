// Local preview only. Never copy the player's file into web assets.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),http=require('node:http')
const host='127.0.0.1:18799',origin='http://'+host
const base=path.resolve(__dirname,'../../build/waters-app/build/web')
const sandy=fs.readFileSync(path.join(__dirname,'sandy-01.json'),'utf8').replaceAll('\r','')
const grids=[...JSON.parse(sandy).cases,...require('./waters-01.json').cases].map(b=>b.grid)
const hash=data=>crypto.createHash('sha256').update(data).digest('hex')
const version=hash(JSON.stringify(grids)).slice(0,16)
const key='jellyfish-friends.waters-'+version
if(!fs.readFileSync(path.join(base,'main.dart.js'),'utf8').includes(key))throw Error('Rebuild for this catalog')
function initial(){
 if(!process.argv[2])return ''
 const log=JSON.parse(fs.readFileSync(path.join(process.argv[2],'sandy-01-play.json'),'utf8'))
 if(log.id!=='sandy-01-play'||log.digest!==hash(sandy))throw Error('Wrong source')
 const games=Array.from({length:50},()=>[]),visited=[]
 for(const [n,,kind,...args] of log.events){
  const stack=games[n-1]
  if(!stack)throw Error('Invalid number')
  if(kind==='start')visited.push(n-1)
  if(['connect','remove','reset'].includes(kind))stack.push([kind,...args])
  if(kind==='undo'&&!stack.pop())throw Error('Unexpected undo')
 }
 const value=JSON.stringify({version:3,games,visited,tutorialSeen:true})
 return 'if(localStorage.getItem('+JSON.stringify(key)+')===null)localStorage.setItem('+JSON.stringify(key)+','+JSON.stringify(value)+');'
}
const seed=initial()
const types={'.js':'text/javascript','.json':'application/json','.html':'text/html;charset=utf-8','.wasm':'application/wasm','.webp':'image/webp','.ttf':'font/ttf','.otf':'font/otf','.png':'image/png','.mjs':'text/javascript'}
const files=new Map()
function register(dir){
 for(const e of fs.readdirSync(dir,{withFileTypes:true})){
  const file=path.join(dir,e.name)
  if(e.isDirectory())register(file)
  if(e.isFile()&&!file.endsWith('.map'))files.set('/'+path.relative(base,file).split(path.sep).join('/'),file)
 }
}
register(base)
http.createServer((req,res)=>{
 const fail=code=>{res.writeHead(code);res.end()}
 if(req.headers.host!==host || (req.headers.origin&&req.headers.origin!==origin))return fail(403)
 if(!['GET','HEAD'].includes(req.method))return fail(405)
 let name
 try{name=decodeURIComponent(new URL(req.url,origin).pathname)}catch{return fail(400)}
 if(name==='/')name='/index.html'
 const file=files.get(name)
 if(!file)return fail(404)
 const init=name==='/waters-start.js'
 if(init && req.headers['sec-fetch-site']!=='same-origin')return fail(403)
 res.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream','Cache-Control':'no-store','Cross-Origin-Resource-Policy':'same-origin','X-Frame-Options':'DENY','X-Content-Type-Options':'nosniff'})
 if(init)return res.end(seed)
 fs.createReadStream(file).on('error',()=>res.destroy()).pipe(res)
}).listen(18799,'127.0.0.1',()=>console.log(origin,version))
