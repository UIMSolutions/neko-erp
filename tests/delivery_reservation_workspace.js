const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const src=fs.readFileSync('web/app.js','utf8'),ctx={};vm.createContext(ctx);vm.runInContext(src.slice(src.indexOf('function deliveryReservationTargets('),src.indexOf('Object.assign(dict.de,{reservation_destination_required')),ctx);
const d={lines:[{lineNo:1},{lineNo:2}]},o={lines:[{product:'p'},{product:'s'}]},p=[{id:'p',kind:'goods',status:'active'},{id:'s',kind:'service',status:'active'}];
assert.equal(JSON.stringify(ctx.deliveryReservationTargets(d,o,p,'w','l')),JSON.stringify([{lineNo:1,warehouseId:'w',locationId:'l'}]));
assert.throws(()=>ctx.deliveryReservationTargets(d,o,p,'','l'),/reservation_destination_required/);
assert.throws(()=>ctx.deliveryReservationTargets(d,o,p.slice(0,1),'w','l'),/reservation_product_unavailable/);
assert.throws(()=>ctx.deliveryReservationTargets(d,o,[{...p[0],status:'inactive'},p[1]],'w','l'),/reservation_product_unavailable/);
assert.throws(()=>ctx.deliveryReservationTargets({lines:[{lineNo:2}]},o,p,'w','l'),/reservation_no_stock_lines/);
console.log('delivery reservation workspace: stock lines, services, missing destination and product visibility passed');
