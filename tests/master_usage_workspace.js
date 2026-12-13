const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const src=fs.readFileSync('web/app.js','utf8');
const panel={hidden:true,innerHTML:'',textContent:'',replaceChildren(){this.innerHTML='';this.textContent='';}};
let resolveRequest,calls=[],opened=false;
const ctx={me:{isAdmin:true},renderId:1,lang:'de',$:()=>panel,setSidebar:(side,open)=>{opened=side==='secondary'&&open;},esc:v=>String(v??'').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;'),api:(path,body)=>{calls.push([path,body]);return new Promise(resolve=>{resolveRequest=resolve;});}};
vm.createContext(ctx);vm.runInContext(src.slice(src.indexOf('let masterUsageRequest='),src.indexOf('async function mountMasterObjects(')),ctx);
(async()=>{
 let pending=ctx.showMasterUsage('products',{id:'x',number:'1',name:'<test>'},1);
 assert.equal(calls[0][0],'master-usage');assert.equal(calls[0][1].kind,'product');assert.equal(calls[0][1].id,'x');assert.ok(opened&&!panel.hidden);
 resolveRequest({items:[{relation:'inventory_movements',field:'product',count:'1'}]});await pending;
 assert.ok(panel.innerHTML.includes('&lt;test&gt;')&&panel.innerHTML.includes('Physisches Löschen bleibt gesperrt'));
 pending=ctx.showMasterUsage('customers',{id:'y',number:'2',name:'Partner'},1);ctx.clearMasterUsage();resolveRequest({items:[]});await pending;assert.ok(panel.hidden&&!panel.innerHTML);
 ctx.me.isAdmin=false;await ctx.showMasterUsage('products',{id:'x'},1);assert.equal(calls.length,2);
 console.log('Master usage workspace: object identity, escaping, admin visibility and stale response handling passed');
})().catch(e=>{console.error(e);process.exitCode=1;});
