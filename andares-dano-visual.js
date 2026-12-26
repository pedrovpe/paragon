/* Andares — shared, authoritative damage replay. No combat state is modified here. */
(function(){
 'use strict';
 const isGrid=a=>Array.isArray(a)&&a.length===81&&a.every(v=>Number.isInteger(v)&&v>=0&&v<=9);
 const total=a=>a.reduce((n,v)=>n+v,0);
 const isActor=a=>a&&typeof a.name==='string'&&['hero','monster'].includes(a.kind)&&typeof a.token==='string';
 function valid(e){
  if(!e||!Number.isSafeInteger(e.id)||!isActor(e.attacker)||!isActor(e.target)||![e.before,e.after,e.max,e.shieldBefore,e.shieldAfter].every(isGrid))return false;
  if(e.kind==='heal')return e.before.every((v,i)=>v<=e.after[i]&&e.after[i]<=e.max[i]&&e.shieldBefore[i]===e.shieldAfter[i])&&e.healed===total(e.after)-total(e.before)&&e.healed>0;
  if(e.kind&&e.kind!=='damage')return false;
  return e.before.every((v,i)=>v>=e.after[i]&&v<=e.max[i]&&e.shieldBefore[i]>=e.shieldAfter[i])&&
   e.lost===total(e.before)-total(e.after)&&e.blocked===total(e.shieldBefore)-total(e.shieldAfter)&&e.lost+e.blocked>0;
 }
 function element(tag,cls,text){const n=document.createElement(tag);if(cls)n.className=cls;if(text!==undefined)n.textContent=text;return n}
 // Primary and secondary attacks follow the bestiary's monsterSkill order.
 const monsterHits={
  slime:['crush:moss'],
  'goblin-comum':['rend:iron'],
  'esqueleto-guerreiro':['rend:frost'],
  'rato-ocultista':['blast:shade'],
  morcegos:['rend:blood'],
  'aranha-filhote':['rend:venom'],
  diabrete:['blast:fire'],
  'fungo-viscoso':['blast:moss'],
  'lobo-cinzento':['rend:blood'],
  'marionete-quebrada':['crush:iron'],
  'orc-combatente':['crush:fire'],
  'serpente-venenosa':['rend:venom'],
  'guarda-do-reino':['crush:iron'],
  'besouro-gigante':['crush:amber'],
  'cacador-das-sombras':['rend:shade'],
  'golem-de-pedra':['crush:amber'],
  'troll-musgoso':['crush:moss'],
  'homem-rato':['rend:iron'],
  carcereiro:['crush:iron'],
  'olho-profano':['blast:shade'],
  'vhal-zar':['rend:frost','blast:frost'],
  fungor:['crush:amber','blast:venom']
 };
 function impactStyle(event,skillRange){
  const a=event.attack;
  if(!a||event.kind==='heal')return '';
  const types=String(a.type||'').split('+');
  const range=a.slot?null:skillRange?.(event);
  const melee=a.slot==='melee'||range===1;
  if(types.includes('arcano'))return melee&&types.includes('fisico')?'runic':'arcane';
  if(melee)return 'melee';
  if(types.includes('fisico')&&(a.slot==='ranged'||range>1))return 'ranged';
  return '';
 }
 function create({portrait,renderCell,skillRange}){
  let roomKey=null,arenaKey=null,initialized=false,lastId=0,queue=[],current=null,dialog=null,timers=[],scheduled=false;
  const reducedMotion=()=>window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
  function later(fn,ms){const t=setTimeout(fn,ms);timers.push(t);return t}
  function clearTimers(){for(const id of timers)clearTimeout(id);timers=[];scheduled=false}
  function closeDialog(){if(dialog?.open)dialog.close()}
  function reset(){clearTimers();queue=[];current=null;closeDialog()}
  function finish(){if(!current)return;clearTimers();current=null;closeDialog();schedule()}
  function schedule(){if(!scheduled&&!current&&queue.length){scheduled=true;later(()=>{scheduled=false;play()},100)}}
  function getDialog(){
   if(dialog)return dialog;
   dialog=element('dialog','damage-replay');dialog.id='damageReplayDialog';dialog.setAttribute('aria-labelledby','damageReplayTitle');
   dialog.addEventListener('cancel',e=>{e.preventDefault();finish()});
   // If another component or browser closes it, don't leave the queue stuck.
   dialog.addEventListener('close',()=>{if(current&&!dialog.open)finish()});
   document.body.append(dialog);return dialog
  }
  function identity(person,role,heal=false){
   const node=element('div','damage-replay-person '+role);
   const frame=element('div','damage-replay-portrait');
   let img;
   try{img=portrait(person)}catch{}
   frame.append(img||element('span','damage-replay-initial',person.name.slice(0,1).toUpperCase()));
   const name=element('strong','damage-replay-name',person.name);
   const label=element('span','damage-replay-role',role==='attacker'?(heal?'Curador':'Atacante'):(heal?'Curado':'Alvo'));
   node.append(frame,name,label);return node
  }
  function play(){
   if(current||!queue.length)return;
   const event=queue.shift();current=event;const heal=event.kind==='heal',claws=event.attacker.kind==='monster'&&event.target.kind==='hero',fatal=!heal&&(claws||event.target.kind==='monster')&&total(event.before)>0&&total(event.after)===0;
   const d=getDialog();d.replaceChildren();d.classList.toggle('is-heal',heal);d.classList.toggle('is-fatal',false);d.classList.toggle('fatal-windup',false);d.classList.toggle('fatal-pending',fatal);
   const top=element('header','damage-replay-header'),head=element('div','damage-replay-headcopy');
   const title=element('h2','damage-replay-title',event.target.name);title.id='damageReplayTitle';
   const sub=element('div','damage-replay-vitals',total(event.before)+' / '+total(event.max)+' PV');
   head.append(title,sub);
   const skip=element('button','damage-replay-skip','Pular');skip.type='button';skip.addEventListener('click',finish);top.append(head,skip);
   const result=element('div','damage-replay-result'),points=element('strong','damage-replay-damage',heal?'+'+event.healed+' PV':event.lost?'−'+event.lost+' PV':'0 PV');
   result.append(points);
   if(!heal&&event.blocked)result.append(element('span','damage-replay-shield','−'+event.blocked+' proteção'));
   const grid=element('div','damage-replay-grid modal-grid');grid.setAttribute('role','img');
   const cells=[],hits=[];
   function cellRender(i,life,shield){
    const c=cells[i];renderCell(c,life,event.max[i],shield);
    c.classList.toggle('damage-replay-gone',event.max[i]>0&&life===0&&shield===0);
    if(event.max[i]>0&&life===0&&shield===0)c.textContent='';
   }
   for(let i=0;i<81;i++){
    const c=element('span','cell damage-replay-cell');cells.push(c);grid.append(c);cellRender(i,event.before[i],event.shieldBefore[i]);
    if(event.before[i]!==event.after[i]||event.shieldBefore[i]!==event.shieldAfter[i])hits.push(i)
   }
   grid.setAttribute('aria-label','Grid de vida antes '+(heal?'da cura: ':'do dano: ')+total(event.before)+' PV.');
   const route=element('div','damage-replay-route'),arrow=element('span','damage-replay-arrow','→');arrow.setAttribute('aria-hidden','true');
   route.append(identity(event.attacker,'attacker',heal),arrow,identity(event.target,'target',heal));
   const footer=element('p','damage-replay-footer','');
   footer.setAttribute('role','status');
   d.append(top,result,grid,route,footer);
   try{d.showModal()}catch{current=null;queue=[];return}
   result.classList.add('damage-replay-result-in');
   const instant=reducedMotion();
   const special=!heal&&!instant&&event.attacker.kind==='monster'&&event.attack
    ?monsterHits[event.attacker.monster_id]?.[event.attack.monsterSkill??0]:null;
   const [fx,tint]=special?special.split(':'):[instant?'':impactStyle(event,skillRange)];
   const tone=tint?'strike-tone-'+tint:null;
   const lead=({rend:190,crush:230,blast:280,ranged:270,arcane:300})[fx]??(fx?170:0);
   const pause=instant?100:450,step=instant?0:Math.min(fx==='ranged'||fx==='blast'?88:fx==='crush'?26:55,Math.floor(330/Math.max(1,hits.length)));
   // A blade sweeps diagonally. A spell expands outwards from the affected area.
   if(fx==='melee'||fx==='runic')hits.sort((a,b)=>(a%9-Math.floor(a/9))-(b%9-Math.floor(b/9)));
   if(fx==='rend')hits.sort((a,b)=>(a%9+Math.floor(a/9))-(b%9+Math.floor(b/9)));
   if((fx==='arcane'||fx==='crush')&&hits.length){
    const x=total(hits.map(i=>i%9))/hits.length,y=total(hits.map(i=>Math.floor(i/9)))/hits.length;
    const radius=i=>(i%9-x)**2+(Math.floor(i/9)-y)**2;
    hits.sort((a,b)=>radius(a)-radius(b));
   }
   hits.forEach((i,index)=>{
    if(fx)later(()=>{
     if(current!==event)return;
     const c=cells[i];
     const styles=['strike-cell','strike-'+fx];
     if(tone)styles.push(tone);
     c.classList.add(...styles);
     later(()=>c.classList.remove(...styles),980);
    },pause+step*index-lead);
    later(()=>{
     if(current!==event)return;
     const c=cells[i],l=heal?event.after[i]-event.before[i]:event.before[i]-event.after[i],sh=event.shieldBefore[i]-event.shieldAfter[i];
     if(!fx)c.classList.add(heal?'damage-replay-heal-impact':l?'damage-replay-impact':'damage-replay-protection-impact');
     later(()=>{
      if(current!==event)return;
      cellRender(i,event.after[i],event.shieldAfter[i]);
      const float=element('span','damage-replay-float'+(!l?' is-shield':''),(heal?'+':'−')+(l||sh));
      c.append(float);
      if(l&&sh)c.append(element('span','damage-replay-float is-shield is-extra','−'+sh));
     },instant?0:fx?80:150);
    },pause+step*index)
   });
   later(()=>{
    if(current!==event)return;
    sub.textContent=total(event.after)+' / '+total(event.max)+' PV';
    grid.setAttribute('aria-label','Grid de vida após '+(heal?'a cura: ':'o dano: ')+total(event.after)+' PV.');
    if(heal){footer.textContent=total(event.before)===0?'Reviveu!':'Vida recuperada';}else if(total(event.after)===0){footer.textContent='Derrotado';footer.classList.add('is-defeated')}
   },pause+step*hits.length+(instant?20:180));
   if(fatal&&!instant)later(()=>{if(current===event)d.classList.add('fatal-windup')},1450);
   if(fatal)later(()=>{
    if(current!==event)return;
    // Duplicate the final visual grid, not the combat state. Clip each copy
    // along the same diagonal and separate the two halves after the slash.
    const overlay=element('div','damage-replay-fatal-overlay');
    overlay.setAttribute('aria-hidden','true');
    for(const side of (claws?['shard1','shard2','shard3','shard4']:['upper','lower'])){
     const half=grid.cloneNode(true);
     half.classList.add('damage-replay-fatal-half','fatal-'+side);
     half.removeAttribute('role');half.removeAttribute('aria-label');
     for(const n of half.querySelectorAll('.damage-replay-float'))n.remove();
     for(const n of half.querySelectorAll('.damage-replay-cell'))n.classList.remove('damage-replay-impact','damage-replay-protection-impact');
     overlay.append(half);
    }
    const slash=element('div',claws?'claw-strike':'damage-replay-fatal-slash');
    if(claws){for(let i=1;i<=3;i++)slash.append(element('span','claw-tear claw-'+i))}else
    slash.append(element('span','damage-replay-fatal-blade'),element('span','damage-replay-fatal-trail'),element('span','damage-replay-fatal-edge'));
    const sparks=element('div','damage-replay-fatal-sparks');for(let i=0;i<12;i++)sparks.append(element('span','fatal-spark'));
    overlay.append(element('div','damage-replay-fatal-flash'),element('div','damage-replay-fatal-shockwave'),slash,sparks);grid.append(overlay);
    grid.classList.add('fatal-severed');d.classList.remove('fatal-windup');d.classList.add('is-fatal');
    footer.textContent=claws?'DANO FATAL · Herói derrotado':'DANO FATAL · Monstro derrotado';
   },instant?500:1900);
   later(finish,fatal?4500:3000)
  }
  function receive(events,room,arena){
   if(!Array.isArray(events))return;
   const list=events.filter(valid).sort((a,b)=>a.id-b.id);
   if(roomKey!==room){reset();roomKey=room;arenaKey=arena;initialized=false;lastId=0}
   if(!initialized){initialized=true;lastId=list.reduce((n,e)=>Math.max(n,e.id),0);arenaKey=arena;return}
   if(arenaKey!==arena){reset();arenaKey=arena}
   for(const e of list){if(e.id<=lastId)continue;lastId=e.id;queue.push(e)}
   schedule()
  }
  return {receive,reset};
 }
 window.AndaresDamageVisual={create,valid};
})();
