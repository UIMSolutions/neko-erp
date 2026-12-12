'use strict';
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const src=fs.readFileSync('web/app.js','utf8');
const renderer=src.slice(src.indexOf('function salesPrintHtml('),src.indexOf('function clearSalesPrint('));
const escape=src.slice(src.indexOf('esc=v=>'),src.indexOf(', can=p=>'));
const render=vm.runInNewContext('const '+escape+';'+renderer+';salesPrintHtml');
const doc={number:'SO-1',customerName:'<script>alert(1)</script>',currency:'EUR',created:1790000000,status:'released',version:2,calculated:true,totalMinor:'9007199254740993',netMinor:'9007199254740993',taxMinor:'0',grossMinor:'9007199254740993',lines:[{number:'A',name:'<img src=x>',quantity:1,unit:'EA',amountMinor:'9007199254740993',totalMinor:'9007199254740993',discountMinor:'0',taxCode:'ZERO',taxBps:0,taxMinor:'0',grossMinor:'9007199254740993'}]};
const html=render(doc,false,'de');assert(html.includes('90071992547409,93 EUR'));assert(!html.includes('<script>'));assert(!html.includes('<img'));assert(html.includes('&lt;script&gt;'));assert(html.includes('Auftragsbestätigung'));assert(html.includes('Interne Belegkopie'));
const legacy=render({...doc,calculated:false},false,'en');assert(legacy.includes('Tax not calculated'));assert(!legacy.includes('ZERO'));
const quote=render({...doc,validUntil:1791000000,status:'draft'},true,'en');assert(quote.includes('Quotation SO-1'));assert(quote.includes('Valid until (exclusive)'));
console.log('sales print: escaping, exact formatting, legacy warning, quote validity passed');

const addressed=render({...doc,issuer:'<img src=x>',billingAddress:'Billing line 1\nBilling line 2',shippingAddress:'Shipping'},false,'en');assert(addressed.includes('&lt;img src=x&gt;'));assert(!addressed.includes('<img'));assert(addressed.includes('Billing line 1\nBilling line 2'));assert(addressed.includes('Shipping'));assert(legacy.includes('Not recorded'));console.log('address rendering and missing-address warning passed');
const deliveryRenderer=src.slice(src.indexOf('function deliveryPrintHtml('),src.indexOf('async function mountSalesReport('));
const deliveryPrint=vm.runInNewContext('const '+escape+';'+deliveryRenderer+';deliveryPrintHtml');
const note=deliveryPrint({number:'DN-1',orderId:'o',shippingAddress:'<img src=x>\nBerlin',lines:[{lineNo:1,quantity:3}]},[{lineNo:1,name:'<script>x</script>',unit:'EA'}],'en');
assert(note.includes('Internal delivery note DN-1'));assert(note.includes('verify stock posting separately'));assert(note.includes('&lt;img src=x&gt;<br>Berlin'));assert(!note.includes('<img'));assert(!note.includes('<script>'));assert(note.includes('3 EA'));console.log('delivery print: escaping, quantities and internal-note warning passed');
