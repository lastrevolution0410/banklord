'use strict';
const $=id=>document.getElementById(id);
const T=key=>window.BLLang?.tr(key)||key;
const webLocale=()=>window.BLLang?.locale||'deDE';
const state={csrf:'',user:null,guilds:[],guild:null,items:[],cart:new Map(),tab:'inventory',orders:[],details:new Map(),favorites:new Set(),wishlist:[],templates:[],itemPage:1,hasNextItems:false,pendingOrder:null,selectedStockId:null,inventoryFilter:'all',categoryKey:'all',expandedCategories:new Set(),catalogPage:0,showEmpty:false,appearances:new Map(),appearanceRequests:new Map()};
const el=(tag,cls,text)=>{const x=document.createElement(tag);if(cls)x.className=cls;if(text!==undefined)x.textContent=String(text);return x;};
const add=(parent,...nodes)=>{parent.append(...nodes);return parent;};
const freshId=()=>{const bytes=new Uint8Array(16);crypto.getRandomValues(bytes);return 'bl_'+Array.from(bytes,x=>x.toString(16).padStart(2,'0')).join('');};
let toastTimer;
function notice(message,error=false){if(String(message).includes('LOGIN_REQUIRED'))return;const toast=$('toast');toast.textContent=message;toast.className='toast'+(error?' error':'');clearTimeout(toastTimer);toastTimer=setTimeout(()=>toast.classList.add('hidden'),7000);}
async function api(path,opts={}){
  const headers={...(opts.headers||{})};
  if(opts.method && opts.method!=='GET')headers['X-CSRF-Token']=state.csrf;
  const r=await fetch('/api/v1'+path,{...opts,headers,credentials:'same-origin',cache:'no-store'});
  const result=await r.json().catch(()=>({error:'INVALID_SERVER_RESPONSE'}));
  // Session expired or replaced (e.g. after an update): fetch a fresh token and retry once.
  if(result.error==='CSRF_INVALID'&&!opts._retried&&path!=='/session'){
    const fresh=await fetch('/api/v1/session',{credentials:'same-origin',cache:'no-store'}).then(x=>x.json()).catch(()=>null);
    if(fresh&&fresh.csrf){state.csrf=fresh.csrf;return api(path,{...opts,_retried:true});}
  }
  // Not (or no longer) signed in: show the sign-in page instead of a raw error.
  if(result.error==='LOGIN_REQUIRED'&&path!=='/session'){
    if(state.user&&!state.expiring){state.expiring=true;state.user=null;state.guild=null;
      initialize().catch(()=>{}).finally(()=>{state.expiring=false;notice('Deine Anmeldung ist abgelaufen. Bitte melde dich neu an.',true);});}
    const e=Error('LOGIN_REQUIRED');e.silent=true;throw e;}
  if(result.error==='DEMO_READ_ONLY'||result.error==='DEMO_HIDDEN')throw Error(result.error==='DEMO_HIDDEN'?'In der Demo nicht verfügbar.':'Demo: Das geht nur mit einem echten Konto. Änderungen sind hier deaktiviert.');
  if(result.error==='ACCOUNT_LOCKED')throw Error('Dieses Konto ist vom Betreiber der Website gesperrt. Bitte wende dich an ihn.');
  if(result.error==='GUILD_LOCKED')throw Error('Diese Gilde ist vom Betreiber der Website gesperrt. Bitte wende dich an ihn.');
  if(result.error==='FORBIDDEN'){const e=Error('Dafür fehlen dir in dieser Gilde die Rechte. Lade die Seite neu (F5). Hilft das nicht, frag den Gildenleiter nach deiner Rolle.');e.code='FORBIDDEN';e.detail=path;console.warn('FORBIDDEN',path);throw e;}
  if(result.error==='SETUP_REQUIRED'){location.href='install';throw Error('SETUP_REQUIRED');}
  if(!r.ok){const e=Error(result.error||'HTTP_'+r.status);e.detail=result.detail||'';throw e;}
  return result;
}
// Game versions a guild can belong to: label, Wowhead path, Wowhead tooltip data environment.
const GAME={retail:['Retail','',1],mop_classic:['MoP Classic','mop-classic',8],anniversary:['Classic Anniversary','tbc',5],classic_era:['Classic Era','classic',4],forever:['WoW Forever','forever',4]};
function game(flavor){return GAME[flavor||state.guild?.wow_flavor]||GAME.mop_classic;}
function wowheadItem(id){const p=game()[1];return 'https://www.wowhead.com/'+(p?p+'/':'')+'item='+encodeURIComponent(id);}
const post=(p,body,extra={})=>api(p,{method:'POST',headers:{'Content-Type':'application/json',...extra},body:JSON.stringify(body)});
const path=(suffix='')=>'/guilds/'+state.guild.id+'/'+suffix;
function administrator(){return state.guild&&['officer','bank_manager','admin'].includes(state.guild.role);}
function manager(){return state.guild&&['bank_manager','admin'].includes(state.guild.role);}
function cartTotal(){return [...state.cart.values()].reduce((a,x)=>a+x.quantity,0);}
function roleText(role){return {admin:'Administrator',bank_manager:'Bankverwalter',officer:'Offizier',member:'Gildenmitglied'}[role]||role;}
function qty(value){return Number(value||0).toLocaleString(webLocale()==='enUS'?'en-US':'de-DE');}
function setTab(tab){
  if(typeof hideTooltip==='function')hideTooltip();
  if(tab==='admin'&&!administrator())return;
  if(tab==='sync'&&!manager())return;
  if(tab==='procurement'&&!manager())return;
  if(tab==='updates'&&state.guild?.role!=='admin')return;
  if(tab==='operator'&&!state.operator)return;
  if(tab==='operator'){loadOperator().catch(e=>notice(e.message,true));showOperatorPane('guilds');}
  if(tab==='ledger'&&!administrator())return;
  if(tab==='ledger')loadLedger().catch(e=>notice(e.message,true));
  if(tab==='updates'){loadReleases().catch(e=>notice(e.message,true));loadGameVersion().catch(e=>notice(e.message,true));loadDiscord().catch(e=>notice(e.message,true));}
  state.tab=tab;
  for(const name of ['inventory','cart','orders','wanted','notifications','admin','sync','favorites','account','help','members','activity','procurement','ledger','updates','operator'])$('view'+name[0].toUpperCase()+name.slice(1)).classList.toggle('hidden',tab!==name);
  document.querySelectorAll('.tabs [data-tab]').forEach(b=>b.classList.toggle('active',b.dataset.tab===tab));
  const inMore=document.querySelector(`#moreMenu [data-tab="${tab}"]`);$('moreBtn').classList.toggle('active',!!inMore);$('moreLabel').textContent=inMore?inMore.textContent.replace(/^\S+\s/,''):(window.BLLang?.text||String)('Mehr');closeMore();
  if(tab==='cart')renderCart();
  if(tab==='orders'||tab==='admin'||tab==='inventory')loadOrders().catch(e=>notice(e.message,true));
  if(tab==='sync'){loadImports().catch(e=>notice(e.message,true));loadTokens().catch(e=>notice(e.message,true));loadScanAutomation().catch(e=>notice(e.message,true));loadPeerDrafts().catch(e=>notice(e.message,true));}
  if(tab==='notifications')loadNotifications().catch(e=>notice(e.message,true));
  if(tab==='wanted')loadWanted().catch(e=>notice(e.message,true));
  if(tab==='favorites')loadPersonal().catch(e=>notice(e.message,true));
  if(tab==='account'){loadCharacters().catch(e=>notice(e.message,true));loadOrderTokens().catch(e=>notice(e.message,true));}
  if(tab==='help')loadFeedback().catch(e=>notice(e.message,true));
  if(tab==='members')loadMembers().catch(e=>notice(e.message,true));
  if(tab==='admin')loadWeeklyLimit();
  if(tab==='activity')loadActivity().catch(e=>notice(e.message,true));
  if(tab==='procurement')loadProcurement().catch(e=>notice(e.message,true));
}
function updateCartBadge(){$('cartCount').textContent=String(cartTotal());}
async function fillGuildSelector(){
  const sel=$('guildSelector');sel.replaceChildren();
  const mine=state.operator?el('optgroup'):sel;if(state.operator){mine.label='Meine Gilden';sel.append(mine);}
  for(const g of state.guilds){const o=el('option','',`${g.name} · ${g.realm} · ${game(g.wow_flavor)[0]}`);o.value=g.id;mine.append(o);}
  if(!state.operator)return;
  try{const r=await api('/operator/guilds');state.allGuilds=r.guilds;state.opSettings=r.settings;
    const own=new Set(state.guilds.map(g=>Number(g.id)));const rest=r.guilds.filter(g=>!own.has(g.id));
    if(rest.length){const grp=el('optgroup');grp.label='Alle Gilden (Betreiber)';for(const g of rest){const o=el('option','',`${g.name} · ${g.realm} · ${game(g.wow_flavor)[0]}`);o.value='op:'+g.id;grp.append(o);}sel.append(grp);}
  }catch(e){}
}
async function onGuildSelect(){
  const v=$('guildSelector').value;
  if(!String(v).startsWith('op:')){switchGuild();return;}
  const id=Number(String(v).slice(3));const g=(state.allGuilds||[]).find(x=>x.id===id);
  if(!confirm(`Gilde „${g?g.name:id}“ als Betreiber öffnen? Du wirst dort als Administrator eingetragen (steht in ihrem Protokoll).`)){$('guildSelector').value=String(state.guild?.id||'');return;}
  try{await post(`/operator/guilds/${id}/open`,{});const data=await api('/guilds');state.guilds=data.guilds;await fillGuildSelector();$('guildSelector').value=String(id);switchGuild();}
  catch(e){notice(e.message,true);$('guildSelector').value=String(state.guild?.id||'');}
}
const OP_PAGE=20;
async function loadOperator(){
  if(!state.operator)return;
  const r=await api('/operator/guilds');state.allGuilds=r.guilds;loadMailSettings().catch(()=>{});$('opGuildLimit').value=r.settings.guilds_per_account.value;$('opSelfSignup').checked=r.settings.self_signup.value===1;$('opSignupsPerDay').value=r.settings.signups_per_day.value;
  const fl=$('opFlavor');if(fl.options.length<2)for(const [key,info] of Object.entries(GAME)){const o=el('option','',info[0]);o.value=key;fl.append(o);}
  state.opPage=0;renderOperatorGuilds();
  // The feedback inbox exists only on the site that receives reports (official site).
  api(path('feedback')).then(f=>document.querySelector('[data-op="feedback"]').classList.toggle('hidden',!f.inbox)).catch(()=>{});
}
function renderOperatorGuilds(){
  const q=$('opSearch').value.trim().toLowerCase();const fl=$('opFlavor').value;
  const list=(state.allGuilds||[]).filter(g=>(!fl||g.wow_flavor===fl)&&(!q||`${g.name} ${g.realm} ${g.admins}`.toLowerCase().includes(q)));
  const pages=Math.max(1,Math.ceil(list.length/OP_PAGE));state.opPage=Math.min(state.opPage||0,pages-1);
  $('opCount').textContent=`${list.length} von ${(state.allGuilds||[]).length} Gilden`;
  const t=el('table');const head=el('tr');for(const h of ['Gilde','Spielversion','Mitglieder','Admins','Letzte Bestellung',''])head.append(el('th','',h));t.append(add(el('thead'),head));
  const body=el('tbody');
  for(const g of list.slice(state.opPage*OP_PAGE,(state.opPage+1)*OP_PAGE)){const tr=el('tr');
    const mine=g.my_role==='admin';const b=el('button',mine?'secondary button-sm':'button-sm',mine?'Wechseln':'Öffnen');
    b.onclick=()=>{if(mine){$('guildSelector').value=String(g.id);switchGuild();}else{$('guildSelector').value='op:'+g.id;onGuildSelect();}};
    const lk=el('button','secondary button-sm',g.locked?'Entsperren':'Sperren');
    lk.onclick=async()=>{if(!g.locked&&!confirm(`Gilde ${g.name} sperren? Ihre Mitglieder kommen dann nicht mehr hinein, der Companion lädt nichts mehr hoch. Die Daten bleiben erhalten.`))return;
      try{await api('/operator/guilds/'+g.id+'/lock',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({locked:!g.locked})});g.locked=!g.locked;renderOperatorGuilds();notice(g.locked?'Gilde gesperrt.':'Gilde entsperrt.');}catch(err){notice(err.message,true);}};
    tr.append(add(el('td'),el('strong','',g.name),...(g.locked?[el('span','badge badge-bad','gesperrt')]:[]),el('div','muted',`${g.realm} · ${g.region}`)),el('td','',game(g.wow_flavor)[0]),el('td','',String(g.members)),el('td','',g.admins||'–'),
      el('td','',g.last_order?new Date(g.last_order*1000).toLocaleDateString():'–'),add(el('td'),b,lk));body.append(tr);}
  t.append(body);$('operatorGuilds').replaceChildren(list.length?t:el('p','empty-state','Keine Gilde passt zur Suche.'));
  $('opPage').textContent=`Seite ${state.opPage+1} von ${pages}`;$('opPrev').disabled=state.opPage===0;$('opNext').disabled=state.opPage>=pages-1;
}
function showOperatorPane(name){
  document.querySelectorAll('#operatorNav .chip').forEach(c=>c.classList.toggle('active',c.dataset.op===name));
  for(const [k,id] of [['accounts','opPaneAccounts'],['guilds','opPaneGuilds'],['feedback','opPaneFeedback'],['settings','opPaneSettings'],['updates','opPaneUpdates']])$(id).classList.toggle('hidden',k!==name);
  if(name==='accounts')loadAccounts().catch(e=>notice(e.message,true));
  if(name==='settings')loadDemoSetting();
  if(name==='feedback')loadFeedbackInbox().catch(e=>notice(e.message,true));
  if(name==='updates'){loadUpstream();loadReleases().catch(e=>notice(e.message,true));}
}
function switchGuild(){state.bankSummary=null;
  const id=Number($('guildSelector').value);state.guild=state.guilds.find(g=>Number(g.id)===id)||state.guilds[0];
  if(!state.guild)return;
  try{localStorage.setItem('bl.lastGuild',String(state.guild.id));}catch(_e){}
  state.cart.clear();state.pendingOrder=null;state.details.clear();state.appearances.clear();state.appearanceRequests.clear();state.selectedStockId=null;state.inventoryFilter='all';state.categoryKey='all';state.expandedCategories.clear();state.catalogPage=0;appearanceLoading.queue=[];appearanceLoading.queued.clear();iconLookupByItemId.clear();updateCartBadge();
  $('guildTitle').textContent=state.guild.name;
  document.title=(window.BLLang?.text||String)('Gildenbank – '+state.guild.name+' – Banklord');
  $('guildSub').textContent=`${state.guild.realm} · ${game()[0]} · ${roleText(state.guild.role)}`;$('userBadge').textContent='';$('guildSelector').classList.toggle('hidden',state.guilds.length<2&&!state.operator);$('guildSelector').value=String(state.guild.id);renderNewGuildLimit();$('bellBtn').classList.remove('hidden');
  $('adminNavGroup').classList.toggle('hidden',!administrator());$('adminTab').classList.toggle('hidden',!administrator());$('syncTab').classList.toggle('hidden',!manager());$('membersTab').classList.toggle('hidden',state.guild.role!=='admin');$('activityTab').classList.toggle('hidden',!administrator());$('procurementTab').classList.toggle('hidden',!manager());$('ledgerTab').classList.toggle('hidden',!administrator());$('updatesTab').classList.toggle('hidden',state.guild.role!=='admin');$('operatorNavGroup').classList.toggle('hidden',!state.operator);
  state.itemPage=1;setTab('inventory');loadPersonal().catch(()=>{});loadBankSummary();loadItems().catch(e=>notice('Bestand: '+e.message,true));loadNotifications().catch(()=>{});loadWanted().catch(()=>{});loadStart().catch(()=>{});
}
async function initialize(){
  if(location.protocol!=='https:'&&!['localhost','127.0.0.1'].includes(location.hostname))throw Error('HTTPS_REQUIRED');
  const session=await api('/session');state.csrf=session.csrf;state.user=session.user_id;state.demo=Boolean(session.demo);
  $('demoBanner').classList.toggle('hidden',!state.demo);
  const logged=Boolean(state.user);document.body.classList.toggle('is-logged-in',logged);$('loginPage').classList.toggle('hidden',logged);$('workspace').classList.toggle('hidden',!logged);
  $('logoutBtn').classList.toggle('hidden',!logged);$('helpBtn').classList.toggle('hidden',!logged);$('userBadge').textContent=logged?'':'Nicht angemeldet';if(!logged){$('bellBtn').classList.add('hidden');$('guildSelector').classList.add('hidden');$('guildTitle').textContent='Banklord';$('guildSub').textContent='Gildenbank · Bestellungen';}
  const welcome=(location.hash.match(/^#welcome=([a-f0-9]{64})$/)||[])[1];
  if(welcome){$('loginPage').classList.add('hidden');$('workspace').classList.add('hidden');$('welcomePage').classList.remove('hidden');
    $('welcomeForm').onsubmit=async e=>{e.preventDefault();
      if($('welcomePassword').value!==$('welcomePassword2').value){notice('Die Passwörter stimmen nicht überein.',true);return;}
      try{await post('/claims/complete',{welcome,email:$('welcomeEmail').value,password:$('welcomePassword').value,display_name:$('welcomeName').value});
        history.replaceState(null,'',location.pathname);location.reload();}
      catch(err){notice('Registrierung fehlgeschlagen: '+err.message,true);}};
    return;}
  if(!logged){$('signupTab').classList.toggle('hidden',!session.self_signup);if(!session.self_signup&&!$('signupBox').classList.contains('hidden'))loginTab('login');$('forgotBox').classList.toggle('hidden',!session.password_reset);showResetForm();}
  if(!logged){api('/demo').then(d=>$('demoBox').classList.toggle('hidden',!d.enabled)).catch(()=>{});return;}
  const data=await api('/guilds');state.guilds=data.guilds;state.operator=!!data.operator;state.createLimit=data.create_limit;state.created=data.created||0;
  await fillGuildSelector();
  if(!data.guilds.length){notice('Für dein Konto ist noch keine freigeschaltete Gilde hinterlegt.',true);return;}
  try{const last=localStorage.getItem('bl.lastGuild');if(last&&data.guilds.some(g=>String(g.id)===last))$('guildSelector').value=last;}catch(_e){}
  switchGuild();loadNotifications().catch(()=>{});
}
async function loadItems(){
  if(!state.guild)return;
  const q=$('searchInput').value.trim();const data=await api(path('items')+'?q='+encodeURIComponent(q)+'&page='+state.itemPage+'&show_empty='+(state.showEmpty?'1':'0')+'&locale='+encodeURIComponent(webLocale()));state.items=data.items;state.hasNextItems=Boolean(data.has_next);state.catalogPage=0;renderItems();
}
// Presentation-only inventory filters: the server remains authoritative for search and availability.
function filteredInventory(){
  return state.items.filter(item=>{
    if(state.categoryKey!=='all' && !(
      item.category===state.categoryKey ||
      (item.category+'\u001f'+(item.subcategory||''))===state.categoryKey))return false;
    const available=item.available_qty!==null&&Number(item.available_qty)>0;
    if(state.inventoryFilter==='available')return available;
    if(state.inventoryFilter==='unconfirmed')return item.available_qty===null;
    if(state.inventoryFilter==='reserved')return Number(item.reserved_qty)>0;
    if(state.inventoryFilter==='favorites')return state.favorites.has(Number(item.stock_id));
    return true; // server query already applies optional zero-stock filter
  });
}
function renderItemTypeCategories(){
  const root=$('itemTypeCategories');root.replaceChildren();
  const cats=new Map();
  for(const item of state.items){
    const cat=item.category||'Weitere Gegenstände';
    if(!cats.has(cat))cats.set(cat,{count:0,subs:new Map()});
    const value=cats.get(cat);value.count++;
    if(item.subcategory){value.subs.set(item.subcategory,(value.subs.get(item.subcategory)||0)+1);}
  }
  const addCategory=(key,label,count,sub=false,expandable=false)=>{
    const selected=state.categoryKey===key;
    const btn=el('button','catalog-filter catalog-type'+(sub?' catalog-subtype':'')+(selected?' selected':''));
    btn.type='button';btn.setAttribute('aria-pressed',String(selected));
    const symbol=expandable?(state.expandedCategories.has(key)?'− ':'+ '):sub?'  ':'';
    btn.append(el('span','',symbol+label),el('span','filter-count',String(count)));
    btn.onclick=()=>{
      if(expandable){if(state.expandedCategories.has(key))state.expandedCategories.delete(key);else state.expandedCategories.add(key);}
      state.categoryKey=key;renderItems();
    };root.append(btn);
  };
  addCategory('all',T('all'),state.items.length);
  for(const [name,data] of [...cats.entries()].sort((a,b)=>a[0].localeCompare(b[0],webLocale()==='deDE'?'de':'en'))){
    addCategory(name,name,data.count,false,data.subs.size>0);
    if(state.expandedCategories.has(name))for(const [sub,count] of [...data.subs.entries()].sort((a,b)=>a[0].localeCompare(b[0]))){
      addCategory(name+'\u001f'+sub,sub,count,true,false);
    }
  }
}
function renderInventoryFilters(){
  const root=$('inventoryCategories');root.replaceChildren();
  const definitions=[
    ['all',T('all'),state.items.length],
    ['available',T('available'),state.items.filter(x=>x.available_qty!==null&&Number(x.available_qty)>0).length],
    ['reserved',T('reserved'),state.items.filter(x=>Number(x.reserved_qty)>0).length],
    ['unconfirmed',T('unconfirmed'),state.items.filter(x=>x.available_qty===null).length],
    ['favorites',T('star'),state.items.filter(x=>state.favorites.has(Number(x.stock_id))).length],
  ];
  for(const [key,label,count] of definitions){
    const btn=el('button','catalog-filter'+(state.inventoryFilter===key?' selected':''));
    btn.type='button';btn.setAttribute('aria-pressed',String(state.inventoryFilter===key));
    btn.append(el('span','',label),el('span','filter-count',String(count)));
    btn.onclick=()=>{state.inventoryFilter=key;state.catalogPage=0;renderItems();};root.append(btn);
  }
  const toggler=el('label','show-empty-switch');
  const check=el('input');check.type='checkbox';check.checked=state.showEmpty;check.id='showEmptyStock';
  check.onchange=()=>{state.showEmpty=check.checked;state.itemPage=1;loadItems().catch(e=>notice(e.message,true));};
  toggler.append(check,el('span','','Auch leere Bestände anzeigen'));root.append(toggler);
}
// Appearance metadata is untrusted and OPTIONAL: stock numbers always come from our guild API.
// No third-party JavaScript executes in the logged-in application.
const appearanceLoading={observer:null,timer:null,current:null,sticky:false,queue:[],queued:new Set(),active:0};
const iconLookupByItemId=new Map();
/* WarcraftDB advertises a CORS JSON tooltip endpoint with an icon field.
 * Resolve a STRICTLY trusted image URL or icon filename, never arbitrary remote HTML.
 * Numeric client FileDataIDs must NOT be used as Wowhead icon image filenames. */
function trustedIconUrl(value){
  if(value && typeof value==='object')value=value.url||value.src||value.name||value.iconName||null;
  if(typeof value!=='string')return null;
  const raw=value.trim();
  if(/^[A-Za-z][A-Za-z0-9_]{1,79}$/.test(raw))
    return 'https://wow.zamimg.com/images/wow/icons/medium/'+raw.toLowerCase()+'.jpg';
  try{
    const url=new URL(raw,'https://mop.warcraftdb.com');
    if(url.protocol!=='https:'||!['mop.warcraftdb.com','wow.zamimg.com'].includes(url.hostname))return null;
    if(url.port||url.username||url.password||url.search||url.hash)return null;
    if(!/^\/[A-Za-z0-9_./%-]{1,220}\.(?:png|jpg|jpeg|webp)$/i.test(url.pathname) || url.pathname.includes('..'))return null;
    return url.href;
  }catch(_e){return null;}
}

const WOW_QUALITY=['poor','common','uncommon','rare','epic','legendary','artifact','heirloom'];
function stockVisual(item){return state.appearances.get(Number(item.stock_id))||null;}
function qualityClass(visual){return Number.isInteger(visual?.quality)?' bl-quality-'+visual.quality:'';}
function loadIconInto(box,item,url){
  const safeUrl=trustedIconUrl(url);
  if(!safeUrl){box.title='Icon-Adresse ungültig oder nicht aufgelöst';return;}
  const img=el('img');img.alt='';img.loading='lazy';img.referrerPolicy='no-referrer';
  img.onerror=async()=>{
    if(box.firstChild!==img)return;
    img.remove();box.classList.remove('has-image');box.textContent='?';
    box.title='Icon nicht verfügbar – Dateiquelle prüfen';
    if(!box.dataset.iconFallbackAttempted){
      box.dataset.iconFallbackAttempted='1';
      const alternative=await fallbackIconFor(item.wow_item_id);
      if(alternative&&alternative!==safeUrl&&box.isConnected)loadIconInto(box,item,alternative);
    }
  };
  box.replaceChildren(img);box.classList.add('has-image');box.title='';img.src=safeUrl;
}
function makeItemIcon(item){
  const box=el('span','item-icon-placeholder wow-item-icon','');box.setAttribute('aria-hidden','true');
  box.dataset.stockIcon=String(item.stock_id);
  box.title=item.icon_status==='file-id-unresolved'?'Grafik-ID vorhanden, aber noch kein Iconname aufgelöst':'Icon wird geladen';box.textContent='?';
  const meta=stockVisual(item);
  const initialIcon=meta?.icon||item.icon_url||null;
  if(initialIcon)loadIconInto(box,item,initialIcon);
  else box.title='Iconname fehlt; Auflösung aus öffentlicher MoP-Gegenstandsdatenbank läuft, sofern erreichbar';
  return box;
}
// Public WoW item IDs only, no account or guild data is sent. This is a VISUAL
// fallback if the web host cannot reach the icon service or only FileDataIDs were
// captured. Warcraft DB documents cross-origin JSON responses for its tooltip API.
// Never execute third-party JavaScript and never trust response text as HTML.
function fallbackIconFor(wowItemID){
  const id=Number(wowItemID);
  if(!Number.isSafeInteger(id)||id<1||id>10000000)return Promise.resolve(null);
  if(iconLookupByItemId.has(id))return iconLookupByItemId.get(id);
  const work=(async()=>{
    try{
      const controller=new AbortController();
      const abort=setTimeout(()=>controller.abort(),3500);
      let result;
      try{
        const res=await fetch('https://mop.warcraftdb.com/api/v1/tooltip/item/'+id,
          {mode:'cors',credentials:'omit',referrerPolicy:'no-referrer',cache:'force-cache',signal:controller.signal});
        if(!res.ok)return null;
        const raw=await res.text();if(raw.length>100000)return null;
        result=JSON.parse(raw);
      }finally{clearTimeout(abort);}
      // Real provider response: {html, icon, name, quality}. Support a filename,
      // a safe absolute image URL, a relative image path, or nested icon descriptor.
      const value=result?.data&&typeof result.data==='object'?result.data:result;
      return trustedIconUrl(value?.icon)||trustedIconUrl(value?.iconName)||
        trustedIconUrl(result?.icon)||null;
    }catch(_error){
      // Cross-origin failures are common on shared hosting and browsers.
    }
    // Independent Wowhead JSON metadata fallback; no third-party JS or HTML.
    try{
      const controller=new AbortController();const timer=setTimeout(()=>controller.abort(),3500);
      try{
        const res=await fetch('https://nether.wowhead.com/tooltip/item/'+id+'?dataEnv='+game()[2],
          {mode:'cors',credentials:'omit',referrerPolicy:'no-referrer',signal:controller.signal});
        if(!res.ok)return null;
        const raw=await res.text();if(raw.length>100000)return null;
        const data=JSON.parse(raw);
        return trustedIconUrl(data?.icon)||trustedIconUrl(data?.data?.icon)||null;
      }finally{clearTimeout(timer);}
    }catch(_error){return null;}
  })();iconLookupByItemId.set(id,work);return work;
}
async function appearanceFor(item){
  const id=Number(item.stock_id);
  if(state.appearances.has(id))return state.appearances.get(id);
  if(state.appearanceRequests.has(id))return state.appearanceRequests.get(id);
  const guildId=state.guild?.id;
  const requestedLocale=webLocale();
  const promise=(async()=>{
    let value={available:false,icon:null,quality:null,tooltip_html:null};
    try{const r=await api(path('items/'+id+'/appearance')+'?locale='+encodeURIComponent(requestedLocale));value=r.appearance||value;}catch(_err){/* graceful fall-back: no false metadata */}
    if(Number(state.guild?.id)!==Number(guildId)||requestedLocale!==webLocale())return value;
    // The localized client tooltip remains authoritative for display; only
    // the ICON may come from the separate public fallback service.
    if(!value.icon){
      const fallback=await fallbackIconFor(item.wow_item_id);
      if(fallback)value={...value,icon:fallback,icon_fallback:true};
    }
    if(Number(state.guild?.id)!==Number(guildId)||requestedLocale!==webLocale())return value;
    state.appearances.set(id,value);
    // Update only visual nodes; no rerender of the cart or selected input.
    for(const icon of document.querySelectorAll('[data-stock-icon="'+id+'"]')){
      if(value.icon)loadIconInto(icon,item,value.icon);
      else if(!icon.querySelector('img'))icon.title='Keine auflösbare Icon-Dateiquelle vorhanden (Datei-ID genügt nicht)';
    }
    for(const name of document.querySelectorAll('[data-stock-quality="'+id+'"]')){
      for(let n=0;n<8;n++)name.classList.remove('bl-quality-'+n);
      if(Number.isInteger(value.quality))name.classList.add('bl-quality-'+value.quality);
    }
    // A bank name is not necessarily the locale selected in the browser.
    // Client-captured names are intentionally stored per build + language.
    if(value.provider==='game-client-snapshot' && value.name){
      for(const target of document.querySelectorAll('[data-stock-localized-name="'+id+'"]')){
        target.textContent=value.name;
      }
    }
    if(appearanceLoading.current?.stock_id===id)paintTooltip(appearanceLoading.current);
    return value;
  })().finally(()=>{if(state.appearanceRequests.get(id)===promise)state.appearanceRequests.delete(id);});
  state.appearanceRequests.set(id,promise);return promise;
}
// Limit metadata lookups so shared hosting does not receive a request burst.
function queueAppearance(item){
  const id=Number(item.stock_id);
  if(state.appearances.has(id)||state.appearanceRequests.has(id)||appearanceLoading.queued.has(id))return;
  appearanceLoading.queue.push({item,guildId:Number(state.guild?.id)});
  appearanceLoading.queued.add(id);pumpAppearanceQueue();
}
function pumpAppearanceQueue(){
  while(appearanceLoading.active<4&&appearanceLoading.queue.length){
    const task=appearanceLoading.queue.shift();
    appearanceLoading.queued.delete(Number(task.item.stock_id));
    if(task.guildId!==Number(state.guild?.id))continue;
    if(state.appearances.has(Number(task.item.stock_id)))continue;
    appearanceLoading.active++;
    appearanceFor(task.item).finally(()=>{appearanceLoading.active--;pumpAppearanceQueue();});
  }
}
function observeAppearance(icon,item){
  if(typeof IntersectionObserver!=='function'){queueAppearance(item);return;}
  if(!appearanceLoading.observer)appearanceLoading.observer=new IntersectionObserver(entries=>{
    for(const entry of entries){if(!entry.isIntersecting)continue;
      appearanceLoading.observer.unobserve(entry.target);
      const stock=state.items.find(x=>Number(x.stock_id)===Number(entry.target.dataset.stockIcon));
      if(stock)queueAppearance(stock);
    }
  },{rootMargin:'100px'});
  appearanceLoading.observer.observe(icon);
}
function paintTooltip(item){
  const box=$('wowItemTooltip');if(!box)return;
  const visual=stockVisual(item);
  const name=el('strong','wow-tooltip-name'+qualityClass(visual),visual?.name||item.name);
  const link=el('span','wow-tooltip-level','WoW-Item #'+item.wow_item_id);
  const stock=el('div','wow-tooltip-inventory');
  stock.append(el('div','','Bankinventur: '+qty(item.physical_qty)+' Stück'),
    el('div','','Reserviert: '+qty(item.reserved_qty)+' Stück'),
    el('div','status-warn',item.available_qty===null?'Noch nicht freigegeben':'Bestellbar: '+qty(item.available_qty)+' Stück'));
  const body=el('div','wow-tooltip-data');
  if(visual?.provider==='game-client-snapshot' && visual?.tooltip_locale===webLocale()
      && Array.isArray(visual.tooltip_lines) && visual.tooltip_lines.length){
    // No rich HTML from either the WoW client or a third-party service.
    // All strings are rendered as text nodes; colors are strictly normalized.
    for(const line of visual.tooltip_lines){
      const row=el('div','wow-client-tooltip-row');
      const left=el('span','',String(line.left||''));
      const right=el('span','',String(line.right||''));
      if(/^[0-9a-f]{6}$/.test(line.leftColor||'')) left.style.color='#'+line.leftColor;
      if(/^[0-9a-f]{6}$/.test(line.rightColor||'')) right.style.color='#'+line.rightColor;
      if(right.textContent)row.classList.add('has-right');
      row.append(left,right);body.append(row);
    }
  }else{
    body.append(el('p','muted',T('tooltipMissing')));
    if(visual?.provider==='game-client-snapshot' && Number.isInteger(visual.item_level)){
      body.append(el('p','',webLocale()==='deDE'?'Gegenstandsstufe: '+visual.item_level:'Item level: '+visual.item_level));
    }
  }
  const accuracy=el('div','wow-variant-note');
  if(visual?.variant_status==='partial'||visual?.variant_status==='unverified')accuracy.classList.add('wow-variant-warning');
  accuracy.textContent=visual?.provider==='game-client-snapshot' ? (webLocale()==='deDE' ? 'Quelle: lokalisierter WoW-Client-Snapshot (nicht unabhängig verifiziert).' : 'Source: localized WoW client snapshot (not independently verified).') : T('tooltipMissing');
  const note=el('p','wow-tooltip-hint',visual?.provider==='game-client-snapshot' ? ('WoW '+(visual?.client_version||'')+' · '+(visual?.tooltip_locale||'')+' · Build '+(visual?.client_build||'?')) : T('tooltipSource'));
  box.replaceChildren(name,link,body,accuracy,stock,note);
}
function placeTooltip(event){
  const box=$('wowItemTooltip');if(!box||box.classList.contains('hidden'))return;
  const margin=12, width=Math.min(365,window.innerWidth-2*margin);
  box.style.width=width+'px';
  let x=(event?.clientX??window.innerWidth/2)+20;
  let y=(event?.clientY??window.innerHeight/2)+12;
  if(x+width+margin>window.innerWidth)x=(event?.clientX??0)-width-18;
  x=Math.max(margin,Math.min(x,window.innerWidth-width-margin));
  if(y+box.offsetHeight+margin>window.innerHeight)y=Math.max(margin,(event?.clientY??0)-box.offsetHeight-12);
  box.style.left=x+'px';box.style.top=Math.max(margin,y)+'px';
}
function showTooltip(item,event,sticky=false){
  clearTimeout(appearanceLoading.timer);appearanceLoading.current=item;appearanceLoading.sticky=sticky;
  const box=$('wowItemTooltip');if(!box)return;
  paintTooltip(item);box.classList.remove('hidden');box.classList.toggle('is-sticky',sticky);placeTooltip(event);
  appearanceFor(item);
}
function hideTooltip(){clearTimeout(appearanceLoading.timer);appearanceLoading.current=null;appearanceLoading.sticky=false;$('wowItemTooltip')?.classList.add('hidden');$('wowItemTooltip')?.classList.remove('is-sticky');}
function tooltipBindings(node,item){
  node.addEventListener('pointerenter',e=>{
    if(e.pointerType==='touch')return;
    appearanceLoading.timer=setTimeout(()=>showTooltip(item,e),220);
  });
  node.addEventListener('pointerleave',hideTooltip);
  node.addEventListener('pointermove',e=>{if(appearanceLoading.current?.stock_id===item.stock_id)placeTooltip(e);});
  node.addEventListener('focus',()=>{showTooltip(item);});
  node.addEventListener('blur',hideTooltip);
}
window.addEventListener('keydown',e=>{if(e.key==='Escape')hideTooltip();});
window.addEventListener('scroll',()=>{if(!appearanceLoading.sticky)hideTooltip();},{capture:true,passive:true});
document.addEventListener('pointerdown',e=>{if(appearanceLoading.sticky&&!e.target.closest('.wow-detail-tooltip, .wow-item-tooltip'))hideTooltip();});
function renderItemDetail(){
  const root=$('itemDetail');root.replaceChildren();
  const item=state.items.find(x=>Number(x.stock_id)===Number(state.selectedStockId));
  if(!item){root.append(el('p','muted',T('selectItem')));return;}
  const header=el('div','item-detail-heading');
  const icon=makeItemIcon(item);
  const name=el('strong','item-detail-name'+qualityClass(stockVisual(item)),stockVisual(item)?.name||item.name);name.dataset.stockQuality=String(item.stock_id);name.dataset.stockLocalizedName=String(item.stock_id);
  header.append(icon,name);root.append(header);observeAppearance(icon,item);
  const note=el('div','item-detail-stats');
  note.append(el('p',item.available_qty===null?'status-warn big-qty':'status-available big-qty',item.available_qty===null?'Noch nicht freigegeben – bestellbar, sobald ein Bankverwalter die Inventur freigibt':'Du kannst bestellen: '+qty(item.available_qty)+' Stück'),
    el('p','muted','In der Bank: '+qty(item.physical_qty)+' Stück · schon für andere vorgemerkt: '+qty(item.reserved_qty)+' Stück'),
    ...(Number(item.viewonly_qty)>0?[el('p','muted','Davon nur ansehen (gesperrter Tab): '+qty(item.viewonly_qty)+' Stück')]:[]),
    ...(item.unit_price?[add(el('p','muted'),'Marktwert: ',coins(item.unit_price),' pro Stück ('+(item.price_source==='tsm'?'TSM':'Auctionator')+')')]:[]),
  );
  root.append(note);
  const tooltipBtn=el('button','secondary button-sm wow-detail-tooltip',T('openValues'));tooltipBtn.type='button';tooltipBtn.onclick=e=>{showTooltip(item,e,true);placeTooltip(e);};root.append(tooltipBtn);
  const tech=el('details','tech-details');tech.append(el('summary','','Details'),el('p','muted','Bestands-ID: '+item.stock_id+' · WoW-Item: '+item.wow_item_id));
  const link=el('a','item-link','WoW-Gegenstand ansehen ↗');link.href=wowheadItem(item.wow_item_id);link.target='_blank';link.rel='noopener noreferrer';tech.append(link);
  const controls=el('div','detail-order');
  const caption=el('label','','Gewünschte Menge');const amount=el('input');amount.type='number';amount.min='1';amount.max='1000000';amount.value='1';amount.inputMode='numeric';amount.setAttribute('aria-label','Menge für '+item.name);
  caption.append(amount);
  const addBtn=el('button','add-main','🛒 In den Warenkorb');addBtn.type='button';
  if(viewOnly(item)){addBtn.disabled=true;addBtn.textContent='Nur ansehen';}
  addBtn.onclick=()=>{const n=Number(amount.value);if(!Number.isSafeInteger(n)||n<1||n>1000000){notice('Ungültige Menge.',true);return;}
    const id=Number(item.stock_id);const previous=state.cart.get(id)?.quantity||0;
    if(n+previous>1000000){notice('Maximale Anfragemenge überschritten.',true);return;}
    state.cart.set(id,{id,name:item.name,quantity:n+previous,max:1000000,available:item.available_qty===null?null:Number(item.available_qty)});
    state.pendingOrder=null;updateCartBadge();notice(item.available_qty!==null&&n+previous>Number(item.available_qty)?item.name+': nur '+qty(item.available_qty)+' in der Bank. Du bekommst erst diese, der Rest bleibt offen, bis nachgefüllt wird.':item.name+' liegt im Warenkorb. Bestellt ist es erst, wenn du dort auf Absenden klickst.');
  };
  const fav=el('button','secondary button-sm',state.favorites.has(Number(item.stock_id))?'★ Favorit':'☆ Merken');
  fav.type='button';fav.onclick=async()=>{try{const id=Number(item.stock_id);const on=!state.favorites.has(id);
    await api(path('favorites/'+id),{method:on?'PUT':'DELETE'});if(on)state.favorites.add(id);else state.favorites.delete(id);
    renderItems();}catch(e){notice(e.message,true);}};
  const watch=el('button','secondary button-sm',T('wishlist'));watch.type='button';
  watch.onclick=async()=>{const n=Number(prompt('Gewünschte Stückzahl:','10'));if(!Number.isSafeInteger(n)||n<1||n>1000000)return;
    try{await api(path('wishlist/'+item.stock_id),{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({quantity:n})});notice('Wunschmenge gespeichert.');}catch(e){notice(e.message,true);}};
  const small=el('div','detail-small');small.append(fav,watch);
  controls.append(caption,addBtn,el('button','secondary button-sm cart-jump','Warenkorb ansehen →'),small);
  if(manager()){
    const setMin=el('button','secondary button-sm',T('minStock'));setMin.type='button';setMin.onclick=()=>{$('restockStockId').value=item.stock_id;$('restockMin').value='0';$('restockTarget').value='0';setTab('procurement');};controls.append(setMin);
  }
  controls.querySelector('.cart-jump').onclick=()=>setTab('cart');
  root.append(controls,tech);
}
function viewOnly(item){return Number(item.viewonly_qty)>0&&Number(item.physical_qty)-Number(item.reserved_qty)<=Number(item.viewonly_qty);}
function renderItems(){
  const root=$('inventoryItems');root.replaceChildren();$('itemPage').textContent=T('page')+' '+state.itemPage;$('prevItems').disabled=state.itemPage===1;$('nextItems').disabled=!state.hasNextItems;
  const confirmed=state.items.filter(x=>x.available_qty!==null);
  $('stockSummary').replaceChildren(add(el('div','stat'),el('strong','',qty(state.items.length)),el('span','','Einträge auf Seite '+state.itemPage)),
    add(el('div','stat'),el('strong','',qty(confirmed.length)),el('span','','Freigegeben und bestellbar')),
    ...bankStats());
  renderItemTypeCategories();renderInventoryFilters();const filtered=filteredInventory();
  if(!filtered.find(x=>Number(x.stock_id)===Number(state.selectedStockId)))state.selectedStockId=filtered.length?Number(filtered[0].stock_id):null;
  $('visibleItemCount').textContent=qty(filtered.length)+' Treffer auf dieser Seite';
  const dates=state.items.map(x=>x.observed_at).filter(Boolean).sort();
  const newest=dates.length?new Date(dates[dates.length-1].replace(' ','T')+'Z'):null;
  const displayDate=newest&&!Number.isNaN(newest.getTime())?newest.toLocaleString(webLocale()==='deDE'?'de-DE':'en-US'):null;
  $('stockFreshness').textContent=displayDate?('Letzte Inventur: '+displayDate+' · Seitdem kann sich im Spiel etwas geändert haben.'):'Noch keine Inventur freigegeben.';
  if(!filtered.length){root.append(el('p','muted catalog-empty',state.items.length?'Keine passenden Positionen für diesen Filter auf der aktuellen Seite.':'Noch kein bestätigter Bestand oder keine passenden Gegenstände.'));renderItemDetail();return;}
  for(const item of filtered){
    const card=el('button','catalog-item'+(Number(item.stock_id)===Number(state.selectedStockId)?' selected':''));card.type='button';
    card.setAttribute('aria-pressed',String(Number(item.stock_id)===Number(state.selectedStockId)));
    /* Native browser title causes a second, overlapping tooltip. Use our accessible tooltip only. */
    const icon=makeItemIcon(item);const name=el('span','catalog-item-name'+qualityClass(stockVisual(item)||{quality:item.icon_quality}),stockVisual(item)?.name||item.name);name.dataset.stockQuality=String(item.stock_id);name.dataset.stockLocalizedName=String(item.stock_id);
    card.append(icon,name,el('span',item.available_qty===null?'catalog-item-qty unconfirmed':'catalog-item-qty',
      viewOnly(item)?'Nur ansehen':item.available_qty===null?T('stockUnverified'):qty(item.available_qty)+' Stk.'));
    card.onclick=()=>{hideTooltip();state.selectedStockId=Number(item.stock_id);root.querySelectorAll('.catalog-item').forEach(x=>{const selected=x===card;x.classList.toggle('selected',selected);x.setAttribute('aria-pressed',String(selected));});renderItemDetail();};root.append(card);
    observeAppearance(icon,item);tooltipBindings(card,item);
  }
  renderItemDetail();
}
async function loadOrderCharacters(){
  const select=$('orderCharacter');if(!select||!state.guild)return;
  let list=[];try{list=(await api(path('characters'))).characters.filter(c=>Number(c.user_id)===Number(state.user)&&c.verification_status!=='revoked');}catch(e){}
  const keep=select.value;select.replaceChildren();
  for(const c of list){const o=el('option','',c.name+' – '+c.realm);o.value=c.id;select.append(o);}
  if(keep&&list.some(c=>String(c.id)===keep))select.value=keep;
  $('orderCharacterHint').classList.toggle('hidden',list.length>0);$('submitOrder').disabled=list.length===0;
}
async function loadWeeklyLimit(){
  const info=$('weeklyLimitInfo');if(!info||!state.guild)return;
  try{const r=await api(path('order-rules'));info.classList.toggle('hidden',!r.my_limit);
    if(r.my_limit)info.textContent=`Wochenlimit: ${qty(r.my_used)} von ${qty(r.my_limit)} Stück bestellt. Darüber gibt ein Offizier frei.`;
    fillOrderRules(r.rules);}catch(e){}
}
function fillOrderRules(r){
  if(!$('orderRulesForm')||!r)return;
  $('ruleMemberLimit').value=r.member_weekly_limit;$('ruleManagerLimit').value=r.manager_weekly_limit;$('ruleExpiry').value=r.expiry_days;$('ruleViewTabs').value=(r.viewonly_tabs||[]).join(',');
  const admin=state.guild&&state.guild.role==='admin';
  $('orderRulesForm').querySelectorAll('input,button').forEach(x=>x.disabled=!admin);
}
$('orderRulesForm')?.addEventListener('submit',async e=>{
  e.preventDefault();
  const n=id=>Number($(id).value);const tabs=$('ruleViewTabs').value.split(/[ ,;]+/).filter(Boolean).map(Number);
  const body={member_weekly_limit:n('ruleMemberLimit'),manager_weekly_limit:n('ruleManagerLimit'),expiry_days:n('ruleExpiry'),viewonly_tabs:tabs};
  if(Object.values(body).slice(0,3).some(v=>!Number.isSafeInteger(v)||v<0)||tabs.some(t=>!Number.isInteger(t)||t<1||t>8)){notice('Bitte Zahlen prüfen (Tabs 1 bis 8).',true);return;}
  try{const r=await api(path('order-rules'),{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)});fillOrderRules(r.rules);notice('Bestellregeln gespeichert.');}catch(err){notice(err.message,true);}
});
function renderCart(){loadOrderCharacters();loadWeeklyLimit();
  const root=$('cartItems');root.replaceChildren();if(state.cart.size===0){root.append(el('p','empty-state','Dein Warenkorb ist leer. Unter „Gildenbank“ kannst du Gegenstände auswählen.'));$('checkoutForm').classList.add('hidden');$('templateTools').classList.add('hidden');return;}
  $('checkoutForm').classList.remove('hidden');$('templateTools').classList.remove('hidden');
  for(const [id,item] of state.cart){
    const card=el('article','cart-card');card.append(add(el('div'),el('div','item-title',item.name),el('div','muted','Bestellte Stückzahl: '+qty(item.quantity))));
    const actions=el('div','actions');const amount=el('input');amount.type='number';amount.min='1';amount.max=String(item.max);amount.value=String(item.quantity);amount.setAttribute('aria-label','Bestellmenge für '+item.name);
    amount.onchange=()=>{const number=Number(amount.value);if(!Number.isSafeInteger(number)||number<1||number>item.max){amount.value=String(item.quantity);notice('Ungültige Menge.',true);return;}item.quantity=number;state.pendingOrder=null;updateCartBadge();};
    const remove=el('button','secondary button-sm','Entfernen');remove.onclick=()=>{state.cart.delete(id);state.pendingOrder=null;updateCartBadge();renderCart();};add(actions,amount,remove);card.append(actions);root.append(card);
  }
}
async function submitOrder(event){
  event.preventDefault();if(!state.cart.size)return;
  const button=$('submitOrder');button.disabled=true;
  const lines=[...state.cart.values()].map(v=>({stock_id:v.id,quantity:v.quantity}));
  const character=Number($('orderCharacter').value);if(!character){notice('Bitte einen Empfänger-Charakter wählen.',true);button.disabled=false;return;}
  const request={lines,note:$('orderNote').value,character_id:character,urgent:$('orderUrgent').checked};const fingerprint=JSON.stringify(request);
  if(!state.pendingOrder||state.pendingOrder.fingerprint!==fingerprint||state.pendingOrder.guild!==Number(state.guild.id))
    state.pendingOrder={key:freshId(),fingerprint,guild:Number(state.guild.id)};
  try{const result=await post(path('orders'),request,{'Idempotency-Key':state.pendingOrder.key});
    state.cart.clear();state.pendingOrder=null;updateCartBadge();$('orderNote').value='';$('orderUrgent').checked=false;notice('Bestellung #'+result.id+' wurde vom Server bestätigt.');setTab('orders');}
  catch(e){notice('Bestellung nicht bestätigt: '+e.message+'. Warenkorb bleibt erhalten.',true);}
  finally{button.disabled=false;}
}
async function loadOrders(){if(!state.guild)return;const data=await api(path('orders'));state.orders=data.orders;renderOrders();}
const ORDER_STATUS={submitted:['Eingereicht','wait'],partial:['Teilweise genehmigt','ok'],reserved:['Genehmigt – liegt bereit','ok'],partially_fulfilled:['Teilweise ausgegeben','ok'],fulfilled:['Ausgegeben','done'],rejected:['Abgelehnt','bad'],cancelled:['Storniert','bad']};
function statusBadge(status){const [text,kind]=ORDER_STATUS[status]||[status,'wait'];return el('span','badge badge-'+kind,text);}
function when(utc){const d=new Date(String(utc).replace(' ','T')+'Z');if(Number.isNaN(d.getTime()))return String(utc);const loc=webLocale()==='enUS'?'en-US':'de-DE';
  const time=d.toLocaleTimeString(loc,{hour:'2-digit',minute:'2-digit'});const day=new Date();day.setHours(0,0,0,0);const diff=Math.round((day-new Date(d.getFullYear(),d.getMonth(),d.getDate()))/86400000);
  const en=webLocale()==='enUS';return diff===0?(en?'today ':'heute ')+time:diff===1?(en?'yesterday ':'gestern ')+time:d.toLocaleDateString(loc,{day:'2-digit',month:'2-digit'})+' '+time;}
function orderProgress(status){const step={submitted:0,partial:1,reserved:1,partially_fulfilled:1,fulfilled:2}[status];const bar=el('ol','progress');
  if(step===undefined)bar.classList.add('progress-stopped');
  ['Eingereicht','Genehmigt','Ausgegeben'].forEach((label,n)=>bar.append(el('li',step!==undefined&&n<=step?'done':'',label)));return bar;}
function orderGroup(status){return status==='submitted'?'review':['reserved','partial','partially_fulfilled'].includes(status)?'ready':'done';}
const ORDER_NEXT={"submitted": "Die Bankverwaltung prüft deine Bestellung. Du musst nichts tun.", "partial": "Ein Teil ist genehmigt und kommt per Post im Spiel. Was fehlt, steht unter „Details“.", "reserved": "Genehmigt. Die Gegenstände kommen per Post im Spiel.", "partially_fulfilled": "Ein Teil ist unterwegs. Der Rest folgt per Post im Spiel.", "fulfilled": "Fertig. Schau im Spiel in deinen Briefkasten.", "rejected": "Abgelehnt. Frag bei Bedarf die Bankverwaltung nach dem Grund."};
function orderCard(order,adminMode){
  const card=el('article','order-card2');const head=el('div','order-head');const title=el('div');
  title.append(el('div','item-title',(adminMode&&order.display_name?order.display_name+' · ':'')+'Bestellung #'+order.id),el('div','muted',when(order.created_at)+(order.note?' · „'+order.note+'“':'')));
  head.append(title,statusBadge(order.status));if(Number(order.priority)===1&&orderGroup(order.status)!=='done')head.append(el('span','badge badge-bad','Dringend'));if(Number(order.needs_approval)===1&&orderGroup(order.status)!=='done')head.append(el('span','badge badge-wait','Freigabe nötig'));card.append(head);
  if(order.summary)card.append(el('p','order-summary',order.summary));
  card.append(orderProgress(order.status));if(!adminMode&&ORDER_NEXT[order.status])card.append(el('p','order-next',ORDER_NEXT[order.status]));
  const group=orderGroup(order.status);const box=el('div','order-detail hidden');
  const toggle=el('button',adminMode&&group!=='done'?'':'secondary button-sm',adminMode&&group==='review'?'Prüfen & genehmigen':adminMode&&group==='ready'?'Ausgabe bestätigen':'Details');
  toggle.type='button';toggle.onclick=()=>{if(!box.classList.contains('hidden')){box.classList.add('hidden');return;}box.classList.remove('hidden');showOrder(Number(order.id),adminMode,box).catch(e=>notice(e.message,true));};
  card.append(toggle,box);return card;
}
function renderOrders(){
  const root=$('orderList');root.replaceChildren();const admin=$('adminOrders');admin.replaceChildren();
  const mine=state.orders.filter(o=>Number(o.user_id)===Number(state.user));
  if(!mine.length)root.append(el('p','empty-state','Noch keine Bestellungen. Lege in der Gildenbank Gegenstände in den Warenkorb und sende sie ab.'));
  for(const order of mine)root.append(orderCard(order,false));
  if(!administrator())return;
  const filter=state.adminFilter||'review';const counts={review:0,ready:0,done:0};
  for(const order of state.orders){const g=orderGroup(order.status);counts[g]++;if(g===filter)admin.append(orderCard(order,true));}
  document.querySelectorAll('#adminFilter [data-count]').forEach(c=>c.textContent=String(counts[c.dataset.count]));
  const badge=$('openOrderCount');badge.textContent=String(counts.review+counts.ready);badge.classList.toggle('hidden',!(counts.review+counts.ready));
  if(!admin.children.length)admin.append(el('p','empty-state',{review:'Nichts zu prüfen.',ready:'Keine Aufträge, die auf Ausgabe warten.',done:'Noch keine erledigten Aufträge.'}[filter]));
}
async function showOrder(id,adminMode,target){
  const response=await api(path('orders/'+id));const box=target;if(!box)return;box.replaceChildren();
  if(response.order.note)box.append(el('p','muted','Nachricht: '+response.order.note));
  const lines=el('div','stack');for(const line of response.lines){
    lines.append(add(el('div','row'),el('div','item-title',line.name),el('div','muted',`Angefordert: ${qty(line.requested_qty)} · Genehmigt: ${qty(line.approved_qty)} · Ausgegeben: ${qty(line.fulfilled_qty)}${line.decision==='rejected'?' · abgelehnt':''}`)));
  }box.append(lines);
  const open=['submitted','reserved','partial','partially_fulfilled'].includes(response.order.status);
  if(open&&Number(response.order.needs_approval)===1){
    const canApprove=['officer','admin'].includes(state.guild.role);
    const wait=el('div','panel attention');wait.append(el('p','','Diese Bestellung liegt über dem Wochenlimit. Sie wird erst nach Freigabe durch einen Offizier oder Administrator ausgegeben.'));
    if(adminMode&&canApprove){const ok=el('button','','Über Limit freigeben');ok.type='button';ok.onclick=async()=>{ok.disabled=true;try{await post(path('orders/'+id+'/approve'),{});notice('Bestellung freigegeben.');await loadOrders();}catch(err){notice(err.message,true);}finally{ok.disabled=false;}};wait.append(ok);}
    box.append(wait);
  }
  const undecided=response.order.status==='submitted'||(response.order.status==='partially_fulfilled'&&response.lines.every(l=>l.decision==='pending'));
  if(adminMode&&administrator()&&undecided){
    const form=el('form','panel');form.append(el('h3','','Genehmigen oder ablehnen'));
    for(const line of response.lines){const label=el('label','',line.name+' · maximal '+line.requested_qty);const input=el('input');input.type='number';input.min=String(line.fulfilled_qty||0);input.max=String(line.requested_qty);input.value=String(line.requested_qty);input.dataset.lineId=line.id;label.append(input);form.append(label);}
    const button=el('button','','Entscheidungen verbindlich speichern');form.append(button);
    form.onsubmit=async e=>{e.preventDefault();const decisions={};for(const input of form.querySelectorAll('[data-line-id]')){const v=Number(input.value);if(!Number.isSafeInteger(v)||v<Number(input.min)||v>Number(input.max)){notice('Ungültige Freigabemenge.',true);return;}decisions[input.dataset.lineId]=v;}
      button.disabled=true;try{const r=await post(path('orders/'+id+'/decide'),{decisions});notice('Gespeichert: '+(ORDER_STATUS[r.status]||[r.status])[0]);await loadOrders();}catch(err){notice(err.message,true);}finally{button.disabled=false;}};
    box.append(form);
  }
  if(adminMode&&manager()&&['reserved','partial','partially_fulfilled'].includes(response.order.status)){
    const form=el('form','panel');form.append(el('h3','','Physische Ausgabe bestätigen'));
    const remaining=response.lines.filter(l=>l.decision==='approved'&&Number(l.approved_qty)>Number(l.fulfilled_qty));
    for(const line of remaining){const row=el('div','split');row.append(el('strong','',line.name+' ('+(Number(line.approved_qty)-Number(line.fulfilled_qty))+' offen)'));
      const qtyInput=el('input');qtyInput.type='number';qtyInput.min='1';qtyInput.max=String(Number(line.approved_qty)-Number(line.fulfilled_qty));qtyInput.value=qtyInput.max;
      const send=el('button','secondary button-sm','Diese Ausgabe bestätigen');send.type='button';send.onclick=async()=>{
        if(!window.confirm('Nur bestätigen, wenn diese Menge im Spiel tatsächlich ausgegeben wurde.'))return;
        const q=Number(qtyInput.value);if(!Number.isSafeInteger(q)||q<1||q>Number(qtyInput.max)){notice('Ungültige Teilmenge.',true);return;}
        send.disabled=true;try{const r=await post(path('orders/'+id+'/fulfill'),{line_id:Number(line.id),quantity:q},{'Idempotency-Key':freshId()});notice('Ausgabe gebucht: '+(ORDER_STATUS[r.status]||[r.status])[0]);await loadOrders();}catch(e){notice(e.message,true);}finally{send.disabled=false;}
      };row.append(qtyInput,send);form.append(row);}
    box.append(form);
  }
  if(['submitted','reserved','partial','partially_fulfilled'].includes(response.order.status) && (Number(response.order.user_id)===Number(state.user)||administrator())) {
    const cancel=el('button','danger button-sm','Bestellung / Restmenge stornieren');cancel.onclick=async()=>{if(!confirm('Bestellung wirklich stornieren? Bereits ausgegebene Mengen bleiben gebucht.'))return;try{await post(path('orders/'+id+'/cancel'),{});notice('Bestellung storniert.');await loadOrders();}catch(err){notice(err.message,true);}};box.append(cancel);
  }
  box.classList.remove('hidden');box.scrollIntoView({behavior:'smooth',block:'nearest'});
}

async function loadNotifications(){
  if(!state.guild)return;
  const response=await api(path('notifications'));
  const root=$('notificationsList');root.replaceChildren();
  const unread=response.notifications.filter(x=>!x.read_at);
  $('notificationCount').textContent=String(unread.length);
  if(!response.notifications.length)root.append(el('p','muted','Noch keine Mitteilungen.'));
  const labels={'order.submitted':'Neue Bestellung eingereicht','order.decided':'Deine Bestellung wurde bearbeitet','order.fulfilled':'Gegenstände wurden als ausgegeben gebucht','order.cancelled':'Bestellung storniert','wanted.claimed':'Jemand farmt für dein Gesuch','wanted.delivered':'Ein Teil deines Gesuchs wurde abgegeben','wanted.done':'Dein Gesuch ist erfüllt'};
  for(const n of response.notifications){
    const card=el('article','order-card');card.append(add(el('div'),el('strong','',labels[n.kind]||n.kind),el('div','muted',n.wanted_id?`${n.wanted_name} · ${when(n.created_at)}${n.read_at?' · gelesen':''}`:`Auftrag #${n.order_id} · ${when(n.created_at)}${n.read_at?' · gelesen':''}`)));
    if(!n.read_at){const mark=el('button','secondary button-sm','Gelesen');mark.onclick=async()=>{await post(path('notifications/'+n.id+'/read'),{});await loadNotifications();};card.append(mark);}
    root.append(card);
  }
}

async function loadImports(){
  const r=await api(path('imports'));const root=$('importList');root.replaceChildren();
  const open=r.imports.filter(x=>x.status==='pending').length;const banner=$('syncStatus');
  if(banner){banner.className='status-banner '+(open?'warn':'ok');banner.replaceChildren(el('strong','',open?(open===1?'1 neuer Scan wartet auf Freigabe.':open+' neue Scans warten auf Freigabe.'):(r.imports.length?'✓ Alles aktuell – kein Scan wartet.':(manager()?'Noch kein Scan da.':'Noch kein Scan da. Gildenbank im Spiel öffnen, dann /reload.'))));
    if(!r.imports.length&&manager()){banner.append(el('p','muted','Erster Schritt: Verbindungscode erzeugen und im Banklord Companion einfügen. Danach im Spiel die Gildenbank öffnen und /reload eingeben.'));
      const c=el('button','button-sm','Verbindungscode erzeugen');c.onclick=()=>{const d=$('tokenResult').closest('details');if(d)d.open=true;createToken().then(()=>$('tokenResult').scrollIntoView({behavior:'smooth',block:'center'})).catch(e=>notice(e.message,true));};banner.append(c);}
    if(open){const go=el('button','button-sm','Jetzt prüfen');go.onclick=()=>{const first=r.imports.find(x=>x.status==='pending');reviewImport(first.id).then(()=>$('importReview').scrollIntoView({behavior:'smooth'})).catch(e=>notice(e.message,true));};banner.append(go);}}
  if(!r.imports.length){root.append(el('p','muted','Noch keine Scans importiert.'));return;}
  const SCAN_STATUS={pending:'wartet auf Freigabe',reconciled:'übernommen',rejected:'verworfen',superseded:'ersetzt'};
  for(const scan of r.imports){
    const card=el('div','row');card.append(el('strong','','#'+scan.id+' · '+(SCAN_STATUS[scan.status]||scan.status)),el('div','muted','Scanzeit: '+when(scan.observed_at)));
    const view=el('button','secondary button-sm','Positionen prüfen');view.onclick=()=>reviewImport(scan.id).catch(e=>notice(e.message,true));card.append(view);root.append(card);
  }
}
let scanPreviewObserver=null;
async function reviewImport(id,page=1){
  // The icon preview is deliberately independent of approval or stock changes.
  if(scanPreviewObserver){scanPreviewObserver.disconnect();scanPreviewObserver=null;}
  const result=await api(path('imports/'+id+'/review')+'?locale='+encodeURIComponent(webLocale())+'&page='+page);
  const root=$('importReview');root.replaceChildren();root.classList.remove('hidden');
  root.append(el('h3','','Scan #'+id+' · '+(({pending:'wartet auf Freigabe',reconciled:'übernommen',rejected:'verworfen',superseded:'ersetzt'})[result.import.status]||result.import.status)));
  root.append(el('p','muted','Vergleiche die Liste mit der Gildenbank im Spiel. Stimmt alles, bestätigst du ganz unten.'));
  const cover=result.icon_coverage;
  if(cover){const td=el('details','tech-details');td.append(el('summary','','Technische Details'));root.append(td);td.append(el('p','muted',`Icon-Vorschau (${result.icon_locale||'deDE'}, Seite ${page}): ${cover.icon_available} mit Iconnamen · ${cover.file_id_only} nur Grafik-ID · ${cover.missing} ohne Icondaten. Fehlende Icons werden für sichtbare Zeilen optional über die öffentliche MoP-Gegenstandsdatenbank ergänzt; Bestände ändern sich dabei nicht.`));}
  const missingIcons=[];
  const pendingIcons=[];
  let previewIconLoads=0;
  const pumpPreviewIcons=()=>{
    while(previewIconLoads<2&&pendingIcons.length){
      const job=pendingIcons.shift();previewIconLoads++;
      fallbackIconFor(job.id).then(url=>{
        if(!url || !job.box.isConnected)return;
        const img=el('img');img.src=url;img.alt='';img.loading='lazy';img.referrerPolicy='no-referrer';
        img.onerror=()=>{img.remove();job.box.textContent='?';job.box.title='Externe Grafik nicht erreichbar';};
        job.box.replaceChildren(img);
        job.box.title='Externes MoP-Icon nach Gegenstands-ID (nicht von Blizzard bestätigt)';
      }).finally(()=>{previewIconLoads--;pumpPreviewIcons();});
    }
  };
  for(const item of result.items){
    const line=el('div','row bl-scan-preview-row');
    const iconBox=el('span','bl-scan-preview-icon');
    if(item.preview_icon){
      const icon=el('img');icon.src=item.preview_icon;icon.alt='';icon.loading='lazy';icon.referrerPolicy='no-referrer';
      icon.onerror=()=>{icon.remove();iconBox.textContent='?';iconBox.title='Iconbild konnte nicht geladen werden';};
      iconBox.append(icon);
    }else{
      iconBox.textContent='?';
      iconBox.title=item.icon_status==='file_id_only'?'Grafik-ID aus WoW vorhanden; Iconname fehlt':'Keine Icondaten vom Client erfasst';
      missingIcons.push({box:iconBox,id:item.wow_item_id});
    }
    line.append(iconBox,el('div','item-title',`${item.item_name} · ${qty(item.scanned_qty)} Stück`),
      el('div','muted',item.known_qty===null?'neu':`bisher ${qty(item.known_qty)}`));
    root.append(line);
  }
  // Lazy-load only icons the user scrolls into view: no hundred-request burst.
  if(typeof IntersectionObserver==='function' && missingIcons.length){
    const jobs=new Map(missingIcons.map(job=>[job.box,job]));
    scanPreviewObserver=new IntersectionObserver(entries=>{
      for(const entry of entries){
        if(!entry.isIntersecting)continue;
        scanPreviewObserver?.unobserve(entry.target);
        const job=jobs.get(entry.target);
        if(job){pendingIcons.push(job);jobs.delete(entry.target);}
      }
      pumpPreviewIcons();
    },{rootMargin:'120px'});
    for(const job of missingIcons)scanPreviewObserver.observe(job.box);
  }else if(missingIcons.length){
    // Browsers without IntersectionObserver still get icons at a low request rate.
    pendingIcons.push(...missingIcons);pumpPreviewIcons();
  }
  if(page>1||result.has_next){
    const nav=el('div','split bl-scan-pages');
    if(page>1){const prev=el('button','secondary button-sm','Vorherige 100');prev.onclick=()=>reviewImport(id,page-1).catch(e=>notice(e.message,true));nav.append(prev);}
    nav.append(el('span','muted',`Scan-Positionen · Seite ${page} (je 100)`));
    if(result.has_next){const next=el('button','secondary button-sm','Nächste 100');next.onclick=()=>reviewImport(id,page+1).catch(e=>notice(e.message,true));nav.append(next);}
    root.append(nav);
  }
  const preflight=result.preflight||{};
  if(result.import.status==='pending'){
    const explanations={
      MOVEMENTS_AFTER_SCAN:'Nach dem Scan wurde auf der Website eine Ausgabe oder Korrektur gebucht. Dieser Scan zeigt noch den Stand davor und würde die Buchung doppelt zählen.',
      SNAPSHOT_TOO_OLD:'Dieser Scan ist älter als 12 Stunden (automatische Freigabe: 30 Minuten) oder die PC-Uhrzeit war falsch.',
      SCAN_OLDER_THAN_STOCK:'Der Bestand wurde bereits mit einem neueren Scan abgeglichen. Ein älterer Scan darf ihn nicht zurücksetzen.',
      RESERVATION_EXCEEDS_SCAN:'Laut Scan liegen weniger Gegenstände in der Bank, als für genehmigte Bestellungen reserviert sind. Bitte offene Bestellungen prüfen.',
      SNAPSHOT_NOT_LATEST:'Es wurde bereits eine neuere Inventur hochgeladen. Nur die neueste Inventur darf bestätigt werden.',
      SNAPSHOT_NOT_PENDING:'Diese Inventur ist nicht mehr zur Bestätigung zugelassen.',
      LEGACY_SCAN_REFRESH_REQUIRED:'Diese Inventur wurde vor der Korrektur des Erfassungszeitfensters hochgeladen. Bitte einen neuen vollständigen Scan übertragen und nur den neuen Eintrag prüfen.'
    };
    if(!preflight.can_confirm){
      const warning=el('div','danger-note',explanations[preflight.reason]||'Diese Inventur kann momentan nicht bestätigt werden. Bitte eine aktuelle Inventur durchführen.');
      if(preflight.conflict){
        const c=preflight.conflict;
        warning.append(el('p','',`Letzte kollidierende Buchung: ${({fulfill:'Ausgabe',manual_adjust:'manuelle Korrektur',scan_reconcile:'früherer Inventurabgleich'})[c.event_type]||c.event_type} · ${when(c.created_at)} · Buchung #${c.ledger_id}.`));
        if(c.clock_anomaly)warning.append(el('p','','Auffälligkeit: Diese Buchungszeit liegt mehr als fünf Minuten vor der Serverzeit in der Zukunft. Eine ältere Datenbank-Zeitzonenkonfiguration ist möglich. Keinen Zeitstempel manuell korrigieren; zunächst Datenbank-/Ledgerzeiten prüfen.'));
      }
      warning.append(el('p','','Die Buchungssperre bleibt aktiv. Bitte die Gildenbank nach dieser Buchung vollständig neu scannen, /reload ausführen und den neuen Scan übertragen. Der Scan muss nach der letzten Buchung beginnen und innerhalb von 12 Stunden bestätigt werden.'));
      const retry=el('button','secondary button-sm','Scanprüfung aktualisieren');
      retry.onclick=()=>reviewImport(id,page).catch(e=>notice(e.message,true));
      warning.append(retry);root.append(warning);
    }else{
      root.append(el('p','muted','✓ Vorprüfung bestanden.'));
    }
  }
  if(result.import.status==='pending'&&preflight.can_confirm){
    const caution=el('p','danger-note','Stimmen Gegenstände und Mengen mit der Gildenbank im Spiel überein? Dann dein Website-Passwort eingeben, den Haken setzen und auf „Bestand übernehmen“ klicken. Das geht bis 30 Minuten nach dem Scan.');
    const form=el('form','panel');
    const confirmationLabel=el('label','','Dein Website-Passwort');
    const password=el('input');password.type='password';password.autocomplete='current-password';password.required=true;
    confirmationLabel.append(password);
    const checkboxLabel=el('label','split');
    const checkbox=el('input');checkbox.type='checkbox';checkbox.style.width='auto';checkbox.required=true;
    checkboxLabel.append(checkbox,el('span','','Ich habe die Liste geprüft. Sie stimmt mit der Gildenbank überein.'));
    const btn=el('button','danger','Bestand übernehmen');btn.type='submit';
    form.append(caution,confirmationLabel,checkboxLabel,btn);
    form.onsubmit=async event=>{event.preventDefault();
      if(!checkbox.checked||!password.value)return;
      btn.disabled=true;try{const response=await post(path('imports/'+id+'/confirm'),{confirmation:'BANKSTAND_MANUELL_GEPRUEFT',password:password.value});
        notice('Bestand serverseitig abgeglichen: '+response.reconciliation.changed_stocks+' Änderungen.');password.value='';await loadImports();await loadItems();}
      catch(e){notice('Bestandsabgleich abgelehnt: '+e.message,true);}finally{btn.disabled=false;password.value='';}
    };
    root.append(form);
  }
}
async function loadScanAutomation(){
 const root=$('autoScanControls'),out=$('autoScanStatus');if(!root||!manager())return;
 const cfg=await api(path('scan-automation'));
 out.textContent=cfg.enabled?'Eingeschaltet. Gilt für den PC, der mit dem Automatik-Code verbunden ist.':'Ausgeschaltet. Du gibst jeden Scan selbst frei.';
 root.replaceChildren();
 if(state.guild.role!=='admin')return;
 const info=el('p','muted',cfg.enabled?'Beim Ausschalten werden alle Automatik-Codes der Gilde ungültig. Die PCs müssen danach neu verbunden werden.':'Einmal einrichten: Passwort eingeben, zustimmen, dann den neuen Code im Companion einfügen.');
 const form=el('form','stack compact');const label=el('label','','Name des PCs');
 const device=el('input');device.value='Gildenbank-PC';device.maxLength=80;label.append(device);
 const pwLabel=el('label','','Dein Banklord-Passwort (zur Sicherheit)');const pw=el('input');pw.type='password';pw.required=true;pw.autocomplete='current-password';pwLabel.append(pw);
 const agreeLabel=el('label','');const agree=el('input');agree.type='checkbox';agree.required=true;agreeLabel.className='check-row';agreeLabel.append(agree,document.createTextNode(' Ich bin einverstanden, dass Scans den Bestand ohne meine Freigabe ändern. Auffällige Scans warten weiter auf mich.'));
 const btn=el('button',cfg.enabled?'danger':'','');btn.type='submit';btn.textContent=cfg.enabled?'Automatische Freigabe ausschalten':'Einschalten und Code erzeugen';
 form.append(info,...(cfg.enabled?[]:[label]),pwLabel,agreeLabel,btn);
 form.onsubmit=async e=>{e.preventDefault();if(!agree.checked||!pw.value)return;
  btn.disabled=true;
  try{const r=await post(path('scan-automation'),{enabled:!cfg.enabled,password:pw.value,label:device.value,confirmation:'AUTOMATISCHER_BANKABGLEICH'});
   pw.value='';const credential=r.automation?.credential;
   if(credential)showConnectCode($('tokenResult'),credential.token,'Neuer Verbindungscode mit automatischer Freigabe – im Companion des Bankverwalters einfügen (ersetzt den bisherigen):');
   notice(cfg.enabled?'Automatik deaktiviert.':'Eingeschaltet. Jetzt den Code im Companion einfügen.');await loadScanAutomation();await loadTokens();
  }catch(err){notice('Automatikkonfiguration fehlgeschlagen: '+err.message,true);}finally{pw.value='';btn.disabled=false;}
 };
 root.append(form);
}
async function loadTokens(){
  const result=await api(path('bridge-tokens'));const root=$('tokenList');root.replaceChildren();
  if(!result.tokens.some(t=>!t.revoked_at)){const d=document.querySelector('#viewSync details.more-box');if(d)d.open=true;}
  for(const t of result.tokens){const row=el('div','row');row.append(el('strong','',t.label),el('div','muted',`#${t.id} · ${t.scope} · gültig bis ${when(t.expires_at)} · ${t.revoked_at?'widerrufen':'aktiv'}`));
    if(!t.revoked_at&&state.guild.role==='admin'){const btn=el('button','danger button-sm','Widerrufen');btn.onclick=async()=>{if(!confirm('Diesen Bridge-Schlüssel sofort sperren?'))return;await api(path('bridge-tokens/'+t.id),{method:'DELETE'});await loadTokens();};row.append(btn);}root.append(row);}
}
async function createToken(){
  const label=window.prompt('Name des Windows-Geräts für diesen Bridge-Schlüssel:','Bankverwalter-PC');if(!label)return;
  const result=await post(path('bridge-tokens'),{label});const data=result.credential;showConnectCode($('tokenResult'),data.token,'Verbindungscode für den Companion des Bankverwalters (gilt 90 Tage, lädt Scans zur Prüfung hoch):');
  await loadTokens();
}
function connectCode(token){const json=JSON.stringify({s:location.origin,g:Number(state.guild.id),t:token});return 'BL1C:'+btoa(json).replace(/\+/g,'-').replace(/\//g,'_').replace(/=+$/,'');}
function showConnectCode(root,token,intro){root.replaceChildren();root.classList.remove('hidden');
  const code=connectCode(token);const box=el('input');box.readOnly=true;box.value=code;box.onclick=()=>box.select();
  const copy=el('button','button-sm','Code kopieren');copy.type='button';copy.onclick=async()=>{try{await navigator.clipboard.writeText(code);copy.textContent='Kopiert ✓';}catch(_e){box.select();}};
  root.append(el('strong','',intro),el('p','muted','Im Companion in das Feld „Verbindungscode“ einfügen und speichern – fertig. Der Code ist nur jetzt sichtbar.'),box,copy);}
async function loadOrderTokens(){
  const result=await api(path('bridge-tokens'));const root=$('orderTokenList');root.replaceChildren();
  for(const t of result.tokens.filter(x=>x.scope==='member.orders'&&!x.revoked_at)){
    const row=el('div','row');row.append(el('strong','',t.label),el('div','muted',`gültig bis ${when(t.expires_at)} · zuletzt benutzt ${t.last_used_at?when(t.last_used_at):'noch nie'}`));
    const btn=el('button','danger button-sm','Sperren');
    btn.onclick=async()=>{if(!confirm('Diesen Schlüssel sofort sperren? Der Companion kann danach keine Bestellungen mehr übertragen.'))return;
      await api(path('bridge-tokens/'+t.id),{method:'DELETE'});await loadOrderTokens();};
    row.append(btn);root.append(row);
  }
}
async function createOrderToken(){
  const label=window.prompt('Name dieses PCs (nur zur Wiedererkennung):','Mein PC');if(!label)return;
  const result=await post(path('bridge-tokens'),{label,scope:'member.orders'});const data=result.credential;
  showConnectCode($('orderTokenResult'),data.token,'Dein persönlicher Verbindungscode (gilt 180 Tage, nicht weitergeben):');
  await loadOrderTokens();
}
const UPSTREAM_ERR={UPSTREAM_UNREACHABLE:'Update-Server nicht erreichbar',UPSTREAM_HASH_MISMATCH:'Download beschädigt (Prüfsumme falsch)',MANIFEST_SIGNATURE_INVALID:'Signatur ungültig – Update abgelehnt',MANIFEST_INVALID:'Update-Beschreibung ungültig',SODIUM_MISSING:'PHP-Erweiterung sodium fehlt',UPSTREAM_TOO_LARGE:'Download zu groß'};
async function loadUpstream(){
  let box=$('upstreamBox');if(!box){box=el('div','panel');box.id='upstreamBox';$('systemCols').append(box);}
  box.replaceChildren(el('h3','','Website-Updates'));
  let st;try{st=await api(path('upstream-update'));}catch(e){box.append(el('p','muted','Status nicht verfügbar.'));return;}
  if(st.publisher){box.append(el('p','muted',`Diese Website ist der offizielle Update-Server (Version ${st.installed}). Neue Versionen kommen per Veröffentlichung vom Entwickler-Rechner.`));return;}
  box.append(el('p','muted',`Installiert: ${st.installed}${st.latest?' · neueste offizielle Version: '+st.latest:''} · Automatische Prüfung alle 6 Stunden: ${st.auto?'an':'aus'}`));
  if(st.checked_at)box.append(el('p',st.error?'error':'muted',st.error?`Letzte Prüfung ${when(st.checked_at)}: ${UPSTREAM_ERR[st.error]||st.error}`:`Letzte Prüfung ${when(st.checked_at)}: ${st.result==='installed'?'Version '+st.installed_now+' eingespielt (mit Backup)':st.result==='running'?'läuft gerade':'aktuell'}`));
  const b=el('button','secondary','Jetzt nach Updates suchen');b.onclick=async()=>{b.disabled=true;b.textContent='Prüfe …';try{const r=await post(path('upstream-update'),{});if(r.result==='installed'){alert('Version '+r.installed_now+' wurde eingespielt. Die Seite lädt neu.');location.reload();return;}}finally{await loadUpstream();}};
  box.append(b);
}
async function loadDemoSetting(){
  const box=$('demoSettingBox');
  box.replaceChildren(el('h3','','Öffentliche Demo'));
  let st;try{st=await api(path('demo-setting'));}catch(e){box.append(el('p','muted','Nicht verfügbar.'));return;}
  box.append(el('p','muted','Besucher ohne Konto können sich Banklord mit einer eigenen Beispiel-Gilde ansehen. Deine echten Gildendaten sind dort nicht sichtbar, und Änderungen sind gesperrt.'));
  const b=el('button','secondary',st.enabled?'Demo ausschalten':'Demo einschalten');
  b.onclick=async()=>{b.disabled=true;try{await post(path('demo-setting'),{enabled:!st.enabled});notice(st.enabled?'Demo ausgeschaltet.':'Demo eingeschaltet. Der Knopf erscheint auf der Anmeldeseite.');}catch(e){notice(e.message,true);}await loadDemoSetting();};
  box.append(el('p','',st.enabled?'Status: eingeschaltet':'Status: ausgeschaltet'),b);
}
async function loadReleases(){
  const r=await api(path('release-tokens'));const list=$('releaseTokenList');list.replaceChildren();
  for(const t of r.tokens.filter(x=>!x.revoked_at)){const row=el('div','row');row.append(el('strong','',t.label),el('div','muted',`zuletzt benutzt ${t.last_used_at?when(t.last_used_at):'noch nie'}`));
    const b=el('button','danger button-sm','Sperren');b.onclick=async()=>{if(!confirm('Veröffentlichungs-Schlüssel sperren?'))return;await api(path('release-tokens/'+t.id),{method:'DELETE'});await loadReleases();};row.append(b);list.append(row);}
  const rel=$('releaseList');rel.replaceChildren();
  for(const p of r.publications)rel.append(el('div','row muted',`${when(p.published_at)} · Web ${p.web_version}${Number(p.web_applied)?' (eingespielt)':''} · Addon ${p.addon_version} · Companion ${p.companion_version} · Updater ${p.updater_version}`));
  if(!r.publications.length)rel.append(el('div','muted','Noch keine automatische Veröffentlichung.'));
  const cur=r.current&&r.current.versions||null;const dev=$('deviceList');dev.replaceChildren();
  if(cur)dev.append(el('p','muted',`Aktuell: Addon ${cur.addon} · Companion ${cur.companion} · Update-Dienst ${cur.updater}`));
  for(const d of r.devices){const stale=(Date.now()-new Date(String(d.last_seen).replace(' ','T')+'Z').getTime())>3*86400000;
    const ok=cur&&d.addon_version===cur.addon&&d.companion_version===cur.companion&&(!d.updater_version||d.updater_version===cur.updater);
    const row=el('div','row device-row');row.append(add(el('div'),el('strong','',d.device+' · '+d.display_name),el('div','muted',`Addon ${d.addon_version||'?'} · Companion ${d.companion_version||'?'} · Update-Dienst ${d.updater_version||'?'} · zuletzt ${when(d.last_seen)}`)),
      el('span','badge '+(ok?'badge-ok':stale?'badge-done':'badge-wait'),ok?'Aktuell':stale?'Länger offline':'Update ausstehend'));dev.append(row);}
  if(!r.devices.length)dev.append(el('p','empty-state','Noch kein PC hat sich gemeldet. Companions ab Version 0.5.0 melden sich automatisch.'));
}
async function createReleaseToken(){
  const label=window.prompt('Name des Geräts, das veröffentlichen darf:','Entwickler-Mac');if(!label)return;
  const r=await post(path('release-tokens'),{label});const root=$('releaseTokenResult');root.replaceChildren();root.classList.remove('hidden');
  root.append(el('strong','','Nur jetzt sichtbar. Auf dem Mac in die Datei ~/.banklord/publish-token speichern.'),el('p','',r.credential.token),
    el('p','muted','Der Schlüssel erlaubt nur das Hochladen. Veröffentlicht wird ausschließlich, was mit dem Release-Schlüssel signiert ist.'));
  await loadReleases();
}
async function importFile(event){
  event.preventDefault();const f=$('scanFile').files[0];if(!f||f.name!=='Banklord.lua'||f.size>4_194_304){notice('Banklord.lua mit maximal 4 MiB auswählen.',true);return;}
  const data=new FormData();data.set('savedvars',f);
  try{const result=await api(path('imports'),{method:'POST',body:data});notice('Scan #'+result.import.id+' als unbestätigte Inventur vorgemerkt.');await loadImports();}catch(e){notice('Import fehlgeschlagen: '+e.message,true);}
}
document.querySelectorAll('.tabs [data-tab]').forEach(b=>b.addEventListener('click',()=>setTab(b.dataset.tab)));
function closeMore(){$('moreMenu').classList.add('hidden');$('moreBtn').setAttribute('aria-expanded','false');}
$('moreBtn').onclick=e=>{e.stopPropagation();const open=$('moreMenu').classList.toggle('hidden');$('moreBtn').setAttribute('aria-expanded',String(!open));};
document.addEventListener('click',e=>{if(!e.target.closest('.nav-more'))closeMore();});
document.addEventListener('keydown',e=>{if(e.key==='Escape')closeMore();});
$('bellBtn').onclick=()=>setTab('notifications');
$('refreshAdminOrders').onclick=()=>loadOrders().catch(e=>notice(e.message,true));
document.querySelectorAll('#activityFilter .chip').forEach(c=>c.onclick=()=>{state.activityFilter=c.dataset.filter;document.querySelectorAll('#activityFilter .chip').forEach(x=>x.classList.toggle('active',x===c));renderActivity();});
$('refreshActivity').onclick=()=>loadActivity().catch(e=>notice(e.message,true));
document.querySelectorAll('#adminFilter .chip').forEach(c=>c.onclick=()=>{state.adminFilter=c.dataset.filter;document.querySelectorAll('#adminFilter .chip').forEach(x=>x.classList.toggle('active',x===c));renderOrders();});
$('loginForm').addEventListener('submit',async e=>{e.preventDefault();try{const r=await post('/login',{email:$('email').value,password:$('password').value});state.csrf=r.csrf;$('password').value='';await initialize();notice('Erfolgreich angemeldet.');}catch(err){notice('Anmeldung fehlgeschlagen: '+err.message,true);}});
$('logoutBtn').addEventListener('click',async()=>{try{await post('/logout',{});state.cart.clear();state.details.clear();state.guild=null;await initialize();notice('Abgemeldet.');}catch(e){notice(e.message,true);}});
$('guildSelector').addEventListener('change',onGuildSelect);
document.querySelectorAll('#operatorNav .chip').forEach(c=>c.onclick=()=>showOperatorPane(c.dataset.op));
$('opSearch').oninput=()=>{state.opPage=0;renderOperatorGuilds();};$('opFlavor').onchange=()=>{state.opPage=0;renderOperatorGuilds();};
// Operator: accounts (lock, reset password). Passwords are never shown.
let acTimer=null;state.acPage=0;
async function loadAccounts(){
  // Chrome autofills this hidden search box with the user's e-mail: only site operators may search accounts.
  if(!state.operator||state.tab!=='operator')return;
  // Browsers sometimes autofill the search box with your own e-mail: never start filtered.
  if(!state.acLoaded){state.acLoaded=true;$('acSearch').value='';}
  const r=await api('/operator/accounts?q='+encodeURIComponent($('acSearch').value.trim())+'&page='+state.acPage);
  const pages=Math.max(1,Math.ceil(r.total/50));$('acCount').textContent=`${r.total} Konten`;
  const t=el('table');const head=el('tr');for(const h of ['Konto','Gilden','Registriert','Zuletzt angemeldet',''])head.append(el('th','',h));t.append(add(el('thead'),head));
  const body=el('tbody');
  for(const a of r.accounts){const tr=el('tr');const actions=el('td');
    const who=add(el('td'),el('strong','',a.display_name),...(a.locked?[el('span','badge badge-bad','gesperrt')]:[]),...(a.operator?[el('span','badge badge-ok','Betreiber')]:[]),
      el('div','muted',a.pending?'Registrierung noch nicht abgeschlossen':a.email),...(a.characters?[el('div','muted','Charaktere: '+a.characters)]:[]));
    if(!a.operator){
      const lk=el('button','secondary button-sm',a.locked?'Entsperren':'Sperren');
      lk.onclick=async()=>{if(!a.locked&&!confirm(`Konto ${a.display_name} sperren? Es kann sich dann nicht mehr anmelden.`))return;
        try{await api('/operator/accounts/'+a.id+'/lock',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({locked:!a.locked})});notice(a.locked?'Konto entsperrt.':'Konto gesperrt.');loadAccounts();}catch(err){notice(err.message,true);}};
      actions.append(lk);}
    if(!a.operator&&!a.pending){
      const reset=async send=>{if(send&&!confirm(`Link zum Zurücksetzen an ${a.email} schicken?`))return;
        try{const x=await api('/operator/accounts/'+a.id+'/reset',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({send})});
          if(x.sent){notice('Link per E-Mail verschickt.');return;}
          const box=$('acLink');box.classList.remove('hidden');box.replaceChildren(el('strong','',`Link für ${a.display_name} (24 Stunden gültig, nur einmal nutzbar):`),el('code','',x.link));
          const cp=el('button','button-sm','Kopieren');cp.onclick=()=>navigator.clipboard.writeText(x.link).then(()=>notice('Kopiert.'));box.append(cp);box.scrollIntoView({block:'center'});}
        catch(err){notice(err.message==='MAIL_NOT_POSSIBLE'?'E-Mail geht hier nicht (kein E-Mail-Versand eingerichtet). Nimm „Reset-Link anzeigen“.':err.message==='MAIL_FAILED'?'Versand fehlgeschlagen. E-Mail-Einstellungen prüfen.':err.message,true);}};
      const rm=el('button','secondary button-sm','Reset-Link per E-Mail');rm.onclick=()=>reset(true);
      const rl=el('button','secondary button-sm','Reset-Link anzeigen');rl.onclick=()=>reset(false);
      actions.append(rm,rl);}
    tr.append(who,el('td','',a.guilds?a.guilds.replace(/\((admin|bank_manager|officer|member)\)/g,(_,r)=>'('+roleText(r)+')'):'–'),el('td','',new Date(a.created_at*1000).toLocaleDateString()),el('td','',a.last_login?new Date(a.last_login*1000).toLocaleDateString():'–'),actions);body.append(tr);}
  t.append(body);$('operatorAccounts').replaceChildren(r.accounts.length?t:el('p','empty-state','Kein Konto passt zur Suche.'));
  $('acPage').textContent=`Seite ${state.acPage+1} von ${pages}`;$('acPrev').disabled=state.acPage===0;$('acNext').disabled=state.acPage>=pages-1;
}
$('acSearch').oninput=()=>{clearTimeout(acTimer);acTimer=setTimeout(()=>{state.acPage=0;loadAccounts().catch(e=>notice(e.message,true));},300);};
$('acPrev').onclick=()=>{state.acPage--;loadAccounts().catch(e=>notice(e.message,true));};$('acNext').onclick=()=>{state.acPage++;loadAccounts().catch(e=>notice(e.message,true));};
$('opPrev').onclick=()=>{state.opPage--;renderOperatorGuilds();};$('opNext').onclick=()=>{state.opPage++;renderOperatorGuilds();};
$('operatorSettings').onsubmit=async e=>{e.preventDefault();try{await api('/operator/settings',{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({guilds_per_account:Number($('opGuildLimit').value),self_signup:$('opSelfSignup').checked?1:0,signups_per_day:Number($('opSignupsPerDay').value)})});notice('Gespeichert.');}catch(err){notice(err.message==='INVALID_SETTING'?'Bitte eine Zahl von 0 bis 50.':err.message,true);}};
let searchTimer;$('searchInput').addEventListener('input',()=>{state.itemPage=1;state.categoryKey='all';state.inventoryFilter='all';clearTimeout(searchTimer);searchTimer=setTimeout(()=>loadItems().catch(e=>notice(e.message,true)),280);});
$('checkoutForm').addEventListener('submit',submitOrder);
$('prevItems').onclick=()=>{if(state.itemPage>1){state.itemPage--;loadItems().catch(e=>notice(e.message,true));}};
$('nextItems').onclick=()=>{if(state.hasNextItems){state.itemPage++;loadItems().catch(e=>notice(e.message,true));}};
$('clearInventorySearch').onclick=()=>{$('searchInput').value='';state.itemPage=1;state.categoryKey='all';state.inventoryFilter='all';loadItems().catch(e=>notice(e.message,true));$('searchInput').focus();};
$('refreshOrders').onclick=()=>loadOrders().catch(e=>notice(e.message,true));
$('refreshNotifications').onclick=()=>loadNotifications().catch(e=>notice(e.message,true));
$('importForm').addEventListener('submit',importFile);
$('createToken').onclick=()=>createToken().catch(e=>notice(e.message,true));
$('createOrderToken').onclick=()=>createOrderToken().catch(e=>notice(e.message,true));
$('createReleaseToken').onclick=()=>createReleaseToken().catch(e=>notice(e.message,true));
// Light polling only while tab is visible, maximum once per 20 seconds. No open socket required.
setInterval(()=>{if(!state.guild||document.hidden)return;
  if(state.tab==='orders'||state.tab==='admin')loadOrders().catch(()=>{});
  if(state.tab==='inventory')loadItems().catch(()=>{});
  if(state.tab==='notifications')loadNotifications().catch(()=>{});
},20000);

// Member functions: server-validated, guild-scoped; no HTML from users is injected.
async function loadPersonal(){
  if(!state.guild)return;
  const [fav,wish,tmp]=await Promise.all([api(path('favorites')),api(path('wishlist')),api(path('templates'))]);
  state.favorites=new Set(fav.favorites.map(x=>Number(x.stock_id)));
  state.wishlist=wish.wishlist;state.templates=tmp.templates;
  const r=$('favoriteList');r.replaceChildren();
  for(const item of fav.favorites){const row=el('div','row');row.append(el('strong','',item.name));const b=el('button','secondary button-sm','Entfernen');b.onclick=async()=>{await api(path('favorites/'+item.stock_id),{method:'DELETE'});await loadPersonal();renderItems();};row.append(b);r.append(row);}if(!r.children.length)r.append(el('p','muted','Noch keine Favoriten.'));
  const w=$('wishlistList');w.replaceChildren();
  for(const item of wish.wishlist){const row=el('div','row');row.append(el('strong','',item.name+' · '+item.desired_qty+' Stück'));const b=el('button','secondary button-sm','Entfernen');b.onclick=async()=>{await api(path('wishlist/'+item.stock_id),{method:'DELETE'});await loadPersonal();};row.append(b);w.append(row);}if(!w.children.length)w.append(el('p','muted','Keine Wunschmengen.'));
  const t=$('templateList');t.replaceChildren();for(const item of tmp.templates){const row=el('div','row');row.append(el('strong','',item.title));const use=el('button','','In Warenkorb');use.onclick=async()=>{
    let added=0;for(const line of item.lines){let match;try{const result=await api(path('items/'+line.stock_id));match=result.item;}catch(err){notice('Vorlagenitem #'+line.stock_id+' nicht mehr vorhanden.',true);continue;}
      state.cart.set(Number(line.stock_id),{id:Number(line.stock_id),name:match.name,quantity:line.quantity,max:1000000});added++;}
    state.pendingOrder=null;
    updateCartBadge();notice(added+' Positionen übernommen. Verfügbarkeit beim Absenden erneut geprüft.');setTab('cart');};
    const del=el('button','secondary button-sm','Löschen');del.onclick=async()=>{await api(path('templates/'+item.id),{method:'DELETE'});await loadPersonal();};row.append(use,del);t.append(row);}
  if(!t.children.length)t.append(el('p','muted','Noch keine Vorlagen.'));
}
$('refreshFavorites').onclick=()=>loadPersonal().catch(e=>notice(e.message,true));
$('saveTemplate').onclick=async()=>{if(!state.cart.size)return notice('Warenkorb ist leer.',true);const title=$('templateName').value.trim();try{await post(path('templates'),{title,lines:[...state.cart.values()].map(x=>({stock_id:x.id,quantity:x.quantity}))});$('templateName').value='';await loadPersonal();notice('Bestellvorlage gespeichert.');}catch(e){notice(e.message,true);}};
async function loadCharacters(){const result=await api(path('characters'));const r=$('characterList');r.replaceChildren();for(const c of result.characters)r.append(add(el('div','row'),el('strong','',c.name+' – '+c.realm),el('span','tag',c.verification_status)));if(!r.children.length)r.append(el('p','muted','Noch kein Charakter zugeordnet.'));}
$('characterForm').onsubmit=async e=>{e.preventDefault();try{await post(path('characters'),{name:$('characterName').value,realm:state.guild.realm});$('characterName').value='';await loadCharacters();notice('Charakter eingetragen – Verifizierung ausstehend.');}catch(err){notice(err.message,true);}};
const ROLE_INFO={member:'kann Bestand ansehen und bestellen',officer:'kann zusätzlich alle Aufträge sehen und genehmigen',bank_manager:'kann zusätzlich Inventur, Ausgabe und Nachkauf verwalten',admin:'darf alles, auch Mitglieder und System'};
async function loadMembers(){
  if(state.guild.role!=='admin')return;
  const [m,c]=await Promise.all([api(path('members')),api(path('characters'))]);
  const names=new Map(m.members.map(x=>[Number(x.user_id),x.display_name]));
  const open=c.characters.filter(ch=>ch.verification_status==='unverified');
  const todo=$('characterAdminList');todo.replaceChildren();$('memberTodo').classList.toggle('hidden',!open.length);
  for(const ch of open){const row=el('div','row member-todo');
    row.append(el('span','',`${names.get(Number(ch.user_id))||'Ein Mitglied'} möchte den Charakter „${ch.name}“ zuordnen.`));
    for(const [label,status,cls] of [['Bestätigen','verified',''],['Ablehnen','revoked','danger']]){const b=el('button','button-sm '+cls,label);b.type='button';
      b.onclick=async()=>{try{await post(path('characters/'+ch.id+'/review'),{status});await loadMembers();notice(status==='verified'?'Charakter bestätigt.':'Charakter abgelehnt.');}catch(e){notice(e.message,true);}};row.append(b);}
    todo.append(row);}
  const chars=new Map();for(const ch of c.characters){if(ch.verification_status==='revoked')continue;const k=Number(ch.user_id);if(!chars.has(k))chars.set(k,[]);chars.get(k).push(ch.name+(ch.verification_status==='verified'?' ✓':' (ungeprüft)'));}
  const r=$('memberList');r.replaceChildren();
  for(const member of m.members){const row=el('div','row member-row');
    const info=add(el('div'),el('strong','',member.display_name),el('div','muted',member.email+(chars.has(Number(member.user_id))?' · '+chars.get(Number(member.user_id)).join(', '):'')));
    const sel=el('select');for(const key of ['member','officer','bank_manager','admin']){const o=el('option','',roleText(key));o.value=key;o.selected=key===member.role;sel.append(o);}
    const status=el('select');for(const [key,label] of [['active','Aktiv'],['disabled','Gesperrt']]){const o=el('option','',label);o.value=key;o.selected=key===member.status;status.append(o);}
    const save=el('button','button-sm','Speichern');save.type='button';save.disabled=true;
    const self=Number(member.user_id)===Number(state.user);if(self){sel.disabled=true;status.disabled=true;save.title='Eigene Rechte kann man nicht selbst ändern.';}
    const changed=()=>{save.disabled=self||(sel.value===member.role&&status.value===member.status);};sel.onchange=changed;status.onchange=changed;
    save.onclick=async()=>{if(status.value==='disabled'&&!confirm(member.display_name+' sperren? Das Konto kann sich danach nicht mehr anmelden und der Companion wird abgewiesen.'))return;
      try{await api(path('members/'+member.user_id),{method:'PATCH',headers:{'Content-Type':'application/json'},body:JSON.stringify({role:sel.value,status:status.value})});await loadMembers();notice('Gespeichert.');}catch(err){notice(err.message,true);}};
    row.append(info,sel,status,save);r.append(row);}
}
$('inviteRole').onchange=()=>{$('inviteRoleInfo').textContent=roleText($('inviteRole').value)+' '+ROLE_INFO[$('inviteRole').value]+'.';};
$('issueInvite').onclick=async()=>{try{const r=await post(path('invitations'),{role:$('inviteRole').value});const out=$('inviteResult');out.classList.remove('hidden');
  const msg=`Hallo! Du bist zur Gildenbank von ${state.guild.name} eingeladen. Öffne ${location.origin}, klicke unter „Anmelden“ auf „Einladungscode bekommen?“ und gib diesen Code ein: ${r.invitation.token} (48 Stunden gültig).`;
  const box=el('textarea');box.rows=3;box.readOnly=true;box.value=msg;const copy=el('button','button-sm','Nachricht kopieren');copy.type='button';
  copy.onclick=async()=>{try{await navigator.clipboard.writeText(msg);copy.textContent='Kopiert ✓';}catch(_e){box.select();}};
  out.replaceChildren(el('strong','','Fertige Nachricht – z. B. per Discord-Privatnachricht schicken:'),box,copy);}catch(e){notice(e.message,true);}};
const ACTIVITY={
  'order.create':['order','📜',e=>`${e.actor||'Jemand'} hat Bestellung #${e.entity_id} aufgegeben`],
  'order.decide':['order','✔️',e=>`${e.actor||'Ein Verwalter'} hat Bestellung #${e.entity_id}${e.owner?' von '+e.owner:''} geprüft`],
  'order.fulfill':['order','📦',e=>`${e.actor||'Ein Verwalter'} hat Gegenstände aus Bestellung #${e.entity_id}${e.owner?' an '+e.owner:''} ausgegeben`],
  'order.deliver':['order','✉️',e=>`${e.actor||'Ein Verwalter'} hat Bestellung #${e.entity_id}${e.owner?' an '+e.owner:''} per Post verschickt`],
  'order.expired':['order','⌛',e=>`Bestellung #${e.entity_id}${e.owner?' von '+e.owner:''} ist abgelaufen`],
  'order.limit_approved':['order','✔️',e=>`${e.actor||'Ein Offizier'} hat Bestellung #${e.entity_id}${e.owner?' von '+e.owner:''} über dem Wochenlimit freigegeben`],
  'member.claim.redeemed':['people','🤝',e=>`${e.actor||'Jemand'} ist per Bestätigung im Spiel beigetreten`],
  'member.invite.joined':['people','🤝',e=>`${e.actor||'Jemand'} ist per Einladung beigetreten`],
  'operator.opened':['people','🛠️',e=>`${e.actor||'Der Betreiber'} hat die Gilde als Betreiber geöffnet`],
  'operator.locked':['people','🔒',e=>`${e.actor||'Der Betreiber'} hat die Gilde gesperrt`],
  'operator.unlocked':['people','🔓',e=>`${e.actor||'Der Betreiber'} hat die Gilde entsperrt`],
  'account.signup':['people','✨',e=>`${e.actor||'Jemand'} hat die Gilde selbst bei Banklord angemeldet`],
  'guild.order_rules':['people','📋',e=>`${e.actor||'Ein Admin'} hat die Bestellregeln geändert`],
  'order.cancel':['order','✖️',e=>`${e.actor||'Jemand'} hat Bestellung #${e.entity_id}${e.owner&&e.owner!==e.actor?' von '+e.owner:''} storniert`],
  'scan.staged':['scan','🔍',e=>`Neuer Bankscan #${e.entity_id} hochgeladen${e.actor?' von '+e.actor:''}`],
  'scan.manually_confirmed':['scan','✅',e=>`${e.actor||'Ein Verwalter'} hat Bankscan #${e.entity_id} freigegeben${changes(e)}`],
  'scan.automatically_reconciled':['scan','⚙️',e=>`Bankscan #${e.entity_id} automatisch übernommen${changes(e)}`],
  'scan.retention_pruned':['scan','🧹',()=>'Alte Bankscans aufgeräumt (die letzten 5 bleiben)'],
  'scan.automation.enabled':['scan','⚙️',e=>`${e.actor||'Admin'} hat die automatische Scan-Freigabe eingeschaltet`],
  'scan.automation.disabled':['scan','⚙️',e=>`${e.actor||'Admin'} hat die automatische Scan-Freigabe ausgeschaltet`],
  'peer.drafts.staged':['order','✉️',()=>'Bestellentwürfe aus dem Spiel eingegangen'],
  'bridge.token.created':['people','🔑',e=>`${e.actor||'Jemand'} hat einen Companion-Verbindungscode erzeugt`],
  'bridge.token.revoked':['people','🔒',e=>`${e.actor||'Jemand'} hat einen Companion-Verbindungscode gesperrt`],
  'character.review':['people','🛡️',e=>`${e.actor||'Ein Verwalter'} hat einen Charakter geprüft`],
  'membership.change':['people','👥',e=>`${e.actor||'Ein Admin'} hat die Rechte eines Mitglieds geändert`],
  'restock.configure':['scan','📈',e=>`${e.actor||'Ein Verwalter'} hat einen Mindestbestand festgelegt`],
};
function changes(e){try{const d=JSON.parse(e.details_json||'{}');return Number.isInteger(d.changed_stocks)?` (${d.changed_stocks} Mengen geändert)`:'';}catch(_e){return '';}}
function dayLabel(utc){const d=new Date(String(utc).replace(' ','T')+'Z');const t=new Date();t.setHours(0,0,0,0);const diff=Math.round((t-new Date(d.getFullYear(),d.getMonth(),d.getDate()))/86400000);
  return diff===0?'Heute':diff===1?'Gestern':d.toLocaleDateString(webLocale()==='enUS'?'en-US':'de-DE',{weekday:'long',day:'2-digit',month:'2-digit'});}
function ledgerText(x){const n=Number(x.physical_delta),r=Number(x.reserved_delta);const parts=[];
  if(x.event_type==='fulfill')parts.push(`${Math.abs(n)} ausgegeben`);
  else if(x.event_type==='scan_reconcile')parts.push(`${n>0?'+':'−'}${Math.abs(n)} laut Bankscan`);
  else if(x.event_type==='manual_adjust')parts.push(`${n>0?'+':'−'}${Math.abs(n)} von Hand korrigiert`);
  if(x.event_type==='reserve')parts.push(`${Math.abs(r)} für eine Bestellung reserviert`);
  if(x.event_type==='release')parts.push(`${Math.abs(r)} Reservierung aufgehoben`);
  return `${x.name}: ${parts.join(', ')||x.event_type}`;}
let activityCache=[];
function renderActivity(){
  const filter=state.activityFilter||'all';const list=$('activityList');list.replaceChildren();let lastDay='';
  for(const e of activityCache){const [group,icon,text]=ACTIVITY[e.action]||['other','•',()=>e.action];if(filter!=='all'&&group!==filter)continue;
    const day=dayLabel(e.created_at);if(day!==lastDay){list.append(el('h4','timeline-day',day));lastDay=day;}
    const row=el('div','timeline-row');row.append(el('span','timeline-icon',icon),el('span','timeline-text',text(e)),el('span','timeline-time',when(e.created_at).replace(/^(heute|gestern) /,'')));list.append(row);}
  if(!list.children.length)list.append(el('p','empty-state','Für diesen Filter gibt es noch keine Einträge.'));
}
async function loadActivity(){
  const [dashboard,activity]=await Promise.all([api(path('dashboard')),api(path('activity'))]);
  const count=s=>dashboard.orders.filter(g=>s.includes(g.status)).reduce((a,g)=>a+Number(g.total),0);
  const root=$('dashboardSummary');root.replaceChildren();
  for(const [value,label] of [[dashboard.stock.items,'Gegenstandsarten'],[qty(dashboard.stock.physical),'Stück auf Lager'],[qty(dashboard.stock.reserved),'davon reserviert'],
    [count(['submitted']),'Bestellungen zu prüfen'],[count(['reserved','partial','partially_fulfilled']),'warten auf Ausgabe'],[count(['fulfilled']),'erledigt']])
    root.append(add(el('div','stat'),el('strong','',String(value)),el('span','',label)));
  activityCache=activity.events;renderActivity();
  const ledger=$('stockLedger');ledger.replaceChildren();
  if(manager()){const journal=await api(path('ledger'));
    for(const x of journal.entries)ledger.append(add(el('div','row'),el('span','',ledgerText(x)),el('span','muted',` · ${x.actor_name||'System'} · ${when(x.created_at)}`)));
    if(!ledger.children.length)ledger.append(el('p','muted','Noch keine Bestandsbewegungen.'));
  }else ledger.append(el('p','muted','Nur für Bankverwalter sichtbar.'));
}
$('registerForm').onsubmit=async e=>{e.preventDefault();try{const r=await post('/register',{invitation:$('registerCode').value,email:$('registerEmail').value,display_name:$('registerName').value,password:$('registerPass').value});state.csrf=r.csrf;$('registerPass').value='';await initialize();notice('Konto eingerichtet.');}catch(err){notice(err.message==='EMAIL_ALREADY_REGISTERED'?'Du hast schon ein Konto. Melde dich an und löse den Code unter „Mehr → Konto & Gilden“ mit „Einladung einlösen“ ein.':err.message==='INVITE_EXPIRED_OR_USED'?'Der Einladungscode ist abgelaufen oder schon benutzt. Bitte um einen neuen.':'Registrierung: '+err.message,true);}};
// Self sign-up of a guild leader: account + guild in one step (operator switch).
for(const [key,info] of Object.entries(GAME)){const o=el('option','',info[0]);o.value=key;$('signupFlavor').append(o);}
function syncSignupRealm(){const forever=$('signupFlavor').value==='forever';$('signupRealmLabel').classList.toggle('hidden',forever);$('signupRealm').required=!forever;}
$('signupFlavor').onchange=syncSignupRealm;syncSignupRealm();
$('signupForm').onsubmit=async e=>{e.preventDefault();
  const forever=$('signupFlavor').value==='forever';
  try{const r=await post('/signup',{guild_name:$('signupGuild').value.trim(),wow_flavor:$('signupFlavor').value,realm:forever?'':$('signupRealm').value.trim(),region:$('signupRegion').value,
      display_name:$('signupName').value.trim(),email:$('signupEmail').value.trim(),password:$('signupPass').value});
    state.csrf=r.csrf;$('signupPass').value='';await initialize();setTab('account');
    $('newGuildPanel').classList.remove('hidden');$('newGuildForm').classList.add('hidden');$('newGuildNext').classList.remove('hidden');
    notice(`Willkommen! Deine Gilde ${r.guild.name} ist angelegt. Die nächsten Schritte stehen unter „Konto & Gilden“.`);}
  catch(err){const m={EMAIL_ALREADY_REGISTERED:'Mit dieser E-Mail gibt es schon ein Konto. Melde dich an und lege die Gilde unter „Mehr → Konto & Gilden“ an.',
      GUILD_EXISTS:'Diese Gilde gibt es hier schon. Bitte einen Admin dieser Gilde um eine Einladung.',INVALID_GUILD:'Bitte Gildenname und Realm prüfen (mindestens 2 Zeichen).',
      INVALID_REGISTRATION:'Bitte Anzeigename, E-Mail und Passwort prüfen (mindestens 14 Zeichen).',SIGNUP_CLOSED:'Neue Gilden können sich hier gerade nicht selbst anmelden.',
      SIGNUP_DAILY_LIMIT:'Heute haben sich schon sehr viele Gilden angemeldet. Bitte versuche es morgen noch einmal.',REGISTRATION_RATE_LIMIT:'Zu viele Versuche. Bitte in einer Stunde noch einmal.'};
    notice(m[err.message]||err.message,true);}};
// Forgot password: link by e-mail; the page opens with #reset=<token>.
function resetToken(){const m=location.hash.match(/^#reset=(bpr1_[a-f0-9]{64})$/);return m?m[1]:null;}
function loginTab(t){document.querySelectorAll('[data-login-tab]').forEach(b=>{const on=b.dataset.loginTab===t;b.classList.toggle('active',on);b.setAttribute('aria-selected',String(on));});document.querySelectorAll('[data-login-pane]').forEach(p=>p.classList.toggle('hidden',p.dataset.loginPane!==t));}
document.querySelectorAll('[data-login-tab]').forEach(b=>b.addEventListener('click',()=>loginTab(b.dataset.loginTab)));
function showResetForm(){const t=resetToken();if(t)loginTab('login');$('resetForm').classList.toggle('hidden',!t);if(t)$('resetForm').scrollIntoView({block:'center'});}
$('forgotForm').onsubmit=async e=>{e.preventDefault();
  try{await post('/password/forgot',{email:$('forgotEmail').value.trim(),lang:webLocale().startsWith('en')?'en':'de'});
    notice('Wenn es zu dieser E-Mail ein Konto gibt, ist jetzt ein Link unterwegs. Schau auch im Spam-Ordner nach.');$('forgotBox').open=false;}
  catch(err){notice(err.message==='MAIL_UNAVAILABLE'?'Der E-Mail-Versand klappt gerade nicht. Bitte später noch einmal oder den Betreiber fragen.':err.message==='TOO_MANY_ATTEMPTS'?'Zu viele Versuche. Bitte in einer Stunde noch einmal.':'Bitte eine gültige E-Mail eingeben.',true);}};
$('resetForm').onsubmit=async e=>{e.preventDefault();
  try{const r=await post('/password/reset',{token:resetToken(),password:$('resetPass').value});state.csrf=r.csrf;$('resetPass').value='';
    history.replaceState(null,'',location.pathname);await initialize();notice('Neues Passwort gespeichert. Du bist angemeldet.');}
  catch(err){notice(err.message==='RESET_INVALID'?'Der Link ist abgelaufen oder wurde schon benutzt. Fordere unter „Passwort vergessen?“ einen neuen an.':err.message==='WEAK_PASSWORD'?'Das Passwort braucht mindestens 14 Zeichen.':err.message,true);}};
// Operator: SMTP account for the website's e-mails. The password is write-only.
async function loadMailSettings(){const m=(await api('/operator/mail')).mail;
  $('mailHost').value=m.host;$('mailPort').value=String(m.port);$('mailUser').value=m.user;$('mailFrom').value=m.from;$('mailFromName').value=m.from_name;$('mailPass').value='';
  $('mailStatus').textContent=m.ready?'✓ Eingerichtet. Links in E-Mails führen zu '+m.site_url:'Noch nicht eingerichtet – „Passwort vergessen?“ ist ausgeblendet.';}
$('mailSettings').onsubmit=async e=>{e.preventDefault();
  try{await api('/operator/mail',{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({host:$('mailHost').value.trim(),port:Number($('mailPort').value),user:$('mailUser').value.trim(),
      password:$('mailPass').value,from:$('mailFrom').value.trim(),from_name:$('mailFromName').value.trim()})});await loadMailSettings();notice('E-Mail-Einstellungen gespeichert. Jetzt „Test-E-Mail an mich“ klicken.');}
  catch(err){notice(err.message==='INVALID_MAIL_SETTINGS'?'Bitte Server, Benutzer und Absender prüfen.':err.message==='MAIL_KEY_UNAVAILABLE'?'Der Ordner private/ ist nicht beschreibbar – das Passwort kann nicht sicher gespeichert werden.':err.message,true);}};
$('mailTest').onclick=async()=>{try{await api('/operator/mail/test',{method:'POST'});notice('Test-E-Mail verschickt – schau in dein Postfach.');}
  catch(err){notice(err.message==='MAIL_NOT_CONFIGURED'?'Erst speichern (mit Passwort).':mailProblem(err.detail),true);}};
// What went wrong with the test e-mail, in plain words (stage + SMTP code from the server).
function mailProblem(d){const [stage,code]=String(d||'').split(':');
  const t={connect:'Der Mailserver ist von der Website aus nicht erreichbar. Server und Port prüfen – oder der Webspace sperrt ausgehende Verbindungen auf diesem Port (dann 587 probieren).',
    tls:'Die verschlüsselte Verbindung klappt nicht (Zertifikat oder TLS). Den anderen Port probieren (465 oder 587).',
    greeting:'Der Mailserver antwortet nicht wie erwartet.',ehlo:'Der Mailserver lehnt die Begrüßung ab.',starttls:'Der Mailserver bietet auf diesem Port kein STARTTLS an – Port 465 probieren.',
    auth:'Anmeldung am Mailserver abgelehnt: Benutzer oder Passwort stimmen nicht. Passwort neu eintragen und speichern.',
    from:'Der Mailserver lehnt die Absender-Adresse ab. Sie muss zum Postfach passen (meist gleich dem Benutzer).',
    rcpt:'Der Mailserver lehnt den Empfänger ab (deine eigene Konto-E-Mail).',data:'Der Mailserver hat die E-Mail nicht angenommen.'}[stage];
  return (t||'Versand fehlgeschlagen.')+(d?` (Code: ${d})`:'');}
$('joinGuildForm').onsubmit=async e=>{e.preventDefault();try{const r=await post('/invitations/redeem',{invitation:$('joinGuildCode').value.trim()});$('joinGuildCode').value='';$('joinGuildPanel').classList.add('hidden');await initialize();notice(`Du bist jetzt auch in der Gilde ${r.guild.name}. Oben kannst du zwischen deinen Gilden wechseln.`);}catch(err){notice(err.message==='ALREADY_MEMBER'?'Du bist schon Mitglied dieser Gilde.':err.message==='MEMBERSHIP_DISABLED'?'Dein Zugang zu dieser Gilde ist gesperrt. Bitte wende dich an den Admin der Gilde.':err.message==='INVITE_EXPIRED_OR_USED'?'Der Einladungscode ist abgelaufen oder schon benutzt. Bitte um einen neuen.':err.message,true);}};
// Text-only addon cart transfer, never authoritative. Matches exact WoW item variation.
function parseAddonTransfer(input){
  if(input.length>20000||!input.startsWith('BL1|'))throw Error('Übertragungscode ungültig');
  const chunks=input.slice(4).split('|');if(chunks.length<1||chunks.length>50)throw Error('Zu viele Positionen');
  const output=[];for(const chunk of chunks){const match=chunk.match(/^(\d{1,10}),(\d{1,7}),(item:[0-9:\-]{1,150})$/);if(!match)throw Error('Fehlerhafter Code');const id=Number(match[1]),quantity=Number(match[2]);if(!Number.isSafeInteger(id)||!Number.isSafeInteger(quantity)||quantity<1||quantity>1000000)throw Error('Ungültige Mengen');output.push({id,quantity,variant:match[3]});}return output;
}
$('importAddonCart').onclick=async()=>{try{const transfer=parseAddonTransfer($('addonTransfer').value.trim());let count=0;for(const part of transfer){const resp=await api(path('items')+'?q='+part.id);const same=resp.items.filter(x=>Number(x.wow_item_id)===part.id);const exact=same.filter(x=>x.variant_key===part.variant);const matches=exact.length?exact:same;if(matches.length!==1)throw Error('Item/Variante '+part.id+' ist auf dem Server nicht eindeutig vorhanden');const item=matches[0];/* Unverified requests remain pending approval. */state.cart.set(Number(item.stock_id),{id:Number(item.stock_id),name:item.name,quantity:part.quantity,max:1000000});state.pendingOrder=null;count++;}updateCartBadge();renderCart();notice(count+' Positionen in den Web-Warenkorb übernommen. Bitte vor Bestellung prüfen.');}catch(err){notice(err.message,true);}};

initialize().then(()=>{if(manager())loadTokens().catch(()=>{});}).catch(err=>{if(!state.user)$('loginPage').classList.remove('hidden');notice('Server derzeit nicht bereit: '+err.message,true);});

// Extended bank management: manual worklists only; every mutation server-authorized.
let restockOptions=new Map();
async function loadProcurement(){
  if(!manager())return;
  const [restock,manifest]=await Promise.all([api(path('procurement/rules')),api(path('fulfillment/manifest'))]);
  restockOptions=new Map(restock.options.map(o=>[o.name,o]));const dl=$('restockOptions');dl.replaceChildren();
  for(const o of restock.options){const opt=el('option');opt.value=o.name;dl.append(opt);}
  const rules=[...restock.rules].sort((a,b)=>({shortage:0,unverified:1,ok:2}[a.status]-{shortage:0,unverified:1,ok:2}[b.status])||a.name.localeCompare(b.name));
  const short=rules.filter(x=>x.status==='shortage');restockShort=short;
  const sum=$('restockSummary');sum.replaceChildren();
  for(const [v,l] of [[short.length,'Gegenstände fehlen'],[qty(short.reduce((a,x)=>a+Number(x.missing_qty||0),0)),'Stück nachkaufen'],[rules.length-short.length,'ausreichend oder unklar']])sum.append(add(el('div','stat'),el('strong','',String(v)),el('span','',l)));
  const r=$('restockList');r.replaceChildren();
  for(const rule of rules){
    const avail=Number(rule.physical_qty)-Number(rule.reserved_qty);
    const kind=rule.status==='shortage'?['badge-bad',`${qty(rule.missing_qty)} nachkaufen`]:rule.status==='ok'?['badge-ok','Genug da']:['badge-wait','Noch nicht gezählt'];
    const line=el('div','row restock-row');
    line.append(add(el('div'),el('strong','',rule.name),el('div','muted',`${qty(avail)} verfügbar${Number(rule.reserved_qty)?' ('+qty(rule.reserved_qty)+' reserviert)':''} · mindestens ${qty(rule.minimum_qty)}, auffüllen auf ${qty(rule.target_qty)}${rule.observed_at?' · Stand '+when(rule.observed_at):''}`)),el('span','badge '+kind[0],kind[1]));
    const edit=el('button','secondary button-sm','Ändern');edit.type='button';
    edit.onclick=()=>{$('restockItem').value=rule.name;$('restockStockId').value=rule.stock_id;$('restockMin').value=rule.minimum_qty;$('restockTarget').value=rule.target_qty;$('restockItem').scrollIntoView({behavior:'smooth',block:'center'});$('restockMin').focus();};
    line.append(edit);
    if(rule.status==='shortage'){const ask=el('button','secondary button-sm','Als Gesuch');ask.type='button';ask.title='Die Gilde bitten, die fehlende Menge zu farmen';
      ask.onclick=()=>wantedDo(async()=>{await post(path('wanted'),{item:rule.name,item_id:Number(rule.wow_item_id),quantity:Math.min(100000,Number(rule.missing_qty)),for_bank:true});await loadWanted();},'Gesuch der Gildenbank eingetragen.');line.append(ask);}
    r.append(line);
  }
  if(!r.children.length)r.append(el('p','empty-state','Noch kein Mindestbestand festgelegt. Oben einen Gegenstand auswählen und Mengen eintragen.'));
  // Empty list: the form comes first, so a new bank manager sees where to start.
  const need=$('restockNeedPanel'),form=$('restockFormPanel');
  if(need&&form){if(!rules.length)need.before(form);else form.before(need);}
  sum.classList.toggle('hidden',!rules.length);
  const f=$('fulfillmentManifest');f.replaceChildren();const byMember=new Map();
  for(const item of manifest.manifest){if(!byMember.has(item.display_name))byMember.set(item.display_name,[]);byMember.get(item.display_name).push(item);}
  for(const [name,items] of byMember)f.append(add(el('div','row'),el('strong','',name+': '),el('span','',items.map(i=>`${qty(i.to_issue)}× ${i.name} (#${i.order_id})`).join(' · '))));
  if(!f.children.length)f.append(el('p','muted','Gerade ist nichts zu übergeben.'));
}
$('restockItem').addEventListener('input',()=>{const o=restockOptions.get($('restockItem').value);$('restockStockId').value=o?o.id:'';});
$('restockForm').onsubmit=async e=>{
  e.preventDefault();
  const stock=Number($('restockStockId').value),minimum=Number($('restockMin').value),target=Number($('restockTarget').value);
  if(!stock){notice('Bitte einen Gegenstand aus der Vorschlagsliste wählen.',true);return;}
  if(!Number.isSafeInteger(stock)||stock<1||!Number.isSafeInteger(minimum)||minimum<0||!Number.isSafeInteger(target)||target<minimum||target>1000000){notice('Mindestbestand und Ziel prüfen.',true);return;}
  try{await api(path('procurement/rules/'+stock),{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({minimum,target})});await loadProcurement();notice('Mindestbestand gespeichert.');}
  catch(err){notice(err.message,true);}
};
// Shopping list strings for the auction house addons. Only rows that are short.
let restockShort=[];
function auctionatorList(rows){return 'Banklord Nachkauf^'+rows.map(r=>`"${String(r.name).replace(/[\^";]/g,'')}";;0;0;0;0;0;0;0;0;;#;;${Number(r.missing_qty)}`).join('^');}
function tsmList(rows){return rows.map(r=>'i:'+Number(r.wow_item_id)).join(',');}
async function copyText(text,label){
  if(!text){notice('Gerade fehlt nichts.',true);return;}
  try{await navigator.clipboard.writeText(text);notice(label+' kopiert.');}catch(e){prompt(label+' (Strg+C):',text);}
}
$('copyAuctionator').onclick=()=>copyText(restockShort.length?auctionatorList(restockShort):'','Auctionator-Liste');
$('copyTsm').onclick=()=>copyText(tsmList(restockShort),'TSM-Liste');
$('downloadProcurement').onclick=async()=>{
  try{
    const r=await fetch('/api/v1'+path('procurement/export.csv'),{credentials:'same-origin',cache:'no-store'});
    if(!r.ok)throw Error('CSV-Ausgabe: '+r.status);
    const blob=await r.blob(),url=URL.createObjectURL(blob),a=document.createElement('a');
    a.href=url;a.download='bl-nachbeschaffung.csv';document.body.append(a);a.click();a.remove();URL.revokeObjectURL(url);
  }catch(err){notice(err.message,true);}
};

// Addon whispers are NEVER authoritative. Admin sees only unverified drafts.
async function loadPeerDrafts(){
 if(!manager())return;
 const data=await api(path('peer-drafts'));
 const root=$('peerDraftList');root.replaceChildren();
 if(!data.drafts.length){root.append(el('p','muted','Noch keine übertragenen Ingame-Entwürfe.'));return;}
 for(const row of data.drafts){
  const box=el('div','panel');
  box.append(el('strong','',row.sender+' · '+when(row.received_at)+' · ungeprüfter Entwurf'));
  const area=el('textarea');area.value=row.transfer_code;area.readOnly=true;area.rows=2;area.setAttribute('aria-label','Nicht bestätigter Warenkorb-Transfercode');
  box.append(area,el('p','muted','Nicht als Bestellauftrag freigegeben. Absender nur nach separater Anmeldung/Prüfung zuordnen.'));
  root.append(box);
 }
}
$('refreshPeerDrafts').onclick=()=>loadPeerDrafts().catch(e=>notice(e.message,true));

// Changing UI locale invalidates all item visuals because tooltips are locale-keyed.
document.addEventListener('banklord:language-changed',()=>{
 state.appearances.clear();state.appearanceRequests.clear();appearanceLoading.queue=[];appearanceLoading.queued.clear();
 hideTooltip();if(state.guild)renderItems();
});
document.addEventListener('DOMContentLoaded',()=>{
 const s=$('languagePicker');if(!s)return;
 s.value=webLocale();s.addEventListener('change',()=>window.BLLang?.set(s.value));
});

// Display only informational release metadata, never make authorization decisions
// or install unverified files from JavaScript. Real signature validation belongs
// to the separate Windows Updater. Web upgrades remain admin+password protected.
document.getElementById('checkUpdateFeed')?.addEventListener('click',async()=>{
 const target=$('updateFeedStatus');target.textContent='Updatekanal wird abgefragt …';
 try{
  const response=await fetch('/updates/preview/manifest.json',{credentials:'omit',cache:'no-store'});
  if(!response.ok)throw Error('HTTP '+response.status);
  const data=await response.json();
  if(typeof data?.payload!=='string'||typeof data?.signature!=='string'||data.payload.length>20000)throw Error('Ungültiges Veröffentlichungsformat');
  const payload=JSON.parse(atob(data.payload));
  const safe=v=>typeof v==='string'&&v.length<=90?v:'unbekannt';
  target.textContent='Kanal: '+safe(payload.channel)+'\nClient: '+safe(payload.client)+'\nAddon: '+safe(payload.addon?.version)+'\nCompanion: '+safe(payload.companion?.version)+'\nManifest gefunden – kryptografische Prüfung erfolgt ausschließlich im Windows-Updater.';
 }catch(e){target.textContent='Updatekanal nicht abrufbar: '+e.message;}
});

// Browser stock view is a server snapshot, not live bank data. Refresh while
// visible so new auto-reconciled scans appear without requiring F5.
setInterval(()=>{
 if(document.visibilityState!=='visible'||!state.guild)return;
 if(state.tab==='inventory')loadItems().catch(()=>{});
 else if(state.tab==='sync')loadImports().catch(()=>{});
},45000);

$('demoBtn').onclick=async()=>{const b=$('demoBtn');b.disabled=true;try{await post('/demo/start',{});location.reload();}catch(e){notice(e.message,true);b.disabled=false;}};
$('demoEndBtn').onclick=async()=>{try{await post('/logout',{});}finally{location.reload();}};

(()=>{const ua=navigator.userAgent||'';
  if(!/Windows/.test(ua)){$('windowsHint')?.classList.add('hidden');document.querySelectorAll('.js-win').forEach(e=>e.textContent='Datei öffnen und den Schritten folgen.');}
  for(const a of [$('downloadMain'),$('downloadStart')]){if(!a)continue;
    if(/Mac OS X|Macintosh/.test(ua)){a.href='/api/v1/download/setup?os=mac-arm64';a.textContent='⬇ Banklord für macOS herunterladen';}
    else if(/Linux/.test(ua)&&!/Android/.test(ua)){a.href='/api/v1/download/setup?os=linux-x64';a.textContent='⬇ Banklord für Linux herunterladen';}}})();

// ---- Help & feedback ------------------------------------------------------
const feedback={kind:null,inboxStatus:'new',inbox:false};
const feedbackKinds={bug:{title:'Fehler melden',icon:'🐞',area:'Wo tritt es auf?'},idea:{title:'Idee vorschlagen',icon:'💡',area:'Was betrifft es?'},language:{title:'Sprache anfragen',icon:'🌐',area:'Wo wird die Sprache gebraucht?'}};
const feedbackStatus={new:['Eingegangen','badge-wait'],seen:['Gesehen','badge-wait'],planned:['Geplant','badge-ok'],done:['Erledigt','badge-done'],rejected:['Abgelehnt','badge-bad'],duplicate:['Schon gemeldet','badge-done'],pending:['Wird gesendet','badge-wait']};
const feedbackErrors={FEEDBACK_TITLE_REQUIRED:'Bitte einen kurzen Titel angeben (mindestens 4 Zeichen).',FEEDBACK_TEXT_REQUIRED:'Bitte etwas genauer beschreiben (mindestens 10 Zeichen).',FEEDBACK_LANGUAGE_REQUIRED:'Bitte die gewünschte Sprache angeben.',INVALID_EMAIL:'Die E-Mail-Adresse ist ungültig.',FEEDBACK_RATE_LIMIT:'Zu viele Meldungen in kurzer Zeit. Bitte später erneut versuchen.',FEEDBACK_UNREACHABLE:'Das Banklord-Projekt ist gerade nicht erreichbar. Bitte später erneut versuchen.',FEEDBACK_DISABLED:'Meldungen sind auf dieser Website ausgeschaltet.'};
function feedbackBadge(status){const [text,cls]=feedbackStatus[status]||[status,'badge-wait'];return el('span','badge '+cls,text);}
function chooseFeedbackKind(kind){
  feedback.kind=kind;
  document.querySelectorAll('.feedback-kind').forEach(b=>b.classList.toggle('active',b.dataset.kind===kind));
  const form=$('feedbackForm');form.classList.remove('hidden');
  $('feedbackFormTitle').textContent=T(feedbackKinds[kind].title);$('feedbackAreaLabel').textContent=T(feedbackKinds[kind].area);
  form.querySelectorAll('[data-for]').forEach(x=>x.classList.toggle('hidden',!x.dataset.for.split(' ').includes(kind)));
  $('feedbackArea').value=kind==='bug'?'unknown':'addon';
  (kind==='language'?$('feedbackLanguage'):$('feedbackTitle')).focus();
}
function resetFeedbackForm(){
  $('feedbackForm').reset();$('feedbackForm').classList.add('hidden');feedback.kind=null;
  document.querySelectorAll('.feedback-kind').forEach(b=>b.classList.remove('active'));
}
async function submitFeedback(ev){
  ev.preventDefault();if(!feedback.kind||!state.guild)return;
  const k=feedback.kind;
  const body={kind:k,area:$('feedbackArea').value,contact:$('feedbackContact').value.trim(),meta:{lang:webLocale()}};
  if(k==='bug')Object.assign(body,{title:$('feedbackTitle').value,text:$('feedbackTextBug').value,steps:$('feedbackSteps').value,expected:$('feedbackExpected').value});
  if(k==='idea')Object.assign(body,{title:$('feedbackTitle').value,text:$('feedbackTextIdea').value});
  if(k==='language')Object.assign(body,{language:$('feedbackLanguage').value,help:$('feedbackHelp').value,text:$('feedbackTextLanguage').value});
  const button=$('feedbackSubmit');button.disabled=true;
  try{
    const r=await post(path('feedback'),body);
    resetFeedbackForm();
    notice(T('Danke! Deine Meldung ist angekommen.')+(r.report.number?' #'+r.report.number:''));
    await loadFeedback();
  }catch(e){notice(T(feedbackErrors[e.message]||e.message),true);}
  finally{button.disabled=false;}
}
async function loadFeedback(){
  if(!state.guild)return;
  const r=await api(path('feedback'));
  $('feedbackDisabled').classList.toggle('hidden',r.enabled!==false);
  $('feedbackKinds').classList.toggle('hidden',r.enabled===false);
  const root=$('feedbackMine');root.replaceChildren();
  if(!r.mine.length)root.append(el('p','muted','Du hast noch nichts gemeldet.'));
  for(const f of r.mine){
    const item=el('article','order-card2 feedback-item');
    const head=el('div','order-head');
    head.append(add(el('div'),el('strong','',(feedbackKinds[f.kind]?.icon||'')+' '+f.title)),feedbackBadge(f.status));
    const meta=el('div','muted');meta.append(el('span','',T(feedbackKinds[f.kind]?.title||f.kind)));
    if(f.number)meta.append(el('span','',' · #'+f.number));
    meta.append(el('span','',' · '+(f.source==='ingame'?T('aus dem Spiel'):T('von der Website'))));
    meta.append(el('span','',' · '+new Date(f.created_at*1000).toLocaleString(webLocale()==='enUS'?'en-US':'de-DE',{dateStyle:'medium',timeStyle:'short'})));
    item.append(head,meta);
    if(f.reply){const reply=el('div','feedback-reply');reply.append(el('strong','','Antwort: '),el('span','',f.reply));item.append(reply);}
    root.append(item);
  }
  feedback.inbox=!!r.inbox;
}
async function loadFeedbackInbox(){
  const q=feedback.inboxStatus?'?status='+encodeURIComponent(feedback.inboxStatus):'';
  const r=await api(path('feedback/inbox'+q));
  document.querySelectorAll('#feedbackInboxFilter .chip').forEach(c=>{
    c.classList.toggle('active',c.dataset.status===feedback.inboxStatus);
    const n=c.dataset.status?(r.counts[c.dataset.status]||0):Object.values(r.counts).reduce((a,b)=>a+b,0);
    let count=c.querySelector('.count');if(!count){count=el('span','count');c.append(count);}count.textContent=String(n);
  });
  const root=$('feedbackInbox');root.replaceChildren();
  if(!r.items.length)root.append(el('p','muted','Keine Meldungen in dieser Ansicht.'));
  const labels={steps:'Schritte',expected:'Erwartet',language:'Sprache',help:'Hilft beim Übersetzen'};
  const areas={addon:'Addon im Spiel',web:'Website',companion:'Companion',setup:'Setup oder Updates',unknown:'Weiß nicht'};
  for(const f of r.items){
    const item=el('article','order-card2 feedback-item');
    const head=el('div','order-head');
    head.append(add(el('div'),el('strong','',(feedbackKinds[f.kind]?.icon||'')+' #'+f.id+' '+f.title)),feedbackBadge(f.status));
    const meta=el('div','muted');
    meta.append(el('span','',feedbackKinds[f.kind]?.title||f.kind),el('span','',' · '+T(areas[f.details.area]||f.details.area||'')),el('span','',' · '+when(f.created_at)),el('span','',' · '+f.site));
    const versions=Object.entries(f.meta||{}).map(([k,v])=>k+' '+v).join(', ');
    if(versions)meta.append(el('span','',' · '+versions));
    item.append(head,meta,el('div','feedback-details',f.details.text||''));
    for(const [k,label] of Object.entries(labels)) if(f.details[k]){const d=el('div','feedback-details');d.append(el('strong','',T(label)+': '),el('span','',f.details[k]));item.append(d);}
    if(f.contact){const c=el('div','muted');c.append(el('span','','Kontakt: '),add(el('a','',f.contact)));c.querySelector('a').href='mailto:'+f.contact;item.append(c);}
    const form=el('form','feedback-answer');
    const sel=el('select');for(const [v,[t]] of Object.entries(feedbackStatus)) if(v!=='pending'){const o=el('option','',t);o.value=v;sel.append(o);}sel.value=f.status;
    const reply=el('textarea');reply.rows=2;reply.maxLength=1000;reply.value=f.reply||'';reply.placeholder=T('Antwort an die meldende Person (optional)');
    const save=el('button','button-sm','Speichern');save.type='submit';
    form.append(add(el('label','','Status'),sel),add(el('label','','Antwort'),reply),save);
    form.onsubmit=async ev=>{ev.preventDefault();save.disabled=true;try{await api(path('feedback/inbox/'+f.id),{method:'PATCH',headers:{'Content-Type':'application/json'},body:JSON.stringify({status:sel.value,reply:reply.value})});notice(T('Gespeichert.'));await loadFeedbackInbox();}catch(e){notice(e.message,true);}finally{save.disabled=false;}};
    item.append(form);root.append(item);
  }
}
document.querySelectorAll('.feedback-kind').forEach(b=>b.addEventListener('click',()=>chooseFeedbackKind(b.dataset.kind)));
$('feedbackForm').addEventListener('submit',submitFeedback);
$('feedbackCancel').addEventListener('click',resetFeedbackForm);
$('refreshFeedback').addEventListener('click',()=>loadFeedback().catch(e=>notice(e.message,true)));
document.querySelectorAll('#feedbackInboxFilter .chip').forEach(c=>c.addEventListener('click',()=>{feedback.inboxStatus=c.dataset.status;loadFeedbackInbox().catch(e=>notice(e.message,true));}));

// Game version of the guild (System view, admins). Locked once the guild has stock.
async function loadGameVersion(){
  const r=await api(path('game-version'));const sel=$('gameVersionSelect');sel.replaceChildren();
  for(const [key,info] of Object.entries(GAME)){const o=el('option','',info[0]);o.value=key;o.selected=key===r.wow_flavor;sel.append(o);}
  sel.disabled=r.locked;$('saveGameVersion').disabled=r.locked;
  $('gameVersionNote').textContent=r.locked?'Festgelegt, weil die Gilde schon Bestand hat. Für eine andere Spielversion unter „Konto & Gilden → Eigene Gilde anlegen“ eine weitere Gilde anlegen.':'Noch änderbar, solange die Gilde keinen Bestand hat.';
}
$('saveGameVersion').onclick=async()=>{
  try{const r=await api(path('game-version'),{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify({wow_flavor:$('gameVersionSelect').value})});
    state.guild.wow_flavor=r.wow_flavor;$('guildSub').textContent=`${state.guild.realm} · ${game()[0]} · ${roleText(state.guild.role)}`;
    await loadGameVersion();notice('Spielversion gespeichert.');}
  catch(e){notice(e.message==='GAME_VERSION_LOCKED'?'Die Gilde hat schon Bestand. Die Spielversion ist deshalb festgelegt.':e.message,true);}
};

// Gold amounts like in game: 1.234g 56s 78c (silver/copper only when not zero).
// Gold like in game: 1.661 (gold coin) 57 (silver coin) 61 (copper coin).
function coins(copper){const c=Math.max(0,Math.round(Number(copper)||0));const g=Math.floor(c/10000),si=Math.floor(c%10000/100),co=c%100;
  const out=el('span','coins');out.title=gold(c);
  const part=(n,k)=>{out.append(document.createTextNode(n),el('span','coin coin-'+k));};
  if(g)part(qty(g),'g');if(si)part(String(si),'s');if(co||(!g&&!si))part(String(co),'c');return out;}
function gold(copper){const c=Math.max(0,Math.round(Number(copper)||0));const g=Math.floor(c/10000),si=Math.floor(c%10000/100),co=c%100;
  return [g?qty(g)+'g':'',si?si+'s':'',co||(!g&&!si)?co+'c':''].filter(Boolean).join(' ');}
// Bank gold and estimated value for everyone (from the last bank visit of a bank manager).
function bankStats(){const b=state.bankSummary;if(!b)return[];const out=[];
  if(b.money)out.push(add(el('div','stat'),add(el('strong'),coins(b.money.copper)),el('span','','Gold in der Gildenbank')));
  if(b.stock_value&&b.stock_value.priced_items>0)out.push(add(el('div','stat'),add(el('strong'),'≈ ',coins(b.stock_value.copper)),el('span','','Marktwert der Gegenstände')));
  return out;}
async function loadBankSummary(){try{state.bankSummary=await api(path('bank-log/summary?days=30'));if(state.items)renderItems();}catch(_e){state.bankSummary=null;}}
const LEDGER_ACTION={deposit:['eingezahlt','in'],withdraw:['entnommen','out'],move:['verschoben',''],repair:['Reparatur','out'],withdrawForTab:['für Fach entnommen','out'],buyTab:['Fach gekauft','out'],depositSummary:['Einzahlung (gesammelt)','in']};
state.ledgerKind='';
async function loadLedger(){
  const player=$('ledgerPlayer').value.trim();
  const [sum,list]=await Promise.all([api(path('bank-log/summary?days='+(state.ledgerDays||30))),api(path('bank-log?days=90&kind='+encodeURIComponent(state.ledgerKind)+'&player='+encodeURIComponent(player)))]);
  state.bankSummary=sum;
  const stats=$('ledgerStats');stats.replaceChildren(
    add(el('div','stat'),add(el('strong'),sum.money?coins(sum.money.copper):'–'),el('span','',sum.money?'Gold in der Bank · Stand '+when(sum.money.observed_at):'Noch kein Goldstand erfasst')),
    add(el('div','stat'),add(el('strong'),...(sum.stock_value.priced_items?['≈ ',coins(sum.stock_value.copper)]:['–'])),el('span','',sum.stock_value.priced_items?'Marktwert von '+qty(sum.stock_value.priced_items)+' Gegenständen (TSM/Auctionator)':'Kein Marktwert: TSM oder Auctionator beim Bankverwalter nötig')),
    add(el('div','stat'),el('strong','',qty(list.entries.length)),el('span','','Einträge in der Liste')));
  const root=$('ledgerEntries');root.replaceChildren();
  for(const e of list.entries){const [text,dir]=LEDGER_ACTION[e.action]||[e.action,''];
    const what=e.kind==='money'?coins(e.quantity):qty(e.quantity)+'× '+(e.item_name||('Item '+e.wow_item_id));
    const where=e.kind==='item'?(e.action==='move'?' · Fach '+e.tab_no+' → '+e.tab_to:' · Fach '+e.tab_no):'';
    root.append(add(el('div','ledger-row'),el('span','muted',when(e.happened_at)),el('span','',e.player+' '+text+where),add(el('span','amount'+(dir?' amount-'+dir:'')),(dir==='in'?'+ ':dir==='out'?'− ':''),what)));}
  if(!list.entries.length)root.append(el('p','muted','Noch keine Einträge. Sie erscheinen, sobald ein Bankverwalter mit Banklord 0.13 oder neuer die Gildenbank öffnet und danach /reload macht.'));
  const top=$('ledgerTop');top.replaceChildren();
  for(const t of sum.top_items||[]){const left=t.days_left===null?'':t.stock===0?'Vorrat leer':t.days_left<1?'reicht keinen Tag mehr':t.days_left>=365?'reicht über ein Jahr':`reicht noch etwa ${t.days_left} Tag(e)`;
    top.append(add(el('div','row restock-row'),add(el('div'),el('strong','',t.name||('Item '+t.item_id)),el('div','muted',`${qty(t.out)} entnommen · ${qty(t.in)} eingelagert · ${qty(t.stock)} vorrätig`)),left?el('span','badge '+(t.days_left<7?'badge-bad':t.days_left<30?'badge-wait':'badge-ok'),left):''));}
  if(!top.children.length)top.append(el('p','muted','In diesem Zeitraum wurde nichts entnommen.'));
  const people=$('ledgerPlayers');people.replaceChildren();
  for(const p of sum.players){const parts=[];const sep=()=>{if(parts.length)parts.push(' · ');};
    if(p.gold_in){sep();parts.push(add(el('span','amount-in'),'+ ',coins(p.gold_in)));}
    if(p.gold_out){sep();parts.push(add(el('span','amount-out'),'− ',coins(p.gold_out)));}
    if(p.items_in){sep();parts.push(el('span','amount-in','+'+qty(p.items_in)+' Stück'));}
    if(p.items_out){sep();parts.push(el('span','amount-out','−'+qty(p.items_out)+' Stück'));}
    people.append(add(el('div','ledger-row'),el('strong','',p.player),el('span','muted',''),add(el('span','amount'),...parts)));}
  if(!sum.players.length)people.append(el('p','muted','Noch keine Beiträge erfasst.'));
}
$('ledgerFilter').addEventListener('click',e=>{const b=e.target.closest('button[data-kind]');if(!b)return;state.ledgerKind=b.dataset.kind;
  for(const x of $('ledgerFilter').querySelectorAll('button'))x.classList.toggle('active',x===b);loadLedger().catch(err=>notice(err.message,true));});
$('ledgerDays').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;state.ledgerDays=Number(b.dataset.days);
  for(const x of $('ledgerDays').querySelectorAll('button'))x.classList.toggle('active',x===b);loadLedger().catch(err=>notice(err.message,true));});
let ledgerTimer=null;$('ledgerPlayer').addEventListener('input',()=>{clearTimeout(ledgerTimer);ledgerTimer=setTimeout(()=>loadLedger().catch(err=>notice(err.message,true)),350);});
$('ledgerCsv').onclick=async()=>{
  try{const r=await fetch('/api/v1'+path('bank-log/export.csv?days=3650&kind='+encodeURIComponent(state.ledgerKind)+'&player='+encodeURIComponent($('ledgerPlayer').value.trim())),{credentials:'same-origin',cache:'no-store'});
    if(!r.ok)throw Error('HTTP_'+r.status);const url=URL.createObjectURL(await r.blob());const a=el('a');a.href=url;a.download='banklord-kassenbuch.csv';document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),1000);}
  catch(e){notice(e.message,true);}};

// Discord notifications (System, admins). The webhook itself is never shown again.
async function loadDiscord(){const r=await api(path('discord'));$('discordUrl').value='';
  $('discordUrl').placeholder=r.configured?'Verbunden – zum Ändern neue URL einfügen':'https://discord.com/api/webhooks/…';
  $('discordState').textContent=r.configured?'Verbunden.':'Noch nicht eingerichtet.';
  for(const box of document.querySelectorAll('[data-discord]'))box.checked=r.events.includes(box.dataset.discord);
  $('testDiscord').disabled=!r.configured;$('removeDiscord').disabled=!r.configured;}
async function saveDiscord(body){try{await api(path('discord'),{method:'PUT',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)});await loadDiscord();notice('Discord-Einstellungen gespeichert.');}
  catch(e){notice(e.message==='INVALID_DISCORD'?'Bitte eine Discord-Webhook-URL einfügen (beginnt mit https://discord.com/api/webhooks/).':e.message,true);}}
$('saveDiscord').onclick=()=>{const events=[...document.querySelectorAll('[data-discord]')].filter(b=>b.checked).map(b=>b.dataset.discord);const url=$('discordUrl').value.trim();saveDiscord(url?{webhook_url:url,events}:{events});};
$('removeDiscord').onclick=()=>saveDiscord({webhook_url:''});
$('testDiscord').onclick=async()=>{try{await post(path('discord/test'),{});notice('Testnachricht wird gesendet. Sie erscheint gleich im Discord-Kanal.');}catch(e){notice(e.message,true);}};

// Further guilds (System, admins): e.g. the same guild in another game version.
for(const [key,info] of Object.entries(GAME)){const o=el('option','',info[0]);o.value=key;$('newGuildFlavor').append(o);}
// WoW Forever has no realms: no realm field, the guild name alone identifies the guild.
function syncNewGuildRealm(){const forever=$('newGuildFlavor').value==='forever';const r=$('newGuildRealm');
  $('newGuildRealmLabel').classList.toggle('hidden',forever);
  if(forever)r.value='Forever';else if(r.value==='Forever')r.value='';}
$('newGuildFlavor').onchange=syncNewGuildRealm;
$('newGuildForm').onsubmit=async e=>{e.preventDefault();
  try{const r=await post('/guilds',{name:$('newGuildName').value.trim(),realm:$('newGuildRealm').value.trim(),region:$('newGuildRegion').value,wow_flavor:$('newGuildFlavor').value});
    state.guilds.push(r.guild);state.created=(state.created||0)+1;await fillGuildSelector();
    $('guildSelector').value=String(r.guild.id);$('newGuildForm').reset();switchGuild();setTab('account');$('newGuildPanel').classList.remove('hidden');$('newGuildForm').classList.add('hidden');$('newGuildNext').classList.remove('hidden');$('newGuildNext').scrollIntoView({block:'center'});
    notice('Gilde „'+r.guild.name+'“ angelegt. Du bist dort Administrator.');}
  catch(err){notice(err.message==='GUILD_EXISTS'?'Diese Gilde gibt es hier schon. Bitte einen Admin dieser Gilde um eine Einladung.':err.message==='INVALID_GUILD'?'Bitte Gildenname und Realm prüfen.':err.message==='GUILD_LIMIT'?'Du hast schon so viele Gilden angelegt, wie erlaubt sind. Wende dich an den Betreiber der Website.':err.message,true);}};
function renderMyGuilds(){
  const list=$('myGuildList');list.replaceChildren();
  for(const g of state.guilds){const row=el('div','row');const cur=state.guild&&Number(g.id)===Number(state.guild.id);
    row.append(add(el('div'),el('strong','',`${g.name} · ${g.realm}`),el('div','muted',`${game(g.wow_flavor)[0]} · ${roleText(g.role)}`)));
    if(cur)row.append(el('span','badge badge-ok','Aktuell'));
    else{const b=el('button','secondary button-sm','Wechseln');b.onclick=()=>{$('guildSelector').value=String(g.id);switchGuild();setTab('account');};row.append(b);}
    list.append(row);}
}
function toggleGuildBox(id){for(const x of ['joinGuildPanel','newGuildPanel'])$(x).classList.toggle('hidden',x!==id||!$(x).classList.contains('hidden'));
  if(!$(id).classList.contains('hidden'))$(id).querySelector('input')?.focus();}
$('showJoin').onclick=()=>toggleGuildBox('joinGuildPanel');
$('showNewGuild').onclick=()=>{$('newGuildNext').classList.add('hidden');toggleGuildBox('newGuildPanel');};
function renderNewGuildLimit(){
  renderMyGuilds();
  const lim=state.createLimit;const left=lim==null?null:Math.max(0,lim-(state.created||0));
  $('newGuildLimit').textContent=lim==null?'':left>0?`Du kannst noch ${left} Gilde(n) anlegen.`:'Du kannst keine weitere Gilde anlegen. Wende dich an den Betreiber der Website.';
  $('newGuildForm').classList.toggle('hidden',left===0);
  if(state.guild&&!$('newGuildName').value)$('newGuildFlavor').value=state.guild.wow_flavor;
  syncNewGuildRealm();
}

// Wanted board: who needs what, and who farms it.
const WANTED_ERR={INVALID_WANTED_ITEM:'Bitte einen Gegenstand eintragen (Name oder Wowhead-Link).',INVALID_QUANTITY:'Bitte eine Menge zwischen 1 und 100.000 eintragen.',WANTED_LIMIT:'Du hast schon 20 offene Gesuche. Bitte erst eins schließen.',
  WANTED_TAKEN:'Dafür farmt schon jemand die ganze Menge.',WANTED_CLOSED:'Dieses Gesuch ist schon erledigt.',WANTED_OWN:'Das ist dein eigenes Gesuch.',WANTED_NOT_CLAIMED:'Bitte zuerst „Ich farme das“ anklicken.',WANTED_NOT_FOUND:'Dieses Gesuch gibt es nicht mehr.'};
async function wantedDo(fn,message){try{await fn();if(message)notice(message);}catch(e){if(!e.silent)notice(WANTED_ERR[e.message]||e.message,true);if(state.tab==='wanted')loadWanted().catch(()=>{});}}
let wantedRows=[];
async function loadWanted(){
  if(!state.guild)return;const guild=state.guild.id;const r=await api(path('wanted'));if(!state.guild||state.guild.id!==guild)return;
  showWanted(r.wanted);
}
function showWanted(rows){
  wantedRows=rows;const free=rows.filter(w=>w.status==='open'&&!w.own&&w.claimed<w.quantity).length;
  $('wantedCount').textContent=String(free);$('wantedCount').classList.toggle('hidden',!free);
  $('wantedBankRow').classList.toggle('hidden',!administrator());if(!administrator())$('wantedBank').checked=false;
  const dl=$('wantedOptions');dl.replaceChildren();
  for(const name of [...new Set(state.items.map(i=>i.name))].slice(0,1000)){const o=el('option');o.value=name;dl.append(o);}
  renderWanted();
}
function renderWanted(){
  const f=state.wantedFilter||'all';const list=$('wantedList');list.replaceChildren();
  const rows=wantedRows.filter(w=>f==='free'?w.status==='open'&&!w.own&&w.claimed<w.quantity:f==='farm'?w.my_claim>w.my_delivered:f==='own'?w.own:true);
  for(const w of rows)list.append(wantedCard(w));
  if(!rows.length)list.append(el('p','empty-state',f==='all'?'Gerade sucht niemand etwas. Trag oben ein, was du brauchst.':f==='free'?'Hier gibt es gerade nichts zu farmen.':f==='farm'?'Du hast noch kein Gesuch übernommen.':'Du hast noch kein Gesuch eingetragen.'));
}
function wantedCard(w){
  const act=(action,body,message)=>wantedDo(async()=>{const r=await post(path('wanted/'+w.id+'/'+action),body);showWanted(r.wanted);},message);
  const btn=(text,cls,fn)=>{const b=el('button',cls,text);b.type='button';b.onclick=fn;return b;};
  const card=el('article','order-card wanted-card');const info=el('div','wanted-info');
  const title=el('strong');title.append(`${qty(w.quantity)}× `);
  if(w.item_id){const a=el('a','',w.name);a.href=wowheadItem(w.item_id);a.target='_blank';a.rel='noopener noreferrer';title.append(a);}else title.append(w.name);
  info.append(title,el('div','muted',(w.for_bank?'Für die Gildenbank':w.own?'Dein Gesuch':`Für ${w.requester}`)+' · '+when(new Date(w.created_at*1000).toISOString().slice(0,19))));
  if(w.note)info.append(el('div','wanted-note',w.note));
  const bar=el('div','wanted-bar'),a=el('span','wanted-claimed'),d=el('span','wanted-delivered');
  a.style.width=Math.min(100,100*w.claimed/w.quantity)+'%';d.style.width=Math.min(100,100*w.delivered/w.quantity)+'%';bar.append(a,d);info.append(bar);
  info.append(el('div','muted',`${qty(w.delivered)} von ${qty(w.quantity)} abgegeben`));
  for(const c of w.claims)info.append(el('div','muted',c.delivered>=c.quantity?`✓ ${c.name}: ${qty(c.quantity)} abgegeben`:`• ${c.name} farmt ${qty(c.quantity)}`));
  if(w.in_bank>0&&w.status==='open')info.append(el('div','wanted-note',`${qty(w.in_bank)} liegen schon in der Gildenbank und können bestellt werden.`));
  const actions=el('div','wanted-actions');const left=w.quantity-w.claimed;
  if(w.status!=='open')actions.append(el('span','badge badge-ok','Erfüllt'));
  else{
    if(w.my_claim>w.my_delivered){
      actions.append(el('div','muted',w.recipient?`Per Post an ${w.recipient} schicken oder in die Gildenbank legen, dann:`:'In die Gildenbank legen, dann:'));
      actions.append(btn(`${qty(w.my_claim-w.my_delivered)} abgegeben`,'button-sm',()=>act('deliver',{},'Danke! Das Gesuch ist aktualisiert.')));
      actions.append(btn('Doch nicht','secondary button-sm',()=>act('claim',{quantity:0})));
    }else if((!w.own||w.for_bank)&&left>0){
      const n=el('input','wanted-qty');n.type='number';n.min='1';n.max=String(left);n.value=String(left);n.setAttribute('aria-label','Menge');
      actions.append(n,btn('Ich farme das','button-sm',()=>act('claim',{quantity:w.my_claim+Number(n.value||0)},'Super! Du stehst jetzt als Farmer dabei.')));
    }else if(!w.own)actions.append(el('span','badge badge-wait','Vergeben'));
    if(w.can_close)actions.append(btn(w.own?'Erledigt':'Schließen','secondary button-sm',()=>{if(confirm('Dieses Gesuch schließen?'))act('close',{},'Gesuch geschlossen.');}));
  }
  return add(card,info,actions);
}
$('refreshWanted').onclick=()=>loadWanted().catch(e=>notice(e.message,true));
$('wantedFilter').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;state.wantedFilter=b.dataset.filter;for(const x of $('wantedFilter').querySelectorAll('button'))x.classList.toggle('active',x===b);renderWanted();});
$('wantedForm').onsubmit=e=>{e.preventDefault();wantedDo(async()=>{
  await post(path('wanted'),{item:$('wantedItem').value.trim(),quantity:Number($('wantedQty').value),note:$('wantedNote').value.trim(),for_bank:$('wantedBank').checked});
  $('wantedForm').reset();$('wantedBank').checked=false;await loadWanted();},'Gesuch eingetragen. Die Gilde kann es jetzt sehen.');};

// Help for the page that is open right now (question mark in the top bar).
const PAGE_HELP={
 inventory:[["Suche oder Kategorie nutzen und den Gegenstand anklicken.","Menge wählen und auf „In den Warenkorb“ klicken.","Zum Warenkorb wechseln und absenden."],"Die grüne Zahl zeigt, wie viel du bestellen kannst. Liegt etwas nicht in der Bank? Dann hilft „Gesuche“.",["mitglieder#bestellen-auf-der-website","mitglieder.en#ordering-on-the-website"]],
 cart:[["Mengen prüfen.","Wenn du magst, eine Notiz dazuschreiben.","Absenden. Danach findest du alles unter „Meine Bestellungen“."],"Erst nach dem Absenden sieht die Bankverwaltung deine Bestellung.",["mitglieder#bestellen-auf-der-website","mitglieder.en#ordering-on-the-website"]],
 orders:[["Eingereicht: Die Bankverwaltung prüft deine Bestellung.","Genehmigt: Die Gegenstände sind für dich vorgemerkt.","Ausgegeben: Schau im Spiel in deinen Briefkasten."],"Du musst nichts tun, während du wartest. Unter „Details“ kannst du eine offene Bestellung stornieren.",["mitglieder#was-passiert-nach-der-bestellung","mitglieder.en#what-happens-after-ordering"]],
 wanted:[["Suchst du etwas? Gegenstand und Menge oben eintragen.","Willst du helfen? Beim Gesuch auf „Ich farme das“ klicken.","Gefarmtes in die Gildenbank legen und als abgegeben melden."],"Übernimm ruhig nur einen Teil. Den Rest können andere farmen.",["mitglieder#gesuche-wer-farmt-was","mitglieder.en#wanted-who-farms-what"]],
 favorites:[["In der Gildenbank einen Gegenstand anklicken.","Auf „Merken“ oder „Wunschliste“ klicken.","Hier wiederfinden und schneller bestellen."],"Bestellst du oft dasselbe? Speichere den Warenkorb als Vorlage.",["mitglieder","mitglieder.en"]],
 account:[["Setup herunterladen und auf dem Spiele-PC installieren.","WoW starten und im Spiel einmal /reload eingeben.","Im Companion auf „Verbinden“ klicken."],"Nur bestellen über die Website? Dann brauchst du nichts zu installieren, nur deinen Charakternamen.",["mitglieder#einmal-einrichten","mitglieder.en#set-up-once"]],
 notifications:[["Hier stehen Neuigkeiten zu deinen Bestellungen und Gesuchen."],"Die Zahl an der Glocke zeigt, was du noch nicht gelesen hast.",["mitglieder#was-passiert-nach-der-bestellung","mitglieder.en#what-happens-after-ordering"]],
 help:[["Oben die passende Anleitung öffnen.","Bei „Schnelle Hilfe“ das Problem anklicken.","Nichts dabei? Unten eine Meldung schicken."],"Auf jeder Seite öffnet das Fragezeichen oben die passende Hilfe.",["faq","faq.en"]],
 admin:[["Bestellung öffnen, prüfen und genehmigen oder ablehnen.","Im Spiel die Gildenbank öffnen und auf „Alle entnehmen“ klicken.","Am Briefkasten auf „Alle versenden“ klicken."],"Was du im Spiel verschickst, bucht Banklord selbst. Auf der Website musst du dann nichts mehr bestätigen.",["bankverwalter#kurz-dein-alltag-in-3-schritten","bankverwalter.en#in-short-your-routine-in-3-steps"]],
 sync:[["Im Spiel die Gildenbank öffnen und kurz warten.","Im Spiel /reload eingeben. Der Companion lädt den Stand hoch.","Hier prüfen und freigeben. Erst dann gilt der neue Bestand."],"Kommt kein Scan an? Prüfe, ob der Companion läuft und verbunden ist.",["gildenleiter#schritt-4-die-gildenbank-zum-ersten-mal-einlesen","gildenleiter.en#step-4-read-the-guild-bank-for-the-first-time"]],
 procurement:[["Für wichtige Gegenstände einen Mindestbestand festlegen.","Fällt der Vorrat darunter, steht er unter „Was fehlt?“.","Einkaufen oder mit „Als Gesuch“ die Gilde fragen."],"Was die Gilde oft braucht, zeigt das Kassenbuch.",["bankverwalter#was-wird-am-meisten-gebraucht","bankverwalter.en#what-is-used-most"]],
 ledger:[["Oben zwischen Gold und Gegenständen wählen.","Rechts sehen, was am meisten gebraucht wird.","Bei Bedarf als CSV herunterladen."],"Das Kassenbuch füllt sich, wenn die Bankverwaltung im Spiel die Gildenbank öffnet.",["bankverwalter#kassenbuch-bankwert-und-discord","bankverwalter.en#cash-book-bank-value-and-discord"]],
 members:[["Rolle wählen und Einladung erzeugen.","Den Link an das neue Mitglied schicken.","Charaktere bestätigen, die unter „Wartet auf dich“ stehen."],"Für Helfer an der Gildenbank ist „Bankverwalter“ die richtige Rolle.",["bankverwalter#neuen-bankverwalter-ernennen","bankverwalter.en#appointing-a-new-bank-manager"]],
 activity:[["Hier steht, wer was wann getan hat.","Mit den Filtern die Liste verkürzen."],"Das Protokoll dient nur zum Nachsehen. Du kannst hier nichts kaputt machen.",["bankverwalter#auf-der-website","bankverwalter.en#on-the-website"]],
 updates:[["Prüfen, ob die Spielversion stimmt.","Wenn gewünscht, Discord verbinden und die Meldungen ankreuzen.","Bei den PCs sehen, ob alles aktuell ist."],"Updates kommen von selbst. Du musst nichts herunterladen.",["bankverwalter#kassenbuch-bankwert-und-discord","bankverwalter.en#cash-book-bank-value-and-discord"]]};
function openPageHelp(){
  const h=PAGE_HELP[state.tab]||PAGE_HELP.help,view=$('view'+state.tab[0].toUpperCase()+state.tab.slice(1));
  const name=view?.querySelector('h2')?.textContent||'Gildenbank';
  const list=el('ol','help-steps');for(const s of h[0])list.append(el('li','',s));
  const link=el('a','button-link','Ausführliche Anleitung mit Bildern');link.href='/api/v1/docs/'+h[2][webLocale()==='enUS'?1:0];link.target='_blank';link.rel='noopener';
  $('pageHelpTitle').textContent=name;$('pageHelpBody').replaceChildren(el('h4','','So geht es'),list,el('p','help-tip',h[1]),link);
  $('pageHelpMore').classList.toggle('hidden',state.tab==='help');$('pageHelp').showModal();
}
$('helpBtn').onclick=openPageHelp;$('pageHelpClose').onclick=()=>$('pageHelp').close();
$('pageHelp').onclick=e=>{if(e.target===$('pageHelp'))$('pageHelp').close();};
$('pageHelpMore').onclick=()=>{$('pageHelp').close();setTab('help');};
// First steps: a short checklist until everything is set up (or hidden by the user).
const startKey=()=>'bl.start.'+state.user+'.'+state.guild.id;
async function loadStart(force){
  const box=$('startSteps');box.classList.add('hidden');if(!state.guild||state.demo)return;
  try{if(force)localStorage.removeItem(startKey());else if(localStorage.getItem(startKey()))return;}catch(_e){}
  const guildId=state.guild.id,steps=[];
  if(manager()){
    const [tk,it]=await Promise.all([api(path('bridge-tokens')),api(path('items')+'?q=&page=1&show_empty=1&locale='+encodeURIComponent(webLocale()))]);
    steps.push([tk.tokens.some(x=>!x.revoked_at),'Spiele-PC verbinden','Setup installieren, dann im Companion auf „Verbinden“ klicken.','account'],
      [it.items.some(x=>x.observed_at),'Gildenbank einlesen','Im Spiel die Gildenbank öffnen, /reload eingeben, hier freigeben.','sync']);
    if(state.guild.role==='admin'){const m=await api(path('members'));steps.push([m.members.length>1,'Mitglieder einladen','Einladung erzeugen und den Link verschicken.','members']);}
  }else{
    const [c,o]=await Promise.all([api(path('characters')),api(path('orders'))]);
    steps.push([c.characters.length>0,'Charakter eintragen','Damit die Bankverwaltung weiß, an wen die Post geht.','account'],
      [o.orders.some(x=>Number(x.user_id)===Number(state.user)),'Zum ersten Mal bestellen','Unten einen Gegenstand anklicken und in den Warenkorb legen.','inventory']);
  }
  if(Number(state.guild?.id)!==Number(guildId))return;
  const done=steps.filter(s=>s[0]).length;
  const hide=()=>{try{localStorage.setItem(startKey(),'1');}catch(_e){}box.classList.add('hidden');};
  if(done===steps.length&&!force){hide();return;}
  const head=el('div','start-head'),x=el('button','secondary button-sm','Ausblenden');x.type='button';x.onclick=hide;
  head.append(el('h3','','Erste Schritte'),el('span','badge badge-'+(done===steps.length?'done':'wait'),`${done} von ${steps.length} erledigt`),x);
  const list=el('ol','start-list');
  for(const [ok,title,text,tab] of steps){const li=el('li',ok?'done':'');li.append(add(el('div'),el('strong','',title),el('span','muted',text)));
    if(ok)li.append(el('span','badge badge-done','Erledigt'));
    else if(tab!=='inventory'){const b=el('button','button-sm','Öffnen');b.type='button';b.onclick=()=>setTab(tab);li.append(b);}
    list.append(li);}
  box.replaceChildren(head,list);box.classList.remove('hidden');
}
$('showStart').onclick=()=>{setTab('inventory');loadStart(true).catch(e=>notice(e.message,true));};
