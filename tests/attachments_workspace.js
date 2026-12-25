const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const src=fs.readFileSync('web/app.js','utf8');
const panel={hidden:true,innerHTML:'',textContent:'',replaceChildren(){this.innerHTML='';this.textContent='';},querySelectorAll(){return [];}};
let resolveRequest,calls=[];
const ctx={dict:{de:{},en:{}},renderId:1,lang:'de',window:{},token:'secret',$:id=>id==='attachmentPanel'?panel:{},setSidebar(){},encodeURIComponent,Intl,Date,
 esc:v=>String(v??'').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;'),
 api:path=>{calls.push(path);return new Promise(r=>{resolveRequest=r;});}};
ctx.t=k=>ctx.dict[ctx.lang][k]||k;
vm.createContext(ctx);vm.runInContext(src.slice(src.indexOf('Object.assign(dict.de,{attachments:'),src.indexOf('Object.assign(workspaceGuidance,{customers:')),ctx);
(async()=>{
 assert.deepEqual(Object.keys(ctx.dict.de).sort(),Object.keys(ctx.dict.en).sort());
 const file={id:'f"1',name:'<img src=x>.pdf',size:1536,createdBy:'<b>',created:1770000000,scan:'clean',status:'active',hold:false,version:1,downloadable:true};
 const data={items:[file],canWrite:true,canHold:false,retainedUntil:0,maxBytes:26214400};
 let html=ctx.attachmentHtml(data,'<Partner>');
 assert.ok(html.includes('&lt;img')&&html.includes('&lt;Partner&gt;')&&!html.includes('<img')&&!html.includes('<b>'));
 assert.ok(html.includes('data-file="f&quot;1"')&&html.includes('1,5 KB')&&html.includes('data-file-action="delete"')&&!html.includes('data-file-action="hold"'));
 // Read-only users, blocked files, holds and retention remove the matching actions.
 html=ctx.attachmentHtml({...data,canWrite:false},'x');assert.ok(!html.includes('type="file"')&&!html.includes('"delete"')&&html.includes('"download"'));
 html=ctx.attachmentHtml({...data,items:[{...file,downloadable:false,scan:'failed',hold:true}],canHold:true},'x');
 assert.ok(!html.includes('"download"')&&!html.includes('"delete"')&&html.includes('Löschsperre aufheben')&&html.includes('gesperrt'));
 html=ctx.attachmentHtml({...data,retainedUntil:4102444800},'x');assert.ok(!html.includes('"delete"')&&html.includes('1.1.2100'));
 assert.ok(!html.includes('"correct"'));html=ctx.attachmentHtml({...data,retainedUntil:4102444800,items:[{...file,correctable:true}]},'x');assert.ok(html.includes('"correct"')&&!html.includes('"delete"'));
 ctx.lang='en';assert.ok(ctx.attachmentHtml({...data,items:[]},'x').includes('No attachments.'));
 // A late answer for another object must not be displayed.
 const pending=ctx.showAttachments('crm.partner',{id:'a&b',name:'A'},1);
 assert.equal(calls[0],'files?ownerType=crm.partner&ownerId=a%26b');
 ctx.clearAttachments();resolveRequest(data);await pending;assert.ok(panel.hidden&&!panel.innerHTML);
 await ctx.showAttachments('crm.partner',{id:'a'},0);assert.equal(calls.length,1);
 console.log('attachments workspace: escaping, action visibility, translations and stale responses passed');
})().catch(e=>{console.error(e);process.exitCode=1;});
