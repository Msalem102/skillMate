import fs from 'node:fs'
import path from 'node:path'
import { spawn } from 'node:child_process'
import { once } from 'node:events'
import { createInterface } from 'node:readline'
import { fileURLToPath } from 'node:url'
import { withDatabase } from './local_db.mjs'

process.chdir(fileURLToPath(new URL('..',import.meta.url)))
const ui = process.argv.includes('--ui-test')
const test = ui || process.argv.includes('--test')

async function run(command,args,env) {
  const child=spawn(command,args,{stdio:'inherit',env})
  const [code,signal]=await once(child,'exit')
  // Ctrl+C is the documented way to end the interactive local demo.
  if (!test && signal==='SIGINT') return
  if (code!==0) throw new Error(args.join(' ')+' failed: '+(signal??code))
}

// Let Dart bind its own free HTTP port, including when two test runs overlap.
async function withDemo(env,work) {
  const child=spawn('dart',['run','bin/demo.dart',...(ui ? [] : ['--rpc-only'])],{
    stdio:['ignore','pipe','inherit'],env:{...env,PORT:'0'}
  })
  const done=once(child,'exit')
  const lines=createInterface({input:child.stdout})
  try {
    const url=await Promise.race([
      once(lines,'line').then(([line])=>line.match(/^Open (http:\/\/127\.0\.0\.1:\d+\/)/)?.[1]),
      done.then(()=>null)
    ])
    if (!url) throw new Error('Demo server failed to start')
    await work(url)
  } finally {
    lines.close()
    child.kill()
    await done
  }
}

async function launch(db,connection) {
  const env={...process.env,...connection}
  if (test&&!ui) {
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
    console.log('Local PostgreSQL ready',connection.PGPORT)
  } finally {await client.end()}

  if (ui) {
    await withDemo(env,url=>run(process.execPath,['../tool/exchange.cjs',new URL(url).port],process.env))
  } else if (test) {
    await run('dart',['run','bin/check.dart'],env)
    const {checkDemo}=await import('./check_pilot.mjs')
    await withDemo(env,url=>checkDemo(url,db))
  } else {
    await run('dart',['run','bin/demo.dart'],{...env,PORT:'8787'})
  }
}

try {
  await withDatabase({root:path.resolve('.local'),test},launch)
} catch (error) {
  console.error(error)
  process.exit(1)
}
