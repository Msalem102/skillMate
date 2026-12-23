import assert from 'node:assert/strict'
import { once } from 'node:events'
import fs from 'node:fs'
import { createServer } from 'node:net'
import { tmpdir } from 'node:os'
import path from 'node:path'
import test from 'node:test'
import { withDatabase } from './local_db.mjs'

test('a fresh database uses portable messages and keeps multilingual text',async t=>{
  const root=fs.mkdtempSync(path.join(tmpdir(),'SkillMate review '))
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}))
  await withDatabase({root,test:true},async db=>{
    const client=db.getPgClient()
    await client.connect()
    try {
      const text='Öğrenci · مهارة · 🎸'
      const result=await client.query(
        "select current_setting('lc_messages') as locale, current_setting('server_encoding') as encoding, $1::text as sample",
        [text])
      assert.deepEqual(result.rows[0],{locale:'C',encoding:'UTF8',sample:text})
    } finally { await client.end() }
  })
  assert.deepEqual(fs.readdirSync(root),[])
})

for (const stage of ['initialization','startup']) {
  test(stage+' failure removes only the current test directory',async t=>{
    const root=fs.mkdtempSync(path.join(tmpdir(),'skillmate-db-check-'))
    t.after(()=>fs.rmSync(root,{recursive:true,force:true}))
    // Stand-ins for the persistent demo and a different test in progress.
    for (const name of ['db','password','test-other']) fs.writeFileSync(path.join(root,name),name)
    const options={root,test:true}
    if (stage==='initialization') {
      options.initdbFlags=['--invalid-test-option']
    } else {
      const occupied=createServer()
      occupied.listen(0,'127.0.0.1')
      await once(occupied,'listening')
      t.after(()=>occupied.close())
      options.port=occupied.address().port
    }
    await assert.rejects(withDatabase(options,()=>assert.fail('Unexpected startup')),
      new RegExp('PostgreSQL '+stage+'.*failed'))
    assert.deepEqual(fs.readdirSync(root).sort(),['db','password','test-other'])
    for (const name of fs.readdirSync(root)) assert.equal(fs.readFileSync(path.join(root,name),'utf8'),name)
  })
}
