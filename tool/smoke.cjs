const {chromium}=require('playwright');
(async()=>{
const browser=await chromium.launch({channel:'chrome',headless:true});
try{
 const p=await browser.newPage({viewport:{width:390,height:844}});
 p.on('pageerror',e=>console.log("ERROR",e.message));
 p.on('console',m=>{if(m.type()==='error')console.log(m.text().slice(0,180))});
 const snap=async(name,wait=520)=>{await p.mouse.move(1,450);await p.waitForTimeout(wait);await p.screenshot({path:'build/'+name+'.png'})}
 const click=async(x,y)=>{await p.mouse.click(x,y);await p.waitForTimeout(550)};
 await p.goto('http://127.0.0.1:8787/');
 await snap('intro',3600);
 await click(344,34);await snap('login');
 await click(177,245);await snap('explore',950);
 await click(150,795);await snap('requests');
 await click(150,235);await snap('deal');
}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)})
