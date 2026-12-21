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
 const save=async(p,name)=>p.screenshot({path:'../build/'+name+'.png'});
 const state=async student=>(await fetch(url+'rpc',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({student,action:'state',payload:{}})})).json();
 try{
 const [a,b]=await Promise.all([page('Europe/Istanbul'),page('UTC')]);
 await a.waitForTimeout(3800);
 for(const [p,y] of [[a,245],[b,336]]){await click(p,350,24);await click(p,177,y);await click(p,114,804);await click(p,140,210)}
 await save(a,'pending');
 await click(a,160,688);await save(a,'approved');
 assert.equal((await state(1)).deals[0].status,'active');
 await a.waitForTimeout(4200);
 await save(b,'helper');
 await click(a,165,690);await save(a,'confirm');
 await click(a,205,471);
 assert.equal((await state(1)).deals[0].finished.length,1);
 await click(b,165,690);await click(b,205,471);
 await save(b,'complete');
 assert.equal((await state(1)).deals[0].status,'completed');
 assert.equal((await state(1)).wallet.available,90);
 await click(b,175,590);await save(b,'review');
 await click(b,294,288);await click(b,180,640);
 assert.equal((await state(1)).reviews[0].score,5);
 await click(a,364,27);await save(a,'chat');
 await click(a,100,802);await a.keyboard.type('Great work, thank you!');
 await click(a,353,805);await save(a,'sent');
 assert.equal((await state(2)).messages.at(-1).body,'Great work, thank you!');
 await a.setViewportSize({width:320,height:680});
 await click(a,28,30);await click(a,28,30);await click(a,29,640);
 await save(a,'narrow');
 await a.setViewportSize({width:390,height:844});
 await a.waitForTimeout(300);
 await click(a,75,422);await save(a,'detail');
 await click(a,260,790);await save(a,'proposal');
 await click(a,99,235);await a.keyboard.type('Design a photography club flyer');
 await click(a,126,505);await save(a,'terms');
 await a.mouse.wheel(0,1100);await a.waitForTimeout(700);await save(a,'deadline');
 // Both dialogs require confirmation. Tomorrow at 17:00 in Istanbul is 14:00 UTC.
 await a.locator('flt-semantics-placeholder').first().evaluate(el=>el.click());
 const confirmPicker=async(x,name)=>{
  await click(a,x,580);
  await save(a,name);
  const ok=a.getByRole('button',{name:'OK',exact:true});
  const box=await ok.boundingBox({timeout:3000});
  await click(a,box.x+box.width/2,box.y+box.height/2);
 };
 await confirmPicker(110,'deadline-calendar');
 await confirmPicker(285,'deadline-time');
 await save(a,'deadline-selected');
 await click(a,145,787);await a.mouse.wheel(0,1000);await a.waitForTimeout(600);
 await save(a,'preview');
 await click(a,160,657);await save(a,'hours-request');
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
 await click(b,171,674);
 const updated=await state(1);
 assert.equal(updated.deals[0].status,'active');
 assert.equal(updated.wallet.available,30);
 assert.equal(updated.wallet.held,60);
 console.log('PASS new credit request visible on other phone, 60m reserved');
 assert.deepEqual(errors,[]);
 console.log('PASS two browsers, agreement, completion, wallet and chat');
 }finally{console.log(errors);await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)})
