// Development only. Spawn the native PostgreSQL bundled for this OS.
import EmbeddedPostgres from 'embedded-postgres'
import { randomBytes } from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'
import { spawn } from 'node:child_process'
import { fileURLToPath } from 'node:url'
process.chdir(fileURLToPath(new URL('..',import.meta.url)))
const ui = process.argv.includes('--ui-test')
const test = ui || process.argv.includes('--test')
const root = path.resolve('.local')
fs.mkdirSync(root, {recursive:true,mode:0o700})
const dir = test ? fs.mkdtempSync(path.join(root,'test-')) : root
const file = path.join(dir,'password')
if(!fs.existsSync(file))fs.writeFileSync(file,randomBytes(24).toString('hex'),{mode:0o600})
const password=fs.readFileSync(file,'utf8')
const databaseDir=path.join(dir,'db'),port=test?55539:55538
const db=new EmbeddedPostgres({databaseDir,port,user:'postgres',password,
 authMethod:'scram-sha-256',persistent:true,initdbFlags:['--encoding=UTF8','--locale=C'],
 postgresFlags:['-h','127.0.0.1','-k',''],onLog:msg=>{if(/fatal/i.test(msg))console.error(msg)}})
if(!fs.existsSync(path.join(databaseDir,'PG_VERSION')))await db.initialise()
await db.start()
try {
 if(test&&!ui) {
   const {checkPilot}=await import('./check_pilot.mjs')
   await checkPilot(db)
 }
 const client=db.getPgClient()
 await client.connect()
 try {
  await client.query('begin')
  for(const script of fs.readdirSync('sql').filter(s=>s.endsWith('.sql')).sort()){
   await client.query(fs.readFileSync('sql/'+script,'utf8'))
  }
  await client.query('commit')
  console.log('Local PostgreSQL ready',port)
 } finally {await client.end()}
 const child=spawn('dart',['run',test&&!ui?'bin/check.dart':'bin/demo.dart'],{stdio:'inherit',env:{...process.env,PORT:ui?'8788':'8787',PGPORT:String(port),PGPASSWORD:password}})
 const done = new Promise(resolve=>child.on('exit',code=>resolve(code??1)))
 if(ui){
  try{
   for(let tries=0; tries<50; tries++){
    if(await fetch('http://127.0.0.1:8788/').then(r=>r.ok).catch(()=>false)) break
    await new Promise(r=>setTimeout(r,200))
   }
   const smoke=spawn(process.execPath,['../tool/exchange.cjs'],{stdio:'inherit'})
   process.exitCode=await new Promise(resolve=>smoke.on('exit',code=>resolve(code??1)))
  }finally{child.kill();await done}
 }else {
   const code=await done
   if(test && code!==0)throw new Error('Dart checks failed with exit code '+code)
   process.exitCode=code
 }
} finally {
 await db.stop()
 if(test)fs.rmSync(dir,{recursive:true})
}
