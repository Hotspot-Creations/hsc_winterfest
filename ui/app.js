'use strict';
const $ = selector => document.querySelector(selector);
const main=$('main'), modal=$('dialog'), view=$('#view'), launch=$('#launch');
const runtime=typeof window.GetParentResourceName==='function';
const preview=!runtime && new URLSearchParams(location.search).has('preview');
const labels={
  overview:['Overview','Check featured activities and your festival status.'],
  activities:['Activities','GPS marks a destination. Travel there before choosing Interact.'],
  advent:['Advent','Open available doors and spend tickets in the shop.'],
  passport:['Passport','See progress saved by the server.'],
  santa:['Operation Santa','Open the journal to start. Follow your current clue.'],
  events:['Events','Check the celebration status before travelling.']
};
const symbols={Scavenger:'gift',Deliveries:'gift',Heist:'lock',Fair:'ferris-wheel',Puzzles:'star',
  Racing:'flag',Workshop:'candy-cane',Photos:'sparkles',Rescues:'compass',Celebration:'party-popper',
  Charity:'bell',Advent:'calendar-days',Reindeer:'tree-pine',Decorations:'tree-pine'};
const esc=value=>String(value??'').replace(/[&<>"']/g,c=>'&#'+c.charCodeAt(0)+';');
const list=value=>Array.isArray(value)?value:[];
const icon=name=>`<svg aria-hidden="true" viewBox="0 0 24 24">${icons[name]||icons.snowflake}</svg>`;
const btn=(id,label,style='')=>`<button class="${style}" data-go="${esc(id)}">${label}</button>`;
const action=(id,label)=>btn(id,label,'primary');
const alt=(id,label)=>btn(id,label,'secondary');
const tag=text=>`<b>${text}</b>`;
const title=(name,sub)=>tag(esc(sub))+'<h1>'+esc(name)+'</h1>';
const arrow=icon('arrow-right');
const number=n=>Number(n||0).toLocaleString('en-US');
let config={}, db={}, tabs=[], items=[], current, detail, mission, epoch=0, revision=0;
let busy=false, timer, confirmAction, touring=false, forceGuide=false;
const find=key=>items.find(a=>a.key===key);
const progress=a=>db.passport?.modules?.[a.key]||{};
const repeatable=a=>['fair','workshop','celebration'].includes(a.kind);
const count=m=>Object.values(m.done||{}).filter(Boolean).length;
function reason(key){
  const status=config.maps?.activities?.[key];
  return status?.available===false?status.reason||'Required map offline. Choose another activity.':'';
}
function notice(text){
  const el=modal.open?$('dialog [role=status]'):$('#notice');
  el.textContent=text||'Request failed. Try again.';
  el.hidden=false;
  if(!modal.open){
    clearTimeout(timer);
    timer=setTimeout(()=>el.hidden=true,5500);
  }
}
async function api(name,data={}){
  if(preview)return window.fixture.simulate(name,data);
  const controller=new AbortController();
  const timeout=setTimeout(()=>controller.abort(),10000);
  try{
    const r=await fetch('https://'+GetParentResourceName()+'/'+name,{
      method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data),signal:controller.signal});
    if(!r.ok)throw Error();
    return await r.json();
  }catch{
    return {ok:false,message:'No response. Reopen Winterfest to check your progress before retrying.'};
  }finally{clearTimeout(timeout);}
}
function summary(a){
  const m=progress(a);
  if(reason(a.key))return 'Map unavailable';
  if(m.completed)return 'Completed';
  switch(a.kind){
    case 'fair':return m.attemptsToday?number(m.attemptsToday)+' booth plays':'Games & Lucky Wheel';
    case 'race':return m.best?'Best time · '+number(m.best)+' s':'Choose a course';
    case 'delivery':return m.active?'Delivery in progress':'Pick up parcels';
    case 'charity':return 'Donate at a station';
    case 'advent':return 'Daily rewards';
    case 'workshop':return number(m.cycles)+' toys made';
    case 'story':return 'Step '+number(m.step||1);
    case 'celebration':return db.passport?.celebration?'Live now':'Waiting for the show';
    default:return number(count(m))+' collected';
  }
}
function row(a){
  return btn('item:'+a.key,`<i>${icon(symbols[a.key])}</i><span>${esc(a.title)}<small>${esc(summary(a))}</small></span>${icon('chevron-right')}`,'row');
}
function tracked(){
  return items.filter(a=>!['Charity','Advent'].includes(a.key));
}
function stamps(full=false){
  const all=tracked().filter(a=>full||!repeatable(a)).sort((a,b)=>Number(!!progress(b).completed)-Number(!!progress(a).completed));
  return '<div class="stamps">'+all.slice(0,full?all.length:8).map(a=>{
    const done=progress(a).completed;
    return `<div class="${done?'earned':''}" aria-label="${esc(a.title)} · ${esc(summary(a))}">
      <i>${icon(symbols[a.key])}</i>${full?esc(a.title)+'<small>'+esc(summary(a))+'</small>':''}</div>`;
  }).join('')+'</div>';
}
function overview(){
  const featured=[...new Set([...list(config.featured).map(find),...items])].filter(a=>a&&!reason(a.key)).slice(0,3);
  const show=tabs.includes('activities')&&featured.length;
  const goals=tracked().filter(a=>!repeatable(a));
  const pass=tabs.includes('passport')&&goals.length;
  const hero=show?action('activities','Explore activities '+arrow):'';
  return `<div class="top"><article class="scene"><div>
    ${tag(icon('map-pin')+esc(config.branding?.subtitle||'A San Andreas Christmas'))}
    <h1>${esc(config.branding?.title||'Winterfest')}</h1>
    <p>${show?'Choose an activity and set your route.':'Welcome to the winter festival.'}</p>${hero}
    </div></article>
    ${pass?`<aside><h2>${icon('book-open')}Festival passport</h2>
    <div class="count"><em>${goals.filter(a=>progress(a).completed).length}</em> / ${goals.length} completed</div>
    ${stamps()}${alt('passport','View passport '+arrow)}</aside>`:''}</div>
    ${show?`<div class="line"><h2>Featured activities</h2>${btn('activities','View all '+arrow)}</div>
    <div class="rows">${featured.map(row).join('')}</div>`:''}`;
}
function accessible(info,node,index,m){
  switch(info.kind){
    case 'story':case 'workshop':return index===(m.step||1)-1;
    case 'delivery':return m.loaded?.[node.id]&&!m.done?.[node.id]||(m.active?node.id===m.active:index===0);
    case 'rescue':return m.phase==='find'?node.id===m.active:index===0;
    case 'collect':return !m.done?.[node.id];
    default:return true;
  }
}
function objectives(){
  const {info,progress:m={}}=detail;
  let html=title(info.title,summary(info))+'<p>'+esc(info.description)+'</p>';
  if(reason(info.key))return html+'<p>'+esc(reason(info.key))+'</p>';
  if(info.kind==='race')return html+'<div class="actions">'+action('courses','Choose course')+alt('racegps','GPS to selected course')+'</div>';
  if(m.completed&&!['workshop','fair','celebration'].includes(info.kind))return html+'<p>Completed. Choose another activity.</p>';
  if(info.kind==='fair')html+='<p>Booth plays today · '+number(m.attemptsToday)+' / '+number(info.maxPlays)+'</p>';
  const nodes=list(info.nodes).filter((node,i)=>accessible(info,node,i,m));
  return html+(nodes.map(n=>`<article class="event"><h2>${esc(n.label)}</h2><p>${esc(n.detail)}</p>
    <div class="actions">${action('gps:'+n.id,icon('navigation')+'GPS')}${alt('act:'+n.id,'Interact')}</div></article>`).join('')||
    '<p>No objectives available. Refresh or choose another activity.</p>');
}
function advent(){
  const a=db.advent,c=config.adventConfig;
  if(reason('Advent'))return '<p>'+esc(reason('Advent'))+' Choose another activity.</p>';
  if(!a?.ok||!c)return '<p>Calendar unavailable. Refresh in a moment.</p>';
  const days=[];
  for(let i=c.startDay;i<=c.endDay;i++){
    const claimed=a.claims?.[i],ready=a.active&&!claimed&&(a.catchUp?i<=a.day:i===a.day);
    days.push(btn('day:'+i,i+icon(claimed?'check':ready?'gift':'lock'),ready?'primary':''));
  }
  return title('Advent calendar',a.active?'December '+a.day+' · '+a.year:'Season closed · '+a.year)+
    '<div class="days">'+days.join('')+'</div><h2>Ticket shop · '+number(a.tickets)+' tickets</h2><div class="actions">'+
    (a.canShop?list(c.shop).map((p,i)=>alt('shop:'+i,esc(p.label)+' · '+number(p.tickets)+' tickets')).join(''):'Shop unavailable. Ask staff to check the economy bridge.')+'</div>';
}
function charity(){
  const c=db.charity,k=config.charityConfig;
  if(reason('Charity'))return '<p>'+esc(reason('Charity'))+' Choose another activity.</p>';
  if(!c?.ok||!k)return '<p>Charity unavailable. Refresh in a moment.</p>';
  let html=title('Charity drive','Your contribution · '+number(c.myTotal))+
    '<h2>Community donations · '+number(c.total)+' / '+number(c.goal)+'</h2>';
  if(!c.canDonate)html+='<p>Visit a donation station, then refresh to contribute.</p><div class="actions">'+
    list(k.stations).map((v,i)=>alt('station:'+(i+1),'GPS · '+esc(v.label))).join('')+'</div>';
  else if(!c.money&&!c.inventory)html+='<p>No donation methods available. Contact staff.</p>';
  else html+='<div class="actions">'+(c.money?list(k.presets).map(v=>alt('cash:'+v,'Donate $'+number(v))).join('')+alt('cash','Custom amount'):'')+
    (c.inventory?list(k.items).map((v,i)=>alt('itemGift:'+i,'Donate '+esc(v.label))).join(''):'')+'</div>';
  return html+'<p>Community milestones</p>'+list(k.milestones).map(v=>'<p>'+esc(v.name)+' · '+number(v.value)+(c.total>=v.value?' · Reached':'')+'</p>').join('');
}
function story(){
  const m=mission;
  if(!m?.ok)return '<p>'+esc(m?.message||'Mission unavailable. Try refreshing.')+'</p>';
  const blocked=reason('OperationSanta')||m.reason;
  return `<article class="scene"><div>${title('Operation Santa',m.chapter?'Chapter '+m.chapter:'Mission journal')}
    <h2>${esc(m.title||(m.finished?'Available chapters complete':'Santa has disappeared'))}</h2>
    <p>${esc(blocked||m.description||(m.finished?'Review the evidence in your journal.':'Open the journal to begin your investigation.'))}</p>
    <div class="actions">${action('journal','Open journal')}${m.id&&!blocked&&!m.blocked?alt('osgps','GPS')+alt('osact','Interact'):''}</div></div></article>`;
}
function events(){
  const p=db.passport,sites=Object.values(config.maps?.sites||{}).filter(s=>s.available===false);
  return title('Grand celebration',p.celebration?'Show in progress':'Waiting for the show')+
    '<article class="event"><h2>Community Spirit · '+number(p.globalSpirit)+' / '+number(p.spiritGoal)+'</h2>'+
    '<p>Earn Spirit from festival activities. Join the crowd when the fireworks start.</p>'+
    action('item:Celebration','Celebration details '+arrow)+'</article>'+
    sites.map(s=>'<p>'+esc(s.label||s.id)+' · '+esc(s.reason||'Site unavailable. Choose another location.')+'</p>').join('');
}
const pages={overview,passport:()=>title('Festival passport','Activity progress')+stamps(true),
  activities:()=>title('Activities','Choose your next stop')+'<div class="list">'+items.map(row).join('')+'</div>',
  advent,charity,santa:story,events,activity:objectives};
function render(){
  $('nav').innerHTML=tabs.map(id=>btn(id,labels[id][0])).join('');
  const active=$('nav [data-go="'+current+'"]')||$('nav [data-go="activities"]')||$('nav button');
  active?.setAttribute('aria-current','page');
  view.className=current;
  view.innerHTML=pages[current]();
  view.scrollTop=0;
  const p=db.passport;
  $('#balance').textContent=(preview?'Preview · ':'')+number(p.spirit)+' Spirit · '+number(p.tickets)+' tickets';
  active?.focus({preventScroll:true});
}
async function navigate(id,key){
  const token=++revision;
  if(id==='activity'&&key==='Advent')id='advent';
  if(id==='activity'&&key==='Charity')id='charity';
  if(!tabs.includes(id)&&!(id==='activity'&&key==='Celebration'&&tabs.includes('events'))&&!(tabs.includes('activities')&&(id==='activity'&&find(key)||id==='charity'&&find('Charity'))))id=tabs[0];
  if(id==='activity'){
    const result=await api('wfActivity',{name:key});
    if(token!==revision)return;
    if(!result.ok||!result.info)return notice(result.message||'Activity unavailable. Choose another.');
    detail=result;
  }
  if(id==='santa'){
    const result=await api('wfMission',{action:'state'});
    if(token!==revision)return;
    mission=result;
  }
  current=id;
  render();
}
function popup(name,body,accept,submit){
  confirmAction=submit;
  modal.innerHTML=tag(preview?'Local preview':'HSC Winterfest')+'<h2 id="heading">'+esc(name)+'</h2>'+body+
    '<div class="actions">'+action('confirm',accept)+alt('back',touring?'Skip':'Cancel')+'</div><p role="status"></p>';
  modal.showModal();
  modal.querySelector('input,button').focus();
}
function dismiss(){
  if(touring){
    touring=false;
    if(config.tutorial)api('hscwf_tour_finish').then(r=>{if(!r.ok&&!main.hidden)notice(r.message);});
  }
  confirmAction=null;
  modal.close();
}
function guide(){
  if(modal.open)return;
  touring=true;
  const steps=tabs.map(id=>'<p><strong>'+labels[id][0]+'</strong> · '+esc(config.guide?.[id]||labels[id][1])+'</p>');
  popup('Welcome to Winterfest',steps.join(''),'Get started',dismiss);
}
async function transact(name,data){
  const token=epoch;
  const result=await api(name,data);
  if(token!==epoch)return;
  if(!result.ok)return notice(result.message||'Request declined. Refresh and try again.');
  dismiss();
  await refresh();
  if(token===epoch)notice(result.message||'Progress updated.');
}
function donation(item,preset){
  const k=config.charityConfig;
  const lo=item?1:k.minimum,hi=item?item.maxQuantity:k.maximum;
  const input=preset?'<p>Donate $'+number(preset)+' of your in-game money?</p>':
    '<label>'+(item?'Quantity':'Amount in dollars')+' ('+number(lo)+' – '+number(hi)+')<input type="number" min="'+lo+'" max="'+hi+'" required value="'+lo+'"></label>';
  popup(item?'Donate '+item.label:'Confirm donation',input,'Donate',()=>{
    const value=preset||Number($('dialog input').value);
    if(!Number.isSafeInteger(value)||value<lo||value>hi)return notice('Enter a whole number within the displayed range.');
    return item?transact('wfDonateItem',{itemId:item.id,quantity:value}):transact('wfDonateCash',{amount:value});
  });
}
async function run(id){
  const [op,arg]=id.split(/:(.*)/);
  if(tabs.includes(id))return navigate(id);
  if(op==='item'){
    if(reason(arg))return notice(reason(arg));
    return navigate('activity',arg);
  }
  if(op==='day'){
    const a=db.advent,day=Number(arg);
    if(a.claims?.[day])return notice('Already claimed. Choose a door marked with a gift.');
    if(!a.active||day>a.day||day<a.day&&!a.catchUp)return notice('Door locked. Check the calendar on December '+day+'.');
    return popup('December '+day,'<p>Claim this day’s reward?</p>','Open gift',()=>transact('wfClaimDoor',{day}));
  }
  if(op==='shop'){
    const p=config.adventConfig.shop[arg];
    return popup(p.label,'<p>Spend '+number(p.tickets)+' festival tickets?</p>','Redeem',()=>transact('wfRedeem',{prizeId:p.id}));
  }
  if(op==='cash')return donation(null,Number(arg));
  if(op==='itemGift')return donation(config.charityConfig.items[arg]);
  if(op==='confirm')return confirmAction?.();
  if(op==='guide')return guide();
  if(op==='refresh')return refresh();
  let r;
  const token=epoch;
  if(op==='station')r=await api('wfWaypoint',{name:'Charity',id:arg});
  else if(['osgps','osact','journal'].includes(op)){
    r=await api('wfMission',{action:({osgps:'gps',osact:'interact',journal:'journal'})[op],id:mission.id});
  }else if(op==='courses')r=await api('wfCourses');
  else if(['gps','racegps','act'].includes(op)){
    const name=detail.info.key;
    if(reason(name))return notice(reason(name));
    r=await api(op==='act'?'wfAction':'wfWaypoint',{name,id:arg});
  }else return;
  if(token===epoch&&(!r.ok||r.message))notice(r.message);
}
async function refresh(){
  const token=epoch;
  const result=await api('wfDashboard');
  if(token!==epoch)return;
  if(!result?.ok)return notice(result?.passport?.message||'Progress unavailable. Refresh to retry.');
  db=result;
  await navigate(current,detail?.info.key);
}
function hide(){
  cancelAnimationFrame(frame);
  epoch++;revision++;busy=false;
  if(modal.open)dismiss();
  main.hidden=true;
  $('#notice').hidden=true;
  document.body.classList.remove('moving');
  if(preview){launch.hidden=false;launch.focus();}
}
async function closeMenu(){
  if(modal.open)return dismiss();
  if(runtime){
    const token=epoch;
    const result=await api('wfClose');
    if(token!==epoch)return;
    if(!result.ok)return notice('Close failed. Use /wfui reset to release focus.');
  }
  hide();
}
async function openMenu(message){
  const token=++epoch;
  config=message;
  items=list(config.catalog).filter(a=>a.key!=='Secrets'&&!(a.key==='Advent'&&config.tabs?.advent===false));
  tabs=Object.keys(labels).filter(id=>config.tabs?.[id]!==false&&
    (id!=='advent'||find('Advent'))&&(id!=='santa'||config.mission)&&
    (id!=='events'||find('Celebration'))&&(id!=='activities'||items.length));
  if(!tabs.length)return fatal('Enable at least one dashboard tab in Config.UI.Tabs.');
  launch.hidden=true;
  main.hidden=false;
  current=tabs[0];detail=null;db={};
  $('nav').replaceChildren();
  $('#balance').textContent='';
  $('footer [data-go=guide]').hidden=!config.tutorial;
  view.innerHTML='<p>Loading your festival progress…</p>';
  if(runtime){
    await new Promise(requestAnimationFrame);
    if(token!==epoch)return;
    const ack=await api('wfVisible');
    if(token!==epoch)return;
    if(!ack.ok)return fatal('Visibility acknowledgement failed. Reopen Winterfest.');
  }
  const [result,tour]=await Promise.all([api('wfDashboard'),config.tutorial?api('hscwf_tour_bootstrap'):null]);
  if(token!==epoch)return;
  if(!result?.ok){
    view.innerHTML='<p>Progress unavailable. Select Refresh to retry.</p>';
    return notice(result?.passport?.message);
  }
  db=result;
  await navigate(current);
  if(token!==epoch)return;
  if(message.view&&message.view!==current)await navigate(message.view,message.activity);
  if(token===epoch&&(forceGuide||tour?.ready&&tour.autoOffer&&!tour.tourSeen)){
    forceGuide=false;
    guide();
  }
  if(token===epoch&&tour&&!tour.ready)notice('Character tour unavailable. Use Replay guide after loading.');
}
function fatal(reason){
  hide();
  if(runtime)api('wfLoadError',{reason:String(reason)});
}
function move(step){
  document.body.classList.add('moving');
  const controls=[...(modal.open?modal:main).querySelectorAll('button:not([hidden]),input')];
  const target=controls[(controls.indexOf(document.activeElement)+step+controls.length)%controls.length];
  target?.focus({preventScroll:true});
  target?.scrollIntoView({block:'nearest'});
}
function scroll(step){
  const area=modal.open?modal:view;
  area.scrollBy(0,step*area.clientHeight*.7);
}
main.onclick=async e=>{
  const go=e.target.closest('button')?.dataset.go;
  if(!go)return;
  if(go==='close')return closeMenu();
  if(busy)return notice('Request in progress. Please wait.');
  if(go==='back')return dismiss();
  const token=epoch;
  busy=true;
  try{await run(go);}finally{if(token===epoch)busy=false;}
};
modal.oncancel=e=>{e.preventDefault();dismiss();};
document.addEventListener('keydown',e=>{
  if(main.hidden)return;
  if(e.key==='Escape'){e.preventDefault();if(!e.repeat)closeMenu();return;}
  if(e.target.tagName==='INPUT'&&e.key!=='Tab'){
    if(e.key==='Enter')$('dialog [data-go=confirm]').click();
    return;
  }
  if(e.key==='PageDown'||e.key==='PageUp'){e.preventDefault();scroll(e.key==='PageDown'?1:-1);return;}
  if(e.key.startsWith('Arrow')||e.key==='Tab'){
    e.preventDefault();
    move(e.key==='ArrowLeft'||e.key==='ArrowUp'||e.shiftKey?-1:1);
  }
});
let last=new Set();
function controller(){
  if(main.hidden)return;
  const pad=Array.from(navigator.getGamepads?.()||[]).find(Boolean);
  const down=new Set();
  pad?.buttons.forEach((b,i)=>{if(b.pressed)down.add(i);});
  for(const i of down){
    if(last.has(i))continue;
    if(i===0){
      if(document.activeElement.tagName==='INPUT')$('dialog [data-go=confirm]').click();
      else document.activeElement.click();
    }
    if(i===1)closeMenu();
    if(i===4||i===5)scroll(i===4?-1:1);
    if([12,13,14,15].includes(i)){
      const active=document.activeElement;
      if(active.tagName==='INPUT'&&i<14){if(i===12)active.stepUp();else active.stepDown();}
      else move(i===12||i===14?-1:1);
    }
  }
  last=down;
  if(pad)document.activeElement?.classList.add('pad');
  frame=requestAnimationFrame(controller);
}
document.addEventListener('focusout',e=>e.target.classList.remove('pad'));
let frame;
function start(message){
  if(!main.hidden)return;
  openMenu(message).catch(fatal);
  frame=requestAnimationFrame(controller);
}
if(runtime){
  window.addEventListener('message',({data})=>{
    if(data?.type==='prepare')api('wfReady');
    if(data?.type==='open')start(data);
    if(data?.type==='close')hide();
    if(data?.action==='hscwf:tour:force'){
      if(main.hidden)forceGuide=true;else guide();
    }
    if(data?.action==='winterfest:mapStatus'){
      config.maps=data.payload;
      if(!main.hidden&&db.passport?.ok&&!modal.open)render();
    }
  });
  window.addEventListener('error',e=>fatal(e.message));
  window.addEventListener('unhandledrejection',e=>fatal(e.reason));
}else if(preview){
  document.body.classList.add('preview');
  const script=document.createElement('script');
  script.src='preview.js';
  script.onload=()=>{launch.onclick=()=>start(window.fixture.mock);launch.click();};
  document.head.append(script);
}
