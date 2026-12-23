// Development only. A test owns just its unique directory and PostgreSQL process.
import EmbeddedPostgres from 'embedded-postgres'
import { randomBytes } from 'node:crypto'
import { once } from 'node:events'
import fs from 'node:fs'
import { createServer } from 'node:net'
import path from 'node:path'

async function reservePort() {
  const socket = createServer()
  socket.listen(0, '127.0.0.1')
  await once(socket, 'listening')
  return socket
}

export async function withDatabase({root, test, initdbFlags=[], port}, work) {
  fs.mkdirSync(root, {recursive:true, mode:0o700})
  const dir = test ? fs.mkdtempSync(path.join(root,'test-')) : root
  let db, reservation, started=false, stage='preparation'
  let interrupted=false
  const interrupt=()=>{interrupted=true}
  if (!test) process.once('SIGINT',interrupt)
  try {
    const file = path.join(dir,'password')
    if (!fs.existsSync(file)) fs.writeFileSync(file,randomBytes(24).toString('hex'),{mode:0o600})
    const password = fs.readFileSync(file,'utf8')
    const databaseDir = path.join(dir,'db')
    if (test && port == null) {
      reservation = await reservePort()
      port = reservation.address().port
    }
    port ??= 55538
    db = new EmbeddedPostgres({
      databaseDir,port,user:'postgres',password,authMethod:'scram-sha-256',persistent:true,
      // embedded-postgres sets --lc-messages=en_US.UTF-8 separately. Minimal
      // Linux installs may only have C, even when --locale=C is supplied.
      initdbFlags:['--encoding=UTF8','--locale=C','--lc-messages=C',...initdbFlags],
      postgresFlags:['-h','127.0.0.1','-k',''],
      onLog:msg=>{
        // The outage check and Ctrl+C deliberately close connected clients.
        if ((test || interrupted) && /FATAL: +terminating connection due to administrator command/.test(msg)) return
        if (/fatal/i.test(msg)) console.error(msg)
      }
    })
    stage='initialization'
    if (!fs.existsSync(path.join(databaseDir,'PG_VERSION'))) {
      // The package leaves its temporary password file on failed initdb.
      const previous = process.env.TMPDIR
      try {
        if (test) process.env.TMPDIR=dir
        await db.initialise()
      } finally {
        if (previous == null) delete process.env.TMPDIR
        else process.env.TMPDIR=previous
      }
    }
    stage='startup on port '+port
    reservation?.close()
    reservation=undefined
    await db.start()
    started=true
    return await work(db,{PGPORT:String(port),PGPASSWORD:password})
  } catch (error) {
    if (started) throw error
    throw new Error('PostgreSQL '+stage+' failed', {cause:error})
  } finally {
    if (!test) process.off('SIGINT',interrupt)
    reservation?.close()
    // start() rejects on process close. stop() waits for a future exit event.
    if (started) await db.stop()
    if (test) fs.rmSync(dir,{recursive:true,force:true})
  }
}
