'use strict';
const $=id=>document.getElementById(id), dict={de:{login:'Anmelden',logout:'Abmelden',user:'Benutzer',password:'Passwort',help:'Hilfe',loginHint:'Melde dich mit deinem Benutzerkonto an. Bei Problemen wende dich an die Administration.',search:'Suchen',dashboard:'Übersicht',customers:'Geschäftspartner',users:'Benutzerverwaltung',roles:'Rollenverwaltung',permissions:'Rechtekatalog',modules:'Module',name:'Name',role:'Rolle',active:'Aktiv',save:'Speichern',edit:'Bearbeiten',welcome:'Willkommen bei Neko ERP',noResults:'Keine Ergebnisse',notifications:'Benachrichtigungen',read:'Alle gelesen',saved:'Änderung gespeichert',signedIn:'Erfolgreich angemeldet',error:'Vorgang fehlgeschlagen',helpText:'Nutze die globale Suche für Module und Geschäftspartner. Die Sprachwahl bleibt im Browser gespeichert. Benutzer und Rollen werden von der Administration verwaltet. Neue Passwörter benötigen mindestens 12 Zeichen. Die Glocke zeigt Sitzungsmeldungen und unter PostgreSQL gespeicherte Meldungen. Bei Problemen kontaktiere deine Administration.',id:'Kennung',newUser:'Benutzer anlegen / aktualisieren',newRole:'Rolle anlegen / aktualisieren',protected:'Die Administratorrolle ist geschützt.',yes:'Ja',no:'Nein',passwordHint:'Neues Passwort (mindestens 12 Zeichen)'},en:{login:'Sign in',logout:'Sign out',user:'User',password:'Password',help:'Help',loginHint:'Sign in using your account. Contact your administrator if you need assistance.',search:'Search',dashboard:'Dashboard',customers:'Business partners',users:'User management',roles:'Role management',permissions:'Permission catalog',modules:'Modules',name:'Name',role:'Role',active:'Active',save:'Save',edit:'Edit',welcome:'Welcome to Neko ERP',noResults:'No results',notifications:'Notifications',read:'Mark all read',saved:'Changes saved',signedIn:'Signed in successfully',error:'Operation failed',helpText:'Use global search to find modules and business partners. Your language choice is saved in this browser. Administrators manage users and roles. New passwords require at least 12 characters. The bell shows session messages and stored notifications when using PostgreSQL. Contact your administrator for assistance.',id:'Identifier',newUser:'Create / update user',newRole:'Create / update role',protected:'The administrator role is protected.',yes:'Yes',no:'No',passwordHint:'New password (at least 12 characters)'}};
Object.assign(dict.de,{tenant:'Mandant',tenants:'Mandanten',organizations:'Organisationseinheiten',organization:'Organisation',parent:'Übergeordnete Einheit (optional)',create:'Neu anlegen',optionalPassword:'Passwort (bei Änderungen optional)',reserved:'Administrative Rechte sind der geschützten Admin-Rolle vorbehalten.'});
Object.assign(dict.en,{tenant:'Tenant',tenants:'Tenants',organizations:'Organizational units',organization:'Organization',parent:'Parent unit (optional)',create:'Create new',optionalPassword:'Password (optional for updates)',reserved:'Administrative permissions are reserved for the protected admin role.'});
Object.assign(dict.de,{scope:"Geltungsbereich",own:"Eigene Organisation",subtree:"Eigene Organisation und Untereinheiten",tenantScope:"Gesamter Mandant",scopeHelp:"CRM-Rechte gelten nur im Rollenbereich. Organisationsstruktur und IAM bleiben mandantenweit administriert."});
Object.assign(dict.en,{scope:"Access scope",own:"Own organization",subtree:"Own organization and descendants",tenantScope:"Entire tenant",scopeHelp:"CRM permissions apply only within the role scope. Organization structure and IAM remain tenant-wide administrative functions."});
Object.assign(dict.de,{grants:'Erweiterte Rollenzuweisungen',relationships:'CRM-Beziehungen',effect:'Effekt',allow:'Erlauben',deny:'Verbieten',relation:'Beziehung',resource:'Datensatz-ID',kind:'Beziehungstyp',starts:'Beginn (UTC)',ends:'Ende (UTC)',owner:'Eigentümer',assignee:'Bearbeiter',viewer:'Leser',advancedHelp:'Erweiterte Zuweisungen gelten für CRM. Verbote haben Vorrang. Beziehungsrechte gelten nur für Lesen. Leeres Ende bedeutet unbefristet.'});
Object.assign(dict.en,{grants:'Advanced role assignments',relationships:'CRM relationships',effect:'Effect',allow:'Allow',deny:'Deny',relation:'Relationship',resource:'Record ID',kind:'Relationship type',starts:'Start (UTC)',ends:'End (UTC)',owner:'Owner',assignee:'Assignee',viewer:'Viewer',advancedHelp:'Advanced assignments apply to CRM. Denies override allows. Relationships apply to read only. An empty end means no expiry.'});
Object.assign(dict.de,{audit:'Audit & Sicherheit',sequence:'Sequenz',timestamp:'Zeitpunkt (UTC)',actor:'Akteur',action:'Aktion',phase:'Phase',outcome:'Ergebnis',correlation:'Anfrage-ID',older:'Ältere Ereignisse',latest:'Neueste Ereignisse',auditHelp:'Das Audit-Protokoll zeigt mandantenbezogene API-Versuche und Ergebnisse. Passwörter und Sitzungs-Token werden nicht gespeichert. Ein Versuch ohne Ergebnis kann auf einen Abbruch oder einen Speicherfehler hinweisen.'});
Object.assign(dict.en,{audit:'Audit & security',sequence:'Sequence',timestamp:'Time (UTC)',actor:'Actor',action:'Action',phase:'Phase',outcome:'Outcome',correlation:'Request ID',older:'Older events',latest:'Latest events',auditHelp:'The audit log shows tenant-specific API attempts and results. Passwords and session tokens are not stored. An attempt without a result may indicate interruption or storage failure.'});
let auditBefore=0;
let lang=localStorage.getItem('neko.lang')==='en'?'en':'de',token='',me=null,page='dashboard',notices=[],unread=0,renderId=0;
Object.assign(dict.de,{dependencies:'Abhängigkeiten',disableCrm:'CRM deaktivieren',enableCrm:'CRM aktivieren',dispatchEvent:'Nächstes Ereignis verarbeiten',moduleHelp:'CRM kann je Mandant deaktiviert werden. Ereignisse werden derzeit manuell verarbeitet.',eventAttempted:'Verarbeitungsversuch abgeschlossen',noEvents:'Keine fälligen Ereignisse'});
Object.assign(dict.en,{dependencies:'Dependencies',disableCrm:'Disable CRM',enableCrm:'Enable CRM',dispatchEvent:'Process next event',moduleHelp:'CRM can be disabled per tenant. Events are currently processed manually.',eventAttempted:'Processing attempt completed',noEvents:'No due events'});
Object.assign(dict.de,{customer_created:'Geschäftspartner erfolgreich angelegt',persistentNotice:'Gespeicherte Meldungen',localNotice:'Sitzungsmeldungen',failedEvents:'Fehlgeschlagene Ereignisse',retryEvent:'Erneut einplanen',attempts:'Versuche',eventType:'Ereignistyp',moduleHelp:'CRM kann je Mandant deaktiviert werden. Ereignisse können manuell oder durch den optionalen Worker verarbeitet werden.',readVisible:'Angezeigte Meldungen als gelesen markieren'});
Object.assign(dict.en,{customer_created:'Business partner created successfully',persistentNotice:'Stored notifications',localNotice:'Session notifications',failedEvents:'Failed events',retryEvent:'Schedule retry',attempts:'Attempts',eventType:'Event type',moduleHelp:'CRM can be disabled per tenant. Events can be processed manually or by the optional worker.',readVisible:'Mark displayed notifications as read'});
let inbox=[],serverUnread=0,noticeBusy=false,sessionGeneration=0,polling=true,inboxBefore='';
Object.assign(dict.de,{inbox:'Posteingang',preferences:'Mein Profil',language:'Sprache',theme:'Design',polling:'Automatische Benachrichtigungsabfrage',light:'Hell',dark:'Dunkel',postgresOnly:'Dauerhafte Speicherung benötigt PostgreSQL.',markRead:'Als gelesen markieren',status:'Status'});
Object.assign(dict.en,{inbox:'Inbox',preferences:'My profile',language:'Language',theme:'Theme',polling:'Automatic notification refresh',light:'Light',dark:'Dark',postgresOnly:'Persistent storage requires PostgreSQL.',markRead:'Mark as read',status:'Status'});
function applyPreferences(p){if(!p.enabled)return;lang=p.language;document.documentElement.dataset.bsTheme=p.theme;polling=p.polling;translate();}

const t=k=>contributions.find(c=>c.page===k)?.[lang]||dict[lang][k]||k, esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])), can=p=>me?.permissions.includes(p);
let pages=[], contributions=[];
Object.assign(dict.de,{sidebarRelatedHeading:'Verwandte Arbeitsbereiche',sidebarNavigation:'Navigation',sidebarSupport:'Kontext & Hilfe',sidebarCurrent:'Aktueller Arbeitsbereich',sidebarQuickLinks:'Schnellzugriff',sidebarCollapse:'Einklappen',sidebarExpand:'Ausklappen'});
Object.assign(dict.en,{sidebarRelatedHeading:'Related workspaces',sidebarNavigation:'Navigation',sidebarSupport:'Context & help',sidebarCurrent:'Current workspace',sidebarQuickLinks:'Quick access',sidebarCollapse:'Collapse',sidebarExpand:'Expand'});
const sidebarPreferences={primary:true,secondary:false};
function setSidebar(side,expanded,persist=true){sidebarPreferences[side]=expanded;const primary=side==='primary',button=$(primary?'togglePrimary':'toggleSecondary');$(primary?'primaryBody':'secondaryBody').hidden=!expanded;$('erpShell').classList.toggle(side+'-collapsed',!expanded);button.setAttribute('aria-expanded',String(expanded));const label=t(primary?'sidebarNavigation':'sidebarSupport')+': '+t(expanded?'sidebarCollapse':'sidebarExpand');button.setAttribute('aria-label',label);button.title=label;button.removeAttribute('data-t');button.textContent=primary?(expanded?'‹':'›'):(expanded?'›':'‹');if(persist){try{localStorage.setItem('neko.sidebar.'+side,String(expanded));}catch(e){}}}
for(const side of ['primary','secondary']){let saved=null;try{saved=localStorage.getItem('neko.sidebar.'+side);}catch(e){}setSidebar(side,saved===null?side==='primary':saved==='true',false);$(side==='primary'?'togglePrimary':'toggleSecondary').onclick=()=>setSidebar(side,!sidebarPreferences[side]);}
$('sidebarDashboard').onclick=()=>open('dashboard');$('sidebarHelp').onclick=()=>open('help');$('sidebarNotifications').onclick=()=>$('bell').click();
function translate(){document.documentElement.lang=lang;$('lang').value=lang;document.querySelectorAll('[data-t]').forEach(e=>e.textContent=t(e.dataset.t));document.querySelectorAll('[data-placeholder]').forEach(e=>{e.placeholder=t(e.dataset.placeholder);e.setAttribute('aria-label',e.placeholder)});for(const side of ['primary','secondary'])setSidebar(side,sidebarPreferences[side],false);if(me)refreshSidebarContext();}
function error(e){$('error').hidden=false;$('error').textContent=t('error')+': '+e.message;}
async function api(path,body){let requestToken=token, generation=sessionGeneration;let r=await fetch('/api/v1/'+path,{method:body===undefined?'GET':'POST',headers:{'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},...(body===undefined?{}:{body:JSON.stringify(body)})});let data=await r.json();if(generation!==sessionGeneration||requestToken!==token)throw Error('session_changed');if(!r.ok){if(r.status===401&&token) reset();throw Error(data.error||r.status)}return data;}
function reset(){clearSalesPrint();sessionGeneration++;polling=true;inboxBefore='';lang=localStorage.getItem('neko.lang')==='en'?'en':'de';document.documentElement.dataset.bsTheme=localStorage.getItem('neko.theme')==='dark'?'dark':'light';translate();inbox=[];serverUnread=0;noticeBusy=false;pages=[];contributions=[];auditBefore=0;token='';me=null;notices=[];unread=0;renderId++;$('workspace').hidden=true;$('login').hidden=false;$('loginForm').reset();$('content').replaceChildren();$('sidebarContextTitle').textContent='';$('sidebarContextHelp').textContent='';$('sidebarWorkflow').textContent='';$('sidebarRelated').replaceChildren();clearMasterUsage();clearAttachments();$('nav').replaceChildren();expandedWorkspaces.clear();expandedWorkspaces.add('work');lastNavigationPage=null;$('notifications').hidden=true;$('searchResults').hidden=true;$('search').value='';$('error').hidden=true;}
function notify(key){notices.unshift(key);notices=notices.slice(0,50);unread=Math.min(50,unread+1);showNotices();}
async function refreshNotices(){
 if(!token||!me||noticeBusy)return;
 let generation=sessionGeneration;noticeBusy=true;
 try{let r=await api('notifications');if(generation!==sessionGeneration)return;inbox=r.items||[];serverUnread=r.unread||0;showNotices();}
 catch(e){/* next poll retries; api handles expired session */}
 finally{if(generation===sessionGeneration)noticeBusy=false;}
}
function showNotices(){
 $('count').textContent=unread+serverUnread;
 $('notifications').innerHTML='<h3>'+esc(t('notifications'))+'</h3><div class="text-secondary">'+esc(t('persistentNotice'))+'</div>'+inbox.map(n=>'<div class="list-group-item '+(n.read?'text-secondary':'fw-bold')+'">'+esc(t(n.template))+'<div class="small text-secondary">'+esc(n.createdAt)+' UTC</div></div>').join('')+'<div class="text-secondary mt-2">'+esc(t('localNotice'))+'</div>'+notices.map(n=>'<div class="list-group-item">'+esc(t(n))+'</div>').join('')+'<button class="btn mt-2" id="read">'+esc(t('readVisible'))+'</button>';
 $('read').onclick=async()=>{let generation=sessionGeneration;try{let ids=inbox.filter(n=>!n.read).map(n=>n.id);if(ids.length)await api('notifications/read',{ids});if(generation!==sessionGeneration)return;unread=0;await refreshNotices();showNotices();}catch(e){if(generation===sessionGeneration)error(e)}};
}
setInterval(()=>{if(!document.hidden&&polling)refreshNotices()},15000);
// Business workspaces: presentation metadata only; authorization remains server-side.
const workspaceGroups = [{"id": "work", "de": "Mein Arbeitsplatz", "en": "My workspace", "pages": ["dashboard", "inbox", "education", "preferences", "help"]}, {"id": "master", "de": "Stammdaten", "en": "Master data", "pages": ["customers", "partnerDetails", "partnerRelations", "partnerFinance", "products", "categories", "units", "variants", "suppliers", "prices", "exchange"]}, {"id": "sales", "de": "Vertrieb · Order-to-Cash", "en": "Sales · Order-to-Cash", "pages": ["quotations", "salesOrders", "deliveries", "salesCalculation", "salesReport", "marketing"]}, {"id": "purchase", "de": "Einkauf · Procure-to-Pay", "en": "Procurement · Procure-to-Pay", "pages": ["requisitions", "rfqs", "supplierQuotes", "purchaseOrders", "goodsReceipts", "purchaseReport"]}, {"id": "inventory", "de": "Lager & Logistik", "en": "Inventory & logistics", "pages": ["warehouses", "stock", "fleet", "sustainability"]}, {"id": "configuration", "de": "Fachliche Konfiguration", "en": "Business configuration", "pages": ["taxRates", "customFields"]}, {"id": "admin", "de": "Administration & Sicherheit", "en": "Administration & security", "pages": ["tenants", "organizations", "users", "roles", "grants", "permissions", "relationships", "audit", "modules"]}];
const workspaceGuidance = {"marketing":{"de":"Veranstaltungen anlegen und aktive Kunden derselben Organisation anmelden.","en":"Create events and register active customers from the same organization."},"dashboard": {"de": "Nutze die Übersicht als Einstieg. Öffne einen Arbeitsbereich links; der Posteingang enthält Meldungen.", "en": "Use the dashboard as your starting point. Open a workspace on the left; the inbox contains notifications."}, "customers": {"de": "Geschäftspartner mit passender Organisation und Kunden- oder Lieferantenrolle anlegen. Danach Adressen, Kontakte und Rollen pflegen.", "en": "Create a business partner in the appropriate organization with a customer or supplier role. Then maintain addresses, contacts and roles."}, "products": {"de": "Artikelart, Organisation und Mengeneinheit festlegen. Danach Preise und gegebenenfalls Bezugsquellen pflegen.", "en": "Set product type, organization and unit of measure. Then maintain prices and supplier products as needed."}, "quotations": {"de": "Kunden und Artikel wählen, Mengen und Preise erfassen, Gültigkeit prüfen. Freigabe und Folgebelege gemäß verfügbarer Aktionen verwenden.", "en": "Choose customer and products, enter quantities and prices, check validity. Use release and follow-on documents where available."}, "salesOrders": {"de": "Auftrag mit Kunde und Positionen anlegen, Preise und Lieferadresse prüfen, freigeben. Anschließend Lieferbeleg erfassen.", "en": "Create an order with customer and lines, verify prices and shipping address, release. Then create a delivery record."}, "deliveries": {"de": "Freigegebenen Auftrag wählen, Liefermengen erfassen, Lager und Lagerplatz wählen, reservieren und freigeben. Versand bestätigen und Bestandsjournal prüfen. Manuelle Freigabe ohne Reservierung erzeugt keine automatische Lagerbuchung.", "en": "Select a released order, enter delivery quantities, select warehouse and location, reserve and release. Confirm shipment and check the ledger. Manual release without reservation does not create an automatic stock posting."}, "requisitions": {"de": "Bedarf erfassen und einreichen. Eine andere berechtigte Person genehmigt. Genehmigten Bedarf in Bestellung überführen oder Lieferantenanfragen erfassen.", "en": "Record and submit demand. Another authorized person approves it. Convert approved demand into a purchase order or create requests for quotation."}, "rfqs": {"de": "Genehmigten Bedarf und Lieferanten auswählen. Anfragen erfassen; die Anwendung versendet sie nicht automatisch.", "en": "Select approved demand and suppliers. Record requests; the application does not send them automatically."}, "supplierQuotes": {"de": "Angebote mit vollständigen Mengen und Preisen erfassen, vergleichbare Währungen beachten. Zuschlag erzeugt eine Bestellung.", "en": "Record quotations with complete quantities and prices, compare compatible currencies. Award creates a purchase order."}, "purchaseOrders": {"de": "Lieferant und Artikel mit Bezugsquellen und Preisen prüfen. Bestellung anlegen und freigeben. Wareneingang als Folgebeleg erfassen.", "en": "Check supplier, products, supplier products and prices. Create and release the order. Record the goods receipt as a follow-on document."}, "goodsReceipts": {"de": "Freigegebene Bestellung und offene Mengen prüfen. Ziellagerplatz wählen, Eingang bestätigen. Automatische Buchung im Bestandsjournal kontrollieren; bei ausstehender Buchung Outbox durch Administration prüfen lassen.", "en": "Check released order and remaining quantities. Select destination location and confirm receipt. Check automatic posting in the ledger; ask administration to inspect the outbox if pending."}, "warehouses": {"de": "Lager der Organisation anlegen, hierarchische Lagerplätze pflegen. Für Buchungen einen aktiven Lagerplatz verwenden, keine reine Zone.", "en": "Create warehouse for the organization and maintain hierarchical locations. Use an active posting location, not a pure zone."}, "stock": {"de": "Lager und Lagerplatz auswählen. Verfügbar = physischer Bestand minus aktive Reservierungen. Journal nach Artikel und Zeitraum filtern; nur gebuchte Bewegungen ändern den physischen Bestand.", "en": "Select warehouse and location. Available = on hand minus active reservations. Filter ledger by product and period; only posted movements change physical stock."}, "modules": {"de": "Aktive Module und Ereignisverarbeitung prüfen. Fehlgeschlagene Ereignisse erst nach Ursachenprüfung erneut versuchen.", "en": "Review enabled modules and event processing. Retry failed events only after investigating the cause."}, "grants": {"de": "Benutzer, Rolle, Gültigkeit und Ressourcenbereich prüfen. Rechte nach Minimalprinzip vergeben.", "en": "Check user, role, validity and resource scope. Grant least privilege."}, "audit": {"de": "Ereignisse nach Akteur, Aktion, Ergebnis und Korrelations-ID nachvollziehen. Auditdaten dienen der Diagnose, nicht der Änderung von Belegen.", "en": "Review actor, action, outcome and correlation ID. Audit data supports diagnosis, not document changes."}, "help": {"de": "Suche nach Begriffen oder öffne eine Kategorie. Die Hilfe zeigt nur sichtbare Arbeitsbereiche.", "en": "Search for terms or expand a category. Help only shows visible workspaces."}};
const workspaceRelated = {"customers": ["partnerDetails", "partnerRelations", "partnerFinance", "salesOrders", "purchaseOrders"], "products": ["categories", "units", "prices", "suppliers"], "quotations": ["salesOrders"], "salesOrders": ["customers", "quotations", "deliveries"], "deliveries": ["salesOrders", "warehouses", "stock", "fleet"], "requisitions": ["rfqs", "purchaseOrders"], "rfqs": ["supplierQuotes"], "supplierQuotes": ["purchaseOrders"], "purchaseOrders": ["goodsReceipts", "suppliers"], "goodsReceipts": ["purchaseOrders", "warehouses", "stock", "fleet"], "stock": ["warehouses", "goodsReceipts", "deliveries"], "grants": ["users", "roles", "permissions"], "modules": ["audit"]};
function groupedPages(source, allowed){
 const visible=new Set(source.filter(([p,perm])=>!perm||allowed(perm)).map(([p])=>p));
 const result=workspaceGroups.map(g=>({...g,pages:g.pages.filter(p=>visible.delete(p))})).filter(g=>g.pages.length);
 if(visible.size)result.push({id:'other',de:'Weitere Funktionen',en:'Other functions',pages:[...visible]});
 return result;
}
// Only select pages returned for this tenant and allowed by current permissions.
function entryPage(path,groups){
 const match=/^\/apps\/(sustainability|educations|automotive|marketing|pim|inventories|scm|commerce|retail|operations|hcm|timesheet)\/?$/.exec(path);
 if(!match)return 'dashboard';
 const target={sustainability:'sustainability',educations:'education',automotive:'fleet',marketing:'marketing',pim:'products',inventories:'stock',scm:'purchaseOrders',commerce:'salesOrders'}[match[1]]||'help';
 return groups.some(group=>group.pages.includes(target))?target:'dashboard';
}
function visibleGroups(){return groupedPages(pages,can);}
function guidance(p){return workspaceGuidance[p]?.[lang]||contributions.find(c=>c.page===p)?.[lang==='de'?'helpDe':'helpEn']||'';}
function relatedPages(p){const visible=new Set(visibleGroups().flatMap(g=>g.pages));return (workspaceRelated[p]||[]).filter(x=>visible.has(x));}
const expandedWorkspaces=new Set(['work']);
let lastNavigationPage=null;
function refreshSidebarContext(){
 clearMasterUsage();clearAttachments();
 const c=contributions.find(x=>x.page===page),g=visibleGroups().find(x=>x.pages.includes(page));
 $('sidebarContextTitle').textContent=(g?g[lang]+' · ':'')+t(page);
 $('sidebarContextHelp').textContent=c?.[lang==='de'?'helpDe':'helpEn']||t('helpText');
 $('sidebarWorkflow').textContent=guidance(page);
 $('sidebarDashboard').hidden=!visibleGroups().some(x=>x.pages.includes('dashboard'));
 const links=$('sidebarRelated');links.replaceChildren();
 for(const p of relatedPages(page)){const b=document.createElement('button');b.type='button';b.className='btn btn-sm btn-outline-secondary text-start';b.textContent=t(p);b.onclick=()=>open(p);links.append(b);}
 $('sidebarRelatedHeading').hidden=!links.childElementCount;
}
function nav(){
 refreshSidebarContext();const groups=visibleGroups(),root=$('nav');root.replaceChildren();
 if(lastNavigationPage!==page){const g=groups.find(g=>g.pages.includes(page));if(g)expandedWorkspaces.add(g.id);lastNavigationPage=page;}
 for(const g of groups){
  const d=document.createElement('details');d.className='workspace-group';d.open=expandedWorkspaces.has(g.id);
  const heading=document.createElement('summary');heading.textContent=g[lang];if(g.pages.includes(page))heading.classList.add('workspace-current');d.append(heading);
  const items=document.createElement('div');items.className='d-flex flex-column gap-1 mt-1';
  for(const p of g.pages){const b=document.createElement('button');b.type='button';b.className='btn btn-sm '+(page===p?'btn-primary':'btn-ghost-secondary');b.textContent=t(p);if(page===p)b.setAttribute('aria-current','page');b.onclick=()=>{auditBefore=0;inboxBefore='';open(p)};items.append(b);}
  d.append(items);d.ontoggle=()=>{if(d.open)expandedWorkspaces.add(g.id);else expandedWorkspaces.delete(g.id);};root.append(d);
 }
}
function helpWorkspace(){
 const de=lang==='de';return '<div class="card card-body mb-3"><h3>'+ (de?'Arbeiten mit Neko ERP':'Working with Neko ERP')+'</h3><p>'+ (de?'Die Navigation ist nach Geschäftsprozessen gegliedert. Berechtigungen bestimmen die sichtbaren Funktionen. Die rechte Seitenleiste zeigt Hilfestellungen und verwandte Arbeitsbereiche.':'Navigation follows business processes. Permissions determine visible features. The right sidebar shows guidance and related workspaces.')+'</p><p>'+ (de?'Fakturierung, Finanzbuchhaltung und Disposition sind noch nicht Bestandteil dieses Entwicklungsstands.':'Billing, financial accounting and materials planning are not part of this development version.')+'</p><label for="helpSearch" class="form-label">'+ (de?'Hilfe durchsuchen':'Search help')+'</label><input id="helpSearch" class="form-control" type="search"><p id="helpEmpty" class="text-secondary mt-2" hidden>'+ (de?'Keine Treffer':'No results')+'</p></div>'+visibleGroups().map(g=>'<details class="card card-body mb-2 help-group" open><summary class="fw-bold">'+esc(g[lang])+'</summary>'+g.pages.map(p=>'<article class="help-entry border-top pt-3 mt-3"><h4>'+esc(t(p))+'</h4><p>'+esc(guidance(p))+'</p><button type="button" class="btn btn-sm" data-help-page="'+esc(p)+'">'+(de?'Arbeitsbereich öffnen':'Open workspace')+'</button></article>').join('')+'</details>').join('')+'<div class="card card-body"><p>'+esc(t('scopeHelp'))+'</p><p>'+esc(t('advancedHelp'))+'</p><p>'+esc(t('auditHelp'))+'</p></div>';
}
function mountHelpWorkspace(){
 const root=$('content');for(const b of root.querySelectorAll('[data-help-page]'))b.onclick=()=>open(b.dataset.helpPage);
 $('helpSearch').oninput=()=>{const q=$('helpSearch').value.trim().toLocaleLowerCase();let count=0;for(const g of root.querySelectorAll('.help-group')){let n=0;for(const entry of g.querySelectorAll('.help-entry')){entry.hidden=!!q&&!entry.textContent.toLocaleLowerCase().includes(q);if(!entry.hidden)n++;}g.hidden=!n;if(q&&n)g.open=true;count+=n;}$('helpEmpty').hidden=!!count;};
}
const table=(heads,rows)=>'<div class="card table-responsive"><table class="table table-vcenter"><thead><tr>'+heads.map(h=>'<th>'+esc(t(h))+'</th>').join('')+'</tr></thead><tbody>'+rows.map(r=>'<tr>'+r.map(v=>'<td>'+esc(v)+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>';
const field=(key,type='text')=>'<label class="form-label">'+t(key)+'</label><input class="form-control mb-2" name="'+key+'" type="'+type+'" required>';const form=(title,body)=>'<form id="editor" class="card card-body mt-3"><h3>'+t(title)+'</h3>'+body+'<button class="btn btn-primary mt-2">'+t('save')+'</button></form>';
const activeField=()=>'<label class="form-check mt-2"><input type="checkbox" name="active" checked> '+t('active')+'</label>';
async function loadContributions(){contributions=await api('contributions');pages=contributions.map(c=>[c.page,c.permission||null]);}

Object.assign(dict.de,{objectNew:'Neu anlegen',objectEdit:'Bearbeiten',objectCancel:'Abbrechen',objectSearch:'Nach ID oder Name suchen',objectActions:'Aktionen',objectEmpty:'Keine passenden Datensätze',objectProtected:'Systemmandant bleibt aktiv.',objectNoDelete:'Deaktivierung statt Löschen: Referenzen bleiben erhalten.',objectConfirmDisable:'Datensatz wirklich deaktivieren?',objectConfirmHierarchy:'Übergeordnete Organisation wirklich ändern?',objectRelogin:'Mandant gespeichert. Bitte erneut anmelden.',objectDuplicate:'Diese ID existiert bereits.',objectStale:'Datensatz wurde geändert. Bitte neu laden.',objectPassword:'Initiales Administratorpasswort (12–256 Zeichen)',objectNewActive:'Neue Mandanten sind aktiv.'});
Object.assign(dict.en,{objectNew:'Create new',objectEdit:'Edit',objectCancel:'Cancel',objectSearch:'Search by ID or name',objectActions:'Actions',objectEmpty:'No matching records',objectProtected:'The system tenant remains active.',objectNoDelete:'Deactivate rather than delete: references are retained.',objectConfirmDisable:'Deactivate this record?',objectConfirmHierarchy:'Change the parent organization?',objectRelogin:'Tenant saved. Please sign in again.',objectDuplicate:'This ID already exists.',objectStale:'Record has changed. Reload and review.',objectPassword:'Initial administrator password (12–256 characters)',objectNewActive:'New tenants are active.'});
function iamParentChoices(rows,id){
 const byId=new Map(rows.map(x=>[x.id,x]));
 return rows.filter(x=>{const seen=new Set();let cursor=x.id;while(cursor){if(cursor===id||seen.has(cursor))return false;seen.add(cursor);cursor=byId.get(cursor)?.parent||'';}return true;});
}
function iamObjectBody(kind,old,values){
 const body={id:old?.id||values.id,name:values.name,active:values.active};
 if(kind==='tenants')return {...body,create:!old,password:old?'':values.password,active:!old||old.id==='system'?true:values.active};
 return {...body,parent:values.parent};
}
function mountIamObjects(kind,rows,run){
 const root=$('iamObjectPanel'),tenant=kind==='tenants',manage=can(kind+'.manage');let selected=null,busy=false;
 root.innerHTML='<div class="card card-body"><div class="d-flex gap-2 flex-wrap"><input id="iamObjectSearch" class="form-control" placeholder="'+esc(t('objectSearch'))+'" aria-label="'+esc(t('objectSearch'))+'">'+(manage?'<button type="button" class="btn btn-primary" id="iamObjectNew">'+esc(t('objectNew'))+'</button>':'')+'</div><div id="iamObjectList" class="mt-3"></div></div><div id="iamObjectEditor"></div>';
 const list=$('iamObjectList'),editor=$('iamObjectEditor');
 function draw(){const q=$('iamObjectSearch').value.toLocaleLowerCase();const found=rows.filter(x=>(x.id+' '+x.name).toLocaleLowerCase().includes(q)).sort((a,b)=>a.name.localeCompare(b.name,lang)||a.id.localeCompare(b.id));const headers=['id','name',...(tenant?[]:['parent']),'active',...(manage?['objectActions']:[])];list.innerHTML=found.length?'<div class="table-responsive"><table class="table table-vcenter"><thead><tr>'+headers.map(h=>'<th>'+esc(t(h))+'</th>').join('')+'</tr></thead><tbody>'+found.map(x=>'<tr>'+[x.id,x.name,...(tenant?[]:[x.parent||'—']),t(x.active?'yes':'no')].map(v=>'<td>'+esc(v)+'</td>').join('')+(manage?'<td><button type="button" class="btn btn-sm" data-object-edit="'+esc(x.id)+'">'+esc(t('objectEdit'))+'</button></td>':'')+'</tr>').join('')+'</tbody></table></div>':'<p>'+esc(t('objectEmpty'))+'</p>';for(const b of list.querySelectorAll('[data-object-edit]'))b.onclick=()=>show(rows.find(x=>x.id===b.dataset.objectEdit));}
 function show(old){if(busy)return;selected=old||null;editor.innerHTML='<form class="card card-body mt-3" id="iamObjectForm"><h3>'+esc(t(old?'objectEdit':'objectNew'))+'</h3>'+field('id')+field('name')+(tenant?(old?'':'<label>'+esc(t('objectPassword'))+'</label><input class="form-control" name="password" type="password" minlength="12" maxlength="256" required autocomplete="new-password">'):'<label>'+esc(t('parent'))+'</label><select class="form-select" name="parent"><option value="">—</option>'+iamParentChoices(rows,old?.id).map(x=>'<option value="'+esc(x.id)+'">'+esc(x.name+' · '+x.id)+'</option>').join('')+'</select>')+activeField()+'<p class="text-secondary mt-2">'+esc(t(tenant&&old?.id==='system'?'objectProtected':tenant&&!old?'objectNewActive':'objectNoDelete'))+'</p><div class="btn-list"><button class="btn btn-primary" type="submit">'+esc(t('save'))+'</button><button type="button" class="btn" id="iamObjectCancel">'+esc(t('objectCancel'))+'</button></div></form>';
 const f=$('iamObjectForm'),id=f.elements.namedItem('id'),name=f.elements.namedItem('name');id.value=old?.id||'';id.readOnly=!!old;name.value=old?.name||'';name.maxLength=200;f.active.checked=old?.active??true;f.active.disabled=tenant&&(!old||old.id==='system');if(!tenant)f.parent.value=old?.parent||'';$('iamObjectCancel').onclick=()=>{if(!busy){editor.replaceChildren();selected=null;}};
 f.onsubmit=async e=>{e.preventDefault();if(busy||run!==renderId)return;const original=selected;const body=iamObjectBody(kind,original,{id:id.value,name:name.value,active:f.active.checked,password:f.password?.value||'',parent:f.parent?.value||''});if(!original&&rows.some(x=>x.id===body.id)){error(Error(t('objectDuplicate')));return;}if(original?.active&&!body.active&&!window.confirm(t('objectConfirmDisable')))return;if(!tenant&&original&&original.parent!==body.parent&&!window.confirm(t('objectConfirmHierarchy')))return;busy=true;for(const b of f.querySelectorAll('button'))b.disabled=true;try{const current=await api(kind);if(run!==renderId)return;const latest=current.find(x=>x.id===body.id);if(original?(!latest||['name','active',...(tenant?[]:['parent'])].some(k=>latest[k]!==original[k])):!!latest)throw Error(t('objectStale'));await api(kind,body);if(run!==renderId)return;if(tenant&&body.id===me.tenant&&!body.create){reset();$('error').hidden=false;$('error').textContent=t('objectRelogin');return;}notify('saved');await open(kind);}catch(e){if(run===renderId)error(e);}finally{busy=false;for(const b of f.querySelectorAll('button'))b.disabled=false;}};
 id.focus();if(old)name.focus();}
 $('iamObjectSearch').oninput=draw;if(manage)$('iamObjectNew').onclick=()=>show(null);draw();
}
Object.assign(workspaceGuidance,{tenants:{de:'Wähle Bearbeiten direkt am Mandanten. ID bleibt unverändert. Neue Mandanten benötigen ein initiales Administratorpasswort. Änderungen am eigenen Mandanten erfordern eine erneute Anmeldung. Der Systemmandant bleibt aktiv. Löschen ist nicht verfügbar.',en:'Choose Edit on the tenant row. IDs stay unchanged. New tenants require an initial administrator password. Updating your own tenant requires signing in again. The system tenant stays active. Deletion is unavailable.'},organizations:{de:'Organisation auswählen und Bearbeiten wählen. Name, übergeordnete Organisation und Aktivstatus ändern. Deaktivierung und Hierarchieänderung bestätigen. Prüfe vorher Auswirkungen auf Benutzer und fachliche Berechtigungen. Löschen ist nicht verfügbar.',en:'Select an organization and choose Edit. Change name, parent and active status. Confirm deactivation and hierarchy changes. Review effects on users and business permissions first. Deletion is unavailable.'}});

function iamAccessBody(kind,old,v){
 const id=old?.id||v.id;
 if(kind==='users'){
  if(!v.roles.length||id==='admin'&&(!v.active||!v.roles.includes('admin')))throw Error('invalid_user');
  return {id,password:v.password,roles:v.roles,active:v.active,organization:v.organization};
 }
 if(id==='admin')throw Error('invalid_role');
 return {id,scope:v.scope,permissions:v.permissions};
}
function iamAccessSnapshot(kind,x){return JSON.stringify(kind==='users'?[x.active,x.organization,[...x.roles].sort()]:[x.scope,[...x.permissions].sort()]);}
async function mountIamAccess(kind,rows,run){
 const user=kind==='users',manage=can('iam.'+kind+'.manage'),root=$('iamAccessPanel');
 const [choices,orgs,assigned]=await Promise.all([manage?api(user?'roles':'permissions'):[],manage&&user?api('organizations'):[],!user&&can('iam.users.read')?api('users'):[]]);
 if(run!==renderId)return;
 let busy=false;
 const reserved=['iam.users.manage','iam.roles.manage','organizations.manage','tenants.read','tenants.manage'];
 root.innerHTML='<div class="card card-body"><div class="d-flex gap-2"><input id="iamAccessSearch" class="form-control" aria-label="'+esc(t('objectSearch'))+'" placeholder="'+esc(t('objectSearch'))+'">'+(manage?'<button class="btn btn-primary" id="iamAccessNew">'+esc(t('objectNew'))+'</button>':'')+'</div><div id="iamAccessList" class="mt-3"></div></div><div id="iamAccessEditor"></div>';
 const list=$('iamAccessList'),editor=$('iamAccessEditor');
 const related=x=>assigned.filter(u=>u.roles.includes(x.id)).map(u=>u.id).join(', ');
 function draw(){const q=$('iamAccessSearch').value.toLocaleLowerCase();const found=rows.filter(x=>[x.id,...(user?[x.organization,...x.roles]:[x.scope,...x.permissions,related(x)])].join(' ').toLocaleLowerCase().includes(q)).sort((a,b)=>a.id.localeCompare(b.id,lang));const headers=user?['id','roles','organization','active']:['id','permissions','scope',...(can('iam.users.read')?['users']:[])];list.innerHTML='<div class="table-responsive"><table class="table table-vcenter"><thead><tr>'+[...headers,...(manage?['objectActions']:[])].map(h=>'<th>'+esc(t(h))+'</th>').join('')+'</tr></thead><tbody>'+found.map(x=>'<tr>'+ (user?[x.id,x.roles.join(', '),x.organization,t(x.active?'yes':'no')]:[x.id,x.permissions.join(', '),t(x.scope==='tenant'?'tenantScope':x.scope),...(can('iam.users.read')?[related(x)||'—']:[])]).map(v=>'<td>'+esc(v)+'</td>').join('')+(manage?'<td>'+(user||x.id!=='admin'?'<button type="button" class="btn btn-sm" data-access-edit="'+esc(x.id)+'">'+esc(t('objectEdit'))+'</button>':'—')+'</td>':'')+'</tr>').join('')+'</tbody></table></div>';for(const b of list.querySelectorAll('[data-access-edit]'))b.onclick=()=>show(rows.find(x=>x.id===b.dataset.accessEdit));}
 function show(old){if(busy)return;const protect=user&&old?.id==='admin';const selected=user?old?.roles||[]:old?.permissions||[];const items=user?choices.map(x=>x.id):choices.filter(x=>!reserved.includes(x));const checks=[...new Set([...items,...selected])].map(x=>'<label class="form-check"><input type="checkbox" name="choice" value="'+esc(x)+'" '+(selected.includes(x)?'checked ':'')+(protect&&x==='admin'?'disabled':'')+'> '+esc(x)+'</label>').join('');
 editor.innerHTML='<form class="card card-body mt-3" id="iamAccessForm"><h3>'+esc(t(old?'objectEdit':'objectNew'))+'</h3>'+field('id')+(user?'<label>'+esc(t('optionalPassword'))+'</label><input class="form-control" name="password" type="password" minlength="12" maxlength="256" autocomplete="new-password" '+(old?'':'required')+'><label>'+esc(t('roles'))+'</label>'+checks+'<label>'+esc(t('organization'))+'</label><select class="form-select" name="organization"><option value="">—</option>'+orgs.filter(x=>x.active||x.id===old?.organization).map(x=>'<option value="'+esc(x.id)+'">'+esc(x.name)+'</option>').join('')+'</select>'+activeField(): '<label>'+esc(t('scope'))+'</label><select class="form-select" name="scope">'+['own','subtree','tenant'].map(x=>'<option value="'+x+'">'+esc(t(x==='tenant'?'tenantScope':x))+'</option>').join('')+'</select><p>'+esc(t('reserved'))+'</p>'+checks)+'<p class="text-secondary mt-2">'+esc(t('iamAccessWarning'))+'</p><div class="btn-list"><button class="btn btn-primary">'+esc(t('save'))+'</button><button type="button" class="btn" id="iamAccessCancel">'+esc(t('objectCancel'))+'</button></div></form>';
 const f=$('iamAccessForm'),id=f.elements.namedItem('id');id.value=old?.id||'';id.readOnly=!!old;if(user){f.active.checked=old?.active??true;f.active.disabled=protect;f.organization.value=old?.organization||'';}else f.scope.value=old?.scope||'own';$('iamAccessCancel').onclick=()=>{if(!busy)editor.replaceChildren();};
 f.onsubmit=async e=>{e.preventDefault();if(busy||run!==renderId)return;try{const values=[...f.querySelectorAll('[name=choice]:checked')].map(x=>x.value);const body=iamAccessBody(kind,old,{id:id.value,password:f.password?.value||'',roles:values,permissions:values,active:f.active?.checked,organization:f.organization?.value,scope:f.scope?.value});if(!window.confirm(t('iamAccessConfirm')))return;busy=true;for(const b of f.querySelectorAll('button'))b.disabled=true;const latest=(await api(kind)).find(x=>x.id===body.id);if(run!==renderId)return;if(old?(!latest||iamAccessSnapshot(kind,latest)!==iamAccessSnapshot(kind,old)):!!latest)throw Error(t('objectStale'));await api(kind,body);if(run!==renderId)return;if(user&&body.id===me.user){reset();return;}notify('saved');await open(kind);}catch(e){if(run===renderId)error(e);}finally{busy=false;for(const b of f.querySelectorAll('button'))b.disabled=false;}};id.focus();}
 $('iamAccessSearch').oninput=draw;if(manage)$('iamAccessNew').onclick=()=>show(null);draw();
}
Object.assign(dict.de,{iamAccessWarning:'Änderungen wirken auf Zugriffsrechte. Leeres Passwort erhält das bestehende Passwort. Löschen ist nicht verfügbar.',iamAccessConfirm:'Änderung der Benutzer- oder Rollenrechte bestätigen?'});
Object.assign(dict.en,{iamAccessWarning:'Changes affect access rights. An empty password keeps the existing password. Deletion is unavailable.',iamAccessConfirm:'Confirm changes to user or role permissions?'});
Object.assign(workspaceGuidance,{users:{de:'Benutzer suchen und bearbeiten. Rollen, Organisation und Aktivstatus prüfen. Bei bestehendem Benutzer das Passwort leer lassen, um es zu behalten. Der Administrator bleibt aktiv und behält die Admin-Rolle.',en:'Search and edit users. Review roles, organization and active status. Leave the password blank to keep it. The administrator stays active and retains the admin role.'},roles:{de:'Rollen bearbeiten und Berechtigungen sowie Geltungsbereich prüfen. Die Admin-Rolle ist geschützt. Die Benutzerliste zeigt direkte Rollenzuweisungen; zusätzliche Grants separat prüfen.',en:'Edit roles and review permissions and scope. The admin role is protected. The user list shows direct assignments; review additional grants separately.'}});

Object.assign(dict.de,{masterSearch:'Nummer, Name, ID oder Organisation suchen',masterAll:'Alle Status',masterImmutable:'Nummer, ID und Organisation bleiben unverändert. Bei Artikeln bleibt auch die Mengeneinheit unverändert.',masterArchived:'Archivierte Datensätze zuerst reaktivieren (inaktiv setzen), bevor Stammdaten geändert werden.',masterConfirmStatus:'Status wirklich ändern? Prüfe die Auswirkungen auf Folgeprozesse.'});
Object.assign(dict.en,{masterSearch:'Search number, name, ID or organization',masterAll:'All statuses',masterImmutable:'Number, ID and organization stay unchanged. Product units also stay unchanged.',masterArchived:'Restore archived records to inactive before changing master data.',masterConfirmStatus:'Change status? Review the impact on downstream processes.'});
function masterStatuses(old){return !old?['active']:({active:['active','inactive'],inactive:['inactive','active','archived'],archived:['archived','inactive']}[old.status]||[old.status]);}
function masterBody(kind,old,v){
 const partner=kind==='customers',archived=old?.status==='archived';
 const body={name:archived?old.name:v.name,kind:archived?old.kind:v.kind};
 if(partner){body.role=archived?old.role:v.role;if(old)return {...body,id:old.id,version:old.version,status:v.status};return {...body,organization:v.organization};}
 return {...body,id:old?.id||'',version:old?.version||0,organization:old?.organization||v.organization,unit:old?.unit||v.unit,status:old?v.status:'active'};
}
function masterRows(rows,q,status,language){q=q.trim().toLocaleLowerCase();return rows.filter(x=>(!status||x.status===status)&&[x.number,x.name,x.id,x.organization].join(' ').toLocaleLowerCase().includes(q)).sort((a,b)=>a.name.localeCompare(b.name,language)||a.id.localeCompare(b.id));}
let masterUsageRequest=0;
function clearMasterUsage(){masterUsageRequest++;const panel=$('masterUsagePanel');panel.hidden=true;panel.replaceChildren();}
async function showMasterUsage(kind,obj,run){
 if(!me?.isAdmin||run!==renderId)return;
 const request=++masterUsageRequest,panel=$('masterUsagePanel');
 const label=(de,en)=>lang==='de'?de:en;
 panel.hidden=false;panel.textContent=label('Verwendungsnachweis wird geladen …','Loading where-used report …');setSidebar('secondary',true);
 try{const data=await api('master-usage',{kind:kind==='customers'?'partner':'product',id:obj.id});if(run!==renderId||request!==masterUsageRequest)return;
 panel.innerHTML='<hr><h3 class="h5">'+esc(label('Verwendungsnachweis','Where-used report'))+'</h3><p class="fw-semibold">'+esc(obj.number+' · '+obj.name)+'</p><p class="text-secondary">'+esc(label('Nur geprüfte direkte Referenzen. Kein vollständiger Löschcheck.','Reviewed direct references only. Not a complete deletion check.'))+'</p>'+data.items.map(r=>'<div class="d-flex justify-content-between gap-2"><span>'+esc(r.relation+' / '+r.field)+'</span><strong>'+esc(r.count)+'</strong></div>').join('')+'<p class="text-secondary mt-2">'+esc(label('Physisches Löschen bleibt gesperrt.','Physical deletion remains disabled.'))+'</p>';
 }catch(e){if(run===renderId&&request===masterUsageRequest)panel.textContent=label('Verwendungsnachweis nicht verfügbar.','Where-used report unavailable.');}
}
async function mountMasterObjects(kind,run){
 const partner=kind==='customers',prefix=partner?'crm.customers':'pim.products',manage=can(prefix+'.update'),create=can(prefix+'.create');
 const response=await api(kind);if(run!==renderId)return;const root=$('masterObjectPanel');if(!partner&&!response.enabled){root.textContent=t('postgresOnly');return;}
 const rows=partner?response:response.items||[],orgs=create?await api(partner?'customer-organizations':'product-organizations'):[];if(run!==renderId)return;
 let busy=false;const select=(key,values)=>'<label class="form-label">'+esc(t(key))+'</label><select class="form-select mb-2" name="'+key+'">'+options(values.map(v=>[v,t(v)]))+'</select>';
 root.innerHTML='<div class="card card-body"><div class="d-flex gap-2 flex-wrap"><input id="masterSearch" class="form-control" aria-label="'+esc(t('masterSearch'))+'" placeholder="'+esc(t('masterSearch'))+'"><select id="masterStatus" class="form-select" aria-label="'+esc(t('partnerStatus'))+'">'+options([['',t('masterAll')],...['active','inactive','archived'].map(v=>[v,t(v)])])+'</select>'+(orgs.length?'<button type="button" class="btn btn-primary" id="masterNew">'+esc(t('objectNew'))+'</button>':'')+'</div><div id="masterList" class="mt-3"></div></div><div id="masterEditor"></div>';
 const list=$('masterList'),editor=$('masterEditor');
 function draw(){const found=masterRows(rows,$('masterSearch').value,$('masterStatus').value,lang),headers=[partner?'partnerNumber':'productNumber','name','organization','kind',partner?'partnerRole':'unit','partnerStatus','version','objectActions'];list.innerHTML=found.length?'<div class="table-responsive"><table class="table table-vcenter"><thead><tr>'+headers.map(h=>'<th>'+esc(t(h))+'</th>').join('')+'</tr></thead><tbody>'+found.map(x=>'<tr>'+[x.number||'—',x.name,x.organization,t(x.kind),t(partner?x.role:x.unit),t(x.status),x.version].map(v=>'<td>'+esc(v)+'</td>').join('')+'<td>'+(manage?'<button type="button" class="btn btn-sm" data-master-edit="'+esc(x.id)+'">'+esc(t('objectEdit'))+'</button>':'')+(me?.isAdmin?'<button type="button" class="btn btn-sm" data-master-usage="'+esc(x.id)+'">'+esc(lang==='de'?'Verwendung':'Where used')+'</button>':'')+'<button type="button" class="btn btn-sm" data-master-files="'+esc(x.id)+'">'+esc(t('attachments'))+'</button></td></tr>').join('')+'</tbody></table></div>':'<p>'+esc(t('objectEmpty'))+'</p>';for(const b of list.querySelectorAll('[data-master-edit]'))b.onclick=()=>show(rows.find(x=>x.id===b.dataset.masterEdit));for(const b of list.querySelectorAll('[data-master-files]'))b.onclick=()=>showAttachments(partner?'crm.partner':'pim.product',rows.find(x=>x.id===b.dataset.masterFiles),run);for(const b of list.querySelectorAll('[data-master-usage]'))b.onclick=()=>showMasterUsage(kind,rows.find(x=>x.id===b.dataset.masterUsage),run);}
 function show(old){if(busy||run!==renderId||(old?!manage:!orgs.length))return;clearMasterUsage();const archived=old?.status==='archived';editor.innerHTML='<form class="card card-body mt-3" id="masterForm"><h3>'+esc(t(old?'objectEdit':'objectNew'))+'</h3>'+(old?'<p>'+esc(old.number||old.id)+' · '+esc(old.id)+'</p>':'')+field('name')+select('kind',partner?['organization','person']:['goods','service','material','assembly'])+select(partner?'partnerRole':'unit',partner?['customer','supplier','both','prospect']:['EA','KG','M','L','H'])+select('partnerStatus',masterStatuses(old))+'<label>'+esc(t('organization'))+'</label><select class="form-select" name="organization">'+options(old?[[old.organization,old.organization]]:orgs.map(o=>[o.id,o.name]))+'</select><p class="text-secondary mt-2">'+esc(t(archived?'masterArchived':'masterImmutable'))+'</p><div class="btn-list"><button class="btn btn-primary" type="submit">'+esc(t('save'))+'</button><button type="button" id="masterCancel" class="btn">'+esc(t('objectCancel'))+'</button></div></form>';
 const f=$('masterForm'),get=k=>f.elements.namedItem(k);get('name').value=old?.name||'';get('kind').value=old?.kind||(partner?'organization':'goods');get(partner?'partnerRole':'unit').value=old?(partner?old.role:old.unit):(partner?'customer':'EA');get('partnerStatus').value=old?.status||'active';get('organization').disabled=!!old;get('partnerStatus').disabled=!old;get('name').readOnly=archived;get('kind').disabled=archived;get(partner?'partnerRole':'unit').disabled=archived||(!partner&&!!old);$('masterCancel').onclick=()=>{if(!busy)editor.replaceChildren();};
 f.onsubmit=async e=>{e.preventDefault();if(busy||run!==renderId)return;const status=get('partnerStatus').value;if(!masterStatuses(old).includes(status))return;if(old&&status!==old.status&&!window.confirm(t('masterConfirmStatus')))return;const body=masterBody(kind,old,{name:get('name').value,kind:get('kind').value,role:partner?get('partnerRole').value:undefined,unit:partner?undefined:get('unit').value,status,organization:get('organization').value});busy=true;for(const b of f.querySelectorAll('button'))b.disabled=true;try{await api(partner&&old?'customers/update':kind,body);if(run!==renderId)return;notify('saved');await open(kind);}catch(e){if(run===renderId)error(e);}finally{busy=false;for(const b of f.querySelectorAll('button'))b.disabled=false;}};get('name').focus();}
 $('masterSearch').oninput=draw;$('masterStatus').onchange=draw;if(orgs.length)$('masterNew').onclick=()=>show(null);draw();
}
Object.assign(dict.de,{attachments:'Anhänge',attachmentsLoading:'Anhänge werden geladen …',attachmentsNone:'Keine Anhänge vorhanden.',attachmentsUnavailable:'Anhänge nicht verfügbar.',fileUpload:'Datei hochladen',fileUploading:'Wird hochgeladen',fileDownload:'Herunterladen',fileDelete:'Löschen',fileRestore:'Wiederherstellen',fileHoldSet:'Löschsperre setzen',fileHoldRelease:'Löschsperre aufheben',fileHeld:'Löschsperre',fileDeleted:'Gelöscht',fileConfirmDelete:'Datei löschen? Sie kann nur für begrenzte Zeit wiederhergestellt werden.',fileRetained:'Aufbewahrungspflicht: Löschen möglich ab',scan_clean:'Geprüft',scan_not_scanned:'Nicht auf Schadsoftware geprüft',scan_failed:'Prüfung fehlgeschlagen, gesperrt',scan_infected:'Schadsoftware gefunden, gesperrt',file_too_large:'Die Datei ist zu groß.',unsupported_file_type:'Dateityp nicht erlaubt oder Inhalt passt nicht zur Endung.',invalid_file_name:'Ungültiger Dateiname.',empty_file:'Die Datei ist leer.',incomplete_upload:'Die Übertragung war unvollständig.',file_infected:'Schadsoftware gefunden. Die Datei wurde nicht gespeichert.',quota_exceeded:'Der Speicherplatz des Mandanten ist erschöpft.',owner_changed:'Der Datensatz wurde inzwischen geändert.',file_not_found:'Datei nicht gefunden.',file_not_released:'Die Datei ist nicht zum Herunterladen freigegeben.',legal_hold:'Die Datei hat eine Löschsperre.',retention_period:'Die Aufbewahrungsfrist läuft noch.',fileCorrect:'Fehlerhaften Upload löschen',fileCorrectReason:'Diese Datei ist aufbewahrungspflichtig. Nur versehentlich hochgeladene Dateien dürfen gelöscht werden. Begründung (wird protokolliert):',reason_required:'Eine Begründung ist erforderlich.',invalid_reason:'Die Begründung muss 3 bis 500 Zeichen lang sein.',upload_failed:'Übertragung fehlgeschlagen.'});
Object.assign(dict.en,{attachments:'Attachments',attachmentsLoading:'Loading attachments …',attachmentsNone:'No attachments.',attachmentsUnavailable:'Attachments unavailable.',fileUpload:'Upload file',fileUploading:'Uploading',fileDownload:'Download',fileDelete:'Delete',fileRestore:'Restore',fileHoldSet:'Set legal hold',fileHoldRelease:'Release legal hold',fileHeld:'Legal hold',fileDeleted:'Deleted',fileConfirmDelete:'Delete this file? It can only be restored for a limited time.',fileRetained:'Statutory retention: deletion possible from',scan_clean:'Scanned',scan_not_scanned:'Not scanned for malware',scan_failed:'Scan failed, blocked',scan_infected:'Malware found, blocked',file_too_large:'The file is too large.',unsupported_file_type:'File type not allowed, or content does not match the extension.',invalid_file_name:'Invalid file name.',empty_file:'The file is empty.',incomplete_upload:'The transfer was incomplete.',file_infected:'Malware found. The file was not stored.',quota_exceeded:'The storage quota of the tenant is exhausted.',owner_changed:'The record has changed in the meantime.',file_not_found:'File not found.',file_not_released:'The file is not released for download.',legal_hold:'The file is under legal hold.',retention_period:'The retention period is still running.',fileCorrect:'Delete mistaken upload',fileCorrectReason:'This file is subject to statutory retention. Only files uploaded by mistake may be deleted. Reason (will be logged):',reason_required:'A reason is required.',invalid_reason:'The reason must be 3 to 500 characters long.',upload_failed:'Transfer failed.'});
let attachmentRequest=0,attachmentTransfer=null;
function clearAttachments(){attachmentRequest++;attachmentTransfer?.abort();attachmentTransfer=null;const panel=$('attachmentPanel');panel.hidden=true;panel.replaceChildren();}
function fileSize(n){const u=['B','KB','MB','GB'];let i=0;while(n>=1024&&i<3){n/=1024;i++;}return new Intl.NumberFormat(lang,{maximumFractionDigits:1}).format(n)+' '+u[i];}
function attachmentHtml(data,title){
 const date=v=>new Date(v*1000).toLocaleDateString(lang),button=(f,action,label)=>'<button type="button" class="btn btn-sm" data-file-action="'+action+'" data-file="'+esc(f.id)+'">'+esc(t(label))+'</button>';
 return '<hr><h3 class="h5">'+esc(t('attachments'))+'</h3><p class="fw-semibold">'+esc(title)+'</p><div id="attachmentError" class="alert alert-danger" role="alert" hidden></div>'
 +(data.retainedUntil*1000>Date.now()?'<p class="text-secondary">'+esc(t('fileRetained')+' '+new Date(data.retainedUntil*1000).toLocaleDateString(lang,{timeZone:'UTC'}))+'</p>':'')
 +(data.canWrite?'<label class="form-label" for="attachmentFile">'+esc(t('fileUpload')+' (max. '+fileSize(data.maxBytes)+')')+'</label><input id="attachmentFile" type="file" class="form-control mb-2" accept=".pdf,.png,.jpg,.jpeg,.txt,.csv,.docx,.xlsx"><p id="attachmentProgress" class="text-secondary" role="status" hidden></p>':'')
 +(data.items.length?data.items.map(f=>'<div class="border-top py-2"><div class="fw-semibold">'+esc(f.name)+'</div><small class="text-secondary">'+esc([fileSize(f.size),f.createdBy,date(f.created),t('scan_'+f.scan),...(f.hold?[t('fileHeld')]:[]),...(f.status==='deleted'?[t('fileDeleted')]:[])].join(' · '))+'</small><div class="btn-list mt-1">'
  +(f.downloadable?button(f,'download','fileDownload'):'')
  +(data.canWrite&&f.status==='active'&&!f.hold&&data.retainedUntil*1000<=Date.now()?button(f,'delete','fileDelete'):'')
  +(data.canWrite&&f.correctable?button(f,'correct','fileCorrect'):'')
  +(data.canWrite&&f.status==='deleted'?button(f,'restore','fileRestore'):'')
  +(data.canHold?button(f,'hold',f.hold?'fileHoldRelease':'fileHoldSet'):'')+'</div></div>').join(''):'<p>'+esc(t('attachmentsNone'))+'</p>');
}
// Raw body with progress; the session token stays in the header.
function sendFile(path,file,onProgress){return new Promise((resolve,reject)=>{const x=attachmentTransfer=new XMLHttpRequest();x.open('POST','/api/v1/'+path);x.setRequestHeader('Authorization','Bearer '+token);x.setRequestHeader('Content-Type','application/octet-stream');x.upload.onprogress=e=>{if(e.lengthComputable)onProgress(Math.round(e.loaded/e.total*100));};x.onload=()=>{let d={};try{d=JSON.parse(x.responseText);}catch(e){}if(x.status===201)resolve(d);else reject(Error(d.error||'upload_failed'));};x.onerror=()=>reject(Error('upload_failed'));x.onabort=()=>reject(Error('upload_failed'));x.send(file);});}
async function showAttachments(ownerType,obj,run){
 if(run!==renderId)return;
 clearAttachments();
 const request=attachmentRequest,panel=$('attachmentPanel'),title=[obj.number,obj.name||obj.customerName||obj.supplierName].filter(Boolean).join(' · '),query='ownerType='+encodeURIComponent(ownerType)+'&ownerId='+encodeURIComponent(obj.id),stale=()=>run!==renderId||request!==attachmentRequest;
 const problem=e=>{if(stale())return;const box=$('attachmentError');box.hidden=false;box.textContent=t(e.message);};
 async function draw(){
  const data=await api('files?'+query);if(stale())return;
  panel.innerHTML=attachmentHtml(data,title);
  const input=data.canWrite&&$('attachmentFile');
  if(input)input.onchange=async()=>{
   const file=input.files[0],progress=$('attachmentProgress');if(!file)return;
   $('attachmentError').hidden=true;
   if(file.size>data.maxBytes){problem(Error('file_too_large'));input.value='';return;}
   if(!file.size){problem(Error('empty_file'));input.value='';return;}
   input.disabled=true;progress.hidden=false;progress.textContent=t('fileUploading')+' …';
   try{await sendFile('files?'+query+'&name='+encodeURIComponent(file.name),file,p=>{if(!stale())progress.textContent=t('fileUploading')+' … '+p+' %';});if(!stale())await draw();}
   catch(e){if(!stale()){problem(e);input.disabled=false;input.value='';progress.hidden=true;}}
  };
  for(const b of panel.querySelectorAll('[data-file-action]'))b.onclick=async()=>{
   const f=data.items.find(x=>x.id===b.dataset.file),action=b.dataset.fileAction;
   if(action==='delete'&&!window.confirm(t('fileConfirmDelete')))return;
   let reason='';
   if(action==='correct'){reason=window.prompt(t('fileCorrectReason'));if(reason===null)return;if(!reason.trim()){problem(Error('reason_required'));return;}}
   b.disabled=true;
   try{
    if(action==='download'){const r=await api('files/ticket',{id:f.id});if(stale())return;const a=document.createElement('a');a.href='/api/v1/files/content?ticket='+encodeURIComponent(r.ticket);a.download=f.name;document.body.append(a);a.click();a.remove();b.disabled=false;return;}
    await api('files/'+(action==='correct'?'delete':action),{id:f.id,version:f.version,...(reason?{reason}:{}),...(action==='hold'?{hold:!f.hold}:{})});if(!stale())await draw();
   }catch(e){problem(e);b.disabled=false;}
  };
 }
 panel.hidden=false;panel.textContent=t('attachmentsLoading');setSidebar('secondary',true);
 try{await draw();}catch(e){if(!stale())panel.textContent=e.message==='postgres_required'?t('postgresOnly'):t('attachmentsUnavailable');}
}
function addAttachmentButton(section,ownerType,obj,run){const b=document.createElement('button');b.type='button';b.className='btn mt-2';b.textContent=t('attachments');b.onclick=()=>showAttachments(ownerType,obj,run);section.append(b);}
Object.assign(workspaceGuidance,{customers:{de:'Geschäftspartner nach Nummer, Name oder Organisation suchen und nach Status filtern. Bearbeiten öffnet den Datensatz; Organisation und Nummer bleiben fest. Aktiv → inaktiv → archiviert. Archivierte Datensätze zuerst inaktiv setzen, dann bearbeiten. Versionskonflikte durch Neuladen und Prüfen lösen. Kein physisches Löschen.',en:'Search partners by number, name or organization and filter by status. Edit opens the record; organization and number stay fixed. Active → inactive → archived. Restore archived records to inactive before editing. Reload and review version conflicts. No physical deletion.'},products:{de:'Artikel suchen, Status filtern und direkt bearbeiten. Artikelnummer, Organisation und Mengeneinheit bleiben fest. Aktiv → inaktiv → archiviert; archivierte Artikel zuerst inaktiv setzen. Prüfe offene Belege und Lagerbestände vor Statuswechsel. Kein physisches Löschen.',en:'Search products, filter status and edit directly. Number, organization and unit remain fixed. Active → inactive → archived; restore archived products to inactive first. Review open documents and stock before status changes. No physical deletion.'}});
async function mountConsumption(run){
 const root=$('consumptionPanel'),tr=(de,en)=>lang==='de'?de:en,path='sustainability/records';
 let data;
 try{data=await api(path);}
 catch(e){if(run!==renderId)return;if(e.message==='postgres_required'){root.textContent=t('postgresOnly');return;}throw e;}
 if(run!==renderId)return;
 const orgs=data.organizations||[],rows=data.items||[];
 const labels={energy:tr('Energie','Energy')+' (kWh)',water:tr('Wasser','Water')+' (m³)',fuel:tr('Kraftstoff','Fuel')+' (L)'};
 const month=tr('Monat','Month'),org=tr('Organisation','Organization'),meter=tr('Messstelle','Meter');
 const option=(value,label)=>`<option value="${esc(value)}">${esc(label)}</option>`;
 const choices=values=>[...new Set(values)].map(v=>option(v,v)).join('');
 const number=value=>lang==='de'?value.replace('.',','):value;
 const all=option('',tr('Alle','All'));
 root.innerHTML=`<div class="card card-body mb-3">
  <h3>${tr('Monatsverbrauch','Monthly consumption')}</h3>
  <div class="row mb-3"><div class="col"><label for="consYear">${tr('Jahr','Year')}</label>
  <select id="consYear" class="form-select">${all+choices(rows.map(r=>r.period.slice(0,4)))}</select></div>
  <div class="col"><label for="consOrg">${org}</label>
  <select id="consOrg" class="form-select">${all+choices(rows.map(r=>r.organization))}</select></div></div>
  <div id="consTotals" class="table-responsive"></div>
  <details><summary>${tr('Einzelwerte','Meter details')}</summary><div id="consDetails" class="table-responsive"></div></details></div>`;
 function table(head,body){
  const cells=(tag,values)=>values.map(v=>'<'+tag+'>'+esc(v)+'</'+tag+'>').join('');
  return body.length?'<table class="table"><thead><tr>'+cells('th',head)+'</tr></thead><tbody>'+
   body.map(row=>'<tr>'+cells('td',row)+'</tr>').join('')+'</tbody></table>':tr('Keine Daten','No records');
 }
 function draw(){
  const year=$('consYear').value,organization=$('consOrg').value;
  const visible=rows.filter(r=>r.period.startsWith(year)&&(!organization||r.organization===organization));
  const groups=new Map();
  for(const r of visible){
   const key=JSON.stringify([r.period,r.organization]);
   if(!groups.has(key))groups.set(key,{period:r.period,organization:r.organization});
   groups.get(key)[r.metric]=number(r.monthlyTotal);
  }
  $('consTotals').innerHTML=table([month,org,...Object.values(labels)],
   [...groups.values()].map(g=>[g.period,g.organization,...Object.keys(labels).map(k=>g[k]??'—')]));
  $('consDetails').innerHTML=table([month,org,meter,tr('Verbrauchsart','Resource'),tr('Menge','Amount')],
   visible.map(r=>[r.period,r.organization,r.meter,labels[r.metric],number(r.amount)]));
 }
 $('consYear').onchange=$('consOrg').onchange=draw;draw();
 if(!orgs.length)return;
 root.insertAdjacentHTML('beforeend',`<form id="consCreate" class="card card-body">
  <h3>${tr('Monatswert erfassen','Record monthly usage')}</h3>
  <p>${tr('Verbrauch des Monats eingeben, keinen Zählerstand.','Enter usage for the month, not the cumulative meter reading.')}</p>
  <div class="row g-2">
  <div class="col-md-4"><label for="consOwner">${org}</label><select class="form-select" name="organization" id="consOwner">${choices(orgs)}</select></div>
  <div class="col-md-4"><label for="consPeriod">${month}</label><input class="form-control" type="month" name="period" id="consPeriod" placeholder="2026-12" required></div>
  <div class="col-md-4"><label for="consMeter">${meter}</label><input class="form-control" name="meter" id="consMeter" maxlength="80" required></div>
  <div class="col-md-6"><label for="consMetric">${tr('Verbrauchsart','Resource')}</label><select class="form-select" name="metric" id="consMetric">
  ${Object.entries(labels).map(([v,l])=>option(v,l)).join('')}</select></div>
  <div class="col-md-6"><label for="consAmount">${tr('Menge','Amount')}</label><input class="form-control" inputmode="decimal" name="amount" id="consAmount" required></div></div>
  <button class="btn btn-primary mt-3">${tr('Speichern','Save')}</button></form>`);
 $('consCreate').onsubmit=async e=>{
  e.preventDefault();
  const form=e.currentTarget,button=form.querySelector('button');
  if(run!==renderId||button.disabled)return;
  button.disabled=true;$('error').hidden=true;
  const record=Object.fromEntries(new FormData(form));
  record.amount=record.amount.trim().replace(',','.');
  try{await api(path,record);if(run===renderId)await mountConsumption(run);}
  catch(err){
   const messages={duplicate_consumption:tr('Monatswert bereits vorhanden.','Monthly reading already exists.'),
    invalid_record:tr('Monat und Messstelle prüfen. Menge ab 0 mit bis zu drei Nachkommastellen eingeben.','Check month and meter. Enter a nonnegative amount with up to three decimals.')};
   if(run===renderId)error(new Error(messages[err.message]||err.message));
  }finally{button.disabled=false;}
 };
}
async function mountEducation(run){
 const root=$('educationPanel'),tr=(de,en)=>lang==='de'?de:en,path='education/records';
 let data;
 try{data=await api(path);}
 catch(e){if(run!==renderId)return;if(e.message==='postgres_required'){root.textContent=t('postgresOnly');return;}throw e;}
 if(run!==renderId)return;
 const orgs=data.organizations||[],rows=data.items||[];
 const states={expiring:tr('Läuft in 0–30 Tagen ab','Expires in 0–30 days'),expired:tr('Abgelaufen','Expired'),
  valid:tr('Über 30 Tage gültig','Valid beyond 30 days'),future:tr('Noch nicht gültig','Not yet valid')};
 const fields={organization:tr('Organisation','Organization'),person:tr('Personalreferenz','Person reference'),
  qualification:tr('Qualifikation','Qualification'),certificate:tr('Nachweisnummer','Certificate number'),
  starts:tr('Gültig ab','Valid from'),ends:tr('Gültig bis','Valid through')};
 const option=(value,label)=>`<option value="${esc(value)}">${esc(label)}</option>`;
 root.innerHTML=`<div class="card card-body mb-3">
  <label for="eduFilter">${tr('Gültigkeit am','Validity on')} ${esc(data.asOf)} (UTC)</label>
  <select id="eduFilter" class="form-select mb-3">${option('',tr('Alle','All')+' ('+rows.length+')')}
  ${Object.entries(states).map(([v,l])=>option(v,l+' ('+rows.filter(r=>r.status===v).length+')')).join('')}</select>
  <div id="eduList" class="table-responsive"></div></div>`;
 const filter=$('eduFilter');
 function draw(){
  const visible=rows.filter(r=>!filter.value||r.status===filter.value);
  $('eduList').innerHTML=visible.length?`<table class="table"><thead><tr>
   ${Object.values(fields).map(l=>'<th>'+esc(l)+'</th>').join('')}<th>Status</th></tr></thead><tbody>
   ${visible.map(r=>'<tr>'+Object.keys(fields).map(k=>'<td>'+esc(r[k])+'</td>').join('')+
    '<td>'+esc(states[r.status])+'</td></tr>').join('')}</tbody></table>`:tr('Keine Nachweise','No certificates');
 }
 filter.onchange=draw;draw();
 if(!orgs.length)return;
 root.insertAdjacentHTML('beforeend',`<form id="eduCreate" class="card card-body">
  <h3>${tr('Nachweis erfassen','Record certificate')}</h3>
  <div class="row g-2">${Object.entries(fields).map(([key,label])=>`<div class="col-md-4">
  <label for="edu-${key}">${esc(label)}</label>
  ${key==='organization'?`<select class="form-select" name="organization" id="edu-organization">
  ${orgs.map(o=>option(o,o)).join('')}</select>`:
  `<input required class="form-control" name="${key}" id="edu-${key}" type="${['starts','ends'].includes(key)?'date':'text'}">`}</div>`).join('')}</div>
  <button class="btn btn-primary mt-3">${tr('Speichern','Save')}</button></form>`);
 $('eduCreate').onsubmit=async e=>{
  e.preventDefault();
  const form=e.currentTarget,button=form.querySelector('button');
  if(run!==renderId||button.disabled)return;
  button.disabled=true;$('error').hidden=true;
  try{await api(path,Object.fromEntries(new FormData(form)));if(run===renderId)await mountEducation(run);}
  catch(err){
   const messages={duplicate_certificate:tr('Nachweisnummer bereits erfasst.','Certificate already recorded.'),
    invalid_record:tr('Bitte Angaben und Zeitraum prüfen.','Check fields and date range.')};
   if(run===renderId)error(new Error(messages[err.message]||err.message));
  }finally{button.disabled=false;}
 };
}
async function mountFleet(run){
 const root=$('fleetPanel'),tr=(de,en)=>lang==='de'?de:en;
 let data;
 try{data=await api('fleet/vehicles');}
 catch(e){if(run!==renderId)return;if(e.message==='postgres_required'){root.textContent=t('postgresOnly');return;}throw e;}
 if(run!==renderId)return;
 const owners=data.owners||[],scopes=data.assignmentScopes||[],targets=scopes.filter(Boolean);
 const vehicles=data.items||[],org=id=>id||'—';
 const today=new Date(),date=[today.getFullYear(),String(today.getMonth()+1).padStart(2,'0'),String(today.getDate()).padStart(2,'0')].join('-');
 let selected=vehicles[0]?.id,seq=0;
 let inventory=null;
 function updateDrivePlates(){
  const input=$('drivePlate');
  if(!input)return;
  const before=input.value;
  const entries=inventory?.filter(p=>['available','reserved'].includes(p.status))||[];
  input.parentElement.hidden=input.disabled=!inventory;
  input.innerHTML=options([['',tr('Ohne Vorabreservierung','No advance reservation')],
   ...entries.map(p=>[p.plate,p.plate+(p.status==='reserved'?tr(' · weitere Termine',' · other bookings'):'')])]);
  if(entries.some(p=>p.plate===before))input.value=before;
 }
 async function loadService(panel,vehicle){
  inventory=null;
  updateDrivePlates();
  const current=()=>run===renderId&&panel.isConnected&&$('fleetVehicle').value===vehicle;
  panel.replaceChildren();
  const view=document.createElement('section');
  view.className='card card-body mt-3';
  panel.append(view);
  const live=()=>current()&&view.isConnected;
  let info;
  try{info=await api('fleet/service?'+new URLSearchParams({vehicle}));}
  catch(e){if(live())error(new Error(message(e)));return;}
  if(!live())return;
  const types={inspection:tr('Prüfung','Inspection'),maintenance:tr('Wartung','Maintenance'),warranty:tr('Garantie','Warranty')};
  const states={unknown:tr('Zählerstand fehlt','Reading missing'),planned:tr('Geplant','Planned'),soon:tr('In 30 Tagen fällig oder früher','Due within 30 days'),
   due:tr('Fällig','Due'),overdue:tr('Überfällig','Overdue'),passed:tr('Bestanden','Passed'),
   failed:tr('Nicht bestanden','Failed'),done:tr('Erledigt','Done'),future:tr('Noch nicht gültig','Not active yet'),
   active:tr('Gültig','Active'),expiring:tr('Läuft binnen 30 Tagen ab','Expires within 30 days'),expired:tr('Abgelaufen','Expired')};
  view.innerHTML=`<h3>${tr('Prüfungen, Wartung und Garantien','Inspections, maintenance and warranties')}</h3>
   <p>${esc(info.asOf)} UTC · ${tr('Termine sperren keine Buchungen.','Appointments do not block bookings.')}</p>
   <div id="meterList" class="mb-2"></div>
   <div id="careList" aria-live="polite"></div>`;
  if(info.plateManager){
   const section=document.createElement('section');
   section.className='border-bottom pb-3 mb-3';
   view.prepend(section);
   section.innerHTML=`<h3>${tr('Händlerkennzeichen','Dealer plates')}</h3>`;
   inventory=info.stock||[];
   updateDrivePlates();
   const states={available:tr('Frei','Available'),reserved:tr('Reserviert','Reserved'),
    issued:tr('Ausgegeben','Issued'),disabled:tr('Gesperrt','Disabled')};
   section.insertAdjacentHTML('beforeend',`<form id="stockForm" class="d-flex gap-2 align-items-end mb-3">
    <label>${tr('Bestand der Organisation','Organization inventory')}
     <input class="form-control" name="plate" required maxlength="48"></label>
    <button class="btn btn-outline-primary">${tr('Aufnehmen','Register')}</button>
    </form><div id="stockList" class="mb-3" aria-live="polite"></div>`);
   const register=$('stockForm');
   register.onsubmit=e=>{
    e.preventDefault();
    const plate=register.elements.plate.value;
    if(live()&&confirm(plate+' · '+tr('Aufnehmen?','Register?')))
     submitLoan(register.querySelector('button'),'/stock',{plate,action:'register'});
   };
   for(const p of inventory){
    const row=document.createElement('div');
    row.className='d-flex justify-content-between align-items-center border-bottom py-1';
    row.textContent=p.plate+' · '+states[p.status];
    if(['available','disabled'].includes(p.status)){
     const action=p.status==='disabled'?'enable':'disable';
     const button=document.createElement('button');
     button.className='btn btn-sm btn-outline-secondary';
     button.textContent=action==='enable'?tr('Freigeben','Enable'):tr('Sperren','Disable');
     button.onclick=()=>{
      if(live()&&confirm(p.plate+' · '+button.textContent+'?'))
       submitLoan(button,'/stock',{plate:p.plate,action});
     };
     row.append(button);
    }
    $('stockList').append(row);
   }
   const loans=info.loans||[];
   const open=loans.find(l=>!l.returned);
   async function submitLoan(button,path,data){
    await save(button,async()=>{
     try{
      await api('fleet/plates'+path,{vehicle,...data});
      if(live()&&path==='/return')panel.dispatchEvent(new Event('plateReturned'));
     }
     finally{if(live())await loadService(panel,vehicle);}
    });
   }
   if(open){
    const summary=document.createElement('p');
    summary.id='activePlate';
    summary.textContent=[open.plate,open.trip,open.issued+' UTC'].filter(Boolean).join(' · ');
    const back=document.createElement('button');
    back.id='returnPlate';
    back.className='btn btn-outline-primary';
    back.textContent=tr('Rückgabe erfassen','Record return');
    back.onclick=()=>{
     if(live()&&confirm(open.plate+' · '+back.textContent+'?'))submitLoan(back,'/return',{id:open.id});
    };
    section.append(summary,back);
   }else{
    section.insertAdjacentHTML('beforeend',`<form id="plateForm">
     <label for="dealerPlate">${tr('Kennzeichen','Plate number')}</label>
     <select id="dealerPlate" name="plate" class="form-select mb-2" required>
      ${options([['',tr('Freies Kennzeichen wählen','Select available plate')],...inventory.filter(p=>p.status==='available').map(p=>[p.plate,p.plate])])}
     </select>
     <label for="plateTrip">${tr('Fahrtreferenz (optional)','Trip reference (optional)')}</label>
     <input id="plateTrip" name="trip" class="form-control mb-2" maxlength="80">
     <button class="btn btn-primary">${tr('Kennzeichen ausgeben','Issue plate')}</button></form>`);
    const issue=$('plateForm');
    issue.onsubmit=e=>{
     e.preventDefault();
     const data=Object.fromEntries(new FormData(issue));
     if(live()&&confirm(data.plate+' · '+tr('Ausgeben?','Issue?')))
      submitLoan(issue.querySelector('button'),'',data);
    };
   }
   const history=document.createElement('details');
   history.id='plateHistory';
   history.innerHTML=`<summary class="mt-2">${tr('Letzte Rückgaben','Recent returns')} (UTC)</summary>`;
   for(const loan of loans.filter(l=>l.returned)){
    const line=document.createElement('div');
    line.textContent=[loan.plate,loan.trip,loan.issued+' → '+loan.returned].filter(Boolean).join(' · ');
    history.append(line);
   }
   if(history.childElementCount>1)section.append(history);
  }
  const units=options([['km',tr('Kilometer','Kilometres')],['h',tr('Betriebsstunden','Operating hours')]]);
  const meters=$('meterList');
  for(const m of info.meters||[]){
   const line=document.createElement('div');
   line.textContent=m.value+' '+m.unit+' · '+m.recorded+' UTC';
   meters.append(line);
  }
  if(info.writable){
   meters.insertAdjacentHTML('beforeend',`<form id="meterForm" class="d-flex gap-2 flex-wrap my-2 align-items-end">
    <label>${tr('Zähler','Meter')}<select class="form-select" name="unit">${units}</select></label>
    <label>${tr('Neuer Stand (ganzzahlig)','New reading (whole units)')}<input class="form-control" name="value" type="number" min="0" max="999999999" required></label>
    <button class="btn btn-outline-primary">${tr('Stand speichern','Save reading')}</button></form>`);
   const meter=$('meterForm');
   meter.onsubmit=e=>{
    e.preventDefault();
    if(!live())return;
    const data=Object.fromEntries(new FormData(meter));
    if(!confirm(data.value+' '+data.unit+' · '+tr('Verbindlich speichern?','Confirm reading?')))return;
    save(meter.querySelector('button'),async()=>{
     await api('fleet/meter',{vehicle,...data});
     if(live())await loadService(panel,vehicle);
    });
   };
  }
  const list=$('careList');
  if(!info.items?.length)list.textContent=tr('Noch keine Einträge.','No entries yet.');
  for(const entry of info.items||[]){
   const row=document.createElement('div');
   row.className='border-top py-2';
   const dates=entry.kind==='warranty'?entry.starts+' – '+entry.ends:entry.starts;
   const tone=['overdue','failed','expired'].includes(entry.status)?'text-danger':'';
   row.innerHTML=`<strong>${esc(types[entry.kind])} · ${esc(entry.reference)}</strong>
    <div>${esc(dates)} · <strong class="${tone}">${esc(states[entry.status])}</strong> ${esc(entry.completed)}</div>`;
   if(entry.unit){
    const limit=document.createElement('div');
    limit.textContent=tr('Grenze','Limit')+' '+entry.limit+' '+entry.unit+
     (entry.interval?' · '+tr('Intervall','Interval')+' '+entry.interval+' '+entry.unit:'');
    row.append(limit);
   }
   let stop;
   if(entry.repeatDays){
    const cycle=document.createElement('div');
    cycle.textContent=tr('Wartungsintervall','Maintenance interval')+' · '+entry.repeatDays+tr(' Tage',' days');
    if(info.writable&&!entry.outcome){
     const label=document.createElement('label');
     label.className='d-block mt-1';
     stop=document.createElement('input');
     stop.type='checkbox';
     stop.name='stopSeries';
     label.append(stop,tr(' Serie mit diesem Abschluss beenden',' End series on completion'));
     cycle.append(label);
    }
    row.append(cycle);
   }
   const checks=[];
   for(const [i,name] of (entry.checklist||[]).entries()){
    const label=document.createElement('label');
    label.className='d-block mt-1';
    label.textContent=name+' · ';
    if(entry.outcome)label.append(states[entry.results[i]]);
    else if(info.writable){
     const select=document.createElement('select');
     select.className='form-select';
     select.innerHTML=options([['','—'],['passed',states.passed],['failed',states.failed]]);
     select.required=true;
     label.append(select);
     checks.push(select);
    }
    row.append(label);
   }
   if(checks.length){
    const submit=document.createElement('button');
    submit.className='btn btn-sm btn-outline-primary mt-2';
    submit.textContent=tr('Prüfung abschließen','Complete inspection');
    submit.onclick=()=>{
     if(!live()||checks.some(c=>!c.reportValidity()))return;
     const results=checks.map(c=>c.value);
     const outcome=results.includes('failed')?'failed':'passed';
     if(!confirm(entry.reference+' · '+states[outcome]+'?'))return;
     save(submit,async()=>{
      try{await api('fleet/finish',{vehicle,id:entry.id,outcome,results});}
      finally{if(live())await loadService(panel,vehicle);}
     });
    };
    row.append(submit);
   }else if(info.writable&&!entry.outcome&&entry.kind!=='warranty'){
    for(const outcome of entry.kind==='inspection'?['passed','failed']:['done']){
     const button=document.createElement('button');
     button.className='btn btn-sm btn-outline-primary mt-2 me-2';
     button.textContent=states[outcome];
     button.dataset.outcome=outcome;
     button.onclick=()=>{
      const stopSeries=!!stop?.checked;
      const action=!stop?'':stopSeries?tr(' · Serie beenden',' · End series'):
       tr(' · Folgewartung anlegen',' · Schedule next service');
      if(!live()||!confirm(entry.reference+' · '+states[outcome]+action+'?'))return;
      save(button,async()=>{
       try{await api('fleet/finish',{vehicle,id:entry.id,outcome,stopSeries});}
       finally{if(live())await loadService(panel,vehicle);}
      });
     };
     row.append(button);
    }
   }
   list.append(row);
  }
  if(!info.writable)return;
  view.insertAdjacentHTML('beforeend',`<form id="careForm" class="border-top pt-3 mt-2">
   <label for="careKind">${tr('Art','Type')}</label>
   <select name="kind" id="careKind" class="form-select mb-2">${options(Object.entries(types))}</select>
   <label for="careRef">${tr('Bezeichnung oder Vertragsnummer','Description or contract number')}</label>
   <input id="careRef" name="reference" class="form-control mb-2" required maxlength="120">
   <label id="careLabel" for="careStart"></label>
   <input type="date" name="starts" id="careStart" required class="form-control mb-2" value="${esc(info.asOf)}">
   <div id="careRange"><label for="careEnd">${tr('Gültig bis einschließlich','Valid through')}</label>
   <input type="date" name="ends" id="careEnd" class="form-control mb-2"></div>
   <label id="checkFields">${tr('Prüfpunkte (optional, je eine Zeile, maximal 12)','Checklist (optional, one per line, up to 12)')}
    <textarea id="checkNames" class="form-control mb-2"></textarea></label>
   <div id="repeatFields">
    <label for="repeatDays">${tr('Folgewartung in Tagen ab Abschluss (optional)','Days from completion to next service (optional)')}</label>
    <input id="repeatDays" name="repeatDays" type="number" min="1" max="3650" class="form-control">
    <p class="text-secondary">${tr('Leer lassen für einmalige Wartung. Vor Abschluss den Zählerstand aktualisieren.',
     'Leave blank for one-time maintenance. Update the reading before completion.')}</p>
   </div>
   <div id="limitFields"><label for="careUnit">${tr('Zusätzliche Zählergrenze','Additional meter limit')}</label>
    <select id="careUnit" class="form-select mb-2"><option value="">${tr('Nur Datum','Date only')}</option>${units}</select>
    <label id="limitLabel" for="careLimit"></label>
    <input id="careLimit" type="number" required min="1" max="999999999" class="form-control mb-2"></div>
   <button class="btn btn-primary">${tr('Eintrag speichern','Save entry')}</button></form>`);
  const form=$('careForm'),kind=$('careKind'),end=$('careEnd');
  function mode(){
   const warranty=kind.value==='warranty';
   const inspection=kind.value==='inspection';
   $('repeatFields').hidden=$('repeatDays').disabled=kind.value!=='maintenance';
   $('checkFields').hidden=!inspection;
   $('limitFields').hidden=inspection;
   $('limitLabel').hidden=$('careLimit').hidden=$('careLimit').disabled=inspection||!$('careUnit').value;
   $('limitLabel').textContent=warranty?tr('Absolute Garantiegrenze','Absolute warranty limit'):
    tr('Intervall ab aktuellem Stand','Interval from current reading');
   $('careRange').hidden=end.disabled=!warranty;
   end.required=warranty;end.min=$('careStart').value;
   $('careLabel').textContent=warranty?tr('Gültig ab','Valid from'):tr('Fälligkeit','Due date');
  }
  kind.onchange=()=>{$('careLimit').value='';mode();};
  $('careUnit').onchange=()=>{$('careLimit').value='';mode();};
  $('careStart').oninput=mode;mode();
  form.onsubmit=e=>{
   e.preventDefault();
   if(!live())return;
   const entry=Object.fromEntries(new FormData(form));
   if(entry.kind==='inspection')entry.checklist=$('checkNames').value.split('\n').map(s=>s.trim()).filter(Boolean);
   else if($('careUnit').value){
    entry.unit=$('careUnit').value;
    entry[entry.kind==='warranty'?'limit':'interval']=$('careLimit').value;
   }
   if(entry.kind!=='warranty')entry.ends=entry.starts;
   save(form.querySelector('button'),async()=>{
    await api('fleet/service',{vehicle,...entry});
    if(live())await loadService(panel,vehicle);
   });
  };
 }
 function message(err){
  if(err.message==='follow_up_conflict')return tr('Wartung bleibt offen. Folgetermin bereits belegt oder Zählergrenze überschritten.',
   'Maintenance remains open. Next date conflicts or meter limit exceeded.');
  if(err.message==='drive_unavailable')return tr('Ausgabe nur während der Probefahrt mit freiem Fahrzeug und Kennzeichen möglich.',
   'Issue requires an active test drive window, available vehicle and plate.');
  if(err.message==='stock_conflict')return tr('Kennzeichen bereits erfasst, vergeben oder reserviert.','Plate already registered, issued or reserved.');
  if(err.message==='reservation_conflict')return tr('Fahrzeug oder Kennzeichen für diesen Zeitraum nicht verfügbar.','Vehicle or plate unavailable for this window.');
  if(err.message==='plate_unavailable')return tr('Kennzeichen oder Fahrzeug bereits belegt.','Plate or vehicle already in use.');
  if(err.message==='loan_not_open')return tr('Ausgabe nicht mehr offen.','Loan is no longer open.');
  if(err.message==='meter_required')return tr('Zuerst den Zählerstand erfassen.','Record a reading first.');
  if(err.message==='meter_not_increasing')return tr('Der neue Stand muss höher sein.','The new reading must be higher.');
  if(err.message==='duplicate_entry')return tr('Eintrag bereits vorhanden.','Entry already exists.');
  if(err.message==='entry_not_open')return tr('Eintrag nicht mehr offen.','Entry is no longer open.');
  if(err.message==='vehicle_unavailable')return tr('Zeitraum inzwischen belegt. Bitte erneut prüfen.','Dates already booked. Check again.');
  if(err.message==='duplicate_fleet_number')return tr('Fahrzeugnummer bereits vergeben.','Fleet number already in use.');
  if(err.message==='invalid_fleet_input')return tr('Bitte Nummer und Zeitraum prüfen.','Check number and date range.');
  return err.message;
 }
 async function save(button,action){
  if(run!==renderId||button.disabled||!button.isConnected)return;
  button.disabled=true;
  $('error').hidden=true;
  try{await action();}
  catch(e){if(run===renderId)error(new Error(message(e)));}
  finally{button.disabled=false;}
 }
 function draw(){
  ++seq;
  root.innerHTML='<div class="row g-3"><div class="col-lg-5" id="fleetMaster"></div><div class="col-lg-7" id="fleetSchedule"></div></div>';
  const master=$('fleetMaster'),schedule=$('fleetSchedule');
  if(owners.length){
   master.innerHTML=`<form class="card card-body" id="vehicleCreate">
    <h3>${tr('Neues Fahrzeug','New vehicle')}</h3>
    <label for="fleetNumber">${tr('Fahrzeugnummer','Fleet number')}</label>
    <input required class="form-control mb-2" name="number" id="fleetNumber" maxlength="32" pattern="[A-Za-z0-9][A-Za-z0-9.\\-]{0,31}">
    <label for="fleetModel">${tr('Modell','Model')}</label>
    <input required class="form-control mb-2" name="model" id="fleetModel" maxlength="120">
    <label for="fleetPlate">${tr('Kennzeichen (optional)','Plate (optional)')}</label>
    <input class="form-control mb-2" name="plate" id="fleetPlate" maxlength="32">
    <label for="fleetOwner">${tr('Verantwortliche Organisation','Owning organization')}</label>
    <select class="form-select mb-3" name="organization" id="fleetOwner">${options(owners.map(id=>[id,org(id)]))}</select>
    <button class="btn btn-primary">${tr('Anlegen','Create')}</button></form>`;
   $('vehicleCreate').onsubmit=e=>{
    e.preventDefault();
    const f=e.currentTarget;
    save(f.querySelector('button'),async()=>{
     const created=await api('fleet/vehicles',Object.fromEntries(new FormData(f)));
     if(run!==renderId)return;
     vehicles.push(created);selected=created.id;draw();
    });
   };
  }
  if(!vehicles.length){schedule.textContent=tr('Noch keine Fahrzeuge sichtbar.','No vehicles visible.');return;}
  schedule.innerHTML=`<form class="card card-body mb-3" id="fleetCheck">
   <h3>${tr('Verfügbarkeit','Availability')}</h3>
   <label for="fleetVehicle">${tr('Fahrzeug','Vehicle')}</label>
   <select class="form-select mb-3" id="fleetVehicle" name="vehicle">${options(vehicles.map(v=>[v.id,[v.number,v.model,v.plate,org(v.organization)].filter(Boolean).join(' · ')]))}</select>
   <div class="row mb-3"><div class="col"><label for="fleetStart">${tr('Von','From')}</label>
   <input type="date" class="form-control" id="fleetStart" required name="starts" value="${date}"></div>
   <div class="col"><label for="fleetEnd">${tr('Bis einschließlich','Through')}</label>
   <input type="date" class="form-control" id="fleetEnd" required name="ends" value="${date}"></div></div>
   <button class="btn btn-outline-primary">${tr('Prüfen','Check')}</button></form>
   <div id="fleetResult" aria-live="polite"></div><div id="drivePanel"></div><div id="fleetService"></div>`;
  $('fleetVehicle').value=selected;
  const panel=$('fleetService');
  $('fleetVehicle').onchange=e=>{selected=e.target.value;loadService(panel,selected);};
  loadService(panel,selected);
  const check=$('fleetCheck'),result=$('fleetResult');
  const drives=$('drivePanel');
  panel.addEventListener('plateReturned',()=>{if(result.childElementCount)refresh();});
  check.oninput=()=>{++seq;drives.replaceChildren();result.replaceChildren();$('fleetEnd').min=$('fleetStart').value;};
  check.onsubmit=e=>{e.preventDefault();refresh();};
  async function refresh(){
   const stamp=++seq, query=new URLSearchParams(new FormData(check)), current=()=>run===renderId&&seq===stamp;
   result.replaceChildren();
   drives.replaceChildren();
   const vehicle=vehicles.find(v=>v.id===query.get('vehicle'));
   const editable=scopes.includes(vehicle.organization);
   try{
    const response=await api('fleet/assignments?'+query);
    if(!current())return;
    if(editable&&targets.length){
     drives.innerHTML=`<form id="driveForm" class="card card-body my-3">
      <h3>${tr('Probefahrt reservieren','Reserve test drive')}</h3>
      <label for="driveRef">${tr('Fahrtreferenz','Trip reference')}</label>
      <input id="driveRef" class="form-control mb-2" name="reference" required maxlength="80">
      <label for="driveOrg">${tr('Zielorganisation','Destination organization')}</label>
      <select class="form-select mb-2" id="driveOrg" name="destination">${options(targets.map(id=>[id,id]))}</select>
      <label for="driveDate">${tr('Datum','Date')} (UTC)</label>
      <input id="driveDate" class="form-control mb-2" type="date" name="date" required value="${esc(query.get('starts'))}">
      <div class="row mb-2"><label class="col">${tr('Von','From')} (UTC)
       <input class="form-control" type="time" required name="begins" value="09:00"></label>
       <label class="col">${tr('Bis','Until')} (UTC)
       <input class="form-control" type="time" required name="until" value="10:00"></label></div>
      <label hidden>${tr('Händlerkennzeichen vorab reservieren','Reserve dealer plate')}
       <select class="form-select mb-2" name="plate" id="drivePlate"></select></label>
      <button class="btn btn-primary">${tr('Probefahrt buchen','Book test drive')}</button></form>`;
     const form=$('driveForm');
     updateDrivePlates();
     form.onsubmit=e=>{
      e.preventDefault();
      if(!current())return;
      const data=Object.fromEntries(new FormData(form));
      save(form.querySelector('button'),async()=>{
       await api('fleet/drives',{vehicle:vehicle.id,...data});
       if(current()){
        if(data.plate)await loadService(panel,vehicle.id);
        if(!current())return;
        $('fleetStart').value=$('fleetEnd').min=$('fleetEnd').value=data.date;
        await refresh();
       }
      });
     };
    }
    if(response.available){
     result.innerHTML='<p class="alert alert-success">'+tr('Frei','Available')+'</p>';
     if(!editable)return;
     if(!targets.length){result.append(tr('Keine Zielorganisation verfügbar.','No destination organization available.'));return;}
     result.insertAdjacentHTML('beforeend',`<label for="fleetTarget">${tr('Zielorganisation','Destination organization')}</label>
      <select class="form-select mb-2" id="fleetTarget">${options(targets.map(id=>[id,id]))}</select>
      <button class="btn btn-primary" id="fleetAssign">${tr('Zuordnen','Assign')}</button>`);
     $('fleetAssign').onclick=e=>save(e.currentTarget,async()=>{
      try{await api('fleet/assignments',{...Object.fromEntries(query),destination:$('fleetTarget').value});}
      finally{if(current())await refresh();}
     });
    }else{
     result.innerHTML='<p class="alert alert-warning">'+tr('Belegt','Booked')+'</p>';
     for(const a of response.items){
      const row=document.createElement('div');
      row.className='card card-body mb-2';
      row.textContent=a.starts+' – '+a.ends+' · '+org(a.destination);
      if(a.reference){
       row.textContent=[tr('Probefahrt','Test drive'),a.reference,a.starts,a.begins+' – '+a.until+' UTC',org(a.destination),
        a.plate,a.loanState==='issued'?tr('Ausgegeben','Issued'):a.loanState==='returned'?tr('Zurückgegeben','Returned'):a.plate?tr('Reserviert','Reserved'):''].filter(Boolean).join(' · ');
       const utc=new Date().toISOString();
       if(a.canIssue&&a.starts===utc.slice(0,10)&&a.begins<=utc.slice(11,16)&&utc.slice(11,16)<a.until){
        const issue=document.createElement('form');
        issue.className='d-flex gap-2 mt-2';
        issue.innerHTML=`<label>${tr('Händlerkennzeichen im Fahrtzeitraum','Dealer plate during trip window')}
         <input name="plate" required maxlength="48" class="form-control" value="${esc(a.plate)}" ${a.plate?'readonly':''}></label>
         <button class="btn btn-outline-primary align-self-end">${tr('Ausgeben','Issue')}</button>`;
        issue.onsubmit=e=>{
         e.preventDefault();
         const plate=issue.elements.plate.value;
         if(!current()||!confirm(a.reference+' · '+plate+'?'))return;
         save(issue.querySelector('button'),async()=>{
          await api('fleet/drives/issue',{vehicle:vehicle.id,destination:a.destination,id:a.id,plate});
          if(run===renderId&&selected===vehicle.id)await loadService(panel,vehicle.id);
          if(current())await refresh();
         });
        };
        row.append(issue);
       }
      }
      if(editable&&a.id&&targets.includes(a.destination)&&!a.loanState){
       const button=document.createElement('button');
       button.className='btn btn-outline-danger mt-2';
       button.textContent=a.reference?tr('Probefahrt stornieren','Cancel test drive'):tr('Zuordnung stornieren','Cancel assignment');
       button.onclick=()=>{
        if(!confirm(a.reference?tr('Probefahrt stornieren?','Cancel test drive?'):tr('Gesamte Zuordnung stornieren?','Cancel the entire assignment?')))return;
        save(button,async()=>{
         try{
          await api('fleet/cancel',{vehicle:vehicle.id,id:a.id,destination:a.destination});
          if(current()&&a.plate)await loadService(panel,vehicle.id);
         }
         finally{if(current())await refresh();}
        });
       };
       row.append(button);
      }
      result.append(row);
     }
    }
   }catch(e){if(current())error(new Error(message(e)));}
  }
  refresh();
 }
 draw();
}

async function mountMarketing(run){
 const root=$('marketingPanel'), tr=(de,en)=>lang==='de'?de:en;
 let data;
 try{data=await api('marketing-events');}
 catch(e){if(run!==renderId)return;if(e.message==='postgres_required'){root.textContent=t('postgresOnly');return;}throw e;}
 if(run!==renderId)return;
 const orgs=data.organizations||[], items=data.items||[];
 const label=item=>item.date+' · '+item.title+' · '+(item.organization||'—');
 let selected=items[0]?.id, version=0;

 function submit(form,save){
  form.onsubmit=async e=>{
   e.preventDefault();
   const button=form.querySelector('button');
   if(button.disabled||run!==renderId||!form.isConnected)return;
   button.disabled=true;
   $('error').hidden=true;
   try{await save(new FormData(form));}
   catch(err){if(run===renderId&&form.isConnected)error(err);}
   finally{button.disabled=false;}
  };
 }
 async function participants(){
  const rev=++version, event=items.find(x=>x.id===selected), panel=$('marketingParticipants');
  panel.replaceChildren();
  if(!event||!can('crm.customers.read'))return;
  try{
   const [result,customers]=await Promise.all([api('marketing-registrations?eventId='+encodeURIComponent(event.id)),api('customers')]);
   if(run!==renderId||rev!==version)return;
   const registered=new Set(result.customers||[]), visible=customers.filter(c=>c.organization===event.organization);
   const enrolled=visible.filter(c=>registered.has(c.id));
   panel.innerHTML='<h3>'+tr('Anmeldungen','Registrations')+'</h3>'+
    (enrolled.length?table(['partnerNumber','name'],enrolled.map(c=>[c.number,c.name])):
     '<p>'+tr('Keine sichtbaren Anmeldungen.','No visible registrations.')+'</p>');
   if(!orgs.includes(event.organization))return;
   const choices=visible.filter(c=>c.status==='active'&&['customer','both'].includes(c.role)&&!registered.has(c.id));
   if(!choices.length){panel.insertAdjacentHTML('beforeend','<p>'+tr('Keine weiteren aktiven Kunden verfügbar.','No more active customers available.')+'</p>');return;}
   panel.insertAdjacentHTML('beforeend','<form id="marketingRegister" class="card card-body mt-3"><label for="marketingCustomer">'+tr('Kunde','Customer')+
    '</label><select required class="form-select" name="customer" id="marketingCustomer">'+options(choices.map(c=>[c.id,c.number+' · '+c.name]))+
    '</select><button class="btn btn-primary mt-2">'+tr('Anmelden','Register')+'</button></form>');
   submit($('marketingRegister'),async f=>{
    await api('marketing-registrations',{eventId:event.id,customer:f.get('customer')});
    if(run===renderId&&rev===version)await participants();
   });
  }catch(e){if(run===renderId&&rev===version)error(e);}
 }
 function draw(){
  root.innerHTML='<div class="row g-3"><div class="col-lg-5" id="marketingEvents"></div><div class="col-lg-7" id="marketingParticipants"></div></div>';
  const list=$('marketingEvents');
  if(items.length){
   list.innerHTML='<label for="marketingEvent">'+tr('Veranstaltung','Event')+'</label><select class="form-select" id="marketingEvent">'+options(items.map(x=>[x.id,label(x)]))+'</select>';
   $('marketingEvent').value=selected;
   $('marketingEvent').onchange=e=>{selected=e.target.value;participants();};
  }else list.textContent=tr('Noch keine Veranstaltungen.','No events yet.');
  if(orgs.length){
   list.insertAdjacentHTML('beforeend','<form id="marketingCreate" class="card card-body mt-3"><h3>'+tr('Neue Veranstaltung','New event')+
    '</h3><label for="eventTitle">'+tr('Titel','Title')+'</label><input id="eventTitle" class="form-control" name="title" maxlength="160" required>'+
    '<label for="eventDate">'+tr('Datum','Date')+'</label><input id="eventDate" type="date" name="date" class="form-control" required>'+
    '<label for="eventOrg">'+esc(t('organization'))+'</label><select id="eventOrg" class="form-select" name="organization">'+options(orgs.map(id=>[id,id||'—']))+
    '</select><button class="btn btn-primary mt-2">'+tr('Anlegen','Create')+'</button></form>');
   submit($('marketingCreate'),async f=>{
    const created=await api('marketing-events',Object.fromEntries(f));
    if(run!==renderId)return;
    items.push(created);items.sort((a,b)=>a.date.localeCompare(b.date));selected=created.id;draw();
   });
  }
  participants();
 }
 draw();
}

async function open(p){clearSalesPrint();let perm=pages.find(x=>x[0]===p)?.[1];if(perm&&!can(perm))return;let run=++renderId;page=p;nav();$('error').hidden=true;$('searchResults').hidden=true;let html='',submit=null,auditNext=0,inboxNext='',detailPartners=[];try{
if(p==='sustainability')html='<div id="consumptionPanel"></div>';
if(p==='education')html='<div id="educationPanel"></div>';
if(p==='fleet')html='<div id="fleetPanel"></div>';
if(p==='marketing')html='<div id="marketingPanel"></div>';
if(p==='preferences'){
 let pref=await api('preferences');
 html=table(['tenant','user','organization'],[[me.tenant,me.user,me.organization]]);
 if(!pref.enabled)html+='<p>'+esc(t('postgresOnly'))+'</p>';
 else {html+=form('preferences','<label>'+esc(t('language'))+'</label><select class="form-select" name="language"><option value="de" '+(pref.language==='de'?'selected':'')+'>Deutsch</option><option value="en" '+(pref.language==='en'?'selected':'')+'>English</option></select><label>'+esc(t('theme'))+'</label><select class="form-select" name="theme">'+['light','dark'].map(x=>'<option value="'+x+'" '+(pref.theme===x?'selected':'')+'>'+esc(t(x))+'</option>').join('')+'</select><label class="form-check mt-2"><input type="checkbox" name="polling" '+(pref.polling?'checked':'')+'> '+esc(t('polling'))+'</label>');submit=async f=>{let v={language:f.language.value,theme:f.theme.value,polling:f.polling.checked};await api('preferences',v);applyPreferences({...v,enabled:true});};}
}
if(p==='inbox'){
 let r=await api('notifications?before='+encodeURIComponent(inboxBefore));let items=r.items||[];inboxNext=items.length===50?items[49].id:'';
 html=r.enabled?'<p>'+esc(t('notifications'))+' · '+esc(r.unread)+'</p>'+items.map(n=>'<div class="card card-body mb-2"><div>'+esc(t(n.template))+'</div><small>'+esc(n.createdAt)+' UTC</small>'+(!n.read?'<button class="btn mt-2" data-notice="'+esc(n.id)+'">'+esc(t('markRead'))+'</button>':'')+'</div>').join('')+'<button class="btn" id="inboxLatest">'+esc(t('latest'))+'</button> <button class="btn" id="inboxOlder" '+(inboxNext?'':'disabled')+'>'+esc(t('older'))+'</button>':'<p>'+esc(t('postgresOnly'))+'</p>';
}
if(p==='audit'){let a=await api('audit?limit=100&before='+auditBefore);auditNext=a.length===100?a[a.length-1].sequence:0;html='<p>'+esc(t('auditHelp'))+'</p>'+table(['sequence','timestamp','actor','action','phase','outcome','correlation'],a.map(x=>[x.sequence,new Date(x.timestamp*1000).toISOString(),x.actor,x.action,x.phase,x.outcome,x.correlation]))+'<div class="btn-list mt-3"><button class="btn" id="auditLatest">'+t('latest')+'</button><button class="btn" id="auditOlder" '+(auditNext?'':'disabled')+'>'+t('older')+'</button></div>';} if(p==='dashboard')html='<div class="card card-body"><h2>'+t('welcome')+'</h2><p>'+esc(me.user)+'</p></div>';if(p==='help')html=helpWorkspace();if(p==='customers'||p==='products'){html='<div id="masterObjectPanel"></div>';}if(p==='quotations'){html='<div id="salesPanel"></div>';}if(p==='salesOrders'){html='<div id="salesPanel"></div>';}if(p==='prices'){html='<div id="pricePanel"></div>';}if(p==='suppliers'){html='<div id="supplierPanel"></div>';}if(p==='variants'){html='<div id="variantPanel"></div>';}if(p==='supplierQuotes'){html='<div id="supplierQuotePanel"></div>';}if(p==='rfqs'){html='<div id="rfqPanel"></div>';}if(p==='requisitions'){html='<div id="requisitionPanel"></div>';}if(p==='purchaseOrders'){html='<div id="purchasePanel"></div>';}if(p==='stock'){html='<div id="stockPanel"></div>';}if(p==='warehouses'){html='<div id="warehousePanel"></div>';}if(p==='purchaseReport'){html='<div id="purchaseReportPanel"></div>';}if(p==='salesReport'){html='<div id="salesReportPanel"></div>';}if(p==='goodsReceipts'){html='<div id="receiptPanel"></div>';}if(p==='deliveries'){html='<div id="deliveryPanel"></div>';}if(p==='taxRates'){html='<div id="taxPanel"></div>';}if(p==='salesCalculation'){html='<div id="calculationPanel"></div>';}if(p==='units'){html='<div id="unitPanel"></div>';}if(p==='categories'){html='<div id="categoryPanel"></div>';}if(p==='exchange'){html='<div id="exchangePanel"></div>';}if(p==='customFields'){detailPartners=await api('customers');html='<div id="customFieldPanel"></div>';}if(p==='partnerFinance'){detailPartners=await api('customers');html='<div id="financePanel"></div>';}if(p==='partnerRelations'){detailPartners=await api('customers');html='<div id="partnerRelationPanel"></div>';}if(p==='partnerDetails'){let a=await api('customers');html='<div id="partnerDetailPanel"></div>';submit=null;detailPartners=a;}if(p==='modules'){let a=await api(p);html=table(['id','name','dependencies','active'],a.map(x=>[x.id,x.title,(x.dependencies||[]).join(', '),t(x.enabled?'yes':'no')]));if(a.some(x=>x.configurable)&&can('iam.roles.manage')){let crm=a.find(x=>x.id==='crm');let failed=await api('events/failed');html+='<div class="btn-list mt-3"><button class="btn btn-primary" id="toggleCrm" data-enabled="'+String(!crm.enabled)+'">'+esc(t(crm.enabled?'disableCrm':'enableCrm'))+'</button><button class="btn" id="dispatchEvent">'+esc(t('dispatchEvent'))+'</button></div><p class="text-secondary mt-2">'+esc(t('moduleHelp'))+'</p><h3>'+esc(t('failedEvents'))+'</h3>'+table(['id','eventType','attempts'],failed.map(x=>[x.id,x.eventType,x.attempts]))+failed.map(x=>'<button class="btn btn-outline-secondary m-1" data-retry="'+esc(x.id)+'">'+esc(t('retryEvent'))+' '+esc(x.id)+'</button>').join('');}}if(p==='permissions'){let a=await api(p);html=table(['permissions'],a.map(x=>[x]));}if(p==='users'||p==='roles'){detailPartners=await api(p);html='<div id="iamAccessPanel"></div>';}
if(p==='grants'||p==='relationships'){
 let [a,u]=await Promise.all([api(p),api('users')]);
 const select=(key,values)=>'<label class="form-label">'+esc(t(key))+'</label><select class="form-select mb-2" name="'+key+'">'+values.map(v=>'<option value="'+esc(v[0])+'">'+esc(v[1])+'</option>').join('')+'</select>';
 const users=select('user',u.map(x=>[x.id,x.id]));
 if(p==='grants'){
 let r=await api('roles');let date=v=>v?new Date(v*1000).toISOString():'—';
 html=table(['id','user','role','scope','organization','effect','starts','ends'],a.map(x=>[x.id,x.user,x.role,x.scope,x.organization,x.effect,date(x.starts),date(x.ends)]));
 html+=form('grants',field('id')+users+select('role',r.filter(x=>x.id!=='admin').map(x=>[x.id,x.id]))+select('scope',['own','subtree','tenant','relation'].map(x=>[x,t(x)]))+'<label>'+t('organization')+' / '+t('kind')+'</label><input name="organization" class="form-control" placeholder="sales / assignee">'+select('effect',['allow','deny'].map(x=>[x,t(x)]))+'<label>'+t('starts')+'</label><input class="form-control" name="starts" type="datetime-local"><label>'+t('ends')+'</label><input class="form-control" name="ends" type="datetime-local">');
 submit=f=>{let ts=v=>v?Math.floor(Date.parse(v+'Z')/1000):0;return api(p,{id:f.elements.namedItem('id').value,user:f.user.value,role:f.role.value,scope:f.scope.value,organization:f.organization.value,effect:f.effect.value,starts:ts(f.starts.value),ends:ts(f.ends.value)})};
 }else{
 let c=await api('customers');html=table(['id','user','resource','kind','active'],a.map(x=>[x.id,x.user,x.resource,x.kind,t(x.active?'yes':'no')]));
 html+=form('relationships',field('id')+users+select('resource',c.map(x=>[x.id,x.name+' / '+x.id]))+select('kind',['owner','assignee','viewer'].map(x=>[x,t(x)]))+activeField());
 submit=f=>api(p,{id:f.elements.namedItem('id').value,user:f.user.value,resource:f.resource.value,kind:f.kind.value,active:f.active.checked});
 }}
if(p==='tenants'||p==='organizations'){let a=await api(p);html='<div id="iamObjectPanel"></div>';submit=null;detailPartners=a;}
if(run!==renderId)return;$('content').innerHTML='<h2>'+esc(t(p))+'</h2>'+html;if(p==='sustainability')await mountConsumption(run);if(p==='education')await mountEducation(run);if(p==='fleet')await mountFleet(run);if(p==='marketing')await mountMarketing(run);if(p==='help')mountHelpWorkspace();if(p==='customers'||p==='products')await mountMasterObjects(p,run);if(run!==renderId)return;if(p==='users'||p==='roles'){await mountIamAccess(p,detailPartners,run);if(run!==renderId)return;}if(p==='tenants'||p==='organizations')mountIamObjects(p,detailPartners,run);if(p==='inbox'&&$('inboxLatest')){$('inboxLatest').onclick=()=>{inboxBefore='';open(p)};$('inboxOlder').onclick=()=>{if(inboxNext){inboxBefore=inboxNext;open(p)}};for(let b of $('content').querySelectorAll('[data-notice]'))b.onclick=async()=>{try{await api('notifications/read',{ids:[b.dataset.notice]});await refreshNotices();await open(p)}catch(e){error(e)}};}if(p==='audit'){$('auditLatest').onclick=()=>{auditBefore=0;inboxBefore='';open(p)};$('auditOlder').onclick=()=>{if(auditNext){auditBefore=auditNext;open(p)}};}if(p==='modules'&&$('toggleCrm')){$('toggleCrm').onclick=async()=>{try{await api('modules',{id:'crm',enabled:$('toggleCrm').dataset.enabled==='true'});await loadContributions();await open(p)}catch(e){error(e)}};$('dispatchEvent').onclick=async()=>{try{let r=await api('events/dispatch',{});notify(r.processed?'eventAttempted':'noEvents');await refreshNotices();await open(p)}catch(e){error(e)}};for(let b of $('content').querySelectorAll('[data-retry]'))b.onclick=async()=>{try{await api('events/retry',{id:b.dataset.retry});await open(p)}catch(e){error(e)}};}if(p==='partnerDetails')mountPartnerDetails(detailPartners,run);if(p==='categories')mountCategories(run);if(p==='units')mountUnits(run);if(p==='supplierQuotes')await mountSupplierQuotes(run);if(p==='rfqs')await mountRfqs(run);if(p==='requisitions')await mountRequisitions(run);if(p==='purchaseOrders')await mountPurchase(run);if(p==='warehouses')await mountWarehouses(run);if(p==='stock')await mountStock(run);if(p==='purchaseReport')await mountPurchaseReport(run);if(p==='salesReport')await mountSalesReport(run);if(p==='goodsReceipts')await mountReceipts(run);if(p==='deliveries')await mountDeliveries(run);if(p==='taxRates')await mountTaxes(run);if(p==='salesCalculation')mountCalculation(run);if(p==='salesOrders')await mountOrders(run);if(p==='quotations')await mountOrders(run,true);if(p==='prices')await mountPrices(run);if(p==='suppliers')await mountSuppliers(run);if(p==='variants')await mountVariants(run);if(p==='exchange')mountExchange(run);if(p==='customFields')mountCustomFields(detailPartners,run);if(p==='partnerFinance')mountPartnerFinance(detailPartners,run);if(p==='partnerRelations')mountPartnerRelations(detailPartners,run);if(submit?.init)submit.init($('editor'));if(submit)$('editor').onsubmit=async e=>{e.preventDefault();try{await submit(e.target);notify('saved');me=await api('me');await loadContributions();$('profile').textContent=me.tenant+' / '+me.user;await open(pages.find(x=>x[0]===p)?.[1]&&!can(pages.find(x=>x[0]===p)[1])?'dashboard':p)}catch(e){error(e)}};}catch(e){if(run===renderId)error(e)}}
$('loginForm').onsubmit=async e=>{e.preventDefault();try{token=(await api('login',{tenant:e.target.tenant.value,user:e.target.user.value,password:e.target.password.value})).token;me=await api('me');applyPreferences(await api('preferences'));await loadContributions();e.target.reset();$('login').hidden=true;$('workspace').hidden=false;$('profile').textContent=me.tenant+' / '+me.user;notify('signedIn');await refreshNotices();
 const start=entryPage(location.pathname,visibleGroups());
 if(location.pathname.startsWith('/apps/'))history.replaceState(null,'','/');
 await open(start)}catch(e){error(e)}};
$('logout').onclick=async()=>{try{await api('logout',{})}catch(e){}reset()};$('lang').onchange=()=>{lang=$('lang').value;localStorage.setItem('neko.lang',lang);translate();if(me){showNotices();open(page)}};$('theme').onclick=()=>{let v=document.documentElement.dataset.bsTheme==='dark'?'light':'dark';document.documentElement.dataset.bsTheme=v;localStorage.setItem('neko.theme',v)};document.documentElement.dataset.bsTheme=localStorage.getItem('neko.theme')==='dark'?'dark':'light';$('help').onclick=()=>open('help');$('loginHelp').onclick=()=>{$('loginHint').hidden=!$('loginHint').hidden};$('bell').onclick=()=>{$('notifications').hidden=!$('notifications').hidden;showNotices();refreshNotices()};$('searchForm').onsubmit=async e=>{e.preventDefault();try{let q=$('search').value.trim(),results=(await api('search?q='+encodeURIComponent(q)+'&lang='+lang)).map(x=>[x.title,x.page]);let box=$('searchResults');box.replaceChildren();if(!results.length)box.textContent=t('noResults');for(let [n,p] of results){let b=document.createElement('button');b.className='btn btn-link d-block';b.textContent=n;b.onclick=()=>open(p);box.append(b)}box.hidden=false}catch(e){error(e)}};translate();

$('profile').onclick=()=>open('preferences');

Object.assign(dict.de,{person:'Person',customer:'Kunde',supplier:'Lieferant',both:'Kunde und Lieferant',prospect:'Interessent',partnerRole:'Geschäftspartnerrolle',version:'Version',operation:'Datensatz',newPartner:'Neuer Geschäftspartner',partnerEditor:'Geschäftspartner bearbeiten / anlegen',version_conflict:'Versionskonflikt – Seite neu laden und Änderungen erneut prüfen.'});
Object.assign(dict.en,{person:'Person',customer:'Customer',supplier:'Supplier',both:'Customer and supplier',prospect:'Prospect',partnerRole:'Partner role',version:'Version',operation:'Record',newPartner:'New business partner',partnerEditor:'Edit / create business partner',version_conflict:'Version conflict – reload the page and review changes.'});
Object.assign(dict.de,{partnerDetails:'Adressen & Kontakte',address:'Adresse',contact:'Ansprechpartner',billing:'Rechnung',shipping:'Lieferung',other:'Sonstige',general:'Allgemein',sales:'Vertrieb',purchase:'Einkauf',finance:'Finanzen',street:'Straße / Hausnummer',postal:'Postleitzahl',city:'Ort',country:'Ländercode (z. B. DE)',email:'E-Mail',phone:'Telefon',channel:'Bevorzugter Kanal',none:'Keine Präferenz',category:'Kategorie',detailNew:'Neu anlegen',detailLoad:'Anzeigen',invalid_detail:'Ungültige Adresse oder Kontaktangaben'});
Object.assign(dict.en,{partnerDetails:'Addresses & contacts',address:'Address',contact:'Contact',billing:'Billing',shipping:'Shipping',other:'Other',general:'General',sales:'Sales',purchase:'Purchasing',finance:'Finance',street:'Street / number',postal:'Postal code',city:'City',country:'Country code (e.g. DE)',email:'Email',phone:'Phone',channel:'Preferred channel',none:'No preference',category:'Category',detailNew:'Create new',detailLoad:'Show',invalid_detail:'Invalid address or contact details'});
const options=(xs)=>xs.map(([v,n])=>'<option value="'+esc(v)+'">'+esc(n)+'</option>').join('');
function mountPartnerDetails(partners,run){
 const panel=$('partnerDetailPanel'); if(!panel)return;
 const kinds=['address','contact'].filter(k=>can(k==='address'?'crm.addresses.read':'crm.contacts.read'));
 if(!partners.length||!kinds.length){panel.textContent=t('noResults');return;}
 panel.innerHTML='<div class="card card-body"><label>'+esc(t('customers'))+'</label><select class="form-select mb-2" id="detailPartner">'+options(partners.map(p=>[p.id,p.name]))+'</select><label>'+esc(t('kind'))+'</label><select class="form-select mb-2" id="detailKind">'+options(kinds.map(k=>[k,t(k)]))+'</select><button class="btn btn-primary" id="detailLoad">'+esc(t('detailLoad'))+'</button></div><div id="detailRows" class="mt-3"></div>';
 let seq=0;
 async function load(){const n=++seq,partner=$('detailPartner').value,kind=$('detailKind').value,root=$('detailRows');root.replaceChildren();try{
 const result=await api('partner-details?partner='+encodeURIComponent(partner)+'&kind='+kind);if(run!==renderId||n!==seq)return;
 if(!result.enabled){root.textContent=t('postgresOnly');return;}
 const rows=result.items||[], fields=kind==='address'?['name','street','postal','city','country']:['name','email','phone'];
 root.innerHTML=table(['category',...fields,'version'],rows.map(d=>[t(d.category),...fields.map(f=>d[f]),d.version]));
 if(!can(kind==='address'?'crm.addresses.manage':'crm.contacts.manage'))return;
 const select=(key,values)=>'<label>'+esc(t(key))+'</label><select class="form-select mb-2" name="'+key+'">'+options(values.map(v=>[v,t(v)]))+'</select>';
 root.insertAdjacentHTML('beforeend','<form id="detailEditor" class="card card-body mt-3"><label>'+esc(t('operation'))+'</label><select class="form-select mb-2" name="record">'+options([['',t('detailNew')],...rows.map(d=>[d.id,d.name||d.street])])+'</select>'+select('category',kind==='address'?['billing','shipping','other']:['general','sales','purchase','finance'])+fields.map(k=>'<label>'+esc(t(k))+'</label><input class="form-control mb-2" name="'+k+'" maxlength="256">').join('')+(kind==='contact'?select('channel',['none','email','phone']):'')+'<button class="btn btn-primary" type="submit">'+esc(t('save'))+'</button></form>');
 const f=$('detailEditor'),get=k=>f.elements.namedItem(k);const fill=()=>{let d=rows.find(x=>x.id===get('record').value);for(const k of fields)get(k).value=d?.[k]||'';get('category').selectedIndex=0;if(d)get('category').value=d.category;if(get('channel'))get('channel').value=d?.channel||'none';};get('record').onchange=fill;fill();
 f.onsubmit=async e=>{e.preventDefault();let old=rows.find(x=>x.id===get('record').value),body={id:old?.id||'',partner,kind,category:get('category').value,version:old?.version||1};for(const k of ['name','street','postal','city','country','email','phone','channel'])body[k]=get(k)?.value||'';try{await api('partner-details',body);if(run===renderId&&n===seq){notify('saved');await load();}}catch(e){if(run===renderId&&n===seq)error(e)}};
 }catch(e){if(run===renderId&&n===seq)error(e)}}
 $('detailLoad').onclick=load; $('detailPartner').onchange=$('detailKind').onchange=()=>{++seq;$('detailRows').replaceChildren();};
}
Object.assign(dict.de,{partnerRelations:'Partnerrollen & Beziehungen',rolesExtra:'Zusätzliche Rollen',links:'Fachliche Beziehungen',target:'Zielpartner',carrier:'Frachtführer',service_provider:'Dienstleister',partner:'Partner',parent_company:'Muttergesellschaft',business_partner:'Geschäftsbeziehung',startsEpoch:'Beginn (Unix-Sekunden UTC, 0 = sofort)',endsEpoch:'Ende (Unix-Sekunden UTC, 0 = unbefristet)',legacyRoleHint:'Die bisherige Stammklassifikation bleibt separat bestehen. Zusätzliche Rollen erteilen keine Zugriffsrechte.',invalid_partner_relation:'Ungültige Rolle oder Beziehung'});
Object.assign(dict.en,{partnerRelations:'Partner roles & relationships',rolesExtra:'Additional roles',links:'Business relationships',target:'Target partner',carrier:'Carrier',service_provider:'Service provider',partner:'Partner',parent_company:'Parent company',business_partner:'Business relationship',startsEpoch:'Start (Unix seconds UTC, 0 = immediately)',endsEpoch:'End (Unix seconds UTC, 0 = no expiry)',legacyRoleHint:'The original master classification remains separate. Additional roles do not grant access rights.',invalid_partner_relation:'Invalid role or relationship'});
function mountPartnerRelations(partners,run){
 const panel=$('partnerRelationPanel');let seq=0;
 const modes=[['roles',t('rolesExtra')],['links',t('links')]].filter(([m])=>can(m==='roles'?'crm.partnerroles.read':'crm.partnerlinks.read'));
 if(!modes.length){panel.textContent=t('noResults');return;}
 panel.innerHTML='<p class="text-secondary">'+esc(t('legacyRoleHint'))+'</p><label>'+esc(t('partner'))+'</label><select id="relPartner" class="form-select mb-2">'+options(partners.map(p=>[p.id,p.name]))+'</select><select id="relMode" class="form-select mb-2">'+options(modes)+'</select><button id="relLoad" class="btn btn-primary mb-3">'+esc(t('detailLoad'))+'</button><div id="relRows"></div>';
 async function load(){const n=++seq,partner=$('relPartner').value,mode=$('relMode').value,links=mode==='links',root=$('relRows');root.replaceChildren();if(!partner)return;
 try{const response=await api('partner-relations?partner='+encodeURIComponent(partner)+'&mode='+mode);if(run!==renderId||n!==seq)return;if(!response.enabled){root.textContent=t('postgresOnly');return;}
 const rows=response.items||[],name=id=>partners.find(p=>p.id===id)?.name||id;
 root.innerHTML=table(links?['target','kind','active','startsEpoch','endsEpoch','version']:['kind','active','version'],rows.map(d=>links?[name(d.target),t(d.kind),t(d.active?'yes':'no'),d.starts,d.ends,d.version]:[t(d.kind),t(d.active?'yes':'no'),d.version]));
 if(!can(links?'crm.partnerlinks.manage':'crm.partnerroles.manage'))return;
 const kinds=links?['parent_company','business_partner','service_provider']:['customer','supplier','prospect','carrier','service_provider','partner'];
 root.insertAdjacentHTML('beforeend','<form id="relEditor" class="card card-body mt-3"><select class="form-select mb-2" name="record">'+options([['',t('detailNew')],...rows.map((d,i)=>[String(i),t(d.kind)+(links?' / '+name(d.target):'')])])+'</select><label>'+esc(t('kind'))+'</label><select class="form-select mb-2" name="kind">'+options(kinds.map(k=>[k,t(k)]))+'</select>'+(links?'<label>'+esc(t('target'))+'</label><select class="form-select mb-2" name="target">'+options(partners.filter(p=>p.id!==partner).map(p=>[p.id,p.name]))+'</select>':[''].join(''))+(links?['starts','ends'].map(k=>'<label>'+esc(t(k+'Epoch'))+'</label><input class="form-control mb-2" type="number" min="0" step="1" name="'+k+'" value="0" required>').join(''):'')+'<label class="form-check"><input class="form-check-input" type="checkbox" name="active" checked>'+esc(t('active'))+'</label><button class="btn btn-primary" type="submit">'+esc(t('save'))+'</button></form>');
 const f=$('relEditor'),get=k=>f.elements.namedItem(k),selected=()=>get('record').value===''?null:rows[Number(get('record').value)];
 const fill=()=>{let d=selected();get('kind').value=d?.kind||kinds[0];get('kind').disabled=!!d;get('active').checked=d?.active??true;if(links){get('target').disabled=!!d;if(d)get('target').value=d.target;get('starts').value=d?.starts||0;get('ends').value=d?.ends||0;}};get('record').onchange=fill;fill();
 f.onsubmit=async e=>{e.preventDefault();let d=selected(),body={partner,target:links?get('target').value:'',kind:get('kind').value,active:get('active').checked,starts:links?Number(get('starts').value):0,ends:links?Number(get('ends').value):0,version:d?.version||0};if(links&&!body.target)return;try{await api('partner-relations',body);if(run===renderId&&n===seq){notify('saved');await load();}}catch(e){if(run===renderId&&n===seq)error(e)}};
 }catch(e){if(run===renderId&&n===seq)error(e)}}
 $('relLoad').onclick=load;$('relPartner').onchange=$('relMode').onchange=()=>{++seq;$('relRows').replaceChildren();};
}
Object.assign(dict.de,{partnerFinance:'Finanzstammdaten',bank:'Bankverbindungen',tax:'Steuerdaten',terms:'Zahlungsbedingungen',finLabel:'Bezeichnung / Kontoinhaber',finValue:'IBAN / Steuerkennung / Zahlungsart',bic:'BIC',netDays:'Zahlungsfrist (Tage)',discountDays:'Skontofrist (Tage)',discountBps:'Skonto (Basispunkte, 100 = 1 %)',transfer:'Überweisung',direct_debit:'Lastschrift',cash:'Barzahlung',invalid_finance:'Ungültige Finanzstammdaten',revealFinance:'Sensible Werte anzeigen'});
Object.assign(dict.en,{partnerFinance:'Financial master data',bank:'Bank accounts',tax:'Tax information',terms:'Payment terms',finLabel:'Label / Account holder',finValue:'IBAN / Tax identifier / Payment method',bic:'BIC',netDays:'Payment due (days)',discountDays:'Discount period (days)',discountBps:'Discount (basis points, 100 = 1%)',transfer:'Bank transfer',direct_debit:'Direct debit',cash:'Cash',invalid_finance:'Invalid financial master data',revealFinance:'Reveal sensitive values'});
function mountPartnerFinance(partners,run){
 const panel=$('financePanel');let seq=0;
 const modes=['bank','tax','terms'].filter(k=>can('crm.finance.'+k+'.read'));
 if(!modes.length){panel.textContent=t('noResults');return;}
 panel.innerHTML='<select id="finPartner" class="form-select mb-2">'+options(partners.map(p=>[p.id,p.name]))+'</select><select id="finKind" class="form-select mb-2">'+options(modes.map(k=>[k,t(k)]))+'</select><button id="finLoad" class="btn btn-primary mb-3">'+esc(t('detailLoad'))+'</button><div id="finRows"></div>';
 async function load(){const n=++seq,partner=$('finPartner').value,kind=$('finKind').value,root=$('finRows');root.replaceChildren();if(!partner)return;
 try{const response=await api('partner-finance?partner='+encodeURIComponent(partner)+'&kind='+kind);if(run!==renderId||n!==seq)return;if(!response.enabled){root.textContent=t('postgresOnly');return;}
 const rows=response.items||[],mask=v=>'•••• '+v.slice(-4);
 const draw=show=>{ $('finTable').innerHTML=table(kind==='terms'?['finLabel','finValue','netDays','discountDays','discountBps','version']:['finLabel','finValue','bic','version'],rows.map(d=>kind==='terms'?[d.label,t(d.value),d.netDays,d.discountDays,d.discountBps,d.version]:[d.label,show?d.value:mask(d.value),d.bic,d.version]));};
 root.innerHTML='<div id="finTable"></div>'+(kind!=='terms'?'<label class="form-check"><input id="finReveal" type="checkbox" class="form-check-input">'+esc(t('revealFinance'))+'</label>':'');draw(false);if($('finReveal'))$('finReveal').onchange=e=>draw(e.target.checked);
 if(!can('crm.finance.'+kind+'.manage'))return;
 const field=(k,type='text')=>'<label>'+esc(t(k))+'</label><input class="form-control mb-2" name="'+k+'" type="'+type+'" autocomplete="off" required>';
 root.insertAdjacentHTML('beforeend','<form id="finEditor" class="card card-body mt-3"><select class="form-select mb-2" name="record">'+options([['',t('detailNew')],...rows.map((d,i)=>[String(i),d.label])])+'</select>'+field('finLabel')+(kind==='terms'?'<label>'+esc(t('finValue'))+'</label><select class="form-select mb-2" name="finValue">'+options(['transfer','direct_debit','cash'].map(v=>[v,t(v)]))+'</select>'+['netDays','discountDays','discountBps'].map(k=>field(k,'number')).join(''):field('finValue','password')+(kind==='bank'?'<label>BIC</label><input class="form-control mb-2" name="bic" autocomplete="off">':''))+'<button class="btn btn-primary" type="submit">'+esc(t('save'))+'</button></form>');
 const f=$('finEditor'),get=k=>f.elements.namedItem(k),selected=()=>get('record').value===''?null:rows[Number(get('record').value)];
 const fill=()=>{let d=selected();get('finLabel').value=d?.label||'';get('finValue').value=d?.value||(kind==='terms'?'transfer':'');if(get('bic'))get('bic').value=d?.bic||'';for(const k of ['netDays','discountDays','discountBps'])if(get(k))get(k).value=d?.[k]||0;};get('record').onchange=fill;fill();
 f.onsubmit=async e=>{e.preventDefault();let d=selected(),value=get('finValue').value.trim();if(kind==='bank')value=value.replace(/\s/g,'').toUpperCase();let body={id:d?.id||'',partner,kind,label:get('finLabel').value.trim(),value,bic:(get('bic')?.value||'').trim().toUpperCase(),netDays:Number(get('netDays')?.value||0),discountDays:Number(get('discountDays')?.value||0),discountBps:Number(get('discountBps')?.value||0),version:d?.version||0};try{await api('partner-finance',body);if(run===renderId&&n===seq){notify('saved');await load();}}catch(e){if(run===renderId&&n===seq)error(e)}};
 }catch(e){if(run===renderId&&n===seq)error(e)}}
 $('finLoad').onclick=load;$('finPartner').onchange=$('finKind').onchange=()=>{++seq;$('finRows').replaceChildren();};
}

Object.assign(dict.de,{partnerNumber:"Geschäftspartnernummer"});
Object.assign(dict.en,{partnerNumber:"Business partner number"});
Object.assign(dict.de,{customFields:'Zusatzfelder',fieldDefinition:'Feld definieren (nur Administrator)',fieldKey:'Feldkennung',fieldType:'Datentyp',fieldDe:'Bezeichnung Deutsch',fieldEn:'Bezeichnung Englisch',fieldText:'Text',fieldInteger:'Ganzzahl',fieldBoolean:'Ja/Nein',invalid_field:'Ungültiges Zusatzfeld'});
Object.assign(dict.en,{customFields:'Custom fields',fieldDefinition:'Define field (administrator only)',fieldKey:'Field key',fieldType:'Data type',fieldDe:'German label',fieldEn:'English label',fieldText:'Text',fieldInteger:'Integer',fieldBoolean:'Boolean',invalid_field:'Invalid custom field'});
function mountCustomFields(partners,run){
 const panel=$('customFieldPanel');let seq=0;
 const field=(k)=>'<label>'+esc(t(k))+'</label><input class="form-control mb-2" name="'+k+'" maxlength="120" required>';
 panel.innerHTML='<select id="cfPartner" class="form-select mb-2">'+options(partners.map(p=>[p.id,p.name]))+'</select><button id="cfLoad" class="btn btn-primary mb-3">'+esc(t('detailLoad'))+'</button><div id="cfRows"></div>'+(can('iam.roles.manage')?'<form id="cfDefinition" class="card card-body mt-3"><h3>'+esc(t('fieldDefinition'))+'</h3>'+field('fieldKey')+'<label>'+esc(t('fieldType'))+'</label><select name="kind" class="form-select mb-2">'+options([['text',t('fieldText')],['integer',t('fieldInteger')],['boolean',t('fieldBoolean')]])+'</select>'+field('fieldDe')+field('fieldEn')+'<button class="btn btn-primary">'+esc(t('save'))+'</button></form>':'');
 async function load(){const n=++seq,partner=$('cfPartner').value,root=$('cfRows');root.replaceChildren();if(!partner)return;
 try{let r=await api('custom-fields?partner='+encodeURIComponent(partner));if(run!==renderId||n!==seq)return;if(!r.enabled){root.textContent=t('postgresOnly');return;}
 for(const d of r.definitions||[]){const v=(r.values||[]).find(x=>x.key===d.key), form=document.createElement('form');form.className='card card-body mb-2';const label=document.createElement('label');label.textContent=d[lang]+' ('+d.key+')';form.append(label);const input=document.createElement(d.kind==='boolean'?'select':'input');input.className='form-control mb-2';if(d.kind==='boolean'){for(const k of ['true','false']){const o=document.createElement('option');o.value=k;o.textContent=t(k==='true'?'yes':'no');input.append(o);}}else{input.type='text';input.maxLength=1000;if(d.kind==='integer'){input.inputMode='numeric';input.pattern='-?(0|[1-9][0-9]*)';input.required=true;}}input.value=v?.value||(d.kind==='boolean'?'false':'');input.disabled=!can('crm.customfields.manage');form.append(input);if(can('crm.customfields.manage')){const b=document.createElement('button');b.className='btn btn-primary';b.textContent=t('save');form.append(b);form.onsubmit=async e=>{e.preventDefault();b.disabled=true;try{await api('custom-fields',{partner,key:d.key,value:input.value,version:v?.version||0});if(run===renderId&&n===seq){notify('saved');await load();}}catch(e){if(run===renderId&&n===seq)error(e);}finally{b.disabled=false;}};}root.append(form);}
 }catch(e){if(run===renderId&&n===seq)error(e);}}
 $('cfLoad').onclick=load;$('cfPartner').onchange=()=>{++seq;$('cfRows').replaceChildren();};
 const f=$('cfDefinition');if(f)f.onsubmit=async e=>{e.preventDefault();const get=k=>f.elements.namedItem(k).value;try{await api('custom-fields/define',{key:get('fieldKey'),kind:get('kind'),de:get('fieldDe'),en:get('fieldEn')});if(run===renderId){f.reset();notify('saved');await load();}}catch(e){if(run===renderId)error(e);}};
}
Object.assign(dict.de,{exchange:'Datenimport & Export',exchangeInput:'CSV (max. 100 Datensätze)',exchangePreview:'Vorab prüfen',exchangeCommit:'Import starten',exchangeExport:'CSV herunterladen',exchangeWarning:'Import speichert zeilenweise. Bei Fehlern bleiben bereits gespeicherte Zeilen bestehen. Nicht ungeprüft wiederholen.'});
Object.assign(dict.en,{exchange:'Data import & export',exchangeInput:'CSV (max. 100 records)',exchangePreview:'Validate first',exchangeCommit:'Start import',exchangeExport:'Download CSV',exchangeWarning:'Import commits each row. Earlier rows remain saved on failure. Do not retry without checking.'});
function mountExchange(run){
 const panel=$('exchangePanel');panel.innerHTML=(can('crm.exchange.import')?'<label class="form-label">'+esc(t('exchangeInput'))+'</label><textarea id="exchangeCsv" class="form-control" rows="8" maxlength="262144"></textarea><p class="text-secondary">'+esc(t('exchangeWarning'))+'</p><button id="exchangePreview" class="btn btn-primary">'+esc(t('exchangePreview'))+'</button> <button id="exchangeCommit" class="btn btn-outline-primary" disabled>'+esc(t('exchangeCommit'))+'</button><pre id="exchangeResult" class="mt-3"></pre>':'')+(can('crm.exchange.export')?'<button id="exchangeExport" class="btn btn-secondary mt-3">'+esc(t('exchangeExport'))+'</button>':'');
 const input=$('exchangeCsv');if(input){input.value='name,organization,kind,role\n';let checked=null,busy=false;const preview=$('exchangePreview'),commit=$('exchangeCommit');input.oninput=()=>{checked=null;commit.disabled=true;};
 const execute=async dryRun=>{if(busy||(!dryRun&&checked!==input.value))return;busy=true;const csv=input.value;checked=null;commit.disabled=true;preview.disabled=true;input.disabled=true;try{const result=await api('exchange/import',{csv,dryRun});if(run!==renderId)return;$('exchangeResult').textContent=result.rows.map(r=>`${r.row}: ${r.status}${r.id?' ('+r.id+')':''}`).join('\n');if(dryRun&&result.rows.length&&result.rows.every(r=>r.status==='ready')){checked=csv;commit.disabled=false;}}catch(e){if(run===renderId)error(e);}finally{busy=false;preview.disabled=false;input.disabled=false;}};
 preview.onclick=()=>execute(true);commit.onclick=()=>execute(false);}
 const exportButton=$('exchangeExport');if(exportButton)exportButton.onclick=async()=>{exportButton.disabled=true;try{const result=await api('exchange/export');if(run!==renderId)return;const url=URL.createObjectURL(new Blob([result.csv],{type:'text/csv;charset=utf-8'}));const a=document.createElement('a');a.href=url;a.download='business-partners.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);}catch(e){if(run===renderId)error(e);}finally{exportButton.disabled=false;}};
}

Object.assign(dict.de,{partnerStatus:'Status',inactive:'Inaktiv',archived:'Archiviert'});
Object.assign(dict.en,{partnerStatus:'Status',inactive:'Inactive',archived:'Archived'});

Object.assign(dict.de,{products:'Artikel',productNumber:'Artikelnummer',newProduct:'Neuer Artikel',goods:'Ware',service:'Dienstleistung',material:'Material',assembly:'Baugruppe',unit:'Mengeneinheit',EA:'Stück',KG:'Kilogramm',M:'Meter',L:'Liter',H:'Stunde',invalid_product:'Ungültiger Artikel'});
Object.assign(dict.en,{products:'Products',productNumber:'Product number',newProduct:'New product',goods:'Goods',service:'Service',material:'Material',assembly:'Assembly',unit:'Unit of measure',EA:'Each',KG:'Kilogram',M:'Metre',L:'Litre',H:'Hour',invalid_product:'Invalid product'});
Object.assign(dict.de,{categories:'Artikelkategorien',categoryParent:'Übergeordnete Kategorie',categoryRoot:'Wurzel',categoryAssign:'Kategorie zuordnen',categoryAssigned:'Zugeordnete Kategorien',invalid_category:'Ungültige Kategorie',categoryDe:'Bezeichnung Deutsch',categoryEn:'Bezeichnung Englisch'});
Object.assign(dict.en,{categories:'Product categories',categoryParent:'Parent category',categoryRoot:'Root',categoryAssign:'Assign category',categoryAssigned:'Assigned categories',invalid_category:'Invalid category',categoryDe:'German label',categoryEn:'English label'});
async function mountCategories(run){
 try{
 const cats=await api('categories');if(run!==renderId)return;
 const panel=$('categoryPanel'),byId=new Map(cats.map(c=>[c.id,c]));
 const path=c=>{let parts=[],seen=new Set();while(c&&!seen.has(c.id)){seen.add(c.id);parts.unshift(c[lang]);c=byId.get(c.parent);}return parts.join(' / ');};
 panel.innerHTML=table(['categories','categoryParent'],cats.map(c=>[path(c),byId.get(c.parent)?.[lang]||'—']));
 if(can('pim.categories.manage')){panel.insertAdjacentHTML('beforeend','<form id="categoryCreate" class="card card-body mt-3"><label>'+esc(t('categoryParent'))+'</label><select name="parent" class="form-select">'+options([['',t('categoryRoot')],...cats.map(c=>[c.id,path(c)])])+'</select>'+field('categoryDe')+field('categoryEn')+'<button class="btn btn-primary mt-2">'+esc(t('save'))+'</button></form>');$('categoryCreate').onsubmit=async e=>{e.preventDefault();const f=e.target;try{await api('categories',{parent:f.parent.value,de:f.categoryDe.value,en:f.categoryEn.value});if(run===renderId)await open('categories');}catch(e){if(run===renderId)error(e);}};}
 if(!can('pim.products.read'))return;const r=await api('products');if(run!==renderId||!r.enabled)return;
 panel.insertAdjacentHTML('beforeend','<div class="card card-body mt-3"><label>'+esc(t('products'))+'</label><select id="categoryProduct" class="form-select">'+options([['','—'],...(r.items||[]).map(p=>[p.id,p.number+' '+p.name])])+'</select><div id="categoryAssignments" class="mt-2"></div></div>');
 let seq=0;async function load(){const n=++seq,p=$('categoryProduct').value,root=$('categoryAssignments');root.replaceChildren();if(!p)return;try{const ids=await api('product-categories?product='+encodeURIComponent(p));if(run!==renderId||n!==seq)return;root.innerHTML='<h3>'+esc(t('categoryAssigned'))+'</h3>'+table(['categories'],ids.map(id=>[byId.has(id)?path(byId.get(id)):id]));if(can('pim.categories.assign')&&can('pim.products.update')){root.insertAdjacentHTML('beforeend','<select id="categoryChoice" class="form-select">'+options(cats.filter(c=>!ids.includes(c.id)).map(c=>[c.id,path(c)]))+'</select><button id="categoryAssign" class="btn btn-primary mt-2">'+esc(t('categoryAssign'))+'</button>');$('categoryAssign').onclick=async()=>{const category=$('categoryChoice').value;if(!category)return;try{await api('product-categories',{product:p,category});if(run===renderId&&n===seq)await load();}catch(e){if(run===renderId&&n===seq)error(e);}};}}catch(e){if(run===renderId&&n===seq)error(e);}}
 $('categoryProduct').onchange=load;
 }catch(e){if(run===renderId)error(e);}
}
Object.assign(dict.de,{units:'Mengeneinheiten',dimension:'Dimension',factor:'Faktor',unitFrom:'Quelle',unitTo:'Ziel',numerator:'Zähler',denominator:'Nenner',convertUnit:'Umrechnen',invalid_unit_conversion:'Ungültige Mengenumrechnung'});
Object.assign(dict.en,{units:'Units of measure',dimension:'Dimension',factor:'Factor',unitFrom:'From',unitTo:'To',numerator:'Numerator',denominator:'Denominator',convertUnit:'Convert',invalid_unit_conversion:'Invalid unit conversion'});
async function mountUnits(run){try{const rows=await api('units');if(run!==renderId)return;const root=$('unitPanel');root.innerHTML=table(['unit','dimension','factor'],rows.map(u=>[u.code,u.dimension,u.factor]))+'<form id="unitConvert" class="card card-body mt-3"><label>'+esc(t('unitFrom'))+'</label><select name="from" class="form-select">'+options(rows.map(u=>[u.code,u.code]))+'</select><label>'+esc(t('unitTo'))+'</label><select name="to" class="form-select">'+options(rows.map(u=>[u.code,u.code]))+'</select>'+field('numerator')+field('denominator')+'<button class="btn btn-primary mt-2">'+esc(t('convertUnit'))+'</button><output id="unitResult" class="mt-2"></output></form>';const f=$('unitConvert');f.elements.namedItem('numerator').value='1';f.elements.namedItem('denominator').value='1';let seq=0;f.onsubmit=async e=>{e.preventDefault();const n=++seq;const out=$('unitResult');out.textContent='';try{const q=await api('units/convert',Object.fromEntries(new FormData(f)));if(run===renderId&&n===seq)out.textContent=q.numerator+(q.denominator==='1'?'':' / '+q.denominator);}catch(e){if(run===renderId&&n===seq)error(e);}};}catch(e){if(run===renderId)error(e);}}

Object.assign(dict.de,{variants:'Artikelvarianten',sku:'SKU',variantColor:'Farbe',variantSize:'Größe',invalid_variant:'Ungültige Variante'});
Object.assign(dict.en,{variants:'Product variants',sku:'SKU',variantColor:'Color',variantSize:'Size',invalid_variant:'Invalid variant'});
async function mountVariants(run){
 const r=await api('products');if(run!==renderId)return;
 const panel=$('variantPanel');if(!r.enabled){panel.textContent='PostgreSQL required';return;}
 panel.innerHTML='<label>'+esc(t('products'))+'</label><select id="variantProduct" class="form-select">'+options([['','—'],...(r.items||[]).map(p=>[p.id,p.number+' '+p.name])])+'</select><div id="variantRows" class="mt-3"></div>';
 let seq=0;async function load(){const n=++seq,p=$('variantProduct').value,root=$('variantRows');root.replaceChildren();if(!p)return;
 try{const rows=await api('product-variants?product='+encodeURIComponent(p));if(run!==renderId||n!==seq)return;
 root.innerHTML=table(['sku','name','variantColor','variantSize','version'],rows.map(v=>[v.sku,v.name,v.color,v.size,v.version]));
 if(!can('pim.variants.manage')||!can('pim.products.update'))return;
 root.insertAdjacentHTML('beforeend','<form id="variantEditor" class="card card-body mt-3"><select name="record" class="form-select">'+options([['',t('create')],...rows.map(v=>[v.id,v.sku])])+'</select>'+field('sku')+field('name')+field('variantColor')+field('variantSize')+'<button class="btn btn-primary mt-2">'+esc(t('save'))+'</button></form>');
 const f=$('variantEditor'),get=k=>f.elements.namedItem(k);function fill(){const v=rows.find(x=>x.id===get('record').value);get('sku').value=v?.sku||'';get('sku').disabled=!!v;get('name').value=v?.name||'';get('variantColor').value=v?.color||'';get('variantSize').value=v?.size||'';}get('record').onchange=fill;fill();
 f.onsubmit=async e=>{e.preventDefault();const v=rows.find(x=>x.id===get('record').value);try{await api('product-variants',{id:v?.id||'',product:p,sku:get('sku').value,name:get('name').value,color:get('variantColor').value,size:get('variantSize').value,version:v?.version||0});if(run===renderId&&n===seq)await load();}catch(e){if(run===renderId&&n===seq)error(e);}};
 }catch(e){if(run===renderId&&n===seq)error(e);}}
 $('variantProduct').onchange=load;
}
Object.assign(dict.de,{suppliers:'Bezugsquellen',supplierPartner:'Lieferant',supplierSku:'Lieferantenartikelnummer',leadDays:'Lieferzeit (Tage)',minimum:'Mindestmenge (Basiseinheit)',invalid_supplier:'Ungültige Bezugsquelle'});
Object.assign(dict.en,{suppliers:'Supplier products',supplierPartner:'Supplier',supplierSku:'Supplier SKU',leadDays:'Lead time (days)',minimum:'Minimum quantity (base unit)',invalid_supplier:'Invalid supplier product'});
async function mountSuppliers(run){
 const r=await api('products');if(run!==renderId)return;const panel=$('supplierPanel');if(!r.enabled){panel.textContent='PostgreSQL required';return;}
 const partners=await api('customers');if(run!==renderId)return;
 panel.innerHTML='<select id="supplierProduct" class="form-select">'+options([['','—'],...(r.items||[]).map(p=>[p.id,p.number+' '+p.name])])+'</select><div id="supplierRows" class="mt-3"></div>';
 let seq=0;async function load(){const n=++seq,p=$('supplierProduct').value,root=$('supplierRows');root.replaceChildren();if(!p)return;
 try{const rows=await api('product-suppliers?product='+encodeURIComponent(p));if(run!==renderId||n!==seq)return;
 root.innerHTML=table(['supplierPartner','supplierSku','leadDays','minimum','version'],rows.map(v=>[partners.find(c=>c.id===v.partner)?.name||v.partner,v.sku,v.leadDays,v.minimum,v.version]));
 if(!can('pim.suppliers.manage')||!can('pim.products.update'))return;
 root.insertAdjacentHTML('beforeend','<form id="supplierEditor" class="card card-body mt-3"><select name="record" class="form-select">'+options([['',t('create')],...rows.map(v=>[v.id,v.sku])])+'</select><label>'+esc(t('supplierPartner'))+'</label><select name="partner" class="form-select">'+options([['','—'],...partners.filter(c=>c.status==='active'&&['supplier','both'].includes(c.role)).map(c=>[c.id,c.name])])+'</select>'+field('supplierSku')+field('leadDays')+field('minimum')+'<button class="btn btn-primary mt-2">'+esc(t('save'))+'</button></form>');
 const f=$('supplierEditor'),get=k=>f.elements.namedItem(k);function fill(){const v=rows.find(x=>x.id===get('record').value);get('partner').value=v?.partner||'';get('partner').disabled=!!v;get('supplierSku').value=v?.sku||'';get('leadDays').value=v?.leadDays??0;get('minimum').value=v?.minimum??1;}get('record').onchange=fill;fill();
 f.onsubmit=async e=>{e.preventDefault();const v=rows.find(x=>x.id===get('record').value);try{await api('product-suppliers',{id:v?.id||'',product:p,partner:v?.partner||get('partner').value,sku:get('supplierSku').value,leadDays:Number(get('leadDays').value),minimum:Number(get('minimum').value),version:v?.version||0});if(run===renderId&&n===seq)await load();}catch(e){if(run===renderId&&n===seq)error(e);}};
 }catch(e){if(run===renderId&&n===seq)error(e);}}
 $('supplierProduct').onchange=load;
}
Object.assign(dict.de,{prices:'Artikelpreise',priceKind:'Preisart',priceCurrency:'Währung',amountMinor:'Betrag in Cent / Rappen',priceMinimum:'Mindestmenge',priceStarts:'Beginn (Unix-Sekunden)',priceEnds:'Ende (Unix-Sekunden, 0 = offen)',invalid_price:'Ungültiger Preis',salesPrice:'Verkauf',purchasePrice:'Einkauf'});
Object.assign(dict.en,{prices:'Product prices',priceKind:'Price type',priceCurrency:'Currency',amountMinor:'Amount in minor units',priceMinimum:'Minimum quantity',priceStarts:'Start (Unix seconds)',priceEnds:'End (Unix seconds, 0 = open)',invalid_price:'Invalid price',salesPrice:'Sales',purchasePrice:'Purchase'});
async function mountPrices(run){
 const r=await api('products');if(run!==renderId)return;const panel=$('pricePanel');if(!r.enabled){panel.textContent='PostgreSQL required';return;}
 panel.innerHTML='<select id="priceProduct" class="form-select">'+options([['','—'],...(r.items||[]).map(p=>[p.id,p.number+' '+p.name])])+'</select><div id="priceRows" class="mt-3"></div>';
 let seq=0;async function load(){const n=++seq,p=$('priceProduct').value,root=$('priceRows');root.replaceChildren();if(!p)return;
 try{const rows=await api('product-prices?product='+encodeURIComponent(p));if(run!==renderId||n!==seq)return;
 root.innerHTML=table(['priceKind','priceCurrency','amountMinor','priceMinimum','priceStarts','priceEnds','version'],rows.map(v=>[t(v.kind==='sales'?'salesPrice':'purchasePrice'),v.currency,v.amountMinor,v.minimum,v.starts,v.ends,v.version]));
 if(!can('pim.prices.manage')||!can('pim.products.update'))return;
 root.insertAdjacentHTML('beforeend','<form id="priceEditor" class="card card-body mt-3"><select name="record" class="form-select">'+options([['',t('create')],...rows.map(v=>[v.id,v.kind+' '+v.currency+' / '+v.minimum+' @ '+v.starts])])+'</select><label>'+esc(t('priceKind'))+'</label><select name="kind" class="form-select">'+options([['sales',t('salesPrice')],['purchase',t('purchasePrice')]])+'</select><label>'+esc(t('priceCurrency'))+'</label><select name="currency" class="form-select">'+options(['EUR','USD','GBP','CHF'].map(x=>[x,x]))+'</select>'+field('amountMinor')+field('priceMinimum')+field('priceStarts')+field('priceEnds')+'<button class="btn btn-primary mt-2">'+esc(t('save'))+'</button></form>');
 const f=$('priceEditor'),get=k=>f.elements.namedItem(k);function fill(){const v=rows.find(x=>x.id===get('record').value);for(const [k,val] of Object.entries({kind:v?.kind||'sales',currency:v?.currency||'EUR',amountMinor:v?.amountMinor??0,priceMinimum:v?.minimum??1,priceStarts:v?.starts??0,priceEnds:v?.ends??0})){get(k).value=val;get(k).disabled=!!v&&['kind','currency','priceMinimum','priceStarts'].includes(k);}}get('record').onchange=fill;fill();
 f.onsubmit=async e=>{e.preventDefault();const v=rows.find(x=>x.id===get('record').value);try{const number=k=>{const x=get(k).value;if(!/^\d+$/.test(x)||!Number.isSafeInteger(Number(x)))throw new Error('invalid_price');return Number(x)};await api('product-prices',{id:v?.id||'',product:p,kind:get('kind').value,currency:get('currency').value,amountMinor:number('amountMinor'),minimum:number('priceMinimum'),starts:number('priceStarts'),ends:number('priceEnds'),version:v?.version||0});if(run===renderId&&n===seq)await load();}catch(e){if(run===renderId&&n===seq)error(e);}};
 }catch(e){if(run===renderId&&n===seq)error(e);}}
 $('priceProduct').onchange=load;
}
async function mountOrders(run,quote=false){
 const endpoint=quote?'sales-quotations':'sales-orders',page=quote?'quotations':'salesOrders';
 const tr=(de,en)=>lang==='de'?de:en, rows=await api(endpoint);if(run!==renderId)return;
 const panel=$('salesPanel');
 const amount=(s,c)=>{const a=BigInt(s);return (a/100n).toString()+ (lang==='de'?',':'.')+(a%100n).toString().padStart(2,'0')+' '+c;};
 panel.innerHTML=rows.map(o=>'<section class="card card-body mb-2"><h3>'+esc(o.number)+' · '+esc(o.customerName)+'</h3><p>'+esc(quote?tr('Gültig bis ','Valid until ')+new Date(o.validUntil*1000).toLocaleString():(({draft:tr('Entwurf','Draft'),released:tr('Freigegeben','Released'),cancelled:tr('Storniert','Cancelled')})[o.status]||o.status))+(quote?'':' · V'+esc(o.version))+' · '+esc(amount(o.totalMinor,o.currency))+'</p>'+o.lines.map(l=>'<div>'+esc(l.number+' '+l.name+' · '+l.quantity+' '+l.unit+' · '+amount(l.totalMinor,o.currency))+'</div>').join('')+(o.cancellationReason?'<p>'+esc(o.cancellationReason)+'</p>':'')+(!quote&&o.status==='draft'?'<div class="btn-list mt-2">'+(can('sales.orders.release')?'<button class="btn" data-release="'+esc(o.id)+'">'+tr('Freigeben','Release')+'</button>':'')+(can('sales.orders.cancel')?'<button class="btn" data-cancel="'+esc(o.id)+'">'+tr('Stornieren','Cancel')+'</button>':'')+'</div>':'')+'</section>').join('');
 for(const [i,o] of rows.entries()){const info=document.createElement('p');info.textContent=o.calculated?tr('Netto / Steuer / Brutto: ','Net / tax / gross: ')+[o.netMinor,o.taxMinor,o.grossMinor].map(v=>amount(v,o.currency)).join(' / '):tr('Nicht steuerlich kalkuliert','Tax not calculated');panel.children[i].append(info);}
 for(const [i,o] of rows.entries()){
  const b=document.createElement('button');b.type='button';b.className='btn mt-2';b.textContent=tr('Beleg drucken / PDF','Print document / PDF');
  b.onclick=async()=>{b.disabled=true;try{const fresh=await api(endpoint);if(run!==renderId)return;const doc=fresh.find(x=>x.id===o.id);if(!doc)throw Error('forbidden');showSalesPrint(doc,quote,lang);}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};
  panel.children[i].append(b);if(!quote)addAttachmentButton(panel.children[i],'sales.order',o,run);
 }
 for(const b of panel.querySelectorAll('[data-release],[data-cancel]'))b.onclick=async()=>{const target=b.dataset.release?'released':'cancelled',o=rows.find(x=>x.id===(b.dataset.release||b.dataset.cancel));let reason='';if(target==='cancelled'){reason=prompt(tr('Stornierungsgrund','Cancellation reason'));if(!reason||reason.length>500)return;}else if(!confirm(tr('Auftrag freigeben?','Release order?')))return;b.disabled=true;try{await api('sales-orders/transition',{id:o.id,status:target,reason,version:o.version});if(run===renderId)await open(page);}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};
 if(quote)for(const o of rows){const section=panel.children[rows.indexOf(o)];const info=document.createElement('p');info.textContent=o.status+' · V'+o.version;section.append(info);for(const [target,right,label] of (o.status==='draft'?[['released','release',tr('Freigeben','Release')]]:o.status==='released'?[['converted','convert',tr('In Auftrag übernehmen','Convert to order')],['rejected','reject',tr('Ablehnen','Reject')]]:[])){if(!can('sales.quotations.'+right)||(target==='converted'&&!can('sales.orders.create')))continue;const b=document.createElement('button');b.className='btn mt-2';b.textContent=label;b.onclick=async()=>{if(!confirm(label+'?'))return;b.disabled=true;try{const result=await api(endpoint+'/transition',{id:o.id,status:target,version:o.version});if(run===renderId){if(result.orderNumber)alert(result.orderNumber);await open(page);}}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};section.append(b);}}
 if(!can(quote?'sales.quotations.create':'sales.orders.create')||!can('crm.customers.read')||!can('pim.products.read')||!can('pim.prices.read'))return;
 const [customers,products]=await Promise.all([api('customers'),api('products')]);if(run!==renderId||!products.enabled)return;
 const cs=customers.filter(c=>c.status==='active'&&['customer','both'].includes(c.role)),ps=products.items.filter(p=>p.status==='active');
 const select=(name,values)=>'<select class="form-select" name="'+name+'" required>'+values.map(([id,label])=>'<option value="'+esc(id)+'">'+esc(label)+'</option>').join('')+'</select>';
 panel.insertAdjacentHTML('beforeend','<form id="salesCreate" class="card card-body mt-3"><h3>'+tr('Neuer Entwurf','New draft')+'</h3><label>'+tr('Kunde','Customer')+'</label>'+select('customer',cs.map(c=>[c.id,c.name]))+'<label>'+tr('Währung','Currency')+'</label>'+select('currency',['EUR','USD','GBP','CHF'].map(c=>[c,c]))+(quote?'<label>'+tr('Gültig bis (lokal)','Valid until (local)')+'</label><input type="datetime-local" name="validUntil" required class="form-control">':'')+'<div id="salesLines"></div><button type="button" class="btn mt-2" id="salesAdd">'+tr('Position hinzufügen','Add line')+'</button><button class="btn btn-primary mt-2" '+(!cs.length||!ps.length?'disabled':'')+'>'+tr('Entwurf speichern','Save draft')+'</button></form>');
 const f=$('salesCreate'),lines=$('salesLines');
 const addresses=document.createElement('div');addresses.innerHTML='<p>'+tr('Optionale, manuell erfasste Beleganschriften (keine Stammdatenprüfung)','Optional manually entered document addresses (not master-data verified)')+'</p>'+[['issuer',tr('Absender','Issuer')],['billingAddress',tr('Rechnungsanschrift','Billing address')],['shippingAddress',tr('Lieferanschrift','Shipping address')]].map(([k,label])=>'<label class="form-label">'+esc(label)+'</label><textarea class="form-control" name="'+k+'" maxlength="1000" rows="3"></textarea>').join('');f.insertBefore(addresses,lines);
 if(can('sales.tax.read')){const taxFields=document.createElement('div');taxFields.innerHTML='<label>'+tr('Steuerschlüssel (leer = nicht kalkuliert)','Tax code (empty = not calculated)')+'</label><input name="taxCode" maxlength="32" pattern="[A-Z0-9_]*" class="form-control">'+(can('sales.discounts.apply')?'<label>'+tr('Einheitlicher Positionsrabatt (Basispunkte)','Uniform line discount (basis points)')+'</label><input name="discountBps" type="number" min="0" max="10000" step="1" value="0" class="form-control">':'');f.insertBefore(taxFields,lines);}
const add=()=>{if(lines.children.length>=20)return;const d=document.createElement('div');d.className='border rounded p-2 mt-2';d.innerHTML='<label>'+tr('Artikel','Product')+'</label>'+select('product',ps.map(p=>[p.id,p.number+' '+p.name]))+'<label>'+tr('Menge','Quantity')+'</label><input name="quantity" type="number" min="1" max="1000000" step="1" value="1" required class="form-control"><button type="button" class="btn mt-1">'+tr('Entfernen','Remove')+'</button>';d.querySelector('button').onclick=()=>{if(lines.children.length>1)d.remove()};lines.append(d);};add();$('salesAdd').onclick=add;
 let busy=false;f.onsubmit=async e=>{e.preventDefault();if(busy)return;busy=true;const button=f.querySelector('button[type="submit"]')||f.querySelector('button.btn-primary');button.disabled=true;try{await api(endpoint,{...(quote?{validUntil:Math.floor(new Date(f.validUntil.value).getTime()/1000)}:{}),customer:f.customer.value,currency:f.currency.value,issuer:f.issuer.value,billingAddress:f.billingAddress.value,shippingAddress:f.shippingAddress.value,taxCode:f.elements.namedItem('taxCode')?.value||'',discountBps:Number(f.elements.namedItem('discountBps')?.value||0),lines:[...lines.children].map(d=>({product:d.querySelector('select').value,quantity:Number(d.querySelector('input').value)}))});if(run===renderId)await open(page);}catch(e){if(run===renderId)error(e);}finally{busy=false;button.disabled=false;}};
}
Object.assign(dict.de,{salesCalculation:'Belegkalkulation',calcUnit:'Einzelpreis (Währungsuntereinheiten)',calcQty:'Menge',calcDiscount:'Rabatt (Basispunkte)',calcTax:'Steuer (Basispunkte)',calcRun:'Berechnen',calcNote:'Unverbindliche Vorschau, keine Speicherung. 100 Basispunkte = 1 %. Steuersatz manuell vorgeben.',subtotal:'Ausgangsbetrag',discount:'Rabatt',net:'Netto',tax:'Steuer',gross:'Brutto',invalid_calculation:'Ungültige Kalkulation'});
Object.assign(dict.en,{salesCalculation:'Sales calculation',calcUnit:'Unit price (minor units)',calcQty:'Quantity',calcDiscount:'Discount (basis points)',calcTax:'Tax (basis points)',calcRun:'Calculate',calcNote:'Non-binding preview, not saved. 100 basis points = 1%. Enter tax rate manually.',subtotal:'Subtotal',discount:'Discount',net:'Net',tax:'Tax',gross:'Gross',invalid_calculation:'Invalid calculation'});
Object.assign(dict.de,{requisitions:'Bestellanforderungen',invalid_requisition:'Ungültige Bestellanforderung',requisition_conflict:'BANF-Konflikt – erneut laden'});
Object.assign(dict.de,{supplierQuotes:'Lieferantenangebote',invalid_supplier_quote:'Ungültiges Lieferantenangebot',supplier_quote_conflict:'Angebotskonflikt',rfqs:'Lieferantenanfragen',invalid_rfq:'Ungültige Lieferantenanfrage',rfq_conflict:'Anfragekonflikt – erneut laden'});
Object.assign(dict.en,{requisitions:'Purchase requisitions',invalid_requisition:'Invalid requisition',requisition_conflict:'Requisition conflict – reload'});
Object.assign(dict.en,{supplierQuotes:'Supplier quotations',invalid_supplier_quote:'Invalid supplier quotation',supplier_quote_conflict:'Quotation conflict',rfqs:'Requests for quotation',invalid_rfq:'Invalid request',rfq_conflict:'Request conflict – reload'});
Object.assign(dict.de,{purchaseOrders:'Bestellungen',invalid_purchase:'Ungültige Bestellung, fehlende Bezugsquelle oder Einkaufspreis',purchase_source_changed:'Stammdaten geändert – erneut versuchen'});
Object.assign(dict.en,{purchaseOrders:'Purchase orders',invalid_purchase:'Invalid order, missing supplier relation or purchase price',purchase_source_changed:'Master data changed – try again'});
function mountCalculation(run){const root=$('calculationPanel');const fields=[['unitMinor','calcUnit','1000'],['quantity','calcQty','3'],['discountBps','calcDiscount','1000'],['taxBps','calcTax','1900']];root.innerHTML='<form class="card card-body" id="calcForm"><p>'+esc(t('calcNote'))+'</p>'+fields.map(([n,k,v])=>'<label class="form-label">'+esc(t(k))+'</label><input class="form-control mb-2" name="'+n+'" value="'+v+'" inputmode="numeric" pattern="[0-9]+" maxlength="19" required>').join('')+'<button class="btn btn-primary">'+esc(t('calcRun'))+'</button></form><div id="calcResult" class="mt-3"></div>';const f=$('calcForm');f.onsubmit=async e=>{e.preventDefault();$('calcResult').textContent='';try{const r=await api('sales-calculation',Object.fromEntries(new FormData(f)));if(run!==renderId)return;$('calcResult').innerHTML=table(['subtotal','discount','net','tax','gross'],[[r.subtotal,r.discount,r.net,r.tax,r.gross]]);}catch(e){if(run===renderId)$('calcResult').textContent=t(e.message);}};}
Object.assign(dict.de,{taxRates:'Steuersätze',taxCode:'Steuerschlüssel',taxStarts:'Gültig ab (UTC Unix-Sekunden)',taxBps:'Steuersatz (Basispunkte)',invalid_tax:'Ungültiger oder bereits vorhandener Steuersatz'});
Object.assign(dict.en,{taxRates:'Tax rates',taxCode:'Tax code',taxStarts:'Effective from (UTC Unix seconds)',taxBps:'Rate (basis points)',invalid_tax:'Invalid or duplicate tax rate'});
async function mountTaxes(run){
 const rows=await api('tax-rates');if(run!==renderId)return;const root=$('taxPanel');root.innerHTML=table(['taxCode','taxStarts','taxBps'],rows.map(r=>[r.code,r.starts,r.bps]));
 if(!can('sales.tax.manage'))return;
 root.insertAdjacentHTML('beforeend','<form id="taxEditor" class="card card-body mt-3">'+field('taxCode')+field('taxStarts')+field('taxBps')+'<button class="btn btn-primary mt-2">'+esc(t('save'))+'</button></form>');
 const f=$('taxEditor');f.onsubmit=async e=>{e.preventDefault();const get=k=>f.elements.namedItem(k).value;const starts=get('taxStarts'),bps=get('taxBps');if(!/^\d+$/.test(starts)||!/^\d+$/.test(bps)){error(new Error('invalid_tax'));return;}try{await api('tax-rates',{code:get('taxCode'),starts:Number(starts),bps:Number(bps)});if(run===renderId)await mountTaxes(run);}catch(e){if(run===renderId)error(e);}};
}

// Render only authorized, freshly fetched document snapshots. No external resources.
function salesPrintHtml(o,quote,language){
 const tr=(de,en)=>language==='de'?de:en;
 const money=v=>{const n=BigInt(v);return (n/100n).toString()+(language==='de'?',':'.')+(n%100n).toString().padStart(2,'0')+' '+o.currency;};
 const date=v=>new Date(Number(v)*1000).toISOString().replace('T',' ').slice(0,16)+' UTC';
 const status=({draft:tr('Entwurf','Draft'),released:tr('Freigegeben','Released'),cancelled:tr('Storniert','Cancelled'),rejected:tr('Abgelehnt','Rejected'),converted:tr('Übernommen','Converted')})[o.status]||o.status;
 const row=(label,value)=>'<p><strong>'+esc(label)+':</strong> '+esc(value)+'</p>';
 const cells=values=>values.map(v=>'<td>'+esc(v)+'</td>').join('');
 const heading=quote?tr('Angebot','Quotation'):o.status==='released'?tr('Auftragsbestätigung – interne Vorschau','Order confirmation – internal preview'):tr('Kundenauftrag','Sales order');
 return '<h1>'+esc(heading)+' '+esc(o.number)+'</h1><p class="print-warning">'+esc(tr('Interne Belegkopie – kein versandfertiges Dokument','Internal document copy – not ready for dispatch'))+'</p>'+row(tr('Status','Status'),status)+' '+row(tr('Version','Version'),o.version)+row(tr('Kunde','Customer'),o.customerName)+[['issuer',tr('Absender','Issuer')],['billingAddress',tr('Rechnungsanschrift','Billing address')],['shippingAddress',tr('Lieferanschrift','Shipping address')]].map(([k,label])=>'<p style="white-space:pre-wrap"><strong>'+esc(label)+':</strong> '+esc(o[k]||tr('Nicht erfasst','Not recorded'))+'</p>').join('')+row(tr('Erstellt','Created'),date(o.created))+(quote?row(tr('Gültig bis (exklusiv)','Valid until (exclusive)'),date(o.validUntil)):'')+(o.cancellationReason?row(tr('Stornierungsgrund','Cancellation reason'),o.cancellationReason):'')+
 '<table><thead><tr>'+[tr('Artikel','Product'),tr('Menge','Quantity'),tr('Einzelpreis','Unit price'),tr('Ausgangsbetrag','Subtotal'),tr('Rabatt','Discount'),tr('Steuer','Tax'),tr('Brutto','Gross')].map(v=>'<th>'+esc(v)+'</th>').join('')+'</tr></thead><tbody>'+o.lines.map(l=>'<tr>'+cells([l.number+' – '+l.name,l.quantity+' '+l.unit,money(l.amountMinor),money(l.totalMinor),o.calculated?money(l.discountMinor):'—',o.calculated?l.taxCode+' '+(l.taxBps/100)+' % / '+money(l.taxMinor):'—',o.calculated?money(l.grossMinor):'—'])+'</tr>').join('')+'</tbody></table>'+row(tr('Ausgangssumme','Subtotal'),money(o.totalMinor))+(o.calculated?row(tr('Netto','Net'),money(o.netMinor))+row(tr('Steuer','Tax'),money(o.taxMinor))+row(tr('Brutto','Gross'),money(o.grossMinor)):'<p class="print-warning">'+esc(tr('Nicht steuerlich kalkuliert – keine Aussage zur Steuerbefreiung.','Tax not calculated – no claim of tax exemption.'))+'</p>')+'<p>'+esc(tr('Anschriften sind manuell erfasste Snapshots; keine Stammdatenprüfung.','Addresses are manually entered snapshots; not master-data verified.'))+'</p>';
}
function clearSalesPrint(){document.getElementById('salesPrint')?.remove();document.body.classList.remove('sales-printing');}
function showSalesPrint(o,quote,language){clearSalesPrint();const section=document.createElement('section');section.id='salesPrint';section.innerHTML=salesPrintHtml(o,quote,language);document.body.append(section);document.body.classList.add('sales-printing');try{window.print();}finally{clearSalesPrint();}}
Object.assign(dict.de,{delivery_conflict:'Auftrag nicht freigegeben oder Liefermenge überschritten',invalid_delivery:'Ungültige Lieferpositionen'});
Object.assign(dict.en,{delivery_conflict:'Order not released or quantity exceeded',invalid_delivery:'Invalid delivery lines'});
function deliveryReservationTargets(delivery,order,products,warehouseId,locationId){
 if(!warehouseId||!locationId)throw Error('reservation_destination_required');
 const targets=[];for(const line of delivery.lines){const product=products.find(p=>p.id===order?.lines?.[line.lineNo-1]?.product);if(!product)throw Error('reservation_product_unavailable');if(product.kind==='service')continue;if(product.status!=='active')throw Error('reservation_product_unavailable');targets.push({lineNo:line.lineNo,warehouseId,locationId});}
 if(!targets.length)throw Error('reservation_no_stock_lines');return targets;
}
Object.assign(dict.de,{reservation_destination_required:'Lager und Lagerplatz auswählen',reservation_product_unavailable:'Artikel nicht sichtbar oder inaktiv',reservation_no_stock_lines:'Keine lagerführenden Positionen'});
Object.assign(dict.en,{reservation_destination_required:'Select warehouse and location',reservation_product_unavailable:'Product unavailable or inactive',reservation_no_stock_lines:'No stock lines'});
async function mountDeliveries(run){
 const tr=(de,en)=>lang==='de'?de:en,orders=await api('sales-orders');if(run!==renderId)return;
 const root=$('deliveryPanel');root.innerHTML='<p>'+tr('Lieferbelege erfassen; Versand reservierter Lieferungen löst eine asynchrone Lagerbuchung aus. Unreservierte Lieferungen bleiben manuelle Bestätigungen.','Record deliveries; shipping reserved deliveries triggers asynchronous stock posting. Unreserved deliveries remain manual confirmations.')+'</p><label>'+tr('Auftrag','Order')+'</label><select class="form-select" id="deliveryOrder">'+orders.filter(o=>o.status==='released').map(o=>'<option value="'+esc(o.id)+'">'+esc(o.number+' '+o.customerName)+'</option>').join('')+'</select><div id="deliveryReservation" class="mt-3"></div><div id="deliveryDetail" class="mt-3"></div>';
 const selector=$('deliveryOrder'),detail=$('deliveryDetail');let generation=0,busy=false;
 const reserveAllowed=['sales.deliveries.release','inventory.stock.post','inventory.warehouses.read','inventory.locations.read','pim.products.read'].every(can);
 let products=[],warehouses=[],wh,loc,destinationSeq=0,refreshDestination=()=>{};
 if(reserveAllowed){try{const [w,p]=await Promise.all([api('warehouses'),api('products')]);if(run!==renderId)return;warehouses=w;products=p.items||[];
 const dest=$('deliveryReservation'),opt=(id,name)=>'<option value="'+esc(id)+'">'+esc(name)+'</option>';
 dest.innerHTML='<div class="card card-body"><h3>'+tr('Bestandsreservierung','Stock reservation')+'</h3><p>'+tr('Alle lagerführenden Positionen einer Lieferung werden am gewählten Lagerplatz reserviert. Dienstleistungen sind ausgenommen.','All stock lines of a delivery are reserved at the selected location. Services are excluded.')+'</p><label for="reservationWarehouse">'+tr('Lager','Warehouse')+'</label><select class="form-select" id="reservationWarehouse"></select><label for="reservationLocation">'+tr('Lagerplatz','Location')+'</label><select class="form-select" id="reservationLocation" disabled></select></div>';
 wh=$('reservationWarehouse');loc=$('reservationLocation');refreshDestination=()=>{++destinationSeq;loc.disabled=true;loc.replaceChildren();const order=orders.find(o=>o.id===selector.value);wh.innerHTML=opt('','—')+warehouses.filter(w=>w.status==='active'&&order&&w.organization===order.organization).map(w=>opt(w.id,w.number+' '+w.name)).join('');};
 wh.onchange=async()=>{const stamp=++destinationSeq;loc.disabled=true;loc.replaceChildren();if(!wh.value)return;try{const rows=await api('storage-locations?warehouse='+encodeURIComponent(wh.value));if(run!==renderId||stamp!==destinationSeq)return;loc.innerHTML=opt('','—')+rows.filter(l=>l.status==='active'&&l.kind!=='zone').map(l=>opt(l.id,l.number+' '+l.name)).join('');loc.disabled=false;}catch(e){if(run===renderId&&stamp===destinationSeq)error(e);}};
 }catch(e){if(run!==renderId)return;error(e);}}

 async function load(){const id=selector.value,seq=++generation;detail.textContent='';if(!id)return;try{const data=await api('sales-deliveries?order='+encodeURIComponent(id));if(run!==renderId||seq!==generation)return;
 detail.innerHTML='<h3>'+tr('Bisherige Lieferbelege','Recorded deliveries')+'</h3>'+data.items.map((d,i)=>'<div class="card card-body mb-2"><p>'+esc(d.number+' · '+d.status+' · V'+d.version+' · '+d.lines.map(l=>l.lineNo+': '+l.quantity).join(', '))+'</p><p>'+esc(d.reason||'')+'</p>'+[['released','release',tr('Manuell freigeben (ohne Reservierung)','Release manually (no reservation)')],['shipped','ship',tr('Versand bestätigen','Confirm shipment')],['cancelled','cancel',tr('Stornieren','Cancel')]].filter(([target,perm])=>can('sales.deliveries.'+perm)&&((d.status==='draft'&&target!=='shipped')||(d.status==='released'&&target!=='released'))).map(([target,perm,label])=>'<button type="button" class="btn btn-outline-secondary me-1 mb-1" data-delivery-index="'+i+'" data-delivery-target="'+target+'">'+esc(label)+'</button>').join('')+(d.status==='draft'&&wh?'<button type="button" class="btn btn-primary me-1 mb-1" data-delivery-index="'+i+'" data-delivery-target="released" data-reserve="true">'+tr('Reservieren und freigeben','Reserve and release')+'</button>':'')+(d.status==='shipped'?'<button type="button" class="btn btn-outline-secondary" data-delivery-print="'+i+'">'+tr('Interner Lieferschein','Internal delivery note')+'</button>':'')+'</div>').join('')+'<h3>'+tr('Offene Mengen','Remaining quantities')+'</h3><form id="deliveryForm">'+data.remaining.map(l=>'<label class="form-label">'+esc(l.lineNo+' · '+l.name+' · '+l.remaining+' / '+l.ordered+' '+l.unit)+'</label><input class="form-control mb-2" type="number" min="0" max="'+esc(l.remaining)+'" step="1" value="0" name="'+esc(l.lineNo)+'" '+(l.remaining===0?'disabled':'')+'>').join('')+(can('sales.deliveries.create')?'<button class="btn btn-primary">'+tr('Lieferbeleg anlegen','Create delivery record')+'</button>':'')+'</form>';
 for(const button of detail.querySelectorAll('[data-delivery-index]'))button.onclick=async()=>{if(busy)return;const d=data.items[Number(button.dataset.deliveryIndex)],target=button.dataset.deliveryTarget;let reason='',reservationTargets;if(button.dataset.reserve){try{reservationTargets=deliveryReservationTargets(d,orders.find(o=>o.id===id),products,wh.value,loc.value);}catch(e){error(e);return;}}if(target==='cancelled'){reason=prompt(tr('Stornierungsgrund','Cancellation reason'));if(reason===null||!reason.trim())return;}else if(!confirm(reservationTargets?tr('Bestand reservieren und Lieferung freigeben?','Reserve stock and release delivery?'):target==='released'?tr('Ohne Lagerreservierung freigeben?','Release without stock reservation?'):tr('Statuswechsel bestätigen?','Confirm status change?')))return;busy=true;selector.disabled=true;button.disabled=true;try{await api('sales-deliveries/transition',{orderId:id,id:d.id,status:target,version:d.version,reason,...(reservationTargets?{reservationTargets}:{})});if(run===renderId)await load();}catch(e){if(run===renderId){error(e);await load();}}finally{busy=false;selector.disabled=false;button.disabled=false;}};
 for(const button of detail.querySelectorAll('[data-delivery-print]'))button.onclick=async()=>{if(busy)return;const d=data.items[Number(button.dataset.deliveryPrint)];try{const fresh=await api('sales-deliveries?order='+encodeURIComponent(id));if(run!==renderId||seq!==generation)return;const item=fresh.items.find(x=>x.id===d.id&&x.status==='shipped');if(!item)throw new Error('delivery_not_available');clearSalesPrint();const section=document.createElement('section');section.id='salesPrint';section.innerHTML=deliveryPrintHtml(item,fresh.remaining,lang);document.body.append(section);document.body.classList.add('sales-printing');try{window.print();}finally{clearSalesPrint();}}catch(e){if(run===renderId)error(e);}};
 const f=$('deliveryForm');f.onsubmit=async e=>{e.preventDefault();if(busy||!can('sales.deliveries.create'))return;const lines=Array.from(new FormData(f),([lineNo,quantity])=>({lineNo:Number(lineNo),quantity:Number(quantity)})).filter(l=>l.quantity>0);if(!lines.length)return;if(!confirm(tr('Unveränderlichen Lieferbeleg erstellen?','Create immutable delivery record?')))return;busy=true;selector.disabled=true;const b=f.querySelector('button');b.disabled=true;try{await api('sales-deliveries',{orderId:id,lines});if(run===renderId)await load();}catch(e){if(run===renderId){error(e);await load();}}finally{busy=false;selector.disabled=false;b.disabled=false;}};
 }catch(e){if(run===renderId&&seq===generation)error(e);}}
 selector.onchange=()=>{refreshDestination();load();};refreshDestination();await load();
}

function deliveryPrintHtml(d,remaining,language){
 const tr=(de,en)=>language==='de'?de:en;
 return '<h1>'+tr('Interner Lieferschein','Internal delivery note')+' '+esc(d.number)+'</h1><p>'+tr('Versand bestätigt; Lagerbuchung separat im Bestandsjournal prüfen.','Shipment confirmed; verify stock posting separately in the ledger.')+'</p><p>'+tr('Auftragsreferenz','Order reference')+': '+esc(d.orderId)+'</p><h2>'+tr('Lieferanschrift','Shipping address')+'</h2><p>'+esc(d.shippingAddress||tr('Nicht erfasst','Not recorded')).replace(/\n/g,'<br>')+'</p><table><thead><tr><th>Pos.</th><th>'+tr('Artikel','Product')+'</th><th>'+tr('Menge','Quantity')+'</th></tr></thead><tbody>'+d.lines.map(l=>{const r=remaining.find(x=>x.lineNo===l.lineNo);return '<tr><td>'+esc(l.lineNo)+'</td><td>'+esc(r?.name||'')+'</td><td>'+esc(l.quantity)+' '+esc(r?.unit||'')+'</td></tr>';}).join('')+'</tbody></table>';
}

async function mountSalesReport(run){
 const tr=(de,en)=>lang==='de'?de:en;
 const root=$('salesReportPanel');
 if(!['sales.orders.read','sales.quotations.read','sales.deliveries.read'].every(can)){root.textContent=tr('Zusätzliche Belegleserechte erforderlich.','Additional document read permissions required.');return;}
 const report=await api('sales-report');if(run!==renderId)return;
 const money=(v,c)=>{const n=BigInt(v);return (n/100n).toString()+(lang==='de'?',':'.')+(n%100n).toString().padStart(2,'0')+' '+c;};
 const labels={order:tr('Auftrag','Order'),quotation:tr('Angebot','Quotation'),draft:tr('Entwurf','Draft'),released:tr('Freigegeben','Released'),cancelled:tr('Storniert','Cancelled'),rejected:tr('Abgelehnt','Rejected'),converted:tr('Übernommen','Converted')};
 root.innerHTML='<p>'+tr('Alle sichtbaren Belege, ohne Zeitfilter. Ausgangswerte vor Rabatt und Steuer; kein Umsatz.','All visible documents, no date filter. Base amounts before discount and tax; not revenue.')+'</p><div class="row g-2 mb-3">'+[[tr('Freigegebene Aufträge (mit Lieferrecht)','Released orders (with delivery access)'),report.deliveryVisible],[tr('Vollständig zugeordnet','Fully allocated'),report.fullyAllocated],[tr('Versand vollständig bestätigt','Fully shipping-confirmed'),report.fullyShipped]].map(([label,v])=>'<div class="col-md-4"><div class="card card-body"><div class="text-secondary">'+esc(label)+'</div><h2>'+esc(String(v))+'</h2></div></div>').join('')+'</div><p>'+tr('Versandbestätigung allein belegt keine abgeschlossene Lagerbuchung.','Shipping confirmation alone does not prove stock posting completed.')+'</p><div class="table-responsive"><table class="table"><thead><tr>'+[tr('Belegart','Type'),tr('Status','Status'),tr('Währung','Currency'),tr('Anzahl','Count'),tr('Ausgangswert','Base amount')].map(v=>'<th>'+esc(v)+'</th>').join('')+'</tr></thead><tbody>'+report.buckets.map(b=>'<tr>'+[labels[b.kind]||b.kind,labels[b.status]||b.status,b.currency,String(b.count),money(b.amountMinor,b.currency)].map(v=>'<td>'+esc(v)+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>';
}
async function mountPurchase(run){
 const tr=(de,en)=>lang==='de'?de:en,rows=await api('purchase-orders');if(run!==renderId)return;
 const panel=$('purchasePanel'),money=(v,c)=>{const n=BigInt(v);return (n/100n).toString()+(lang==='de'?',':'.')+(n%100n).toString().padStart(2,'0')+' '+c;};
 panel.innerHTML='<p>'+tr('Ausgangswerte vor Steuer und Rabatt.','Base amounts before tax and discount.')+'</p>'+rows.map(o=>'<section class="card card-body mb-2"><h3>'+esc(o.number+' · '+o.supplierName)+'</h3><p>'+esc(money(o.totalMinor,o.currency))+'</p>'+o.lines.map(l=>'<div>'+esc(l.number+' '+l.name+' · '+l.supplierSku+' · '+l.quantity+' '+l.unit+' · '+money(l.totalMinor,o.currency)+' · '+tr('Mindestmenge','Minimum')+' '+l.minimum+' · '+tr('Beschaffungszeit (Tage)','Lead time (days)')+' '+l.leadDays)+'</div>').join('')+'</section>').join('');
 for(const [i,o] of rows.entries()){
  const section=panel.querySelectorAll('section')[i],info=document.createElement('p');info.textContent=({draft:tr('Entwurf','Draft'),released:tr('Freigegeben','Released'),cancelled:tr('Storniert','Cancelled')})[o.status]+' · V'+o.version+(o.cancellationReason?' · '+o.cancellationReason:'');section.append(info);if(o.requisitionId){const ref=document.createElement('p');ref.textContent='BANF / PR: '+o.requisitionId;section.append(ref);}if(o.supplierQuoteId){const ref=document.createElement('p');ref.textContent='SQ: '+o.supplierQuoteId+' · '+tr('Zuschlagsbegründung: ','Award reason: ')+o.awardReason;section.append(ref);}
  addPurchasePrint(section,run,async()=>{const fresh=(await api('purchase-orders')).find(x=>x.id===o.id);if(!fresh)throw Error('purchase_document_unavailable');return purchasePrintHtml('order',fresh,null,lang);});
  addAttachmentButton(section,'purchase.order',o,run);
  if(o.status!=='draft')continue;
  for(const [target,right,label] of [['released','release',tr('Freigeben','Release')],['cancelled','cancel',tr('Stornieren','Cancel')]])if(can('purchase.orders.'+right)){
   const b=document.createElement('button');b.className='btn btn-outline-secondary mt-2';b.textContent=label;section.append(b);b.onclick=async()=>{let reason='';if(target==='cancelled'){reason=prompt(tr('Stornierungsgrund','Cancellation reason'));if(!reason||!reason.trim())return;}else if(!confirm(tr('Bestellung freigeben?','Release purchase order?')))return;b.disabled=true;try{await api('purchase-orders/transition',{id:o.id,status:target,reason,version:o.version});if(run===renderId)await open('purchaseOrders');}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};
  }
 }
 if(!['purchase.orders.create','crm.customers.read','pim.products.read','pim.suppliers.read','pim.prices.read'].every(can))return;
 const [customers,products]=await Promise.all([api('customers'),api('products')]);if(run!==renderId||!products.enabled)return;
 const cs=customers.filter(c=>c.status==='active'&&['supplier','both'].includes(c.role)),ps=products.items.filter(p=>p.status==='active');
 const select=(name,values)=>'<select class="form-select" name="'+name+'" required>'+values.map(([id,label])=>'<option value="'+esc(id)+'">'+esc(label)+'</option>').join('')+'</select>';
 panel.insertAdjacentHTML('beforeend','<form id="purchaseCreate" class="card card-body mt-3"><h3>'+tr('Neue Bestellung','New purchase order')+'</h3><label>'+tr('Lieferant','Supplier')+'</label>'+select('supplier',cs.map(c=>[c.id,c.name]))+'<label>'+tr('Währung','Currency')+'</label>'+select('currency',['EUR','USD','GBP','CHF'].map(c=>[c,c]))+'<p>'+tr('Bezugsquelle, Mindestmenge und Preis werden beim Speichern geprüft.','Supplier relation, minimum and price are checked when saving.')+'</p><div id="purchaseLines"></div><button type="button" class="btn mt-2" id="purchaseAdd">'+tr('Position hinzufügen','Add line')+'</button><button type="submit" class="btn btn-primary mt-2" '+(!cs.length||!ps.length?'disabled':'')+'>'+tr('Entwurf speichern','Save draft')+'</button></form>');
 const f=$('purchaseCreate'),lines=$('purchaseLines');
 const add=()=>{if(lines.children.length>=20)return;const d=document.createElement('div');d.className='border rounded p-2 mt-2';d.innerHTML='<label>'+tr('Artikel','Product')+'</label>'+select('product',ps.map(p=>[p.id,p.number+' '+p.name]))+'<label>'+tr('Menge','Quantity')+'</label><input name="quantity" type="number" min="1" max="1000000" step="1" value="1" required class="form-control"><button type="button" class="btn mt-1">'+tr('Entfernen','Remove')+'</button>';d.querySelector('button').onclick=()=>{if(lines.children.length>1)d.remove()};lines.append(d);};add();$('purchaseAdd').onclick=add;
 let busy=false;f.onsubmit=async e=>{e.preventDefault();if(busy)return;busy=true;const b=f.querySelector('button[type=submit]');b.disabled=true;try{await api('purchase-orders',{supplier:f.supplier.value,currency:f.currency.value,lines:[...lines.children].map(d=>({product:d.querySelector('select').value,quantity:Number(d.querySelector('input').value)}))});if(run===renderId)await open('purchaseOrders');}catch(e){if(run===renderId)error(e);}finally{busy=false;b.disabled=false;}};
}
async function mountRequisitions(run){
 const tr=(de,en)=>lang==='de'?de:en,rows=await api('purchase-requisitions');if(run!==renderId)return;
 const panel=$('requisitionPanel'),labels={draft:tr('Entwurf','Draft'),submitted:tr('Eingereicht','Submitted'),approved:tr('Genehmigt','Approved'),converted:tr('Übernommen','Converted'),rejected:tr('Abgelehnt','Rejected'),cancelled:tr('Storniert','Cancelled')};
 panel.innerHTML=rows.map(r=>'<section class="card card-body mb-2"><h3>'+esc(r.number+' · '+labels[r.status]+' · V'+r.version)+'</h3><p>'+esc(r.purpose+' · '+r.requester+' · '+r.organization)+'</p>'+r.lines.map(l=>'<div>'+esc(l.number+' '+l.name+' · '+l.quantity+' '+l.unit+' · '+new Date(l.requiredAt*1000).toLocaleString())+'</div>').join('')+'<p>'+esc(r.reason)+'</p></section>').join('');
 for(const [i,r] of rows.entries())for(const [target,right,label] of (r.status==='draft'?[['submitted','submit',tr('Einreichen','Submit')],['cancelled','cancel',tr('Stornieren','Cancel')]]:r.status==='submitted'?[['approved','approve',tr('Genehmigen','Approve')],['rejected','reject',tr('Ablehnen','Reject')]]:[]))if(can('purchase.requisitions.'+right)){
 const b=document.createElement('button');b.className='btn btn-outline-secondary mt-2';b.textContent=label;panel.querySelectorAll('section')[i].append(b);b.onclick=async()=>{let reason='';if(['rejected','cancelled'].includes(target)){reason=prompt(tr('Begründung','Reason'));if(!reason||!reason.trim())return;}else if(!confirm(label+'?'))return;b.disabled=true;try{await api('purchase-requisitions/transition',{id:r.id,status:target,reason,version:r.version});if(run===renderId)await open('requisitions');}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};
 }
 if(['purchase.requisitions.convert','purchase.orders.create','crm.customers.read','pim.products.read','pim.suppliers.read','pim.prices.read'].every(can)&&rows.some(r=>r.status==='approved')){
 const partners=await api('customers');if(run!==renderId)return;
 for(const [i,r] of rows.entries())if(r.status==='approved'){
 const suppliers=partners.filter(c=>c.status==='active'&&['supplier','both'].includes(c.role)&&c.organization===r.organization);
 const f=document.createElement('form');f.className='border rounded p-2 mt-2';f.innerHTML='<label>'+tr('Lieferant','Supplier')+'</label><select name="supplier" class="form-select" required>'+suppliers.map(c=>'<option value="'+esc(c.id)+'">'+esc(c.name)+'</option>').join('')+'</select><label>'+tr('Währung','Currency')+'</label><select name="currency" class="form-select">'+['EUR','USD','GBP','CHF'].map(c=>'<option>'+c+'</option>').join('')+'</select><button class="btn btn-primary mt-2" '+(!suppliers.length?'disabled':'')+'>'+tr('In Bestellung übernehmen','Convert to purchase order')+'</button>';panel.querySelectorAll('section')[i].append(f);
 f.onsubmit=async e=>{e.preventDefault();const b=f.querySelector('button');if(b.disabled||!confirm(tr('BANF vollständig übernehmen?','Convert entire requisition?')))return;b.disabled=true;try{const o=await api('purchase-requisitions/convert',{id:r.id,version:r.version,supplier:f.supplier.value,currency:f.currency.value});if(run===renderId){alert(tr('Bestellung erstellt: ','Order created: ')+o.number);await open('requisitions');}}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};
 }}
 if(!can('purchase.requisitions.create')||!can('pim.products.read'))return;
 const [orgs,products]=await Promise.all([api('requisition-organizations'),api('products')]);if(run!==renderId||!products.enabled)return;const ps=products.items.filter(p=>p.status==='active');
 panel.insertAdjacentHTML('beforeend','<form id="prForm" class="card card-body mt-3"><h3>'+tr('Neuer Bedarf','New demand')+'</h3><label>'+tr('Organisation','Organization')+'</label><select name="organization" class="form-select">'+orgs.map(o=>'<option value="'+esc(o)+'">'+esc(o||'—')+'</option>').join('')+'</select><label>'+tr('Bedarfsgrund','Purpose')+'</label><input name="purpose" maxlength="500" required class="form-control"><div id="prLines"></div><button type="button" id="prAdd" class="btn mt-2">'+tr('Position hinzufügen','Add line')+'</button><button type="submit" class="btn btn-primary mt-2" '+(!orgs.length||!ps.length?'disabled':'')+'>'+tr('Speichern','Save')+'</button></form>');
 const f=$('prForm'),lines=$('prLines');const add=()=>{if(lines.children.length>=20)return;const d=document.createElement('div');d.className='border rounded p-2 mt-2';d.innerHTML='<select class="form-select" required>'+ps.map(p=>'<option value="'+esc(p.id)+'">'+esc(p.number+' '+p.name)+'</option>').join('')+'</select><label>'+tr('Menge','Quantity')+'</label><input type="number" min="1" max="1000000" step="1" value="1" required class="form-control"><label>'+tr('Bedarfstermin (lokal)','Required date (local)')+'</label><input type="datetime-local" required class="form-control"><button type="button" class="btn mt-1">'+tr('Entfernen','Remove')+'</button>';d.querySelector('button').onclick=()=>{if(lines.children.length>1)d.remove()};lines.append(d);};add();$('prAdd').onclick=add;
 let busy=false;f.onsubmit=async e=>{e.preventDefault();if(busy)return;busy=true;const b=f.querySelector('button[type=submit]');b.disabled=true;try{await api('purchase-requisitions',{organization:f.organization.value,purpose:f.purpose.value,lines:[...lines.children].map(d=>({product:d.querySelector('select').value,quantity:Number(d.querySelector('input[type=number]').value),requiredAt:Math.floor(new Date(d.querySelector('input[type=datetime-local]').value).getTime()/1000)}))});if(run===renderId)await open('requisitions');}catch(e){if(run===renderId)error(e);}finally{busy=false;b.disabled=false;}};
}

async function mountRfqs(run){
 const tr=(de,en)=>lang==='de'?de:en,rows=await api('purchase-rfqs');if(run!==renderId)return;
 const panel=$('rfqPanel');panel.innerHTML=rows.map(r=>'<section class="card card-body mb-2"><h3>'+esc(r.number)+'</h3><p>'+esc(r.requisitionId+' · '+r.organization+' · '+new Date(r.deadline*1000).toLocaleString())+'</p>'+r.suppliers.map(s=>'<div>'+esc(s.name)+'</div>').join('')+'</section>').join('');
 for(const [i,r] of rows.entries())addPurchasePrint(panel.querySelectorAll('section')[i],run,async()=>{const fresh=(await api('purchase-rfqs')).find(x=>x.id===r.id);if(!fresh)throw Error('purchase_document_unavailable');const demand=(await api('purchase-requisitions')).find(x=>x.id===fresh.requisitionId);if(!demand)throw Error('purchase_document_unavailable');return purchasePrintHtml('rfq',fresh,demand,lang);});
 if(!can('purchase.rfqs.create')||!can('crm.customers.read'))return;
 const [rs,partners]=await Promise.all([api('purchase-requisitions'),api('customers')]);if(run!==renderId)return;
 const approved=rs.filter(r=>r.status==='approved');
 const f=document.createElement('form');f.className='card card-body mt-3';f.innerHTML='<h3>'+tr('Neue Anfrage (kein Versand)','New request (no dispatch)')+'</h3><label>BANF</label><select name="requisition" class="form-select" required>'+approved.map(r=>'<option value="'+esc(r.id)+'">'+esc(r.number+' '+r.purpose)+'</option>').join('')+'</select><label>'+tr('Angebotsfrist','Response deadline')+'</label><input name="deadline" type="datetime-local" class="form-control" required><div class="mt-2" data-suppliers></div><button class="btn btn-primary mt-2">'+tr('Speichern','Save')+'</button>';panel.append(f);
 const refresh=()=>{const r=approved.find(r=>r.id===f.requisition.value);const ss=partners.filter(c=>c.status==='active'&&['supplier','both'].includes(c.role)&&r&&r.organization===c.organization);f.querySelector('[data-suppliers]').innerHTML=ss.map(c=>'<label class="form-check"><input type="checkbox" name="supplier" value="'+esc(c.id)+'"> '+esc(c.name)+'</label>').join('');f.querySelector('button').disabled=!r||!ss.length;};f.requisition.onchange=refresh;refresh();
 f.onsubmit=async e=>{e.preventDefault();const b=f.querySelector('button');if(b.disabled)return;const suppliers=[...f.querySelectorAll('[name=supplier]:checked')].map(c=>c.value);if(!suppliers.length||suppliers.length>20){alert(tr('1–20 Lieferanten auswählen','Select 1–20 suppliers'));return;}b.disabled=true;try{await api('purchase-rfqs',{requisitionId:f.requisition.value,deadline:Math.floor(new Date(f.deadline.value).getTime()/1000),suppliers});if(run===renderId)await open('rfqs');}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};
}
async function mountSupplierQuotes(run){
 const tr=(de,en)=>lang==='de'?de:en;
 const [rfqs,reqs]=await Promise.all([api('purchase-rfqs'),api('purchase-requisitions')]);if(run!==renderId)return;
 const panel=$('supplierQuotePanel');panel.innerHTML='<label>RFQ</label><select class="form-select" id="sqRfq">'+rfqs.map(r=>'<option value="'+esc(r.id)+'">'+esc(r.number)+'</option>').join('')+'</select><div id="sqResults" class="mt-3"></div><div id="sqForm"></div>';
 const select=$('sqRfq');let generation=0;
 const refresh=async()=>{const seq=++generation,r=rfqs.find(x=>x.id===select.value);if(!r)return;const rows=await api('purchase-supplier-quotes?rfq='+encodeURIComponent(r.id));if(run!==renderId||seq!==generation)return;
 const money=(v,c)=>{const n=BigInt(v);return (n/100n).toString()+(lang==='de'?',':'.')+(n%100n).toString().padStart(2,'0')+' '+c;};
 $('sqResults').innerHTML=rows.map(q=>'<section class="card card-body mb-2"><h3>'+esc(q.number+' · '+q.supplierName)+'</h3><div>'+esc(money(q.totalMinor,q.currency))+'</div><div>'+esc(tr('Max. Lieferzeit: ','Max. lead time: ')+Math.max(...q.lines.map(l=>l.leadDays))+' '+tr('Tage','days'))+'</div><div>'+esc(new Date(q.validUntil*1000).toLocaleString())+' · '+esc(q.validUntil*1000<=Date.now()?tr('Abgelaufen','Expired'):tr('Gültig','Valid'))+'</div></section>').join('');
 const demand=reqs.find(x=>x.id===r.requisitionId);
 if(demand&&demand.status==='approved'&&can('purchase.supplierquotes.award')&&can('purchase.requisitions.convert')&&can('purchase.orders.create')){
  const cards=$('sqResults').querySelectorAll('section');rows.forEach((q,i)=>{if(q.validUntil*1000<=Date.now())return;const f=document.createElement('form');f.className='mt-2';f.innerHTML='<label>'+tr('Zuschlagsbegründung','Award reason')+'</label><input name="reason" required maxlength="500" class="form-control"><button class="btn btn-primary mt-2">'+tr('Zuschlag und Bestellung','Award and create order')+'</button>';cards[i].append(f);f.onsubmit=async e=>{e.preventDefault();const b=f.querySelector('button');if(b.disabled)return;b.disabled=true;try{const o=await api('purchase-supplier-quotes/award',{id:q.id,version:demand.version,reason:f.reason.value});if(run===renderId){alert(tr('Bestellung erstellt: ','Order created: ')+o.number);await open('supplierQuotes');}}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};});
 }
 const area=$('sqForm');area.innerHTML='';if(!can('purchase.supplierquotes.create')||!demand||demand.status!=='approved'||r.deadline*1000<=Date.now())return;
 const f=document.createElement('form');f.className='card card-body';f.innerHTML='<label>'+tr('Lieferant','Supplier')+'</label><select name="supplier" class="form-select">'+r.suppliers.map(s=>'<option value="'+esc(s.id)+'">'+esc(s.name)+'</option>').join('')+'</select><label>'+tr('Währung','Currency')+'</label><select name="currency" class="form-select">'+['EUR','USD','GBP','CHF'].map(c=>'<option>'+c+'</option>').join('')+'</select><label>'+tr('Gültig bis','Valid until')+'</label><input name="validUntil" type="datetime-local" required class="form-control">'+demand.lines.map((l,i)=>'<fieldset class="mt-2"><legend>'+esc(l.name+' · '+l.quantity+' '+l.unit)+'</legend><label>'+tr('Einzelpreis in Untereinheiten','Unit price in minor units')+'</label><input class="form-control" name="amount'+i+'" type="number" min="0" max="1000000000000" step="1" required><label>'+tr('Lieferzeit in Tagen','Lead time in days')+'</label><input class="form-control" name="lead'+i+'" type="number" min="0" max="3650" step="1" required></fieldset>').join('')+'<button class="btn btn-primary mt-3">'+tr('Angebot speichern','Save quotation')+'</button>';area.append(f);
 f.onsubmit=async e=>{e.preventDefault();const b=f.querySelector('button');b.disabled=true;try{await api('purchase-supplier-quotes',{rfqId:r.id,supplier:f.supplier.value,currency:f.currency.value,validUntil:Math.floor(new Date(f.validUntil.value).getTime()/1000),lines:demand.lines.map((l,i)=>({lineNo:i+1,quantity:l.quantity,amountMinor:BigInt(f.elements['amount'+i].value).toString(),leadDays:Number(f.elements['lead'+i].value)}))});if(run===renderId&&seq===generation)await refresh();}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};
 };select.onchange=()=>refresh().catch(e=>{if(run===renderId)error(e)});await refresh();
}

async function mountReceipts(run){
 const tr=(de,en)=>lang==='de'?de:en,orders=await api('purchase-orders');if(run!==renderId)return;
 const root=$('receiptPanel');root.innerHTML='<p>'+tr('Wareneingänge erfassen; Bestätigung startet die Lagerbuchung. Entwürfe reservieren Mengen.','Record goods receipts; confirmation queues stock posting. Drafts reserve quantities.')+'</p><label>'+tr('Auftrag','Order')+'</label><select class="form-select" id="deliveryOrder">'+orders.filter(o=>o.status==='released').map(o=>'<option value="'+esc(o.id)+'">'+esc(o.number+' '+o.supplierName)+'</option>').join('')+'</select><div id="receiptDestination" class="mt-3"></div><div id="deliveryDetail" class="mt-3"></div>';
 const selector=$('deliveryOrder'),detail=$('deliveryDetail');let generation=0,busy=false;
 const canPost=can('purchase.receipts.post')&&can('inventory.stock.post')&&can('inventory.warehouses.read')&&can('inventory.locations.read')&&can('pim.products.read');
 let warehouseId='',locationId='',destinationSeq=0,refreshDestination=()=>{};
 if(canPost){const dest=$('receiptDestination');const warehouses=await api('warehouses');if(run!==renderId)return;
 const opt=(id,name)=>'<option value="'+esc(id)+'">'+esc(name)+'</option>';
 dest.innerHTML='<label>'+tr('Ziellager','Destination warehouse')+'</label><select class="form-select" id="receiptWarehouse">'+opt('','—')+'</select><label>'+tr('Ziellagerplatz','Destination location')+'</label><select class="form-select" id="receiptLocation" disabled></select>';
 const wh=$('receiptWarehouse'),loc=$('receiptLocation');refreshDestination=()=>{++destinationSeq;warehouseId='';locationId='';loc.disabled=true;loc.replaceChildren();const order=orders.find(o=>o.id===selector.value);wh.innerHTML=opt('','—')+warehouses.filter(w=>w.status==='active'&&order&&w.organization===order.organization).map(w=>opt(w.id,w.number+' '+w.name)).join('');};wh.onchange=async()=>{const stamp=++destinationSeq;warehouseId=wh.value;locationId='';loc.disabled=true;loc.replaceChildren();if(!warehouseId)return;try{const rows=await api('storage-locations?warehouse='+encodeURIComponent(warehouseId));if(run!==renderId||stamp!==destinationSeq)return;loc.innerHTML=opt('','—')+rows.filter(l=>l.status==='active'&&l.kind!=='zone').map(l=>opt(l.id,l.number+' '+l.name)).join('');loc.disabled=false;}catch(e){if(run===renderId&&stamp===destinationSeq)error(e);}};loc.onchange=()=>{locationId=loc.value;};
 }

 async function load(){const id=selector.value,seq=++generation;detail.textContent='';if(!id)return;try{const data=await api('purchase-receipts?order='+encodeURIComponent(id));if(run!==renderId||seq!==generation)return;
 detail.innerHTML='<h3>'+tr('Bisherige Wareneingänge','Recorded goods receipts')+'</h3><button type="button" class="btn btn-outline-secondary mb-2" id="receiptRefresh">'+tr('Buchungsstatus aktualisieren','Refresh posting status')+'</button>'+data.items.map((d,i)=>'<div class="card card-body mb-2"><p>'+esc(d.number+' · '+d.status+' · V'+d.version+' · '+d.lines.map(l=>l.lineNo+': '+l.quantity).join(', '))+'</p><p>'+esc(d.reason||'')+'</p><p>'+esc(tr('Lagerbuchung: ','Stock posting: ')+({posted:tr('Gebucht','Posted'),pending:tr('Ausstehend','Pending'),failed:tr('Fehlgeschlagen','Failed'),not_linked:tr('Nicht verknüpft','Not linked')}[d.inventoryStatus]||'—'))+'</p>'+[['posted','post',tr('Eingang bestätigen','Confirm receipt')],['cancelled','cancel',tr('Stornieren','Cancel')]].filter(([target,perm])=>can('purchase.receipts.'+perm)&&d.status==='draft'&&(target!=='posted'||canPost)).map(([target,perm,label])=>'<button type="button" class="btn btn-outline-secondary me-1 mb-1" data-delivery-index="'+i+'" data-delivery-target="'+target+'">'+esc(label)+'</button>').join('')+'<button type="button" class="btn btn-outline-secondary" data-receipt-print="'+i+'">'+tr('Interne Belegkopie','Internal document copy')+'</button></div>').join('')+'<h3>'+tr('Noch erfassbare Mengen','Unreserved quantities')+'</h3><form id="deliveryForm">'+data.remaining.map(l=>'<label class="form-label">'+esc(l.lineNo+' · '+l.name+' · '+l.remaining+' / '+l.ordered+' '+l.unit+' · '+tr('Bestätigt: ','Confirmed: ')+l.received)+'</label><input class="form-control mb-2" type="number" min="0" max="'+esc(l.remaining)+'" step="1" value="0" name="'+esc(l.lineNo)+'" '+(l.remaining===0?'disabled':'')+'>').join('')+(can('purchase.receipts.create')?'<button class="btn btn-primary">'+tr('Wareneingang anlegen','Create receipt')+'</button>':'')+'</form>';
 $('receiptRefresh').onclick=()=>{if(!busy)load();};
 for(const button of detail.querySelectorAll('[data-delivery-index]'))button.onclick=async()=>{if(busy)return;const d=data.items[Number(button.dataset.deliveryIndex)],target=button.dataset.deliveryTarget;let reason='';if(target==='cancelled'){reason=prompt(tr('Stornierungsgrund','Cancellation reason'));if(reason===null||!reason.trim())return;}else {if(!warehouseId||!locationId){error(Error(tr('Ziellagerplatz auswählen','Select destination location')));return;}if(!confirm(tr('Wareneingang und Lagerbuchung bestätigen?','Confirm receipt and queue stock posting?')))return;}busy=true;selector.disabled=true;button.disabled=true;try{await api('purchase-receipts/transition',{orderId:id,id:d.id,status:target,version:d.version,reason,warehouseId,locationId});if(run===renderId)await load();}catch(e){if(run===renderId){error(e);await load();}}finally{busy=false;selector.disabled=false;button.disabled=false;}};
 for(const button of detail.querySelectorAll('[data-receipt-print]'))button.onclick=async()=>{if(busy)return;button.disabled=true;try{const fresh=await api('purchase-receipts?order='+encodeURIComponent(id));const item=fresh.items.find(x=>x.id===data.items[Number(button.dataset.receiptPrint)].id);const order=(await api('purchase-orders')).find(x=>x.id===id);if(run!==renderId||seq!==generation)return;if(!item||!order)throw Error('purchase_document_unavailable');showPurchasePrint(purchasePrintHtml('receipt',item,order,lang));}catch(e){if(run===renderId&&seq===generation)error(e);}finally{button.disabled=false;}};
 const f=$('deliveryForm');f.onsubmit=async e=>{e.preventDefault();if(busy||!can('purchase.receipts.create'))return;const lines=Array.from(new FormData(f),([lineNo,quantity])=>({lineNo:Number(lineNo),quantity:Number(quantity)})).filter(l=>l.quantity>0);if(!lines.length)return;if(!confirm(tr('Unveränderlichen Wareneingangsbeleg erstellen?','Create immutable receipt?')))return;busy=true;selector.disabled=true;const b=f.querySelector('button');b.disabled=true;try{await api('purchase-receipts',{orderId:id,lines});if(run===renderId)await load();}catch(e){if(run===renderId){error(e);await load();}}finally{busy=false;selector.disabled=false;b.disabled=false;}};
 }catch(e){if(run===renderId&&seq===generation)error(e);}}
 selector.onchange=()=>{refreshDestination();load();};refreshDestination();await load();
}


Object.assign(dict.de,{purchase_document_unavailable:'Beleg nicht mehr verfügbar oder nicht sichtbar'});
Object.assign(dict.en,{purchase_document_unavailable:'Document no longer available or visible'});
function addPurchasePrint(section,run,load){
 const b=document.createElement('button');b.type='button';b.className='btn btn-outline-secondary mt-2';b.textContent=lang==='de'?'Interne Belegkopie':'Internal document copy';section.append(b);
 b.onclick=async()=>{b.disabled=true;try{const html=await load();if(run===renderId)showPurchasePrint(html);}catch(e){if(run===renderId)error(e);}finally{b.disabled=false;}};
}
function showPurchasePrint(html){clearSalesPrint();const section=document.createElement('section');section.id='salesPrint';section.innerHTML=html;document.body.append(section);document.body.classList.add('sales-printing');try{window.print();}finally{clearSalesPrint();}}
function purchasePrintHtml(kind,o,parent,language){
 const tr=(de,en)=>language==='de'?de:en;
 const date=v=>new Date(Number(v)*1000).toISOString().replace('T',' ').slice(0,16)+' UTC';
 const row=(k,v)=>'<p><strong>'+esc(k)+':</strong> '+esc(v??'')+'</p>';
 const tab=(headers,rows)=>'<table><thead><tr>'+headers.map(v=>'<th>'+esc(v)+'</th>').join('')+'</tr></thead><tbody>'+rows.map(r=>'<tr>'+r.map(v=>'<td>'+esc(v)+'</td>').join('')+'</tr>').join('')+'</tbody></table>';
 const money=v=>{const n=BigInt(v);return (n/100n).toString()+(language==='de'?',':'.')+(n%100n).toString().padStart(2,'0')+' '+o.currency;};
 const title={order:tr('Bestellung','Purchase order'),rfq:tr('Lieferantenanfrage','Request for quotation'),receipt:tr('Wareneingang','Goods receipt')}[kind];
 if(!title)throw Error('purchase_document_unavailable');
 let html='<h1>'+esc(title+' '+o.number)+'</h1><p class="print-warning">'+tr('Interne Belegkopie – kein versandfertiges Dokument','Internal document copy – not ready for dispatch')+'</p>'+row(tr('Erstellt','Created'),date(o.created));
 if(kind!=='rfq')html+=row(tr('Status','Status'),({draft:tr('Entwurf','Draft'),released:tr('Freigegeben','Released'),posted:tr('Bestätigt','Posted'),cancelled:tr('Storniert','Cancelled')})[o.status]||o.status)+row(tr('Version','Version'),o.version);
 if(kind==='order')return html+row(tr('Lieferant','Supplier'),o.supplierName)+row(tr('Organisation','Organization'),o.organization)+(o.requisitionId?row('BANF / PR ID',o.requisitionId):'')+(o.supplierQuoteId?row('SQ ID',o.supplierQuoteId)+row(tr('Zuschlagsbegründung','Award reason'),o.awardReason):'')+(o.cancellationReason?row(tr('Stornierungsgrund','Cancellation reason'),o.cancellationReason):'')+tab([tr('Artikel','Product'),tr('Lieferantenartikel','Supplier SKU'),tr('Menge','Quantity'),tr('Einzelpreis','Unit price'),tr('Betrag','Amount'),tr('Lieferzeit (Tage)','Lead time (days)')],o.lines.map(l=>[l.number+' – '+l.name,l.supplierSku,l.quantity+' '+l.unit,money(l.amountMinor),money(l.totalMinor),l.leadDays]))+row(tr('Bestellwert','Order value'),money(o.totalMinor))+'<p class="print-warning">'+tr('Vor Steuern und Rabatten. Anschriften nicht erfasst.','Before tax and discounts. Addresses not recorded.')+'</p>';
 if(kind==='rfq'){if(parent.id!==o.requisitionId)throw Error('purchase_document_unavailable');return html+row('BANF / PR',parent.number)+row(tr('Organisation','Organization'),o.organization)+row(tr('Abgabefrist','Response deadline'),date(o.deadline))+row(tr('Zugeordnete Lieferanten','Invited suppliers'),o.suppliers.map(s=>s.name).join('; '))+tab([tr('Artikel','Product'),tr('Menge','Quantity'),tr('Bedarfstermin','Required date')],parent.lines.map(l=>[l.number+' – '+l.name,l.quantity+' '+l.unit,date(l.requiredAt)]))+'<p>'+tr('Interne Sammelansicht – nicht an Lieferanten versenden.','Internal consolidated view – do not send to suppliers.')+'</p>';}
 if(parent.id!==o.orderId)throw Error('purchase_document_unavailable');return html+row(tr('Bestellung','Purchase order'),parent.number)+row(tr('Lieferant','Supplier'),parent.supplierName)+(o.reason?row(tr('Stornierungsgrund','Cancellation reason'),o.reason):'')+tab(['Pos.',tr('Artikel','Product'),tr('Menge','Quantity')],o.lines.map(l=>{const p=parent.lines[l.lineNo-1];if(!p)throw Error('purchase_document_unavailable');return [l.lineNo,p.number+' – '+p.name,l.quantity+' '+p.unit];}))+'<p class="print-warning">'+tr('Keine Lagerbuchung. Nur bestätigte Belege zählen als empfangen.','No stock posting. Only posted documents count as received.')+'</p>';
}

async function mountPurchaseReport(run){
 const tr=(de,en)=>lang==='de'?de:en,root=$('purchaseReportPanel');
 if(!['purchase.orders.read','purchase.requisitions.read','purchase.rfqs.read','purchase.supplierquotes.read','purchase.receipts.read'].every(can)){root.textContent=tr('Zusätzliche Belegleserechte erforderlich.','Additional document read permissions required.');return;}
 const report=await api('purchase-report');if(run!==renderId)return;
 const money=(v,c)=>{if(!c)return '—';const n=BigInt(v);return (n/100n).toString()+(lang==='de'?',':'.')+(n%100n).toString().padStart(2,'0')+' '+c;};
 const labels={order:tr('Bestellung','Order'),requisition:tr('BANF','Requisition'),rfq:tr('Anfrage','RFQ'),supplierquote:tr('Lieferantenangebot','Supplier quotation'),receipt:tr('Wareneingang','Receipt'),draft:tr('Entwurf','Draft'),released:tr('Freigegeben','Released'),cancelled:tr('Storniert','Cancelled'),submitted:tr('Eingereicht','Submitted'),approved:tr('Genehmigt','Approved'),rejected:tr('Abgelehnt','Rejected'),converted:tr('Übernommen','Converted'),recorded:tr('Erfasst','Recorded'),posted:tr('Bestätigt','Posted')};
 root.innerHTML='<p>'+esc(tr('Alle sichtbaren Belege ohne Zeitfilter; Werte vor Steuern und Rabatten. Angebote sind kein Bestellvolumen.','All visible documents without date filter; amounts before tax and discounts. Quotations are not order volume.'))+'</p><div class="row g-2 mb-3">'+[[tr('Freigegebene Bestellungen mit Wareneingangsrecht','Released orders with receipt access'),report.receiptVisible],[tr('Vollständig zugeordnet','Fully allocated'),report.fullyAllocated],[tr('Vollständig empfangen','Fully received'),report.fullyReceived],[tr('Teilweise empfangen','Partially received'),report.partiallyReceived],[tr('Noch nicht empfangen','Not yet received'),report.receiptVisible-report.fullyReceived-report.partiallyReceived]].map(([label,v])=>'<div class="col-md-4"><div class="card card-body"><div class="text-secondary">'+esc(label)+'</div><h2>'+esc(String(v))+'</h2></div></div>').join('')+'</div><p>'+esc(tr('Eingangsbestätigung ist keine Lagerbuchung.','Receipt confirmation is not a stock posting.'))+'</p><div class="table-responsive"><table class="table"><thead><tr>'+[tr('Belegart','Type'),tr('Status','Status'),tr('Währung','Currency'),tr('Anzahl','Count'),tr('Ausgangswert','Base amount')].map(v=>'<th>'+esc(v)+'</th>').join('')+'</tr></thead><tbody>'+report.buckets.map(b=>'<tr>'+[labels[b.kind]||b.kind,labels[b.status]||b.status,b.currency||'—',String(b.count),money(b.amountMinor,b.currency)].map(v=>'<td>'+esc(v)+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>';
}

async function mountWarehouses(run){
 const root=$('warehousePanel'),tr=(de,en)=>lang==='de'?de:en;
 const warehouses=await api('warehouses');if(run!==renderId)return;
 const orgs=can('inventory.warehouses.create')?await api('inventory-organizations'):[];if(run!==renderId)return;
 const opt=(value,label)=>'<option value="'+esc(value)+'">'+esc(label)+'</option>';
 const field=(label,content)=>'<label class="form-label mt-2">'+esc(label)+'</label>'+content;
 const nameInput='<input name="name" class="form-control" required maxlength="200">';
 root.innerHTML='<p>'+esc(tr('Lagerstammdaten ohne Bestandsbuchungen.','Warehouse master data without stock postings.'))+'</p>'+(can('inventory.warehouses.create')?'<form id="warehouseCreate" class="card card-body mb-3">'+field(tr('Name','Name'),nameInput)+field(tr('Organisation','Organization'),'<select name="organization" class="form-select">'+orgs.map(o=>opt(o.id,o.name)).join('')+'</select>')+'<button class="btn btn-primary mt-2">'+esc(tr('Lager anlegen','Create warehouse'))+'</button></form>':'')+field(tr('Lager auswählen','Select warehouse'),'<select id="warehouseChoice" class="form-select">'+opt('', '—')+warehouses.map(w=>opt(w.id,w.number+' · '+w.name+' · '+w.status)).join('')+'</select>')+'<div id="locationPanel" class="mt-3"></div>';
 if($('warehouseCreate'))$('warehouseCreate').onsubmit=async e=>{e.preventDefault();try{await api('warehouses',Object.fromEntries(new FormData(e.target)));if(run===renderId)await open('warehouses')}catch(e){error(e)}};
 let seq=0;const load=async()=>{const id=$('warehouseChoice').value,stamp=++seq,panel=$('locationPanel');panel.replaceChildren();if(!id||!can('inventory.locations.read'))return;
 try{const rows=await api('storage-locations?warehouse='+encodeURIComponent(id));if(run!==renderId||stamp!==seq)return;
 const byId=new Map(rows.map(l=>[l.id,l]));const path=l=>{const parts=[l.number+' · '+l.name],seen=new Set([l.id]);while(l.parentId&&byId.has(l.parentId)&&!seen.has(l.parentId)){l=byId.get(l.parentId);seen.add(l.id);parts.unshift(l.number+' · '+l.name)}return parts.join(' / ')};
 panel.innerHTML='<div class="table-responsive"><table class="table"><thead><tr><th>'+esc(tr('Lagerplatzpfad','Location path'))+'</th><th>'+esc(tr('Typ','Type'))+'</th><th>Status</th></tr></thead><tbody>'+rows.map(l=>'<tr><td>'+esc(path(l))+'</td><td>'+esc(l.kind)+'</td><td>'+esc(l.status)+'</td></tr>').join('')+'</tbody></table></div>'+(can('inventory.locations.create')?'<form id="locationCreate" class="card card-body">'+field(tr('Name','Name'),nameInput)+field(tr('Übergeordneter Lagerplatz','Parent location'),'<select name="parentId" class="form-select">'+opt('',tr('Wurzel','Root'))+rows.filter(l=>l.status==='active').map(l=>opt(l.id,path(l))).join('')+'</select>')+field(tr('Typ','Type'),'<select name="kind" class="form-select">'+['zone','storage','bin','inbound','outbound','quarantine'].map(k=>opt(k,k)).join('')+'</select>')+'<button class="btn btn-primary mt-2">'+esc(tr('Lagerplatz anlegen','Create location'))+'</button></form>':'');
 if($('locationCreate'))$('locationCreate').onsubmit=async e=>{e.preventDefault();try{await api('storage-locations',{...Object.fromEntries(new FormData(e.target)),warehouseId:id});if(run===renderId&&stamp===seq)await load()}catch(e){error(e)}};
 }catch(e){if(run===renderId&&stamp===seq)error(e)}};
 $('warehouseChoice').onchange=load;
}

async function mountStock(run){
 const field=(label,content)=>'<label class="form-label mt-2">'+esc(label)+'</label>'+content;
 const root=$('stockPanel'),tr=(de,en)=>document.documentElement.lang==='de'?de:en,opt=(v,n)=>'<option value="'+esc(v)+'">'+esc(n)+'</option>';
 const warehouses=await api('warehouses');if(run!==renderId)return;
 root.innerHTML=field(tr('Lager','Warehouse'),'<select id="stockWarehouse" class="form-select">'+opt('','—')+warehouses.map(w=>opt(w.id,w.number+' '+w.name)).join('')+'</select>')+'<div id="stockLocations"></div><div id="stockData"></div>';
 let seq=0;const load=async()=>{const stamp=++seq,w=$('stockWarehouse').value;$('stockData').replaceChildren();$('stockLocations').replaceChildren();if(!w)return;const locations=await api('storage-locations?warehouse='+encodeURIComponent(w));if(run!==renderId||stamp!==seq)return;
 $('stockLocations').innerHTML=field(tr('Lagerplatz','Location'),'<select id="stockLocation" class="form-select">'+opt('','—')+locations.map(l=>opt(l.id,l.number+' '+l.name)).join('')+'</select>');
 const show=async()=>{const ticket=++seq,l=$('stockLocation').value,panel=$('stockData');panel.replaceChildren();if(!l)return;const balances=await api('stock-balances?warehouse='+encodeURIComponent(w)+'&location='+encodeURIComponent(l));if(run!==renderId||ticket!==seq)return;
 panel.innerHTML=stockOverview(balances,tr)+table(['name','unit','quantity',tr('Reserviert','Reserved'),tr('Verfügbar','Available')],balances.map(b=>[b.productName,b.unit,b.quantity,b.reserved,b.available]))+'<div class="mt-3" id="stockJournal"></div>';mountStockJournal($('stockJournal'),w,l,balances,()=>run===renderId&&ticket===seq,tr).catch(e=>{if(run===renderId&&ticket===seq)error(e)});if(!can('inventory.stock.post'))return;const products=await api('products');if(run!==renderId||ticket!==seq)return;
 panel.insertAdjacentHTML('beforeend','<form id="stockPost" class="card card-body">'+field(tr('Artikel','Product'),'<select name="product" class="form-select">'+(products.items||[]).filter(p=>p.status==='active'&&p.kind!=='service').map(p=>opt(p.id,p.number+' '+p.name)).join('')+'</select>')+field(tr('Menge (+ Zugang / − Abgang)','Quantity (+ in / − out)'),'<input name="quantity" type="number" min="-1000000" max="1000000" step="1" required class="form-control">')+field(tr('Begründung','Reason'),'<input name="reason" maxlength="500" required class="form-control">')+'<button class="btn btn-primary">'+esc(tr('Buchen','Post'))+'</button></form>');
 let pendingKey='',pendingBody='';$('stockPost').onsubmit=async e=>{e.preventDefault();const button=e.target.querySelector('button');button.disabled=true;const x=Object.fromEntries(new FormData(e.target));try{const body={warehouseId:w,locationId:l,product:x.product,quantity:Number(x.quantity),reason:x.reason};const fingerprint=JSON.stringify(body);if(pendingBody!==fingerprint){pendingKey=Array.from(crypto.getRandomValues(new Uint8Array(16)),b=>b.toString(16).padStart(2,'0')).join('');pendingBody=fingerprint;}await api('stock-movements',{...body,requestKey:pendingKey});pendingKey='';pendingBody='';if(run===renderId&&ticket===seq)await show()}catch(e){if(run===renderId&&ticket===seq){error(e);button.disabled=false;}}};};$('stockLocation').onchange=()=>show().catch(error);};$('stockWarehouse').onchange=()=>load().catch(error);
}

// UTC calendar days: inclusive start and inclusive selected end, exclusive API bound.
function stockOverview(balances,tr){
 const counts=[balances.length,balances.filter(b=>BigInt(b.reserved)>0n).length,balances.filter(b=>BigInt(b.available)===0n).length];
 const labels=[tr('Artikel am Lagerplatz','Products at location'),tr('Artikel mit Reservierung','Products with reservations'),tr('Ohne verfügbaren Bestand','No available stock')];
 return '<div class="row g-2 mb-3">'+counts.map((n,i)=>'<div class="col-12 col-md-4"><div class="card card-body"><div class="text-secondary">'+esc(labels[i])+'</div><div class="h2 mb-0">'+esc(String(n))+'</div></div></div>').join('')+'</div>';
}
function stockHistoryPath(w,l,filters,cursor={id:'',time:0}){
 const q=new URLSearchParams({warehouse:w,location:l,limit:String(filters.limit||50)});
 const day=v=>{if(!/^\d{4}-\d{2}-\d{2}$/.test(v))throw Error('invalid_inventory');const n=Date.parse(v+'T00:00:00Z');if(!Number.isFinite(n)||new Date(n).toISOString().slice(0,10)!==v||n<0)throw Error('invalid_inventory');return n/1000;};
 if(filters.product)q.set('product',filters.product);
 if(filters.from)q.set('from',String(day(filters.from)));
 if(filters.to)q.set('to',String(day(filters.to)+86400));
 if(filters.from&&filters.to&&day(filters.from)>day(filters.to))throw Error('invalid_inventory');
 if(cursor.id){q.set('cursorId',cursor.id);q.set('cursorTime',String(cursor.time));}
 return 'stock-movements?'+q.toString();
}
function stockHistoryRows(items){return items.map(m=>[m.number,new Date(m.created*1000).toISOString().replace('T',' ').slice(0,19)+' UTC',m.productName,m.unit,(BigInt(m.quantity)>0n?'+':'')+String(m.quantity),m.reason,m.receiptLine?String(m.receiptLine):'—',m.deliveryLine?String(m.deliveryLine):'—']);}
async function mountStockJournal(root,w,l,balances,alive,tr){
 const opt=(v,n)=>'<option value="'+esc(v)+'">'+esc(n)+'</option>';
 root.innerHTML='<h3>'+esc(tr('Bestandsjournal','Stock ledger'))+'</h3><form class="card card-body" id="journalFilters"><label class="form-label">'+esc(tr('Artikel','Product'))+'</label><select class="form-select" name="product">'+opt('',tr('Alle Artikel','All products'))+balances.map(b=>opt(b.product,b.productName)).join('')+'</select><label class="form-label">'+esc(tr('Von (UTC)','From (UTC)'))+'</label><input class="form-control" type="date" name="from" min="1970-01-01"><label class="form-label">'+esc(tr('Bis einschließlich (UTC)','Through (UTC)'))+'</label><input class="form-control" type="date" name="to" min="1970-01-01"><label class="form-label">'+esc(tr('Seitengröße','Page size'))+'</label><select class="form-select" name="limit">'+[25,50,100].map(n=>'<option '+(n===50?'selected ':'')+'value="'+n+'">'+n+'</option>').join('')+'</select><button class="btn btn-primary mt-2">'+esc(tr('Filtern / Aktualisieren','Filter / Refresh'))+'</button></form><div id="journalRows" class="mt-2" aria-live="polite"></div><div class="d-flex gap-2 align-items-center mt-2"><button type="button" class="btn" id="journalPrev" disabled>'+esc(tr('Zurück','Previous'))+'</button><span id="journalPage"></span><button type="button" class="btn" id="journalNext" disabled>'+esc(tr('Weiter','Next'))+'</button></div>';
 const get=id=>root.querySelector('#'+id),form=get('journalFilters'),prev=get('journalPrev'),next=get('journalNext'),output=get('journalRows');let filters={limit:50},stack=[{id:'',time:0}],forward=null,seq=0;
 async function load(candidate,criteria){const stamp=++seq;prev.disabled=next.disabled=true;output.textContent=tr('Laden …','Loading …');get('journalPage').textContent='';try{const data=await api(stockHistoryPath(w,l,criteria,candidate.at(-1)));if(!alive()||stamp!==seq)return;stack=candidate;filters=criteria;forward=data.nextId?{id:data.nextId,time:data.nextTime}:null;const heads=[tr('Bewegung','Movement'),tr('Zeitpunkt','Time'),tr('Artikel','Product'),tr('Einheit','Unit'),tr('Menge','Quantity'),tr('Begründung','Reason'),tr('WE-Position','Receipt line'),tr('WA-Position','Shipment line')];output.innerHTML=data.items.length?table(heads,stockHistoryRows(data.items)):'<p>'+esc(tr('Keine Bestandsbewegungen','No stock movements'))+'</p>';get('journalPage').textContent=tr('Seite ','Page ')+stack.length;prev.disabled=stack.length===1;next.disabled=!forward;}catch(e){if(!alive()||stamp!==seq)return;output.textContent=tr('Journal konnte nicht geladen werden: ','Could not load ledger: ')+e.message;forward=null;}}
 form.onsubmit=e=>{e.preventDefault();load([{id:'',time:0}],Object.fromEntries(new FormData(form)));};prev.onclick=()=>{if(stack.length>1)load(stack.slice(0,-1),filters);};next.onclick=()=>{if(forward)load([...stack,forward],filters);};await load(stack,filters);
}

