const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const src=fs.readFileSync('web/app.js','utf8');
const ctx={};vm.createContext(ctx);
vm.runInContext(src.slice(src.indexOf('const workspaceGroups ='),src.indexOf('function visibleGroups()')),ctx);
const pages=JSON.parse(fs.readFileSync('web/modules.json')).flatMap(m=>m.contributions.map(c=>[c.page,c.permission]));
const all=ctx.groupedPages(pages,()=>true),flat=all.flatMap(g=>g.pages);
assert.equal(flat.length,pages.length);assert.equal(new Set(flat).size,pages.length);assert.ok(pages.every(([p])=>flat.includes(p)));assert.ok(!all.some(g=>g.id==='other'));
const limited=ctx.groupedPages(pages,p=>p==='inventory.stock.read');
assert.ok(limited.flatMap(g=>g.pages).includes('stock'));assert.ok(!limited.flatMap(g=>g.pages).includes('warehouses'));assert.ok(!limited.some(g=>g.id==='admin'));
assert.equal(ctx.groupedPages([['future','future.read']],()=>true)[0].pages[0],'future');assert.equal(ctx.groupedPages([['future','future.read']],()=>false).length,0);
assert.equal(all.find(g=>g.id==='sales').pages[0],'quotations');assert.equal(all.find(g=>g.id==='purchase').pages[0],'requisitions');
const h=vm.runInContext('workspaceGuidance',ctx);for(const v of Object.values(h))assert.ok(v.de&&v.en);
console.log('workspace navigation: coverage, order, permissions, extension fallback and bilingual guidance passed');

// An entry link can only select a page in the signed-in user's workspace.
const entries={sustainability:'sustainability',educations:'education',automotive:'fleet',marketing:'marketing',pim:'products',inventories:'stock',scm:'purchaseOrders',commerce:'salesOrders',
               retail:'help',operations:'help',hcm:'help',timesheet:'help'};
for(const [slug,target] of Object.entries(entries)){
  for(const suffix of ['', '/']){
    const path='/apps/'+slug+suffix;
    assert.equal(ctx.entryPage(path,all),target);
    assert.equal(ctx.entryPage(path,[]),'dashboard');
    const withoutTarget=ctx.groupedPages(pages.filter(([p])=>p!==target),()=>true);
    assert.equal(ctx.entryPage(path,withoutTarget),'dashboard');
  }
}
assert.equal(ctx.entryPage('/apps/inventories',limited),'stock');
assert.equal(ctx.entryPage('/apps/pim',limited),'dashboard');
assert.equal(ctx.entryPage('/apps/pim/',ctx.groupedPages(pages,p=>p==='pim.products.read')),'products');
assert.equal(ctx.entryPage('/apps/scm',limited),'dashboard');
assert.equal(ctx.entryPage('/apps/commerce',limited),'dashboard');
for(const path of ['/','/apps/users','/apps/constructor','/apps/hcm/edit','/apps/scm//','/apps/SCM']){
  assert.equal(ctx.entryPage(path,all),'dashboard');
}
console.log('ERP application links: exact paths, missing contributions and permission checks passed');
