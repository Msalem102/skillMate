// Invoked only by --test inside the disposable cluster. Never connect to a hosted URL.
import assert from 'node:assert/strict'
import { request } from 'node:http'
import { crc32 } from 'node:zlib'
import { randomUUID } from 'node:crypto'
import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'

const sql = name => readFileSync('sql/' + name + '.sql', 'utf8')
const user = n => '00000000-0000-4000-8000-00000000000' + n
const pass = label => console.log('PASS ' + label)
const png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='
const listing = {title:'Guitar lessons',description:'Learn to play',category:'Music',
  wanted:'',modes:['hours'],minutes:60,price:0,images:[png]}
const proposal = {title:listing.title,mode:'hours',minutes:60,description:'Easy chords',
  approve:true,deadline_at:'2099-12-31T23:30:00.000Z',place:'Online'}

function helpers(c) {
  const rows = async (s,args) => (await c.query(s,args)).rows
  const scalar = async (s,args) => Object.values((await rows(s,args))[0])[0]
  async function rpc(n,action,payload={}) {
    await c.query('begin')
    try {
      await c.query('set local role authenticated')
      await c.query("select set_config('request.jwt.claim.sub',$1,true)",[user(n)])
      const result = await scalar('select public.skillmate($1,$2::jsonb)', [action,payload])
      await c.query('commit')
      return result
    } catch (e) {
      await c.query('rollback')
      throw e
    }
  }
  const write = (n,action,args) => rpc(n,action,{key:randomUUID(),...args})
  return {rows,scalar,rpc,write}
}

async function baseline(c) {
  return helpers(c).scalar(`select jsonb_build_object(
    'wallets',(select jsonb_agg(w order by owner) from sm.wallets w),
    'deals',(select jsonb_agg(to_jsonb(d)-'sync_xid' order by id) from sm.deals d),
    'terms',(select jsonb_agg(jsonb_strip_nulls(to_jsonb(t)) order by deal,revision) from sm.terms t),
    'ledger',(select jsonb_agg(to_jsonb(m)-'sync_xid' order by id) from sm.movements m),
    'chats',(select jsonb_agg(to_jsonb(m)-'sync_xid' order by id) from sm.messages m),
    'offers',(select jsonb_agg(to_jsonb(o)-'sync_xid' order by id) from sm.offers o),
    'profiles',(select jsonb_agg(to_jsonb(p)-'sync_xid'-'auth_id' order by id) from sm.profiles p))`)
}

export async function checkPilot(db) {
  const cloud = execFileSync('sh',['tool/cloud.sh'],{encoding:'utf8'})
  assert.doesNotMatch(cloud,/create schema if not exists auth|fixture[0-9]|insert into auth.users/i)
  const admin = db.getPgClient()
  await admin.connect()
  const use = async (name,fn) => {
    const c = db.getPgClient(name)
    await c.connect()
    try { return await fn(c) } finally { await c.end() }
  }
  try {
    await admin.query('create database pre_upgrade')
    const before = await use('pre_upgrade',async c=>{
      await c.query(sql('00_demo_identity')+sql('10_data')+sql('90_demo'))
      await c.query(`insert into sm.receipts values ($1,gen_random_uuid(),'legacy','true')`,[user(1)])
      return baseline(c)
    })
    // PostgreSQL template copies include the schema, data, sequences and privileges.
    await admin.query('create database test_backup template pre_upgrade')
    await admin.query('create database restored template test_backup')
    await use('restored',async c=>{
      assert.deepEqual(await baseline(c),before)
      await assert.rejects(c.query(cloud.replace('commit;', 'select 1/0; commit;')),/division by zero/)
      await c.query('rollback')
      assert.equal(await helpers(c).scalar("select to_regclass('sm.upgrades')"),null)
      assert.deepEqual(await baseline(c),before)
      pass('a restored pre-upgrade copy matches the original and a failed upgrade rolls back')
    })
    let reference
    for (const anon of [false,true]) {
      if (anon) await admin.query('create role anon nologin')
      for (const fresh of [true,false]) {
        const name = fresh ? (anon?'fresh_anon':'fresh') : (anon?'restored':'pre_upgrade')
        if (fresh) await admin.query('create database '+name)
        await use(name,async c=>{
          const {scalar,rpc} = helpers(c)
          if (fresh) await c.query(sql('00_demo_identity'))
          if (anon) await c.query('alter default privileges in schema public grant execute on functions to anon')
          await c.query(cloud)
          if (fresh) await c.query(sql('90_demo'))
          if (anon) {
            assert.equal(await scalar("select has_function_privilege('anon','public.skillmate(text,jsonb)','execute')"),false)
            await c.query('grant execute on function public.skillmate(text,jsonb) to anon')
          }
          const versions = await scalar("select jsonb_agg(u order by version) from sm.upgrades u")
          assert.deepEqual(versions.map(v=>v.version),[1,2,3,4,5])
          await c.query(cloud)
          assert.deepEqual(await scalar("select jsonb_agg(u order by version) from sm.upgrades u"),versions)
          if (anon) {
            await c.query('set role anon')
            await assert.rejects(c.query("select public.skillmate('state')"),/permission denied/)
            await c.query('reset role')
          }
          assert.equal((await rpc(1,'state')).wallet.available,90)
          assert.equal(await scalar("select has_function_privilege('authenticated','sm.manage_account(uuid,text,text)','execute')"),false)
          assert.equal(await scalar("select count(*)::int from pg_tables where schemaname='sm' and not rowsecurity"),0)
          const shape = await scalar(`select jsonb_agg(array[table_name,column_name,data_type] order by table_name,column_name)
            from information_schema.columns where table_schema='sm'`)
          reference ??= shape
          assert.deepEqual(shape,reference)
          if (!fresh) {
            assert.deepEqual(await baseline(c),before)
            assert.equal(await scalar("select count(*)::int from sm.receipts where recorded_at is not null"),1)
          }
          pass((fresh?'fresh':'upgrade')+' installer and repeat run '+(anon?'with':'without')+' anon')
        })
      }
    }
    await use('pre_upgrade',checkBookmarksAndReads)
    await use('fresh_anon',checkRules)
    await use('restored',c=>use('restored',second=>checkPages(c,second)))
    await use('fresh',checkAccounts)
  } finally { await admin.end() }
}

async function checkBookmarksAndReads(c) {
  const {rows,rpc,write}=helpers(c)
  const [deal]=(await rpc(1,'state')).deals
  const id=deal.offer
  const save=(n,value)=>write(n,'save',{id,value})
  await save(1,true)
  await save(3,true)
  const before=await rpc(3,'state',{version:2})
  assert.deepEqual(before.saved,[id])
  const refresh=({generation,since})=>rpc(3,'state',{version:2,generation,since})
  await write(2,'archive',{id,revision:1})
  const hidden=await refresh(before)
  assert.notEqual(hidden.generation,before.generation)
  assert(!hidden.offers.some(o=>o.id===id))
  assert.equal(hidden.saved,null)
  assert.equal((await rpc(3,'state')).saved,null)
  assert.equal((await rpc(1,'state')).saved,null)
  await assert.rejects(save(4,true),/unavailable/)
  await save(1,false)
  assert.deepEqual((await rpc(1,'state')).deals,[deal])
  pass('archive hides saved IDs, blocks new saves and allows removal without losing deal history')
  await write(2,'restore',{id,revision:2})
  const restored=await refresh(hidden)
  assert.equal(restored.generation,hidden.generation)
  assert.deepEqual(restored.saved,[id])
  assert.deepEqual((await rpc(3,'state')).saved,[id])
  assert.equal((await refresh(restored)).saved,null)
  for(const n of [1,4]) assert.equal((await rpc(n,'state')).saved,null)
  pass('restore returns only retained bookmarks on both full and incremental refresh')

  // sync_xid changes on EVERY write, including a rewrite of an unchanged seen flag.
  const thread=()=>rows('select id,seen,sync_xid from sm.messages where deal=$1 order by id',[deal.id])
  await write(1,'message',{id:deal.id,body:'My own unread message'})
  await write(2,'message',{id:deal.id,body:'Read up to here'})
  await write(2,'message',{id:deal.id,body:'Still unread'})
  const original=await thread()
  const ack={id:deal.id,through:original.at(-2).id}
  await assert.rejects(write(3,'seen',ack),/unavailable/)
  await write(1,'seen',ack)
  const first=await thread()
  assert.deepEqual(first.map(m=>m.seen),[true,true,true,false,true,false])
  assert.deepEqual(first.filter((m,i)=>m.sync_xid!==original[i].sync_xid).map(m=>m.id),
    [original[2].id,ack.through])
  await write(1,'seen',ack) // write generates a fresh operation key
  assert.deepEqual(await thread(),first)
  pass('read changes only eligible incoming messages and a fresh repeat rewrites zero rows')
}

async function checkRules(c) {
  const {scalar,rpc,write} = helpers(c)
  const id = await write(2,'offer',listing)
  const read = () => rpc(1,'samples',{id})
  assert.deepEqual(await read(),[png])
  await assert.rejects(c.query('insert into sm.samples values($1,1,$2)',[id,'YQ=='.repeat(5)]),/encoding/)
  const wide = Buffer.from(png,'base64')
  wide.writeUInt32BE(951,16)
  const tall = Buffer.from(png,'base64')
  tall.writeUInt32BE(951,20)
  for (const b of [wide,tall]) b.writeUInt32BE(crc32(b.subarray(12,29)),29)
  const damaged = Buffer.from(png,'base64')
  damaged[45] ^= 1
  for (const bad of ['YQ=='.repeat(5),Buffer.from('A string of plain text').toString('base64'),
    wide.toString('base64'),tall.toString('base64'),Buffer.alloc(400001).toString('base64'),
    damaged.toString('base64'),png.slice(0,-12),null]) {
    await assert.rejects(write(2,'offer',{...listing,id,revision:1,images:[png,bad]}),/image|PNG/i)
    assert.deepEqual(await read(),[png])
  }
  await assert.rejects(write(2,'offer',{...listing,id,revision:1,images:Array(5).fill(png)}),/four/)
  assert.equal(await scalar('select revision from sm.offers where id=$1',[id]),1)
  pass('valid PNG, padding, text, dimensions, truncation, decoded size and atomic gallery replacement')
  await c.query('insert into auth.users values($1,$2,now())',[user(7),'fixture7@example.test'])
  assert.deepEqual(await rpc(7,'state'),{me:user(7)})
  await assert.rejects(rpc(7,'samples',{id}),/profile/)
  await assert.rejects(rpc(7,'profile_photo',{id}),/profile/)
  await assert.rejects(rpc(7,'thread',{id}),/profile/)
  await assert.rejects(write(2,'offer',{...listing,modes:['hours','hours']}),/distinct/)
  await assert.rejects(write(2,'offer',{...listing,modes:['swap'],wanted:' \t\n'}),/skill in return/)
  await assert.rejects(write(2,'profile',{name:' \t ',department:'Math',year:'2'}),/check constraint/)
  const draft={...proposal,offer:id}
  const count=()=>scalar('select count(*)::int from sm.deals')
  const before=await count()
  for (const deadline_at of [undefined,null,'Friday','2099-02-29T12:00:00Z',
    '2099-12-31T23:30:00','2099-12-31T24:00:00Z','2020-01-01T12:00:00Z']) {
    await assert.rejects(write(1,'request',{...draft,deadline:'Friday',deadline_at}),/deadline/)
  }
  assert.equal(await count(),before)
  pass('missing, ambiguous, invalid and past deadlines leave no partial requests')
  const deal = await write(1,'request',{...draft,deadline:'Ignore this text'})
  const readDeal=async n=>(await rpc(n,'state',{version:2})).deals.find(d=>d.id===deal)
  for (const n of [1,2]) {
    const {terms}=await readDeal(n)
    assert.equal(new Date(terms.deadline_at).toISOString(),proposal.deadline_at)
    assert.equal(terms.deadline,'31 Dec 2099 23:30 UTC')
  }
  await assert.rejects(write(2,'revise',{...draft,id:deal,revision:1,deadline_at:'2000-01-01T00:00:00Z'}),/future deadline/)
  assert.equal((await readDeal(1)).revision,1)
  assert.deepEqual((await readDeal(1)).agreed,[user(1)])
  pass('both students receive the same instant and a bad revision preserves approvals')
  const message = body=>write(1,'message',{id:deal,body})
  await message(' \t'+'a'.repeat(1200)+'\n ')
  assert.equal(await scalar('select body from sm.messages where deal=$1',[deal]),'a'.repeat(1200))
  await assert.rejects(message(' \t\r\n'),/check constraint/)
  await assert.rejects(message('a'.repeat(1201)),/check constraint/)
  pass('normalized 1200-character message, whitespace, 1201 characters, duplicate methods and empty swaps')
  const ref = {id:deal,revision:1}
  await write(2,'agree',ref)
  await write(2,'finish',ref)
  await write(1,'finish',ref)
  await write(1,'review',{...ref,score:5,body:'  Great!  '})
  for (const version of [1,2]) {
    for (const n of [1,2,3]) {
      const state = await rpc(n,'state',{version})
      const [review] = state.reviews
      const keys = ['author','target','score','created','body']
      if(n!==3) keys.push('deal')
      if(version===2) keys.push('id')
      assert.deepEqual(Object.keys(review).sort(),keys.sort())
      assert.equal(review.body,'Great!')
      assert.equal(review.deal,n===3?undefined:deal)
      if(n===3) assert(!JSON.stringify(state).includes(deal))
    }
  }
  pass('both state formats protect private deal IDs and require a profile for media')
  for (const [n,category,maximum,op,args] of [
    [2,'new offers',20,'offer',{...listing,images:[]}],
    [2,'images',40,'offer',{...listing,id,revision:1,images:[png,png]}],
    [1,'requests',60,'request',{...proposal,offer:id}],
    [1,'messages',60,'message',{id:deal,body:'Last message'}],
  ]) {
    const amount = category==='images'?2:1
    await c.query(`insert into sm.usage_windows values($1,$2,now(),$3)
      on conflict(actor,category) do update set used=excluded.used,started=now()`,[user(n),category,maximum-amount])
    const key=randomUUID()
    const result=await write(n,op,{...args,key})
    assert.equal(await write(n,op,{...args,key}),result)
    const next = category==='images'?{...args,revision:2,images:[png]}:args
    await assert.rejects(write(n,op,next),new RegExp(category))
    assert.equal(await scalar('select used from sm.usage_windows where actor=$1 and category=$2',[user(n),category]),maximum)
    await c.query("update sm.usage_windows set started=now()-interval '2 days' where actor=$1 and category=$2",[user(n),category])
  }
  await message('New window')
  await c.query(readFileSync('tool/review_pilot.sql','utf8'))
  assert.equal(await scalar("select count(*)::int from sm.messages where body='Last message'"),1)
  pass('offers, requests, images and messages enforce quotas after retry lookup and reset by window')
  const full=maximumPng()
  assert.equal(await scalar('select sm.image_size($1)',[full]),400000)
  await c.query(`insert into sm.samples(offer,slot,data)
    select id,i,$1 from sm.offers cross join generate_series(0,3) i where owner=$2`,[full,user(3)])
  for(let i=0;i<4;i++) await write(3,'offer',{...listing,images:Array(4).fill(full)})
  await assert.rejects(write(3,'offer',listing),/8 MB/)
  pass('four exact 400 KB images per gallery and the 8 MB portfolio cap')

  const stale={...listing,modes:['paid'],price:4350,wanted:'Guitar swap',images:[]}
  const paid=await write(4,'offer',stale)
  assert.equal(await scalar('select wanted from sm.offers where id=$1',[paid]),'')
  await write(4,'offer',{...stale,id:paid,revision:1,modes:['swap']})
  assert.equal((await rpc(5,'state')).offers.find(o=>o.id===paid).wanted,stale.wanted)
  await write(4,'offer',{...stale,id:paid,revision:2})
  assert.equal(await scalar('select wanted from sm.offers where id=$1',[paid]),'')
  // Simulate a row written by a previous installation.
  await c.query('alter table sm.offers disable trigger normalize')
  try {
    await c.query('update sm.offers set wanted=$2 where id=$1',[paid,stale.wanted])
  } finally { await c.query('alter table sm.offers enable trigger normalize') }
  for (const version of [1,2]) {
    assert.equal((await rpc(5,'state',{version})).offers.find(o=>o.id===paid).wanted,'')
  }
  pass('non-swap offers discard hidden text and both response versions hide legacy values')
}

async function checkPages(c,second) {
  const {scalar,rows,write,rpc}=helpers(c)
  const id=await scalar('select id from sm.deals limit 1')
  await c.query(`insert into sm.messages(deal,author,body)
    select $1,$2,repeat('m',100) from generate_series(1,1000)`,[id,user(2)])
  await c.query(`insert into sm.offers(owner,title,description,category,modes,minutes)
    select $1,'Course '||i,'Test course','Other','{free}',60 from generate_series(1,90) i`,[user(2)])
  const initial=await rpc(1,'state',{version:2})
  assert.equal(initial.messages.length,40)
  assert.equal(initial.offers.length,40)
  assert(JSON.stringify(initial).length<60000)
  const prior=await rpc(1,'state')
  assert.equal(prior.messages.length,1003)
  const sync={version:2,generation:initial.generation,since:initial.since}
  const offers=[...initial.offers]
  while (offers.length<97) {
    const page=await rpc(1,'state',{version:2,generation:initial.generation,before:{offers:offers.at(-1).id}})
    assert(page.offers?.length)
    offers.push(...page.offers)
  }
  assert.equal(new Set(offers.map(o=>o.id)).size,97)
  await write(1,'message',{id,body:'Newest'})
  const patch=await rpc(1,'state',sync)
  assert.deepEqual(patch.messages.map(m=>m.body),['Newest'])
  assert.equal(patch.offers,null)
  assert.equal((await rpc(1,'state',{...sync,since:patch.since})).messages,null)
  const seen=[...initial.messages]
  while(true) {
    const page=await rpc(1,'thread',{id,before:seen.at(-1).id})
    if(!page.length) break
    seen.push(...page)
  }
  assert.deepEqual(seen.map(m=>m.id),prior.messages.map(m=>m.id).reverse())
  assert.deepEqual(await rpc(3,'thread',{id}),[])
  assert.equal((await rows('select * from sm.messages where deal=$1',[id])).length,1004)
  pass('bounded discovery, 1003 chat rows without gaps, one new message and private thread access')
  await second.query('begin')
  await second.query("insert into sm.messages(deal,author,body) values($1,$2,'Late commit')",[id,user(1)])
  const during=await rpc(1,'state',{...sync,since:patch.since})
  await second.query('commit')
  const later=await rpc(1,'state',{...sync,since:during.since})
  assert.deepEqual(later.messages.map(m=>m.body),['Late commit'])
  const pub=await write(2,'offer',listing)
  const visible=await rpc(1,'state',{...sync,since:later.since})
  assert(visible.offers.some(o=>o.id===pub))
  await write(2,'archive',{id:pub,revision:1})
  const hidden=await rpc(1,'state',{...sync,since:visible.since})
  assert.notEqual(hidden.generation,visible.generation)
  assert(!hidden.offers.some(o=>o.id===pub))
  pass('late commits survive overlapping reads and hiding a listing invalidates the previous cache')
}

async function checkAccounts(c) {
  const {scalar,write,rpc}=helpers(c)
  const manage=(n,op)=>c.query("select sm.manage_account($1,$2,'Fixture review')",[user(n),op])
  await c.query('insert into auth.users values($1,$2,now())',[user(7),'fixture7@example.test'])
  const fields={name:'Unused student',department:'Math',year:'2'}
  const save=args=>write(7,'profile_with_photo',{...fields,...args})
  const read=id=>rpc(1,'profile_photo',{id})
  const profile=state=>state.profiles.find(p=>p.id===user(7))
  await save({photo:png,owner:user(1)})
  const initial=await rpc(1,'state',{version:2})
  const firstPhoto=profile(initial).photo_id
  assert(firstPhoto)
  assert.equal(initial.profiles.find(p=>p.id===user(1)).photo_id,null)
  assert(!JSON.stringify(initial).includes(png))
  assert.deepEqual(await read(firstPhoto),{data:png})
  await write(7,'profile',{...fields,bio:'Updated'})
  await assert.rejects(save({photo_id:firstPhoto,photo:'broken image'}),/encoding/)
  assert.equal(profile(await rpc(1,'state')).bio,'Updated')
  assert.deepEqual(await read(firstPhoto),{data:png})
  pass('profile creation, owner isolation, separate picture fetch and rollback on invalid data')
  const replacement='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII='
  await save({photo_id:firstPhoto,photo:replacement})
  const changed=await rpc(1,'state',{version:2,generation:initial.generation,since:initial.since})
  const secondPhoto=profile(changed).photo_id
  assert.notEqual(secondPhoto,firstPhoto)
  assert.deepEqual(await read(firstPhoto),{data:null})
  await assert.rejects(save({photo_id:firstPhoto,photo:null}),/picture changed/)
  assert.deepEqual(await read(secondPhoto),{data:replacement})
  await save({photo_id:secondPhoto,photo:null})
  assert.equal(profile(await rpc(1,'state',{version:2,generation:changed.generation,since:changed.since})).photo_id,null)
  assert.deepEqual(await read(secondPhoto),{data:null})
  pass('replacement and removal sync to another student and stale drafts cannot remove a newer picture')
  await save({photo:png})
  const lastPhoto=profile(await rpc(1,'state')).photo_id
  await write(7,'request_closure',{})
  await manage(7,'suspend')
  await assert.rejects(rpc(7,'state'),/suspended/)
  await assert.rejects(rpc(7,'profile_photo',{id:lastPhoto}),/suspended/)
  await manage(7,'reinstate')
  assert.equal((await rpc(7,'state')).me,user(7))
  await manage(7,'close')
  assert.deepEqual(await read(lastPhoto),{data:null})
  assert.equal(profile(await rpc(1,'state')).photo_id,null)
  pass('account closure deletes the profile picture')
  await c.query('delete from auth.users where id=$1',[user(7)])
  assert.equal(await scalar('select name from sm.profiles where id=$1',[user(7)]),'Former student')
  pass('an unused profile can close and release its Auth reference')
  const id=await write(2,'offer',listing)
  const first={id:await write(1,'request',{...proposal,offer:id,minutes:20}),revision:1}
  await write(2,'agree',first)
  await write(1,'finish',first)
  await write(2,'finish',first)
  const active={id:await write(1,'request',{...proposal,offer:id}),revision:1}
  await write(2,'agree',active)
  const swap=await write(1,'request',{...proposal,offer:'10000000-0000-4000-8000-000000000001',
    title:'Poster & Logo Design',mode:'swap',give:'Drum lessons'})
  await write(2,'agree',{id:swap,revision:1})
  const ticket=await write(1,'report',{subject:user(2),reason:'Example report'})
  assert(!JSON.stringify(await rpc(2,'state')).includes('Example report'))
  await c.query("select sm.review_report($1,'Suspend pending review')",[ticket])
  await manage(2,'suspend')
  await c.query(readFileSync('tool/review_pilot.sql','utf8'))
  await assert.rejects(c.query(`select sm.cancel_restricted_deal($1,id,updated,'No delivery')
    from sm.deals where id=$2`,[user(2),active.id]),/non-credit/)
  await c.query(`select sm.cancel_restricted_deal($1,id,updated,'Confirmed cancellation')
    from sm.deals where id=$2`,[user(2),swap])
  assert.equal(await scalar('select status from sm.deals where id=$1',[swap]),'cancelled')
  await assert.rejects(rpc(2,'state'),/suspended/)
  assert.deepEqual(await rpc(1,'samples',{id}),[])
  await assert.rejects(manage(2,'close'),/Resolve active/)
  assert.equal((await rpc(1,'state')).wallet.held,60)
  await c.query(`select sm.resolve_hold(id,updated,'release','Reviewer','No delivery') from sm.deals where id=$1`,[active.id])
  const before=await rpc(1,'state',{version:2})
  assert.equal(before.deals.find(d=>d.id===first.id).peer_closed,false)
  const draft={...first,score:5,body:'Delayed public review'}
  await manage(2,'close')
  await assert.rejects(write(2,'profile',{name:'Back',year:'2',department:'Math'}),/closed/)
  await c.query('delete from auth.users where id=$1',[user(2)])
  assert.equal(await scalar('select count(*)::int from sm.samples where offer=$1',[id]),0)
  assert.equal(await scalar('select status from sm.deals where id=$1',[first.id]),'completed')
  assert.equal(await scalar('select sum(held+available)::int from sm.wallets'),90)
  assert.equal((await rpc(1,'state')).wallet.available,70)
  pass('private reporting, suspension, supervised release, closed identity and retained ledger')
  const after=await rpc(1,'state',{version:2,generation:before.generation,since:before.since})
  assert.notEqual(after.generation,before.generation)
  for (const state of [after,await rpc(1,'state')]) {
    assert.equal(state.deals.find(d=>d.id===first.id).peer_closed,true)
    assert.equal(state.deals.find(d=>d.id===first.id).terms.deadline_at,null)
  }
  await assert.rejects(write(1,'message',{id:first.id,body:'Delayed message'}),/account is closed/)
  await assert.rejects(write(1,'review',draft),/account is closed/)
  assert.equal(await scalar('select count(*)::int from sm.messages where deal=$1',[first.id]),0)
  assert.equal((await rpc(3,'state',{version:2})).reviews,null)
  await write(1,'report',{subject:user(2),reason:'Report after closure'})
  pass('closure disables messages and new public reviews while retaining reporting and history')
}

function maximumPng() {
  // A legal private ancillary PNG chunk makes an exact 400,000-byte fixture.
  const tiny=Buffer.from(png,'base64')
  const extra=Buffer.alloc(400000-tiny.length)
  extra.writeUInt32BE(extra.length-12,0)
  extra.write('skIl',4)
  extra.writeUInt32BE(crc32(extra.subarray(4,-4)),extra.length-4)
  return Buffer.concat([tiny.subarray(0,33),extra,tiny.subarray(33)]).toString('base64')
}

// Run last, against the disposable cluster only.
export async function checkDemo(url,db) {
  const endpoint=url+'rpc'
  const headers={'content-type':'application/json'}
  async function post(body,status,contentHeaders=headers) {
    const response=await fetch(endpoint,{method:'POST',headers:contentHeaders,
      body:typeof body==='string'?body:JSON.stringify(body),signal:AbortSignal.timeout(15000)})
    assert.equal(response.status,status)
    assert.match(response.headers.get('content-type'),/^application\/json/)
    const json=await response.json()
    if(status!==200) assert.equal(typeof json.error,'string')
    return json
  }
  const read={student:2,action:'state',payload:{}}
  await post(read,400,{'content-type':'broken'})
  for(const body of ['{','null',[],{...read,student:0},{...read,payload:[]},
    {...read,action:42},{...read,action:'save',payload:{key:randomUUID(),id:'bad-id',value:true}}]) {
    await post(body,400)
  }
  pass('malformed demo JSON, bad fields and invalid identifiers return JSON 400')
  const images=Array(4).fill(maximumPng())
  const id=await post({...read,action:'offer',payload:{key:randomUUID(),...listing,images}},200)
  assert.deepEqual(await post({...read,action:'samples',payload:{id}},200),images)
  pass('the demo accepts and returns four exact 400 KB images')
  const large=' '.repeat(2300000)
  await post(large,413)
  // Withhold the final chunk. The server must reject before end-of-body.
  await new Promise((resolve,reject)=>{
    const req=request(endpoint,{method:'POST',headers,signal:AbortSignal.timeout(5000)},res=>{
      let body=''
      res.on('data',chunk=>body+=chunk)
      res.on('end',()=>{
        req.destroy()
        try {
          assert.equal(res.statusCode,413)
          assert.equal(typeof JSON.parse(body).error,'string')
          resolve()
        } catch(error) {reject(error)}
      })
    })
    req.on('error',reject)
    req.write(large)
  })
  pass('oversized requests return JSON 413 with a length or before the last chunk arrives')
  await db.stop()
  assert.deepEqual(await post(read,503),{error:'Demo database unavailable. Try again later.'})
  pass('a valid demo request after PostgreSQL stops returns JSON 503 without connection details')
}
