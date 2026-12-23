const {chromium} = require('playwright');
const assert = require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true});
 const url='http://127.0.0.1:'+(Number(process.argv[2]) || 8788)+'/';
 const errors=[];
 const page=async timezoneId=>{
  const p=await browser.newPage({viewport:{width:390,height:844},timezoneId});
  p.on('pageerror',e=>errors.push(e.message));
  p.on('response',async r=>{if(r.status()>=400&&r.url().endsWith('rpc'))errors.push(await r.text())});
  await p.goto(url);return p;
 };
 const click=async(p,x,y)=>{await p.mouse.click(x,y);await p.waitForTimeout(500)};
 // Flutter exposes its accessibility tree after the browser opts in.
 const hit=async(p,name,role='button',attempt=0)=>{
  assert.ok(attempt < 3,'Cannot scroll to '+name);
  const target=p.getByRole(role,{name,exact:typeof name==='string'}).first();
  const box=await target.boundingBox({timeout:3500});
  assert.ok(box,'Missing '+name);
  const y=box.y+box.height/2;
  if(y>p.viewportSize().height-8){
   await p.mouse.move(170,510);
   await p.mouse.wheel(0,y-480);
   await p.waitForTimeout(600);
   return hit(p,name,role,attempt+1);
  }
  await click(p,box.x+box.width/2,y);
 };
 const save=async(p,name)=>{
  await p.mouse.move(1,450);
  await p.waitForTimeout(250);
  return p.screenshot({path:'../build/'+name+'.png'});
 };
 const state=async student=>(await fetch(url+'rpc',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({student,action:'state',payload:{}})})).json();
 try{
 const [a,b]=await Promise.all([page('Europe/Istanbul'),page('UTC')]);
 await a.waitForTimeout(3800);
 await Promise.all([[a,245],[b,336]].map(async ([p,y])=>{
  await click(p,344,34);await click(p,177,y);
  await p.locator('flt-semantics-placeholder').first().evaluate(el=>el.click());
  await hit(p,'Requests');await click(p,140,210);
 }));
 await save(a,'pending');
 await hit(a,'I agree to this deal');await save(a,'approved');
 assert.equal((await state(1)).deals[0].status,'active');
 await a.waitForTimeout(4200);
 await save(b,'helper');
 await hit(a,'Confirm completion');await save(a,'confirm');
 await hit(a,'Confirm the work is complete');
 assert.equal((await state(1)).deals[0].finished.length,1);
 await hit(b,'Confirm completion');await hit(b,'Confirm the work is complete');
 await save(b,'complete');
 assert.equal((await state(1)).deals[0].status,'completed');
 assert.equal((await state(1)).wallet.available,90);
 await hit(b,'Leave a review');await save(b,'review');
 await hit(b,'5 stars');await hit(b,'Post review');
 assert.equal((await state(1)).reviews[0].score,5);
 await hit(a,'Message');await save(a,'chat');
 await hit(a,/Write a message/,'textbox');await a.keyboard.type('Great work, thank you!');
 await hit(a,'Send message');await save(a,'sent');
 assert.equal((await state(2)).messages.at(-1).body,'Great work, thank you!');
 await a.setViewportSize({width:320,height:680});
 await hit(a,/^Back\b/);await hit(a,/^Back\b/);await hit(a,'Explore');
 await save(a,'narrow');
 await a.setViewportSize({width:390,height:844});
 await a.waitForTimeout(300);
 await hit(a,'View swap');await save(a,'detail');
 await hit(a,'Propose swap');await save(a,'proposal');
 await hit(a,/Describe the task/,'textbox');await a.keyboard.type('Design a photography club flyer');
 await hit(a,/Skill Hours Spend/);await save(a,'terms');
 await a.mouse.wheel(0,1100);await a.waitForTimeout(700);await save(a,'deadline');
 // Both dialogs require confirmation. Tomorrow at 17:00 in Istanbul is 14:00 UTC.
 const confirmPicker=async(label,name)=>{
  await hit(a,label);
  await save(a,name);
  await hit(a,'OK');
 };
 await confirmPicker('Pick date','deadline-calendar');
 await confirmPicker('Pick time','deadline-time');
 await save(a,'deadline-selected');
 await hit(a,'Next: review the deal');await a.mouse.wheel(0,1000);await a.waitForTimeout(600);
 await save(a,'preview');
 await hit(a,'Agree and send request');await save(a,'hours-request');
 const fresh=(await state(1)).deals[0];
 assert.equal(fresh.terms.mode,'hours');
 assert.equal(fresh.terms.minutes,60);
 assert.match(new Date(fresh.terms.deadline_at).toISOString(),/T14:00:00\.000Z$/);
 assert.equal(fresh.agreed.length,1);
 assert.equal(fresh.status,'pending');
 await click(b,28,26);
 await b.waitForTimeout(4400);
 await save(b,'inbox');
 await click(b,132,211);
 await save(b,'hours-agree');
 await hit(b,'I agree to this deal');
 const updated=await state(1);
 assert.equal(updated.deals[0].status,'active');
 assert.equal(updated.wallet.available,30);
 assert.equal(updated.wallet.held,60);
 console.log('PASS new credit request visible on other phone, 60m reserved');
 assert.deepEqual(errors,[]);
 console.log('PASS two browsers, agreement, completion, wallet and chat');
 }catch(error){
  for(const ctx of browser.contexts()){
   for(const p of ctx.pages())console.error(await p.locator('body').ariaSnapshot());
  }
  throw error;
 }finally{console.log(errors);await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)})
