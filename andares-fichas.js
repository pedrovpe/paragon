(()=>{'use strict';
const $=id=>document.getElementById(id), names=['Guerreira','Guerreiro','Clériga','Clérigo','Arqueira','Arqueiro','Maga','Mago','Ladina','Ladino','Necromante F','Necromante M','Bardo F','Bardo M','Paladina','Paladino'], key='paragon.andares.playtest.v1', sum=a=>a.reduce((s,v)=>s+v,0), clamp=(v,a,b)=>Math.max(a,Math.min(b,Math.trunc(Number(v)||0))), copy=a=>a.slice(), empty=()=>Array(81).fill(0);
let pack=null,hero=null,state=null,states={},test=null,modalMode='damage';
const RST=window.AndaresResistance;
const onlineMode=document.body.classList.contains('andares-online');let onlineCtx=null,onlineRecord=null,onlinePending=null,onlineSaving=false,onlineError=false,onlineRows=[];
if(!onlineMode)try{states=JSON.parse(localStorage.getItem(key)||'{}')||{}}catch{}
const db=()=>new Promise((res,rej)=>{const r=indexedDB.open('paragon-andares-v1',1);r.onupgradeneeded=()=>r.result.createObjectStore('packs');r.onsuccess=()=>res(r.result);r.onerror=()=>rej(r.error)});
async function stored(write){const d=await db();return new Promise((res,rej)=>{const tx=d.transaction('packs',write?'readwrite':'readonly'),s=tx.objectStore('packs'),r=write?s.put(write,'heroes'):s.get('heroes');let value;r.onsuccess=()=>value=r.result;tx.oncomplete=()=>{d.close();res(value)};tx.onerror=()=>{d.close();rej(tx.error)};tx.onabort=()=>{d.close();rej(tx.error)}})}
const gridValid=a=>Array.isArray(a)&&a.length===81&&a.every(v=>Number.isInteger(v)&&v>=0&&v<=9), boxValid=a=>Array.isArray(a)&&a.length===4&&a.every(v=>Number.isFinite(v)&&v>=0&&v<=100);
function validate(p){if(p?.version!==1||p.heroes?.length!==16)throw Error('Pacote incompatível: são necessárias as 16 fichas.');p.heroes.forEach((h,i)=>{if(h.id!==String(i+1)||h.name!==names[i]||!(/^data:image\/webp;base64,[A-Za-z0-9+/=]+$/.test(h.image)||h.image==='./universos/andares/fichas/'+h.id+'.webp')||!gridValid(h.life?.cells)||sum(h.life.cells)!==h.stats?.hp||!boxValid(h.life.box)||!['hp','guard','mana','cor','agi','ins','esp','level','dice','move','initiative'].every(k=>boxValid(h.boxes?.[k]))||h.skills?.length!==3||!h.skills.every(s=>gridValid(s.cells)&&boxValid(s.card)&&['damage','heal','shield','none'].includes(s.kind)))throw Error('Ficha inválida: '+names[i])});return p}
const ESSENCES_MAX=999999999;
function fresh(h){return {...h.stats,max:copy(h.life.cells),life:copy(h.life.cells),shield:empty(),manaMax:h.stats.mana,diceMax:3,essences:0,resistanceBonus:RST.blank()}}
function normalize(h,s){let f=fresh(h);if(!s||!gridValid(s.max)||!gridValid(s.life)||!gridValid(s.shield))return f;f.essences=clamp(s.essences??0,0,ESSENCES_MAX);f.diceMax=clamp(s.diceMax??3,3,6);for(const k of ['guard','mana','manaMax','cor','agi','ins','esp','level','dice','move'])f[k]=clamp(s[k]??f[k],['level','guard'].includes(k)?1:0,k==='level'?12:k==='dice'?f.diceMax:k==='mana'||k==='manaMax'?999:99);f.resistanceBonus=RST.normalize(s.resistanceBonus,f.level);f.max=copy(s.max);f.life=s.life.map((v,i)=>Math.min(v,f.max[i]));f.shield=s.shield.map((v,i)=>f.max[i]?v:0);f.mana=Math.min(f.mana,f.manaMax);f.skillGrids={};for(let i=0;i<3;i++)if(h.skills[i].kind==='damage'&&gridValid(s.skillGrids?.[i]))f.skillGrids[i]=copy(s.skillGrids[i]);return f}
function persist(){if(onlineMode){queueOnlineSave();return}states[hero.id]=state;try{localStorage.setItem(key,JSON.stringify(states));$('status').textContent='Alterações salvas neste navegador.'}catch{$('status').textContent='Não foi possível gravar no armazenamento local.'}}
function make(tag,text,cls){const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(cls)e.className=cls;return e}
function btn(text,fn,cls){const b=make('button',text,cls);b.type='button';b.onclick=fn;return b}
function label(text,node){const l=make('label',text+' ');l.append(node);return l}
function setBox(e,b){['left','top','width','height'].forEach((k,i)=>e.style[k]=b[i]+'%')}
function color(v,kind){if(!v)return '#1e2d3e';const palette=kind==='damage'?['#ae4658','#923547','#782b3b']:kind==='shield'?['#386b9d','#2f5c8c','#244971']:['#39765a','#2f654d','#254f3d'];return palette[Math.min(v,3)-1]}
function renderCell(el,v,max,shield,kind='heal',original=false){el.replaceChildren();el.classList.toggle('inactive',!max);el.classList.toggle('depleted',!!max&&!v);el.classList.toggle('protected',shield>0);el.classList.toggle('original',original);if(original){el.style.backgroundColor='transparent';return}el.style.backgroundColor=!max?'#1e2d3e':!v?'#54363e':color(v,kind);el.style.color='#fff';el.textContent=!max?'':!v?'×':v>1||v<max||shield?String(v):'';if(shield)el.append(make('span','+'+shield,'shield-count'))}
function legend(kind='heal',target=false){const el=make('div',undefined,'grid-legend');const entries=target||kind==='life'?[['#39765a','Vida'],['#54363e','Esgotada'],['#78bfff','Proteção'],['#1e2d3e','Vazia']]:[[color(1,kind),kind==='damage'?'Dano':kind==='shield'?'Proteção':'Cura'],['#1e2d3e','Vazia']];if(target)entries.push(['#f7db9b','Molde']);for(const [c,t] of entries){const span=make('span');const swatch=make('i');swatch.style.backgroundColor=c;span.append(swatch,document.createTextNode(t));el.append(span)}return el}
function hot(b,title,fn,cls='',text=''){let e=btn(text,fn,'hot '+cls);e.setAttribute('aria-label',title);e.title=title;setBox(e,b);$('overlay').append(e);return e}
const displayAttr=v=>v>0?'+'+v:String(v), fieldNames={hp:'Vida atual',guard:'Guarda',mana:'Mana atual',cor:'COR',agi:'AGI',ins:'INS',esp:'ESP',level:'Nível',dice:'Dados Brancos',move:'Movimento',essences:'Essências'};
function renderEssences(){
 const counter=$('essencesCounter');if(!counter||!hero||!state)return;
 const value=clamp(state.essences,0,ESSENCES_MAX);
 $('essencesValue').textContent=value.toLocaleString('pt-BR');
 counter.setAttribute('aria-label','Essências: '+value+'. Clique para alterar o total.');
 counter.onclick=()=>editNumber('essences');
}
function render(){if(!hero)return;renderEssences();$('overlay').replaceChildren();$('sheetImage').alt='Ficha de '+hero.name;$('sheetImage').src=hero.image.startsWith('./')?hero.image+'?v=resistencias-1':hero.image;drawSheetFields(hero,state,onlineRecord?.id,hot);drawOwnBuffs();if(onlineMode&&onlineRecord)inventoryRefresh()}
function drawSheetFields(hero,state,characterId,hot){
const casting=i=>activeBuffs.find(b=>b.caster===characterId&&b.index===i);
const buffs=buffTotals(characterId),vals={hp:sum(state.life),guard:state.guard,mana:state.mana};for(const k of ['hp','guard','mana']){const extra=k==='guard'?buffs.guard:0;const field=hot(hero.boxes[k],fieldNames[k]+(extra?' · base '+vals[k]+' + '+extra+' buff':''),()=>editNumber(k),'value'+(extra?' buff-stat':''),String(vals[k]+extra));if(extra)field.append(make('span','+'+extra,'buff-stat-tag'))}for(const k of ['cor','agi','ins','esp'])hot(hero.boxes[k],k.toUpperCase(),()=>editNumber(k),'value attr',displayAttr(state[k]));hot(hero.boxes.level,'Alterar nível',()=>editNumber('level'),'level','HERÓI · NV. '+state.level);hot(hero.boxes.dice,'Alterar Dados Brancos',()=>editNumber('dice'),'footer','Reserva: '+state.dice+' Dados Brancos (máx. '+state.diceMax+').');hot(hero.boxes.move,'Alterar movimento',()=>editNumber('move'),'footer'+(buffs.move?' buff-stat':''),'Movimento: '+(state.move+buffs.move)+' espaços.'+(buffs.move?' (+'+buffs.move+' buff)':''));hot(hero.boxes.initiative,'Iniciativa calculada pela AGI',()=>editNumber('agi'),'footer','Iniciativa: 2D6 + AGI ('+displayAttr(state.agi)+').');
renderSheetResistances(hero,state,hot);
const grid=hot(hero.life.box,'Abrir Grid de vida',openLife,'gridhot');for(let i=0;i<81;i++){const c=make('span',undefined,'mini-cell');renderCell(c,state.life[i],state.max[i],state.shield[i],'heal',state.life[i]===hero.life.cells[i]&&state.max[i]===hero.life.cells[i]&&!state.shield[i]);grid.append(c)}
hero.skills.forEach((s,i)=>{const card=hot(s.card,'Abrir '+s.name,()=>openSkill(i),'skill'+(casting(i)?' buff-active-skill':''));if(casting(i))card.append(make('span','BUFF ATIVO','buff-skill-tag'));if(s.kind==='damage'&&gridValid(state.skillGrids?.[i])){const g=hot(s.box,'Abrir '+s.name,()=>openSkill(i),'gridhot attack-sheet-grid');for(const v of state.skillGrids[i]){const c=make('span',v>1?String(v):'','mini-cell');c.style.backgroundColor=v?color(v,'damage'):'#e7e5d8';g.append(c)}}});}
const damageLabel=k=>String(k||'').split('+').map(t=>RST.labels[t]||'—').join(' / ');
function typeBadge(k){const el=make('span',undefined,'damage-type-badge');for(const t of String(k||'').split('+'))if(RST.keys.includes(t))el.append(RST.icon(t));el.append(make('span',damageLabel(k)));return el}
function typesLine(types){const el=make('div',undefined,'damage-types-line');for(const k of types||[])el.append(typeBadge(k));return el}
function heroResistanceValues(){return RST.total(hero.resistances,state.resistanceBonus)}
function resistanceList(values){const el=make('div',undefined,'resistance-list');for(const k of RST.keys){const item=make('span',undefined,'resistance-item');item.title=damageLabel(k);item.setAttribute('aria-label',damageLabel(k)+': '+(values?.[k]||0));item.append(RST.icon(k),make('strong',String(values?.[k]||0)));el.append(item)}return el}
function renderSheetResistances(hero,state,hot){
 if(!hero.resistances)return;
 const vals=RST.total(hero.resistances,state.resistanceBonus);RST.keys.forEach((k,i)=>{
  const e=hot([1170/2245.983*100,(930+i*100)/3176.462*100,222/2245.983*100,95/3176.462*100],damageLabel(k)+': '+vals[k]+' · Clique para distribuir pontos',()=>editResistance(k),'sheet-resistance');
  e.append(RST.icon(k),make('strong',String(vals[k])));
 });
}
function editResistance(k){
 rememberRoomDialog('resistance',{type:k});const b=open('Resistências · '+hero.name);
 const values=heroResistanceValues(),spent=RST.spent(state.resistanceBonus),remaining=state.level-1-spent;
 const summary=make('p',remaining+' ponto'+(remaining===1?'':'s')+' disponível'+(remaining===1?'':'is')+' · '+spent+'/'+(state.level-1)+' distribuídos','skill-summary');b.append(summary);
 b.append(make('p','2 pontos iniciais fixos da classe + 1 por nível acima do primeiro. Toque em + ou − para distribuir os pontos ganhos.','dialog-note'));
 const list=make('div',undefined,'resistance-edit-list');for(const key of RST.keys){
 const row=make('div',undefined,'resistance-edit-row');if(k===key)row.classList.add('resistance-edit-selected');
 const info=make('span');info.append(typeBadge(key),make('small','Base '+(hero.resistances?.[key]||0)+' · +' +(state.resistanceBonus[key]||0),'sub'));
 const minus=btn('−',()=>{if(!state.resistanceBonus[key])return;state.resistanceBonus[key]--;finish();editResistance(key)},'resistance-step');
 const plus=btn('+',()=>{if(RST.spent(state.resistanceBonus)>=state.level-1)return;state.resistanceBonus[key]++;finish();editResistance(key)},'resistance-step');
 minus.disabled=!state.resistanceBonus[key];plus.disabled=remaining<=0;minus.setAttribute('aria-label','Remover ponto de '+damageLabel(key));plus.setAttribute('aria-label','Adicionar ponto de '+damageLabel(key));
 row.append(info,minus,make('strong',String(values[key])),plus);list.append(row);
 }b.append(list,btn('Concluir',()=>$('dialog').close(),'primary'));
}
function resistanceAttackSummary(preview){
 const el=make('div',undefined,'resistance-attack-summary');el.append(typeBadge(preview.damageType),make('strong','Resistência '+preview.resistance+' · −'+preview.removed+' de dano no molde'),make('span',sum(preview.raw)+' → '+sum(preview.pattern)+' dano','resistance-total'));
 return el;
}
async function getResistedPreview(kind,actor,attack,target){
 const p=await onlineRPC('andares_resistance_preview',{p_kind:kind,p_actor:actor,p_attack:attack,p_target:target});
 if(!gridValid(p?.pattern)||!gridValid(p?.raw)||!String(p.damageType||'').split('+').every(t=>RST.keys.includes(t))||p.pattern.some((v,i)=>v>p.raw[i])||p.removed!==sum(p.raw)-sum(p.pattern))throw Error('Resposta inválida do sistema de resistências.');
 return p;
}
function resistanceLoadError(e){return ['PGRST202','42883'].includes(e?.code)?'O sistema de resistências precisa da migração andares-resistencias-supabase.sql no Supabase. Nenhum dano foi aplicado.':window.EdenRooms.message(e)}
function resistedPatternDetails(preview){const d=make('details',undefined,'resisted-mold-details');d.append(make('summary','Ver molde de ataque adaptado'));const grid=makeGrid(preview.pattern,'damage');for(let i=0;i<81;i++)if(preview.raw[i]>preview.pattern[i]){grid.children[i].classList.add('resistance-reduced-cell');grid.children[i].title='Resistência removeu '+(preview.raw[i]-preview.pattern[i])+' ponto(s)'}d.append(grid);return d}
function selectHero(id){hero=pack.heroes.find(h=>h.id===id)||pack.heroes[0];state=normalize(hero,states[hero.id]);$('heroSelect').value=hero.id;render()}
function activate(p){pack=validate(p);$('heroSelect').replaceChildren(...pack.heroes.map(h=>{const o=make('option',h.name);o.value=h.id;return o}));$('app').hidden=false;$('importPanel').hidden=true;selectHero(hero?.id||'1')}
function open(title,mode=''){$('dialog').classList.toggle('shop-card-only',mode==='shop-card-only');$('dialogTitle').textContent=title;$('dialogBody').replaceChildren();if(!$('dialog').open)$('dialog').showModal();return $('dialogBody')}
function finish(){persist();render()}
function changeLife(total){let diff=total-sum(state.life);for(let i=0;i<81&&diff!==0;i++){if(diff<0){const v=Math.min(state.life[i],-diff);state.life[i]-=v;diff+=v}else{const v=Math.min(state.max[i]-state.life[i],diff);state.life[i]+=v;diff-=v}}}
function editNumber(k){rememberRoomDialog('number',{field:k});const b=open(fieldNames[k]);const input=make('input');input.type='number';input.className='number-field';input.step='1';input.min=k==='level'||k==='guard'?1:0;input.max=k==='essences'?ESSENCES_MAX:k==='hp'?sum(state.max):k==='mana'?state.manaMax:k==='level'?12:k==='dice'?state.diceMax:99;input.value=k==='hp'?sum(state.life):state[k];if(k==='essences'){input.inputMode='numeric';input.setAttribute('aria-label','Quantidade de Essências')}b.append(input);if(k==='essences')b.append(make('p','Informe o total atual de Essências do personagem.','dialog-note'));if(k==='hp')b.append(make('p','Vida máxima: '+sum(state.max)+'. Para mudar as casas ou a vida máxima, abra o Grid de vida.','dialog-note'));if(k==='dice'){const m=make('input');m.type='number';m.min='3';m.max='6';m.step='1';m.value=state.diceMax;m.className='number-field';b.append(label('Capacidade da reserva (playtest)',m),make('p','Capacidade inicial: 3. Aumente até 6 para testar rolagens com 8 dados.','dialog-note'));m.oninput=()=>input.max=String(clamp(m.value,3,6));b.append(btn('Salvar',()=>{state.diceMax=clamp(m.value,3,6);state.dice=clamp(input.value,0,state.diceMax);finish();$('dialog').close()},'primary'))}else if(k==='mana'){const m=make('input');m.type='number';m.min='0';m.max='999';m.value=state.manaMax;m.className='number-field';b.append(label('Mana máxima',m));m.oninput=()=>input.max=String(clamp(m.value,0,999));input.dataset.maxInput='1';b.append(btn('Salvar',()=>{state.manaMax=clamp(m.value,0,999);state.mana=clamp(input.value,0,state.manaMax);finish();$('dialog').close()},'primary'))}else b.append(btn('Salvar',()=>{const v=clamp(input.value,+input.min,+input.max);if(k==='hp')changeLife(v);else if(k==='level'&&RST.spent(state.resistanceBonus)>v-1){b.append(make('p','Devolva os pontos de resistência excedentes antes de diminuir o nível.','warning'));return}else state[k]=v;finish();$('dialog').close()},'primary'));input.focus();input.select()}
function openLife(){modalMode='damage';lifeModal()}
function lifeModal(){rememberRoomDialog('life',{mode:modalMode});const b=open('Grid de vida · '+hero.name);b.append(make('p','Vida '+sum(state.life)+' / '+sum(state.max)+' · Proteção '+sum(state.shield),'skill-summary'));const controls=make('div',undefined,'controls');for(const [mode,title] of [['damage','Dano −1'],['heal','Cura +1'],['shield','Escudo +1'],['unshield','Escudo −1'],['maxplus','Vida máx. +1'],['maxminus','Vida máx. −1']])controls.append(btn(title,()=>{modalMode=mode;lifeModal()},mode===modalMode?'active':''));b.append(controls);const g=make('div',undefined,'modal-grid');for(let i=0;i<81;i++){const c=btn('',()=>{if(modalMode==='maxplus'){if(state.max[i]<9){state.max[i]++;state.life[i]++}}else if(modalMode==='maxminus'){state.max[i]=Math.max(0,state.max[i]-1);state.life[i]=Math.min(state.life[i],state.max[i]);if(!state.max[i])state.shield[i]=0}else if(state.max[i]){if(modalMode==='damage'){if(state.shield[i])state.shield[i]--;else state.life[i]=Math.max(0,state.life[i]-1)}else if(modalMode==='heal')state.life[i]=Math.min(state.max[i],state.life[i]+1);else if(modalMode==='shield')state.shield[i]=Math.min(9,state.shield[i]+1);else state.shield[i]=Math.max(0,state.shield[i]-1)}finish();lifeModal()},'cell');renderCell(c,state.life[i],state.max[i],state.shield[i]);c.disabled=!state.max[i]&&modalMode!=='maxplus';c.setAttribute('aria-label','Casa '+(i+1)+': '+state.life[i]+'/'+state.max[i]+', proteção '+state.shield[i]);g.append(c)}b.append(g,legend('life'),make('p','A proteção absorve o dano primeiro. A cura não ultrapassa o valor máximo da casa. O modo Vida máx. permite expandir o Grid durante o playtest.','dialog-note'));const r=make('div',undefined,'controls');r.append(btn('Curar tudo',()=>{state.life=copy(state.max);finish();lifeModal()}),btn('Remover escudos',()=>{state.shield=empty();finish();lifeModal()}),btn('Concluir',()=>$('dialog').close(),'primary'));b.append(r)}
function makeGrid(cells,kind){const g=make('div',undefined,'modal-grid');cells.forEach(v=>{let c=make('span',undefined,'cell');renderCell(c,v,v,0,kind);g.append(c)});return g}
function targetFor(id){if(id==='self')return state;if(id==='test'){if(!test)test={max:Array(81).fill(2),life:Array(81).fill(2),shield:empty()};return test}const h=pack.heroes.find(h=>h.id===id);if(!h)return null;states[id]=normalize(h,states[id]);return states[id]}
function saveTarget(id){if(id==='self')finish();else if(id!=='test'){try{localStorage.setItem(key,JSON.stringify(states))}catch{}}}
function openSkill(index,resume=null){const s=hero.skills[index];if(onlineMode&&buffDef(index)){openBuffSkill(index);return;}if(s.kind==='damage'){openDamageSkill(index,resume);return;}if(s.kind==='shield'&&onlineMode){openShieldSkill(index);return;}if(s.kind==='heal'&&onlineMode){openHealSkill(index);return;}let chosen='self',rotation=clamp(resume?.rotation??0,0,3),anchor=clamp(resume?.anchor??40,0,80);rememberRoomDialog('skill',{index,rotation,anchor});const b=open(s.name);const skillAttr=s.meta.match(/\b(COR|AGI|INS|ESP)\b/);if(skillAttr)b.append(btn('Rolar teste de '+skillAttr[1],()=>openDiceRoll(s.name,skillAttr[1].toLowerCase()),'dice-launch'));b.append(make('p','Nv. '+s.level+' · '+(s.cooldown?'Recarga: '+s.cooldown+' turnos':'1 uso por combate')+' · Alcance '+s.range+' · '+s.mana+' Mana','skill-summary'),make('p',s.meta),make('p',s.summary,'skill-summary'),make('p',s.type),make('p',s.effect));if(state.level<s.level)b.append(make('p','Habilidade ainda não liberada neste nível. A prévia e o teste manual continuam disponíveis.','warning'));if(s.kind==='none'){b.append(make('p','Esta habilidade não utiliza Grid. Seu efeito será integrado ao combate futuramente.','dialog-note'));return}b.append(makeGrid(s.cells,s.kind),legend(s.kind));b.append(make('h2',s.kind==='heal'?'Testar cura':'Testar proteção'));b.append(make('p','Modo de teste: não há inimigos, turnos, recargas ou efeitos automáticos nesta etapa. Selecione um alvo e posicione o molde.','dialog-note'));const sel=make('select');const options=s.kind==='damage'?[['test','Inimigo de teste']]:[['self','Próprio herói'],...(onlineMode?[]:pack.heroes.filter(h=>h.id!==hero.id).map(h=>[h.id,h.name]))];for(const [v,t] of options){let o=make('option',t);o.value=v;sel.append(o)}sel.value=chosen;const stats=make('p','','skill-summary'),wrap=make('div'),row=make('div',undefined,'controls');b.append(label('Alvo',sel),stats,row,wrap,legend(s.kind,true));
const occupied=()=>{let m=new Map();s.cells.forEach((v,i)=>{if(!v)return;let x=i%9-4,y=Math.floor(i/9)-4;for(let j=0;j<rotation;j++)[x,y]=[-y,x];x+=anchor%9;y+=Math.floor(anchor/9);if(x>=0&&x<9&&y>=0&&y<9)m.set(y*9+x,v)});return m};
function draw(){rememberRoomDialog('skill',{index,rotation,anchor});const t=targetFor(chosen);stats.textContent='Vida '+sum(t.life)+' / '+sum(t.max)+' · Proteção '+sum(t.shield);const m=occupied(),g=make('div',undefined,'modal-grid');for(let i=0;i<81;i++){const c=btn('',()=>{anchor=i;draw()},'cell');renderCell(c,t.life[i],t.max[i],t.shield[i]);if(m.has(i)){c.classList.add('preview');const shieldBadge=c.querySelector('.shield-count');c.textContent=(s.kind==='damage'?'−':'+')+m.get(i);if(shieldBadge)c.append(shieldBadge);c.style.color='#fff';c.style.backgroundColor=color(m.get(i),s.kind)}c.setAttribute('aria-label','Posicionar molde na casa '+(i+1));g.append(c)}wrap.replaceChildren(g)}
row.append(btn('Girar 90°',()=>{rotation=(rotation+1)%4;draw()}));if(s.kind==='damage')row.append(btn('Restaurar inimigo de teste',()=>{test=null;draw()}));sel.onchange=()=>{chosen=sel.value;draw()};b.append(btn('Aplicar molde de teste',()=>{const t=targetFor(chosen);const ignore=s.kind==='damage'&&/ignora? a proteção|ignore a proteção/i.test(s.effect);for(const [i,v] of occupied()){if(!t.max[i])continue;if(s.kind==='damage'){let d=v;if(!ignore){const absorbed=Math.min(d,t.shield[i]);t.shield[i]-=absorbed;d-=absorbed}t.life[i]=Math.max(0,t.life[i]-d)}else if(s.kind==='heal')t.life[i]=Math.min(t.max[i],t.life[i]+v);else t.shield[i]=Math.min(9,t.shield[i]+v)}saveTarget(chosen);draw()},'primary'));b.append(make('p','O molde aplica apenas uma ocorrência do Grid. Ataques múltiplos e efeitos especiais devem ser testados manualmente. Nenhuma Mana é consumida automaticamente.','dialog-note'));draw()}


/* Damage skill editor and authoritative room attack. A placement is one occurrence of the mold. */
const damagePattern=index=>gridValid(state.skillGrids?.[index])?state.skillGrids[index]:hero.skills[index].cells;
function attackPlacement(pattern,anchor,rotation){
 const hit=new Map();for(let i=0;i<81;i++){const v=pattern[i];if(!v)continue;let x=i%9-4,y=Math.floor(i/9)-4;for(let j=0;j<rotation;j++)[x,y]=[-y,x];x+=anchor%9;y+=Math.floor(anchor/9);if(x>=0&&x<9&&y>=0&&y<9)hit.set(y*9+x,v)}return hit
}
function attackLoss(pattern,life,anchor,rotation){let total=0;for(const [i,v] of attackPlacement(pattern,anchor,rotation))total+=Math.min(life[i],v);return total}
function openDamageSkill(index,resume=null,fromBuff=false){
 const s=hero.skills[index],b=open(s.name),attr=s.meta.match(/\b(COR|AGI|INS|ESP)\b/);let mode=[-1,0,1].includes(resume?.mode)?resume.mode:0;
 b.append(make('p','Nv. '+s.level+' · '+(s.cooldown?'Recarga: '+s.cooldown+' turnos':'1 uso por combate')+' · Alcance '+s.range+' · '+s.mana+' Mana','skill-summary'),make('p',s.type),typeBadge(s.damageType),make('p',s.effect));
 if(state.level<s.level)b.append(make('p','Habilidade ainda não liberada neste nível. Você pode consultar e modificar o molde.','warning'));
 const summary=make('p','','skill-summary'),tools=make('div',undefined,'controls damage-edit-tools'),g=make('div',undefined,'modal-grid damage-edit-grid'),actions=make('div',undefined,'damage-skill-actions');
 const modeButtons=[['Visualizar',0],['+ Aumentar',1],['− Diminuir',-1]].map(([title,n])=>{const c=btn(title,()=>{mode=n;draw()});tools.append(c);return [c,n]});
 tools.append(btn('Restaurar original',()=>{if(!confirm('Restaurar o molde original desta habilidade?'))return;delete (state.skillGrids||{})[index];finish();draw()}));
 const saveNote=make('p','Toque em uma casa para aumentar ou diminuir seu valor. De 0 a 9; as alterações são salvas na ficha.','dialog-note');
 const roll=attr?btn('Rolar '+({COR:'Corpo',AGI:'Agilidade',INS:'Instinto',ESP:'Espírito'}[attr[1]]),()=>openDiceRoll(s.name,attr[1].toLowerCase(),null,true),'dice-launch'):null;
 if(roll)actions.append(roll);
 const attack=btn('Dar dano',()=>openDamageTargets(index),'damage-launch');attack.disabled=!onlineMode||state.level<s.level||sum(state.life)<=0;actions.append(attack);
 function draw(){rememberRoomDialog('skill',{index,mode});const pattern=damagePattern(index);summary.textContent=sum(pattern)+' DANO POR MOLDE · '+pattern.filter(Boolean).length+' CASAS';attack.disabled=!onlineMode||state.level<s.level||sum(state.life)<=0||!sum(pattern);for(const [c,n] of modeButtons){c.classList.toggle('active',mode===n);c.setAttribute('aria-pressed',String(mode===n))}
  g.replaceChildren();for(let i=0;i<81;i++){const v=pattern[i],c=btn('',()=>{if(!mode)return;const next=copy(damagePattern(index));next[i]=clamp(next[i]+mode,0,9);if(next[i]===v)return;state.skillGrids??={};state.skillGrids[index]=next;finish();draw()},'cell');renderCell(c,v,v,0,'damage');c.disabled=!mode;c.setAttribute('aria-label','Casa '+(i+1)+' · dano '+v);g.append(c)}
 }
 b.append(summary,tools,g,actions,legend('damage'),saveNote);appendBuffLink(b,index);
 if(!onlineMode)b.append(make('p','Entre em uma sala online para atacar monstros.','dialog-note'));
 draw()
}
function liveAttackTargets(){return boardRows.filter(t=>t.kind==='monster'&&t.monster_id&&t.monster_instance&&gridValid(t.monster_life)&&t.hp>0&&monsterById(t.monster_id))}
async function refreshAttackBoard(){
 // Avoid sharing a stale polling response with a write in flight.
 if(boardBusy)throw Error('Aguarde a ação atual terminar.');
 const data=await onlineRPC('andares_board_state');boardEpoch++;boardApply(data);boardDraw()
}
async function openDamageTargets(index){
 if(!onlineMode||!onlineRecord||(onlineCtx?.role!=='jogador'&&!controllingBot()))return;
 rememberRoomDialog('targets',{index});const b=open('Dar dano · '+hero.skills[index].name),status=make('p','Carregando inimigos vivos…','sub'),list=make('div',undefined,'attack-target-list');b.append(btn('← Voltar ao ataque',()=>openDamageSkill(index)),status,list);
 const draw=()=>{if(!list.isConnected)return;list.replaceChildren();const targets=liveAttackTargets();status.textContent=targets.length?'Selecione um monstro vivo no combate.':'Nenhum monstro vivo disponível.';for(const t of targets){const m=monsterById(t.monster_id),c=btn('',()=>openDamagePlacement(index,t),'attack-target-card'),info=make('span');info.append(make('strong',t.token+' · '+m.name),make('span',t.hp+' / '+t.hp_max+' PV · Guarda '+m.guard,'sub'),resistanceList(m.resistances));c.append(monsterPortrait(m),info);list.append(c)}};
 try{await refreshAttackBoard();draw()}catch(e){if(list.isConnected)status.textContent=window.EdenRooms.message(e)}
}
async function openDamagePlacement(index,initial,resume=null,weapon=null){
 const m=monsterById(initial.monster_id);if(!m||!onlineRecord)return;
 const b=open('Preparando ataque · '+m.name),wait=make('p','Calculando resistências do alvo…','skill-summary');
 b.append(wait,btn('← Voltar',()=>weapon?inventoryTargets(weapon.item):openDamageTargets(index)));
 try{if(onlinePending||onlineSaving)throw Error('Aguarde o salvamento da ficha antes de atacar.');
 const preview=await getResistedPreview(weapon?'weapon':'skill',onlineRecord.id,weapon?weapon.item.id:index,initial.monster_instance);
 if(!wait.isConnected||!$('dialog').open)return;renderResistedDamage(index,initial,resume,weapon,preview);
 }catch(e){if(wait.isConnected)wait.textContent=resistanceLoadError(e)}
}
function renderResistedDamage(index,initial,resume,weapon,preview){
 const s=weapon?weapon.card:hero.skills[index],m=monsterById(initial.monster_id);if(!m)return;const pattern=copy(preview.pattern),rawPattern=copy(preview.raw);let complete=false,t=initial,rotation=clamp(resume?.rotation??0,0,3),anchor=clamp(resume?.anchor??40,0,80),locked=!!resume?.locked&&resume?.expected===JSON.stringify(initial.monster_life),sending=false;
 const b=open(s.name+' · '+t.token+' '+m.name),nav=make('div',undefined,'controls');nav.append(btn('← Escolher outro alvo',()=>weapon?inventoryTargets(weapon.item):openDamageTargets(index)));const status=make('p','','skill-summary'),instructions=make('p','Posicione o molde sobre o Grid. Clique ou toque para fixar; toque novamente para soltar.','dialog-note'),tools=make('div',undefined,'controls'),g=make('div',undefined,'modal-grid attack-target-grid'),feedback=make('p','','dialog-note');
 const rotate=btn('Girar 90°',()=>{rotation=(rotation+1)%4;draw()}),unlock=btn('Soltar molde',()=>{locked=false;draw()});tools.append(rotate,unlock);
 const apply=btn('Confirmar dano',async()=>{
  if(sending||boardBusy||!locked||complete||!attackLoss(rawPattern,t.monster_life,anchor,rotation))return;
  sending=true;draw();feedback.textContent='';
  try{
   if(onlinePending||onlineSaving){feedback.textContent='Salve as alterações da ficha antes de atacar.';return}
   const before=t.hp;
   const ok=await boardAction(weapon?'andares_weapon_attack':'andares_hero_attack',{p_character:onlineRecord.id,...(weapon?{p_card:weapon.item.id}:{p_skill:index}),p_token:t.token,p_instance:t.monster_instance,p_expected:t.monster_life,p_anchor:anchor,p_rotation:rotation,p_revision:onlineRecord.revision});
   if(!g.isConnected||!$('dialog').open)return;
   const latest=boardRows.find(r=>r.token===t.token&&r.monster_instance===t.monster_instance);
   if(ok&&latest){t=latest;complete=true;feedback.textContent='Dano aplicado: '+(before-t.hp)+' PV · '+(lastAttackResult?.removed??preview.removed)+' ponto(s) removidos pela resistência.'+(t.hp===0?' Monstro derrotado.':'');locked=false;return}
   const error=$('boardStatus').textContent||'Não foi possível aplicar o dano.';
   try{await refreshAttackBoard()}catch{}
   const refreshed=boardRows.find(r=>r.token===t.token&&r.monster_instance===t.monster_instance);
   if(refreshed&&gridValid(refreshed.monster_life))t=refreshed;else t={...t,hp:0};
   feedback.textContent=error;locked=false;complete=true;
  }finally{sending=false;if(g.isConnected)draw()}
 },'primary damage-launch');
 const cells=[];for(let i=0;i<81;i++){const c=btn('',()=>{if(sending||complete||t.hp<=0)return;if(locked){locked=false;anchor=i}else{anchor=i;locked=true}draw()},'cell');c.onpointerenter=e=>{if(e.pointerType==='mouse'&&!locked&&!sending&&!complete&&t.hp>0){anchor=i;draw()}};c.setAttribute('aria-label','Posicionar molde na casa '+(i+1));g.append(c);cells.push(c)}
 function draw(){if(!weapon)rememberRoomDialog('placement',{index,token:t.token,instance:t.monster_instance,anchor,rotation,locked:locked&&!sending,expected:JSON.stringify(t.monster_life)});const hit=attackPlacement(pattern,anchor,rotation),loss=attackLoss(pattern,t.monster_life,anchor,rotation),rawLoss=attackLoss(rawPattern,t.monster_life,anchor,rotation);status.textContent=m.name+' · '+t.hp+' / '+t.hp_max+' PV · Guarda '+m.guard;
  for(let i=0;i<81;i++){const c=cells[i],v=t.monster_life[i];renderCell(c,v,m.life[i],0);c.classList.toggle('attack-preview',hit.has(i));if(hit.has(i)){c.append(make('span','−'+hit.get(i),'attack-impact'));}c.classList.toggle('attack-anchor',locked&&i===anchor);c.disabled=sending||complete||t.hp<=0}
  apply.disabled=sending||complete||boardBusy||!locked||!rawLoss||t.hp<=0;apply.textContent=sending?'Aplicando…':'Confirmar dano · '+loss+' PV';rotate.disabled=unlock.disabled=sending||complete||t.hp<=0;unlock.disabled=unlock.disabled||!locked;
 }
 b.append(nav,status,resistanceAttackSummary(preview),resistedPatternDetails(preview),instructions,tools,g,legend('damage',true),apply,btn('Novo ataque',()=>openDamagePlacement(index,t,null,weapon)),feedback,make('p','Cada confirmação aplica uma ocorrência do molde. Teste de acerto, Mana, alcance, recarga, turnos e efeitos especiais continuam sob controle da mesa.','dialog-note'));draw()
}




/* Manual-duration positive effects. Base character stats remain untouched. */
const buffCatalog=[{"classId":"1","index":1,"name":"Postura da Valquíria","level":6,"kind":"shield","scope":"self","maxTargets":1,"attack":0,"guard":0,"move":0,"duration":"3 turnos","note":"Dano físico +50%; proteção expira após 3 turnos."},{"classId":"2","index":1,"name":"Fúria Inabalável","level":6,"kind":"shield","scope":"self","maxTargets":1,"attack":0,"guard":0,"move":0,"duration":"3 turnos","note":"Dano físico +50%; proteção expira após 3 turnos."},{"classId":"9","index":2,"name":"Valsa das Lâminas","level":12,"kind":"damage","scope":"self","maxTargets":1,"attack":0,"guard":2,"move":0,"duration":"Até o próximo turno","note":"Ative somente se acertar pelo menos um dos ataques."},{"classId":"13","index":1,"name":"Sinfonia da Coragem","level":6,"kind":"shield","scope":"others","maxTargets":2,"attack":1,"guard":0,"move":0,"duration":"3 rodadas","note":"+1 nos testes de ataque e movimento (não aumenta automaticamente os espaços)."},{"classId":"14","index":1,"name":"Marcha dos Heróis","level":6,"kind":"none","scope":"party","maxTargets":6,"attack":2,"guard":1,"move":1,"duration":"3 rodadas","note":"+2 nos testes de ataque, +1 Guarda e +1 espaço de movimento."},{"classId":"15","index":1,"name":"Escudo da Aurora","level":6,"kind":"shield","scope":"party","maxTargets":1,"attack":0,"guard":2,"move":0,"duration":"Até acabar a proteção / 3 rodadas","note":"+2 Guarda enquanto restar a proteção desta habilidade."},{"classId":"15","index":2,"name":"Último Bastião","level":12,"kind":"shield","scope":"party","maxTargets":6,"attack":0,"guard":0,"move":0,"duration":"2 rodadas","note":"Vida não pode cair abaixo de 1 PV durante o efeito; resolver manualmente."},{"classId":"16","index":0,"name":"Golpe Consagrado","level":1,"kind":"damage","scope":"self","maxTargets":1,"attack":0,"guard":1,"move":0,"duration":"Até o próximo turno","note":"Ative somente após acertar o golpe."},{"classId":"16","index":1,"name":"Retaliação Sagrada","level":6,"kind":"damage","scope":"self","maxTargets":1,"attack":0,"guard":0,"move":0,"duration":"3 rodadas","note":"Até 2 contra-ataques contra inimigo adjacente; controlar manualmente."},{"classId":"16","index":2,"name":"Fortaleza Sagrada","level":12,"kind":"shield","scope":"self","maxTargets":1,"attack":0,"guard":0,"move":0,"duration":"2 rodadas","note":"Aliados a até 2 espaços sofrem metade do dano por casa (arredondado para cima); resolver manualmente."}];
let activeBuffs=[],buffsShared=false;
const buffDef=index=>hero?buffCatalog.find(d=>d.classId===hero.id&&d.index===index):null;
const ownCast=index=>activeBuffs.find(b=>b.caster===onlineRecord?.id&&b.index===index);
const receivedBuffs=id=>id?activeBuffs.filter(b=>Array.isArray(b.targets)&&b.targets.includes(id)):[];
function buffTotals(id){return receivedBuffs(id).reduce((a,b)=>({attack:a.attack+(Number(b.attack)||0),guard:a.guard+(Number(b.guard)||0),move:a.move+(Number(b.move)||0)}),{attack:0,guard:0,move:0})}
function buffLabels(b){return [b.attack?'+'+b.attack+' acerto':'',b.guard?'+'+b.guard+' Guarda':'',b.move?'+'+b.move+' movimento':''].filter(Boolean).join(' · ')}
function drawOwnBuffs(){
 const host=$('ownBuffs');if(!host)return;host.replaceChildren();
 const received=receivedBuffs(onlineRecord?.id),cast=activeBuffs.filter(b=>b.caster===onlineRecord?.id),all=[...new Map([...received,...cast].map(b=>[b.id,b])).values()];
 host.hidden=!all.length;if(!all.length)return;
 host.append(make('h2','Buffs ativos'));
 for(const b of all){const own=received.some(x=>x.id===b.id),source=b.caster===onlineRecord?.id,item=make('article',undefined,'buff-card'),info=make('div');
  info.append(make('strong',b.name),make('p',(own?'Recebido de '+b.caster_name:'Conjurado em '+b.targets.length+' alvo(s)')+' · '+b.duration,'sub'),make('p',buffLabels(b)||b.note,'buff-value'));if(own&&buffLabels(b))info.append(make('p',b.note,'sub'));
  const remove=btn(source?'Retirar buff':'Retirar de mim',async()=>{if(!confirm('Encerrar este efeito '+(source?'em todos os alvos?':'em sua ficha?')))return;remove.disabled=true;const ok=await boardAction('andares_buff_remove',{p_buff:b.id,p_target:source?null:onlineRecord.id});if(!ok){remove.disabled=false;$('status').textContent=$('boardStatus').textContent||'Não foi possível retirar o buff.'}},'buff-remove');item.append(info,remove);host.append(item)
 }
}
function applyBuffSnapshot(data){
 const before=JSON.stringify(activeBuffs),shared=Array.isArray(data?.buffs);if(shared)activeBuffs=data.buffs;
 buffsShared=shared||buffsShared;
 if(before!==JSON.stringify(activeBuffs)&&hero&&onlineRecord){render();if(rollSession&&!rollSession.busy&&$('rollDialog').open)refreshRoll()}
}
function buffCandidates(d){return liveHeroTargets().filter(t=>d.scope==='self'?t.character_id===onlineRecord?.id:d.scope==='others'?t.character_id!==onlineRecord?.id:true)}
function appendBuffLink(b,index){const d=buffDef(index);if(!onlineMode||!d)return;const active=ownCast(index),button=btn(active?'Buff ativo · Retirar':'Ativar buff temporário',()=>openBuffSkill(index),'buff-launch');b.append(button)}
async function openBuffSkill(index){
 const d=buffDef(index);if(!d||!onlineRecord)return;rememberRoomDialog('buffSkill',{index});
 const s=hero.skills[index],b=open(s.name),status=make('p','Carregando efeitos…','sub'),list=make('div',undefined,'buff-target-list');b.append(make('p',s.effect),make('p','Duração: '+d.duration+' · encerramento manual','skill-summary'),status,list);
 try{await refreshAttackBoard();if(!list.isConnected)return;const active=ownCast(index);
 if(active){status.textContent='Buff ativo. Retire o efeito antes de ativar novamente.';
  for(const id of active.targets){const t=boardRows.find(r=>r.character_id===id);const line=make('div',undefined,'buff-active-target');const h=pack.heroes.find(h=>h.id===t?.class_id);if(h)line.append(onlinePortrait(h));line.append(make('strong',t?.name||'Aliado fora do combate'));list.append(line)}
  const remove=btn('Retirar buff de todos',async()=>{if(!confirm('Encerrar este efeito em todos os alvos?'))return;remove.disabled=true;const ok=await boardAction('andares_buff_remove',{p_buff:active.id,p_target:null});if(list.isConnected){if(ok)await openBuffSkill(index);else{status.textContent=$('boardStatus').textContent;remove.disabled=false}}},'buff-remove');b.append(remove);
  // Hybrid counterattack remains usable for its stated duration; new activations stay blocked.
  if(d.classId==='16'&&index===1)b.append(btn('Abrir contra-ataque',()=>openDamageSkill(index,null,true),'damage-launch'));
  return
 }
 if(!buffsShared){status.textContent='Execute o SQL de buffs no Supabase.';return}
 const targets=buffCandidates(d),chosen=new Set(d.scope==='self'?targets.map(t=>t.character_id):[]),disabled=state.level<d.level||sum(state.life)<=0;
 status.textContent=disabled?'Habilidade ainda não liberada ou herói derrotado.':'Escolha '+(d.maxTargets===1?'um herói':'até '+d.maxTargets+' heróis')+'.';
 const buttons=[];
 const activate=btn(d.kind==='shield'?'Ativar proteção':'Ativar buff',async()=>{
  if(boardBusy||!chosen.size||onlineSaving||onlinePending)return;
  if(d.kind==='shield'){const selected=targets.filter(t=>chosen.has(t.character_id));openBuffShieldPlacement(index,selected,[],onlineRecord.revision);return}
  activate.disabled=true;for(const x of buttons)x.c.disabled=true;
  const ok=await boardAction('andares_buff_activate',{p_character:onlineRecord.id,p_skill:index,p_targets:[...chosen]});
  if(list.isConnected){if(ok)await openBuffSkill(index);else{status.textContent=$('boardStatus').textContent||'Não foi possível ativar.';draw()}}
 },d.kind==='shield'?'shield-launch':'buff-launch');
 function draw(){for(const {c,id} of buttons){c.setAttribute('aria-pressed',String(chosen.has(id)));c.disabled=disabled||(!chosen.has(id)&&chosen.size>=d.maxTargets)}activate.disabled=disabled||!chosen.size}
 for(const t of targets){const h=pack.heroes.find(h=>h.id===t.class_id),c=btn('',()=>{if(chosen.has(t.character_id))chosen.delete(t.character_id);else if(chosen.size<d.maxTargets)chosen.add(t.character_id);draw()},'shield-target-card buff-target-card'),info=make('span',undefined,'shield-target-info');if(h)c.append(onlinePortrait(h));info.append(make('strong',t.name+(t.mine?' (você)':'')),make('span',t.token+' · '+t.hp+'/'+t.hp_max+' PV','sub'));c.append(info);list.append(c);buttons.push({c,id:t.character_id})}
 b.append(activate,make('p',d.kind==='shield'?'Posicione a proteção nos alvos escolhidos. O buff será ativado automaticamente ao confirmar. Duração, Mana, alcance e efeitos especiais continuam sob controle da mesa.':'Ative somente quando a condição da habilidade for cumprida. Alcance, Mana, proteção restante, efeitos especiais e duração são controlados pela mesa.','dialog-note'));if(d.kind==='damage')b.append(btn('Abrir Grid de ataque',()=>openDamageSkill(index,null,true),'damage-launch'));draw()
 }catch(e){if(list.isConnected)status.textContent=window.EdenRooms.message(e)}
}

/* Online healing: persistent life only, one mold per confirmation. */
function healCanRevive(index){return index===2&&['3','4'].includes(hero?.id)}
function healTargets(index){
 if(hero?.skills[index]?.kind!=='heal'||!onlineRecord)return [];
 return boardRows.filter(t=>t.kind==='hero'&&t.character_id&&Number.isFinite(t.hero_revision)&&gridValid(t.hero_life)&&gridValid(t.hero_max)&&gridValid(t.hero_shield)&&(t.hp>0||healCanRevive(index))&&t.hp<t.hp_max)
}
function healGain(pattern,t,anchor,rotation){
 let gain=0;for(const [i,v] of attackPlacement(pattern,anchor,rotation))gain+=Math.max(0,Math.min(t.hero_max[i]-t.hero_life[i],v));return gain
}
async function openHealSkill(index){
 const s=hero.skills[index];rememberRoomDialog('healSkill',{index});
 const b=open(s.name),status=make('p','Carregando aliados…','sub'),list=make('div',undefined,'shield-target-list');
 b.append(make('p','Nv. '+s.level+' · '+s.meta,'skill-summary'),make('p',s.effect),make('p',s.summary,'skill-summary'),makeGrid(s.cells,'heal'),legend('heal'),make('h2','Escolher quem curar'),status,list);
 try{await refreshAttackBoard();if(!list.isConnected)return;
 const targets=healTargets(index),locked=state.level<s.level||sum(state.life)<=0;
 status.textContent=locked?'Habilidade não liberada ou herói derrotado.':targets.length?'Escolha um herói que precisa recuperar vida.':'Nenhum alvo elegível precisa de cura.';
 for(const t of targets){const h=pack.heroes.find(h=>h.id===t.class_id),c=btn('',()=>openHealPlacement(index,t),'shield-target-card'),info=make('span',undefined,'shield-target-info');
 if(h)c.append(onlinePortrait(h));info.append(make('strong',t.name+(t.character_id===onlineRecord.id?' (você)':'')),make('span',t.token+' · '+t.hp+'/'+t.hp_max+' PV'+(t.hp===0?' · Caído':''),'sub'));c.append(info);c.disabled=locked;list.append(c)}
 }catch(e){if(list.isConnected)status.textContent=window.EdenRooms.message(e)}
}
function openHealPlacement(index,initial,resume=null){
 const s=hero.skills[index],pattern=s.cells;let t=initial,anchor=clamp(resume?.anchor??40,0,80),rotation=clamp(resume?.rotation??0,0,3),locked=!!resume?.locked&&resume?.revision===initial.hero_revision,sending=false,complete=false,invalid=false;
 const b=open(s.name+' · '+t.name),nav=make('div',undefined,'controls'),status=make('p','','skill-summary'),tools=make('div',undefined,'controls'),g=make('div',undefined,'modal-grid heal-target-grid'),feedback=make('p','','dialog-note');
 nav.append(btn('← Escolher outro herói',()=>openHealSkill(index)));
 const rotate=btn('Girar 90°',()=>{rotation=(rotation+1)%4;draw()}),unlock=btn('Soltar molde',()=>{locked=false;draw()});tools.append(rotate,unlock);
 const apply=btn('Confirmar cura',async()=>{
 if(sending||complete||invalid||boardBusy||!locked||!healGain(pattern,t,anchor,rotation)||state.level<s.level||sum(state.life)<=0)return;
 if(onlineSaving||onlinePending){feedback.textContent='Aguarde salvar sua ficha antes de curar.';return}
 sending=true;draw();feedback.textContent='';
 try{
 const before=t.hp,expected=healGain(pattern,t,anchor,rotation),ok=await boardAction('andares_hero_heal',{p_character:onlineRecord.id,p_skill:index,p_target:t.token,p_target_character:t.character_id,p_actor_revision:onlineRecord.revision,p_target_revision:t.hero_revision,p_anchor:anchor,p_rotation:rotation});
 if(!g.isConnected||!$('dialog').open)return;
 if(!ok){const error=lastBoardError||$('boardStatus').textContent||'Não foi possível aplicar a cura.';try{await refreshAttackBoard()}catch{}feedback.textContent=error}
 const latest=boardRows.find(r=>r.token===t.token&&r.character_id===t.character_id&&gridValid(r.hero_life)&&gridValid(r.hero_max)&&gridValid(r.hero_shield));
 if(latest)t=latest;else invalid=true;
 if(ok){complete=true;feedback.textContent='Cura aplicada: +'+(latest?Math.max(0,latest.hp-before):expected)+' PV em '+t.name+'.'}
 else if(!healTargets(index).some(r=>r.token===t.token&&r.character_id===t.character_id))invalid=true;
 locked=false;
 }finally{sending=false;if(g.isConnected)draw()}
 },'primary heal-launch');
 const cells=[];for(let i=0;i<81;i++){const c=btn('',()=>{if(sending||complete||invalid)return;anchor=i;locked=!locked;draw()},'cell');c.onpointerenter=e=>{if(e.pointerType==='mouse'&&!locked&&!sending&&!complete&&!invalid){anchor=i;draw()}};c.setAttribute('aria-label','Posicionar cura na casa '+(i+1));g.append(c);cells.push(c)}
 function draw(){
 rememberRoomDialog('healPlacement',{index,target:t.token,character:t.character_id,anchor,rotation,locked:locked&&!sending&&!complete,revision:t.hero_revision});
 const hit=attackPlacement(pattern,anchor,rotation),gain=healGain(pattern,t,anchor,rotation);
 status.textContent=t.name+' · Vida '+t.hp+'/'+t.hp_max+' · Proteção '+sum(t.hero_shield);
 for(let i=0;i<81;i++){const c=cells[i];renderCell(c,t.hero_life[i],t.hero_max[i],t.hero_shield[i]);const restored=Math.max(0,Math.min(t.hero_max[i]-t.hero_life[i],hit.get(i)||0));c.classList.toggle('heal-preview',hit.has(i));c.classList.toggle('heal-anchor',locked&&i===anchor);if(restored)c.append(make('span','+'+restored,'heal-impact'));c.disabled=sending||complete||invalid}
 apply.disabled=sending||complete||invalid||boardBusy||!locked||!gain||state.level<s.level||sum(state.life)<=0;apply.textContent=sending?'Aplicando…':complete?'Cura aplicada':'Confirmar cura · +'+gain+' PV';rotate.disabled=sending||complete||invalid;unlock.disabled=rotate.disabled||!locked;
 }
 b.append(nav,status,make('p','Posicione o molde. Clique ou toque para fixar.','dialog-note'),tools,g,legend('life'),apply,feedback,make('p','A cura não recupera proteção azul. Aplique uma vez por alvo permitido; alcance, Mana, recarga e efeitos especiais continuam sob controle da mesa.','dialog-note'));draw()
}

/* Online protection: actual living party members, with persistent shield grids. */
function shieldTargets(index){
 const s=hero?.skills[index];if(s?.kind!=='shield'||!onlineRecord)return [];
 return liveHeroTargets().filter(t=>s.range!==0||t.character_id===onlineRecord.id)
}
function shieldGain(pattern,t,anchor,rotation){
 let added=0;for(const [i,v] of attackPlacement(pattern,anchor,rotation)){if(t.hero_max[i])added+=Math.min(9-t.hero_shield[i],v)}return added
}
async function openShieldSkill(index,fromBuff=false){
 if(buffDef(index)?.kind==='shield'){return openBuffSkill(index)}
 const s=hero.skills[index];rememberRoomDialog('shieldSkill',{index});
 const b=open(s.name),status=make('p','Carregando aliados…','sub'),list=make('div',undefined,'shield-target-list');
 b.append(make('p','Nv. '+s.level+' · '+s.meta,'skill-summary'),make('p',s.effect),make('p',s.summary,'skill-summary'),makeGrid(s.cells,'shield'),legend('shield'),make('h2','Escolher quem proteger'),status,list);
 try{await refreshAttackBoard();if(!list.isConnected)return;
 const targets=shieldTargets(index),locked=state.level<s.level||sum(state.life)<=0||!!ownCast(index);
 status.textContent=ownCast(index)?'Buff ativo. Retire-o antes de reutilizar a habilidade.':locked?'Habilidade não liberada ou herói derrotado.':targets.length?(s.range===0?'Esta habilidade protege apenas o próprio herói.':'Selecione um herói vivo no combate.'):'Nenhum herói disponível.';
 for(const t of targets){const h=pack.heroes.find(h=>h.id===t.class_id),c=btn('',()=>openShieldPlacement(index,t),'shield-target-card'),info=make('span',undefined,'shield-target-info');
  if(h)c.append(onlinePortrait(h));info.append(make('strong',t.name+(t.mine?' (você)':'')),make('span',t.token+' · '+t.hp+'/'+t.hp_max+' PV','sub'),make('span','Proteção '+sum(t.hero_shield),'shield-target-value'));c.append(info);c.disabled=locked;list.append(c)}
 appendBuffLink(b,index);
 }catch(e){if(list.isConnected)status.textContent=window.EdenRooms.message(e)}
}
function openShieldPlacement(index,initial,resume=null){
 if(buffDef(index)?.kind==='shield'){return openBuffSkill(index)}
 const s=hero.skills[index],pattern=s.cells;let t=initial,anchor=clamp(resume?.anchor??40,0,80),rotation=clamp(resume?.rotation??0,0,3),locked=!!resume?.locked&&resume?.revision===initial.hero_revision,sending=false,invalid=false;
 const b=open(s.name+' · '+t.name),nav=make('div',undefined,'controls'),status=make('p','','skill-summary'),tools=make('div',undefined,'controls'),g=make('div',undefined,'modal-grid shield-target-grid'),feedback=make('p','','dialog-note');
 nav.append(btn('← Escolher outro herói',()=>openShieldSkill(index)));
 const rotate=btn('Girar 90°',()=>{rotation=(rotation+1)%4;draw()}),unlock=btn('Soltar molde',()=>{locked=false;draw()});tools.append(rotate,unlock);
 const apply=btn('Aplicar proteção',async()=>{
  if(sending||boardBusy||invalid||!locked||t.hp<=0||ownCast(index)||!shieldGain(pattern,t,anchor,rotation))return;
  if(onlineSaving||onlinePending){feedback.textContent='Aguarde salvar sua ficha antes de aplicar proteção.';return}
  sending=true;draw();feedback.textContent='';
  try{
   const before=sum(t.hero_shield),ok=await boardAction('andares_hero_shield',{p_character:onlineRecord.id,p_skill:index,p_target:t.token,p_target_character:t.character_id,p_actor_revision:onlineRecord.revision,p_target_revision:t.hero_revision,p_anchor:anchor,p_rotation:rotation});
   if(!g.isConnected||!$('dialog').open)return;
   if(!ok){const error=$('boardStatus').textContent||'Não foi possível aplicar a proteção.';try{await refreshAttackBoard()}catch{}feedback.textContent=error}
   const latest=shieldTargets(index).find(r=>r.token===t.token&&r.character_id===t.character_id);
   if(latest){t=latest;if(ok)feedback.textContent='Proteção aplicada: +'+(sum(t.hero_shield)-before)+' em '+t.name+'.'}
   else{invalid=true;if(ok)feedback.textContent='Proteção aplicada. Alvo não está mais disponível.'}
   locked=false;
  }finally{sending=false;if(g.isConnected)draw()}
 },'primary shield-launch');
 const cells=[];for(let i=0;i<81;i++){const c=btn('',()=>{if(sending||complete||invalid||t.hp<=0)return;anchor=i;locked=!locked;draw()},'cell');c.onpointerenter=e=>{if(e.pointerType==='mouse'&&!locked&&!sending&&!complete&&!invalid&&t.hp>0){anchor=i;draw()}};c.setAttribute('aria-label','Posicionar proteção na casa '+(i+1));g.append(c);cells.push(c)}
 function draw(){
  rememberRoomDialog('shieldPlacement',{index,target:t.token,character:t.character_id,anchor,rotation,locked:locked&&!sending,revision:t.hero_revision});
  const hit=attackPlacement(pattern,anchor,rotation),gain=shieldGain(pattern,t,anchor,rotation);
  status.textContent=t.name+' · Vida '+t.hp+'/'+t.hp_max+' · Proteção '+sum(t.hero_shield);
  for(let i=0;i<81;i++){const c=cells[i];renderCell(c,t.hero_life[i],t.hero_max[i],t.hero_shield[i]);c.classList.toggle('shield-preview',hit.has(i));c.classList.toggle('shield-anchor',locked&&i===anchor);if(hit.has(i))c.append(make('span','+'+hit.get(i),'shield-impact'));c.disabled=sending||invalid||t.hp<=0}
  apply.disabled=sending||boardBusy||invalid||!locked||!gain||t.hp<=0||state.level<s.level||sum(state.life)<=0||!!ownCast(index);apply.textContent=sending?'Aplicando…':'Aplicar proteção'+(gain?' · +'+gain:'');rotate.disabled=sending||complete||invalid||t.hp<=0;unlock.disabled=rotate.disabled||!locked;
 }
 b.append(nav,status,make('p','Posicione o molde. Clique ou toque para fixar; toque novamente para soltar.','dialog-note'),tools,g,legend('shield',true),apply,feedback,make('p','A proteção é somada somente às casas de vida, até 9 por casa. Cada confirmação protege um alvo. Alcance, Mana, quantidade de alvos, duração e efeitos especiais continuam sob controle da mesa.','dialog-note'));draw()
}


/* Mixed shield + buff skills: prepare each target's mold, then apply the whole cast atomically. */
function buffShieldPlanValid(index,selected,placements,actorRevision){
 const d=buffDef(index);
 if(d?.kind!=='shield'||!onlineRecord||onlineRecord.revision!==actorRevision||ownCast(index)||!Array.isArray(selected)||!Array.isArray(placements)||!selected.length||selected.length>d.maxTargets||placements.length>=selected.length)return false;
 const allowed=new Map(buffCandidates(d).map(t=>[t.character_id,t]));
 if(new Set(selected.map(t=>t.character_id)).size!==selected.length)return false;
 if(selected.some(t=>{const latest=allowed.get(t.character_id);return !latest||latest.token!==t.token||latest.hero_revision!==t.hero_revision}))return false;
 return placements.every((p,i)=>p.character===selected[i].character_id&&p.token===selected[i].token&&p.revision===selected[i].hero_revision&&Number.isInteger(p.anchor)&&p.anchor>=0&&p.anchor<81&&Number.isInteger(p.rotation)&&p.rotation>=0&&p.rotation<4&&shieldGain(hero.skills[index].cells,selected[i],p.anchor,p.rotation)>0)
}
function openBuffShieldPlacement(index,selected,placements=[],actorRevision=onlineRecord?.revision,resume=null){
 if(!buffShieldPlanValid(index,selected,placements,actorRevision)){openBuffSkill(index);return}
 const s=hero.skills[index],t=selected[placements.length],pattern=s.cells,final=placements.length===selected.length-1;
 let anchor=clamp(resume?.anchor??40,0,80),rotation=clamp(resume?.rotation??0,0,3),locked=!!resume?.locked,sending=false;
 const b=open(s.name+' · '+t.name),nav=make('div',undefined,'controls'),status=make('p','','skill-summary'),tools=make('div',undefined,'controls'),g=make('div',undefined,'modal-grid shield-target-grid'),feedback=make('p','','dialog-note');
 nav.append(btn('← Escolher alvos novamente',()=>openBuffSkill(index)));
 if(placements.length)nav.append(btn('← Alvo anterior',()=>{const p=placements[placements.length-1];openBuffShieldPlacement(index,selected,placements.slice(0,-1),actorRevision,{anchor:p.anchor,rotation:p.rotation,locked:true})}));
 const rotate=btn('Girar 90°',()=>{rotation=(rotation+1)%4;draw()}),unlock=btn('Soltar molde',()=>{locked=false;draw()});tools.append(rotate,unlock);
 const apply=btn('Aplicar proteção',async()=>{
  if(sending||boardBusy||!locked||!shieldGain(pattern,t,anchor,rotation)||ownCast(index))return;
  if(onlineSaving||onlinePending){feedback.textContent='Aguarde salvar a ficha antes de confirmar.';return}
  if(!buffShieldPlanValid(index,selected,placements,actorRevision)){feedback.textContent='Uma ficha mudou. Escolha os alvos novamente para atualizar os Grids.';return}
  const next=[...placements,{character:t.character_id,token:t.token,revision:t.hero_revision,anchor,rotation}];
  if(!final){openBuffShieldPlacement(index,selected,next,actorRevision);return}
  sending=true;draw();
  try{
   const ok=await boardAction('andares_shield_buff_apply',{p_character:onlineRecord.id,p_skill:index,p_actor_revision:actorRevision,p_placements:next});
   if(!g.isConnected||!$('dialog').open)return;
   if(ok&&ownCast(index)){await openBuffSkill(index);return}
   feedback.textContent=ok?'Não foi possível confirmar o buff no servidor. Reabra a habilidade.':(lastBoardError||$('boardStatus').textContent||'Não foi possível aplicar a proteção e o buff. Confira se o SQL atualizado foi executado.');
   locked=false;
  }finally{sending=false;if(g.isConnected)draw()}
 },'primary shield-launch');
 const cells=[];for(let i=0;i<81;i++){const c=btn('',()=>{if(sending)return;anchor=i;locked=!locked;draw()},'cell');c.onpointerenter=e=>{if(e.pointerType==='mouse'&&!locked&&!sending){anchor=i;draw()}};c.setAttribute('aria-label','Posicionar proteção na casa '+(i+1));g.append(c);cells.push(c)}
 function draw(){
  rememberRoomDialog('buffShieldPlacement',{index,selected:selected.map(r=>({character:r.character_id,token:r.token,revision:r.hero_revision})),placements,actorRevision,anchor,rotation,locked:locked&&!sending});
  const hit=attackPlacement(pattern,anchor,rotation),gain=shieldGain(pattern,t,anchor,rotation);
  status.textContent='Alvo '+(placements.length+1)+'/'+selected.length+' · '+t.name+' · Vida '+t.hp+'/'+t.hp_max+' · Proteção '+sum(t.hero_shield);
  for(let i=0;i<81;i++){const c=cells[i];renderCell(c,t.hero_life[i],t.hero_max[i],t.hero_shield[i]);c.classList.toggle('shield-preview',hit.has(i));c.classList.toggle('shield-anchor',locked&&i===anchor);if(hit.has(i))c.append(make('span','+'+hit.get(i),'shield-impact'));c.disabled=sending}
  apply.disabled=sending||boardBusy||!locked||!gain||!!ownCast(index);apply.textContent=sending?'Aplicando…':(final?'Aplicar proteção e ativar buff':'Confirmar molde e próximo aliado')+(gain?' · +'+gain:'');rotate.disabled=sending;unlock.disabled=sending||!locked;
 }
 b.append(nav,status,make('p','Posicione o molde e clique ou toque para fixar. A proteção e o buff serão aplicados juntos após o último alvo.','dialog-note'),tools,g,legend('shield',true),apply,feedback);draw()
}
async function restoreBuffShieldPlacement(d){
 try{await refreshAttackBoard();const def=buffDef(d.index);if(ownCast(d.index)||def?.kind!=='shield'||!Array.isArray(d.selected)||!Array.isArray(d.placements))return openBuffSkill(d.index);
 const candidates=buffCandidates(def),selected=d.selected.map(p=>candidates.find(t=>t.character_id===p.character&&t.token===p.token&&t.hero_revision===p.revision));
 if(selected.some(t=>!t)||!buffShieldPlanValid(d.index,selected,d.placements,d.actorRevision))return openBuffSkill(d.index);
 openBuffShieldPlacement(d.index,selected,d.placements,d.actorRevision,d)
 }catch{openBuffSkill(d.index)}
}

/* Master attacks use the same 9x9 rotation, placement and confirmation flow. */
function masterAttacker(token,instance){return boardRows.find(t=>t.kind==='monster'&&t.token===token&&t.monster_instance===instance&&t.hp>0&&monsterById(t.monster_id))}
function liveHeroTargets(){return boardRows.filter(t=>t.kind==='hero'&&t.hp>0&&t.character_id&&Number.isFinite(t.hero_revision)&&gridValid(t.hero_life)&&gridValid(t.hero_max)&&gridValid(t.hero_shield))}
function masterAttackImpact(pattern,t,anchor,rotation){
 let life=0,shield=0;for(const [i,v] of attackPlacement(pattern,anchor,rotation)){if(!t.hero_max[i])continue;const absorbed=Math.min(t.hero_shield[i],v);shield+=absorbed;life+=Math.min(t.hero_life[i],v-absorbed)}return {life,shield}
}
async function openMonsterTargets(token,instance,attackIndex=0){
 if(onlineCtx?.role!=='mestre')return;
 rememberRoomDialog('monsterTargets',{token,instance,attackIndex});
 const b=open('Dar dano · '+token),status=make('p','Carregando heróis vivos…','sub'),list=make('div',undefined,'attack-target-list');
 b.append(btn('← Voltar à ficha',()=>{const a=masterAttacker(token,instance);if(a)monsterDetail(monsterById(a.monster_id),a.token);else $('dialog').close()}),status,list);
 try{await refreshAttackBoard();if(!list.isConnected)return;const a=masterAttacker(token,instance);if(!a){status.textContent='Este monstro foi derrotado ou removido.';return}const m=monsterById(a.monster_id),skill=attackIndex===1?m.extraAttack:m.attack;if(!skill){status.textContent='Ataque indisponível.';return}$('dialogTitle').textContent=skill.name+' · '+a.token;
 const targets=liveHeroTargets();status.textContent=targets.length?'Selecione um herói vivo no combate.':'Nenhum herói vivo disponível.';
 for(const t of targets){const c=btn('',()=>openMonsterPlacement(a,t,null,attackIndex),'attack-target-card'),h=pack.heroes.find(h=>h.id===t.class_id),info=make('span');info.append(make('strong',t.token+' · '+t.name),make('span',t.hp+' / '+t.hp_max+' PV · Guarda '+(Number(t.hero_guard||0)+buffTotals(t.character_id).guard),'sub'));if(h)c.append(onlinePortrait(h));c.append(info);list.append(c)}
 }catch(e){if(list.isConnected)status.textContent=window.EdenRooms.message(e)}
}
async function openMonsterPlacement(attacker,initial,resume=null,attackIndex=0){
 const m=monsterById(attacker.monster_id),skill=attackIndex===1?m?.extraAttack:m?.attack;if(!skill)return;
 const b=open('Preparando ataque · '+initial.name),wait=make('p','Calculando resistências do herói…','skill-summary');
 b.append(wait,btn('← Voltar',()=>openMonsterTargets(attacker.token,attacker.monster_instance,attackIndex)));
 try{const preview=await getResistedPreview('monster',attacker.monster_instance,attackIndex,initial.character_id);
 if(!wait.isConnected||!$('dialog').open)return;renderResistedMonster(attacker,initial,resume,preview,attackIndex);
 }catch(e){if(wait.isConnected)wait.textContent=resistanceLoadError(e)}
}
function renderResistedMonster(attacker,initial,resume,preview,attackIndex=0){
 const m=monsterById(attacker.monster_id),skill=attackIndex===1?m?.extraAttack:m?.attack;if(!skill)return;
 const pattern=preview.pattern,rawPattern=preview.raw;let complete=false,t=initial,anchor=clamp(resume?.anchor??40,0,80),rotation=clamp(resume?.rotation??0,0,3),locked=!!resume?.locked&&resume?.revision===initial.hero_revision,sending=false,invalid=false;
 const b=open(skill.name+' · '+t.name),nav=make('div',undefined,'controls');nav.append(btn('← Escolher outro alvo',()=>openMonsterTargets(attacker.token,attacker.monster_instance,attackIndex)));
 const status=make('p','','skill-summary'),tools=make('div',undefined,'controls'),g=make('div',undefined,'modal-grid attack-target-grid'),feedback=make('p','','dialog-note');
 const rotate=btn('Girar 90°',()=>{rotation=(rotation+1)%4;draw()}),unlock=btn('Soltar molde',()=>{locked=false;draw()});tools.append(rotate,unlock);
 const apply=btn('Confirmar dano',async()=>{
  const impact=masterAttackImpact(rawPattern,t,anchor,rotation);if(sending||complete||boardBusy||invalid||!locked||t.hp<=0||!(impact.life+impact.shield))return;
  sending=true;draw();feedback.textContent='';
  try{const before=t.hp,shieldBefore=sum(t.hero_shield);
   const args={p_attacker:attacker.token,p_instance:attacker.monster_instance,p_target:t.token,p_character:t.character_id,p_revision:t.hero_revision,p_anchor:anchor,p_rotation:rotation};if(attackIndex===1)args.p_attack=attackIndex;const ok=await boardAction(attackIndex===1?'andares_monster_attack_selected':'andares_monster_attack',args);
   if(!g.isConnected||!$('dialog').open)return;
   if(ok){complete=true;const latest=boardRows.find(r=>r.token===t.token&&r.character_id===t.character_id);
    if(latest&&gridValid(latest.hero_life)&&gridValid(latest.hero_shield)){t=latest;const absorbed=shieldBefore-sum(t.hero_shield);feedback.textContent='Dano aplicado: '+(before-t.hp)+' PV · '+(lastAttackResult?.removed??preview.removed)+' ponto(s) removidos pela resistência.'+(absorbed?' '+absorbed+' de proteção consumida.':'')+(t.hp===0?' Herói derrotado.':'')}
    else{invalid=true;feedback.textContent='Ataque aplicado. O alvo não está mais disponível.'}
   }else{complete=true;const error=$('boardStatus').textContent||'Não foi possível aplicar o dano.';try{await refreshAttackBoard()}catch{}const latest=boardRows.find(r=>r.token===t.token&&r.character_id===t.character_id);if(latest&&gridValid(latest.hero_life)&&gridValid(latest.hero_max)&&gridValid(latest.hero_shield))t=latest;else invalid=true;feedback.textContent=error}
   locked=false;if(!masterAttacker(attacker.token,attacker.monster_instance))invalid=true;
  }finally{sending=false;if(g.isConnected)draw()}
 },'primary damage-launch');
 const cells=[];for(let i=0;i<81;i++){const c=btn('',()=>{if(sending||invalid||t.hp<=0)return;anchor=i;locked=!locked;draw()},'cell');c.onpointerenter=e=>{if(e.pointerType==='mouse'&&!locked&&!sending&&!invalid&&t.hp>0){anchor=i;draw()}};c.setAttribute('aria-label','Posicionar molde na casa '+(i+1));g.append(c);cells.push(c)}
 function draw(){
  rememberRoomDialog('monsterPlacement',{token:attacker.token,instance:attacker.monster_instance,attackIndex,target:t.token,character:t.character_id,anchor,rotation,locked:locked&&!sending,revision:t.hero_revision});
  const hit=attackPlacement(pattern,anchor,rotation),impact=masterAttackImpact(pattern,t,anchor,rotation),rawImpact=masterAttackImpact(rawPattern,t,anchor,rotation);
  status.textContent=t.name+' · '+t.hp+' / '+t.hp_max+' PV · Guarda '+(Number(t.hero_guard||0)+buffTotals(t.character_id).guard)+' · Proteção '+sum(t.hero_shield);
  for(let i=0;i<81;i++){const c=cells[i];renderCell(c,t.hero_life[i],t.hero_max[i],t.hero_shield[i]);c.classList.toggle('attack-preview',hit.has(i));if(hit.has(i))c.append(make('span','−'+hit.get(i),'attack-impact'));c.classList.toggle('attack-anchor',locked&&i===anchor);c.disabled=sending||complete||invalid||t.hp<=0}
  apply.disabled=sending||complete||boardBusy||invalid||!locked||t.hp<=0||!(rawImpact.life+rawImpact.shield);apply.textContent=sending?'Aplicando…':'Confirmar dano'+(impact.life+impact.shield?' · '+impact.life+' PV'+(impact.shield?' / '+impact.shield+' proteção':''):'');
  rotate.disabled=sending||invalid||t.hp<=0;unlock.disabled=rotate.disabled||!locked;
 }
 b.append(nav,status,resistanceAttackSummary(preview),resistedPatternDetails(preview),make('p','Posicione o molde. Clique ou toque para fixar; toque novamente para soltar.','dialog-note'),tools,g,legend('damage',true),apply,btn('Novo ataque',()=>openMonsterPlacement(attacker,t,null,attackIndex)),feedback,make('p','A proteção absorve o dano primeiro, casa por casa. Testes, alcance, Mana, turnos e efeitos especiais continuam sob controle da mesa.','dialog-note'));draw()
}

/* Independent local dice test. CSS 3D; no external runtime. */
let rollSession=null,historyClient=null;
function rollId(){
 if(crypto.randomUUID)return crypto.randomUUID();
 const b=crypto.getRandomValues(new Uint8Array(16));
 b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;
 return Array.from(b,(n,i)=>([4,6,8,10].includes(i)?'-':'')+n.toString(16).padStart(2,'0')).join('');
}
function rollNotice(text,failed=false){
 const msg=$('rollSync');if(!msg)return;
 msg.hidden=!text;msg.textContent=text;msg.style.color=failed?'#ffb6ae':'#bdd9ef';
}
async function publishDice(r){
 if(!onlineCtx||!r?.historyId||!r.base)return;
 const v=rollValues(r),id=r.historyId,version=++r.historyVersion;
 const args={p_roll:id,p_version:version,
  p_hero:r.master?null:r.historyHero,p_monster:r.master?r.actor?.instance||null:null,
  p_data:{title:$('rollTitle').textContent,dice:[...r.base,...r.whites.filter(Number.isInteger)],
   removed:[...(r.historyRemoved||[])],attr:$('rollAttr').value,bonus:v.bonus,buff:v.buff,guard:v.guard}};
 const current=()=>rollSession===r&&r.historyId===id&&r.historyVersion===version;
 rollNotice('Enviando rolagem…');
 for(let attempt=0;attempt<3;attempt++){
  try{
   const saved=await onlineRPC('andares_history_roll',args);
   if(saved!==true)throw Error('Rolagem sem confirmação');
   if(current())rollNotice('✓ Registrada no histórico do mestre');
   if(onlineCtx.role==='mestre')historyClient?.sync(id+'/'+version);
   return;
  }catch(error){
   if(r.historyId===id&&r.historyVersion>version)return;
   if(attempt<2){await new Promise(resolve=>setTimeout(resolve,600*(attempt+1)));continue}
   const message='Rolagem não registrada. '+window.EdenRooms.message(error);
   if(current())rollNotice(message,true);
   onlineStatus(message);
  }
 }
}
const isMasterRoll=()=>rollSession?.master===true;
const extraDieName=()=>isMasterRoll()?'Dado Preto':'Dado Branco';
const extraDieLabel=()=>isMasterRoll()?'PRETO':'BRANCO';
function rollActorStats(){if(isMasterRoll()){const t=rollSession.actor&&boardRows.find(t=>t.token===rollSession.actor.token&&t.monster_instance===rollSession.actor.instance&&t.hp>0);return t?monsterById(t.monster_id)||{}:{}}return state||{}}
function rollActorValid(r){return r.master?onlineCtx?.role==='mestre':r.heroId===hero?.id}
const faceRot={1:[0,0],2:[-90,0],3:[0,-90],4:[0,90],5:[90,0],6:[0,180]};
function fairD6(){const bytes=new Uint8Array(1);do{crypto.getRandomValues(bytes)}while(bytes[0]>=252);return 1+bytes[0]%6}
function diceFaceTransform(n){return {1:'translateZ(var(--depth))',2:'rotateX(90deg) translateZ(var(--depth))',3:'rotateY(90deg) translateZ(var(--depth))',4:'rotateY(-90deg) translateZ(var(--depth))',5:'rotateX(-90deg) translateZ(var(--depth))',6:'rotateY(180deg) translateZ(var(--depth))'}[n]}
function dicePose(n){const [x,y]=faceRot[n];return 'rotateX('+x+'deg) rotateY('+y+'deg)'}
function createRollDie(white){const slot=make('div',undefined,'die-slot'+(white?(isMasterRoll()?' black-die':' white-die'):''));const view=make('div',undefined,'die-view'),cube=make('div',undefined,'die-cube');for(let n=1;n<=6;n++){const face=make('div',String(n),'die-face');face.style.transform=diceFaceTransform(n);cube.append(face)}view.append(cube);const tag=make('div',white?extraDieLabel()+' · —':'D6','die-tag');if(white)cube.children[0].textContent='?';slot.append(view,tag);slot.setAttribute('aria-label',white?extraDieName()+' não rolado':'Dado azul não rolado');cube.style.transform=dicePose(1);const d={slot,cube,tag,white,value:null};if(white){slot.setAttribute('role','button');slot.tabIndex=0;slot.title='Toque para remover este '+extraDieName();slot.setAttribute('aria-label','Remover '+extraDieName());slot.onclick=()=>removeWhite(d);slot.onkeydown=e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();removeWhite(d)}}}return d}
function syncRollDice(){const r=rollSession;if(!r)return;const stage=$('rollDiceStage'),count=2+r.pending;while(r.dice.length<count){const d=createRollDie(r.dice.length>=2);r.dice.push(d);stage.append(d.slot)}while(r.dice.length>count)r.dice.pop().slot.remove();stage.dataset.count=String(count)}
async function animateRollDie(d,n,index){d.cube.children[0].textContent='1';d.value=n;d.tag.textContent=d.white?extraDieLabel():'D6';const [x,y]=faceRot[n];const final=dicePose(n),fast=window.matchMedia('(prefers-reduced-motion: reduce)').matches;d.cube.style.transform=final;let animation;if(!fast&&d.cube.animate){animation=d.cube.animate([{transform:'rotateX(0deg) rotateY(0deg) translateY(0px)',offset:0},{transform:'rotateX(380deg) rotateY(270deg) translateY(-15px)',offset:.38},{transform:'rotateX(685deg) rotateY(560deg) translateY(5px)',offset:.72},{transform:'rotateX('+(720+x)+'deg) rotateY('+(720+y)+'deg) translateY(0px)',offset:1}],{duration:1350+index*85,easing:'cubic-bezier(.2,.7,.24,1)',fill:'none'});try{await animation.finished}catch{}}d.tag.textContent=(d.white?extraDieLabel():'D6')+' · '+n;d.slot.setAttribute('aria-label',(d.white?'Remover '+extraDieName():'Dado azul')+': '+n)}
function rollValues(r){const base=r.base?sum(r.base):0,white=sum(r.whites.filter(Number.isInteger)),attr=$('rollAttr').value,bonus=attr?Number(rollActorStats()[attr]||0):0,buff=r.isAttack&&!r.master?buffTotals(onlineRecord?.id).attack:0,total=base+white+bonus+buff,raw=$('rollGuard').value,guard=raw===''?null:clamp(raw,1,999);return {base,white,bonus,buff,total,guard}}

function refreshRoll(){const r=rollSession;if(!r)return;const v=rollValues(r),ready=!!r.base&&!r.busy,unrolled=r.pending-r.whites.filter(Number.isInteger).length;
$('rollReserve').textContent=(2+r.pending)+'/8 dados';
$('rollPlus').disabled=r.busy||r.pending>=6;
for(const d of r.dice)if(d.white){d.slot.setAttribute('aria-disabled',String(r.busy));d.slot.tabIndex=r.busy?-1:0}
$('rollStart').hidden=!!r.base;$('rollStart').disabled=r.busy;
$('rollAgain').hidden=!ready;$('rollAgain').disabled=!ready;
$('rollGuard').disabled=r.busy;const actorSelect=$('rollDialog').querySelector('.master-roll-actor select');if(actorSelect)actorSelect.disabled=r.busy;$('rollCancel').textContent='Fechar';$('rollClose').disabled=r.busy;$('rollCancel').disabled=r.busy;
for(const button of $('rollAttrButtons').querySelectorAll('button')){const k=button.dataset.attr;button.setAttribute('aria-pressed',String($('rollAttr').value===k));button.querySelector('strong').textContent=displayAttr(Number(rollActorStats()[k]||0));button.disabled=r.busy}
$('rollBase').textContent=ready?r.base.join(' + ')+' = '+v.base:'—';$('rollWhite').textContent=ready?(r.whites.some(Number.isInteger)?r.whites.filter(Number.isInteger).join(' + ')+' = '+v.white:'0')+(unrolled?' · '+unrolled+' a rolar':''):'—';$('rollBonus').textContent=displayAttr(v.bonus)+(v.buff?' + '+v.buff+' buff':'');$('rollTotal').textContent=ready?String(v.total):'—';
const outcome=$('rollOutcome');outcome.className='roll-outcome';if(r.busy)outcome.textContent='Os dados estão rolando…';else if(!ready)outcome.textContent='Adicione '+(r.master?'Dados Pretos':'Dados Brancos')+', se quiser, e role os dados.';else if(unrolled)outcome.textContent='Dados novos aguardando rolagem · total anterior';else if(v.guard===null)outcome.textContent='Resultado da rolagem';else{const success=v.total>=v.guard;outcome.classList.add(success?'is-success':'is-failure');outcome.textContent=(success?'SUCESSO':'FALHA')+' · Guarda '+v.guard}}
function newRollSession(actor=null){return {heroId:hero?.id||null,master:onlineCtx?.role==='mestre'&&!controllingBot(),actor,pending:0,base:null,whites:[],dice:[],busy:false}}
function openDiceRoll(title='Teste manual',attr='',actor=null,isAttack=false){
 const master=onlineCtx?.role==='mestre'&&!controllingBot();if((!master&&!hero)||$('rollDialog').open)return;
 rollNotice('');rollSession=newRollSession(actor);rollSession.isAttack=!!isAttack;$('rollTitle').textContent=title;$('rollHero').textContent=master?'Mestre · Teste de dados':hero.name+' · Nv. '+state.level;
 $('rollDialog').classList.toggle('master-roll',master);$('rollPlus').textContent='+ '+extraDieName();$('rollWhite').previousElementSibling.textContent=master?'Dados pretos':'Dados brancos';$('rollDialog').querySelector('.roll-foot').textContent='Toque em um '+extraDieName()+' para removê-lo. Novos dados só rolam ao apertar Rolar.';
 const config=$('rollDialog').querySelector('.roll-config');config.querySelector('.master-roll-actor')?.remove();
 if(master){const select=make('select');select.setAttribute('aria-label','Monstro para teste de atributo');const none=make('option','Teste livre (sem atributo do monstro)');none.value='';select.append(none);
  for(const t of boardRows.filter(t=>t.kind==='monster'&&t.hp>0&&t.monster_instance&&monsterById(t.monster_id))){const o=make('option',t.token+' · '+t.name);o.value=t.monster_instance;select.append(o)}
  select.value=actor?.instance||'';if(!select.value)rollSession.actor=null;
  select.onchange=()=>{const t=boardRows.find(t=>t.kind==='monster'&&t.monster_instance===select.value&&t.hp>0);rollSession.actor=t?{token:t.token,instance:t.monster_instance}:null;refreshRoll();publishDice(rollSession)};
  const field=label('Monstro',select);field.className='master-roll-actor';config.prepend(field)
 }
 $('rollAttr').value=attr;$('rollGuard').value='';$('rollDiceStage').replaceChildren();syncRollDice();refreshRoll();$('rollDialog').showModal()
}
async function initialRoll(){const r=rollSession;if(!r||r.busy||r.base||!rollActorValid(r))return;r.busy=true;if(onlineCtx){r.historyId=rollId();r.historyHero=onlineRecord?.id||null;r.historyVersion=0;r.historyRemoved=[]}r.base=[fairD6(),fairD6()];r.whites=Array.from({length:r.pending},fairD6);void publishDice(r);refreshRoll();await Promise.all(r.dice.map((d,i)=>animateRollDie(d,i<2?r.base[i]:r.whites[i-2],i)));if(rollSession!==r)return;r.busy=false;refreshRoll()}
function addWhite(){const r=rollSession;if(!r||r.busy||!rollActorValid(r)||r.pending>=6)return;r.pending++;if(r.base)r.whites.push(null);syncRollDice();refreshRoll()}
function removeWhite(d){const r=rollSession;if(!r||r.busy||!d.white)return;const i=r.dice.indexOf(d);if(i<2)return;d.slot.remove();r.dice.splice(i,1);if(r.base){const [n]=r.whites.splice(i-2,1);if(Number.isInteger(n))r.historyRemoved?.push(n)}r.pending--;syncRollDice();refreshRoll();publishDice(r)}
async function rollAgain(){const r=rollSession;if(!r||!r.base||r.busy||!rollActorValid(r))return;r.base=null;r.whites=[];await initialRoll()}
function closeRoll(){if(rollSession?.busy)return;$('rollDialog').close()}
$('rollDice').onclick=()=>openDiceRoll();if($('masterRollDice'))$('masterRollDice').onclick=()=>{const t=boardRows.find(t=>t.token===boardSelected&&t.kind==='monster'&&t.hp>0&&t.monster_instance);openDiceRoll('Teste do mestre','',t?{token:t.token,instance:t.monster_instance}:null)};$('rollStart').onclick=initialRoll;$('rollPlus').onclick=addWhite;$('rollAgain').onclick=rollAgain;$('rollClose').onclick=closeRoll;$('rollCancel').onclick=closeRoll;
for(const button of $('rollAttrButtons').querySelectorAll('button'))button.onclick=()=>{if(rollSession?.busy)return;const k=button.dataset.attr;$('rollAttr').value=$('rollAttr').value===k?'':k;refreshRoll();publishDice(rollSession)};
$('rollGuard').oninput=()=>{refreshRoll();publishDice(rollSession)};$('rollDialog').addEventListener('cancel',e=>{if(rollSession?.busy)e.preventDefault()});$('rollDialog').addEventListener('close',()=>{rollSession=null;$('rollDiceStage').replaceChildren()});

$('heroSelect').onchange=()=>selectHero($('heroSelect').value);$('resetHero').onclick=()=>{if(confirm('Restaurar apenas '+hero.name+' aos valores originais?')){state=fresh(hero);finish()}};$('changePack').onclick=()=>{$('importPanel').hidden=false;$('importPanel').scrollIntoView({behavior:'smooth'})};$('closeDialog').onclick=()=>$('dialog').close();$('importFile').onchange=async e=>{const f=e.target.files[0];if(!f)return;try{$('importStatus').textContent='Carregando fichas…';const p=validate(JSON.parse(await f.text()));try{await stored(p)}catch{$('importStatus').textContent='O armazenamento do pacote falhou. As fichas funcionam nesta sessão.'}activate(p);$('importStatus').textContent='Pacote importado.'}catch(err){$('importStatus').textContent=err.message}finally{e.target.value=''}};



/* Level-1 bestiary. The master sees complete reference sheets; tokens share species through the server. */
const monsterCatalog=Array.isArray(window.AndaresMonsters)?window.AndaresMonsters:[];
const monsterById=id=>monsterCatalog.find(m=>m.id===id);
let encounterCount=0,encounterLevel=1;
function monsterPortrait(m,cls='monster-portrait'){
 const p=make('span',undefined,cls);p.setAttribute('role','img');p.setAttribute('aria-label',m.name);
 if(m.level===2)p.style.backgroundImage="url('./andares-monstros-nv2.webp?v=1')";
 if(m.boss){p.style.backgroundImage="url('./"+(m.portraitAsset||"andares-vhal-zar.webp")+"?v=1')";p.style.backgroundSize='cover';p.style.backgroundPosition='center';return p}
 p.style.setProperty('--monster-x',(m.portrait%5)*25+'%');p.style.setProperty('--monster-y',Math.floor(m.portrait/5)*100+'%');
 return p
}
function monsterGrid(values,kind){
 const g=make('div',undefined,'monster-grid');g.setAttribute('role','img');
 g.setAttribute('aria-label',(kind==='damage'?'Grid de dano: ':'Grid de vida: ')+sum(values)+' pontos, '+values.filter(Boolean).length+' casas');
 for(const v of values){const c=make('span',v>1?String(v):'','monster-cell');c.style.backgroundColor=v?color(v,kind):'#202b3a';g.append(c)}return g
}
const monsterLevelLabel=m=>m.boss?'Boss · Andar '+m.level:'Nv. '+m.level;
function monsterStats(m){const stats=make('div',undefined,'monster-stats');stats.append(onlineStat('hp',m.hp+' PV'),onlineStat('mana',m.mana+' Mana'),make('span','Guarda '+m.guard),make('span','Mov. '+m.move));return stats}

/* Token vitality comes from the authoritative board response, not the portrait or template. */
function tokenDefeated(t){return typeof t.hp==='number'&&Number.isFinite(t.hp)&&t.hp<=0}
function boardHealthRatio(t){
 if(typeof t.hp!=='number'||typeof t.hp_max!=='number'||!Number.isFinite(t.hp)||!Number.isFinite(t.hp_max)||t.hp_max<=0)return null;
 return Math.min(1,Math.max(0,t.hp/t.hp_max));
}
function boardHealthArc(t){
 const ratio=boardHealthRatio(t);if(ratio===null||tokenDefeated(t))return null;
 const ns='http://www.w3.org/2000/svg',svg=document.createElementNS(ns,'svg');svg.setAttribute('viewBox','0 0 100 100');svg.setAttribute('class','board-health-arc '+(t.kind==='hero'?'health-hero':'health-monster'));svg.setAttribute('aria-hidden','true');svg.setAttribute('focusable','false');
 const path=(cls)=>{const p=document.createElementNS(ns,'path');p.setAttribute('d','M50 5 A45 45 0 0 1 92.29 65.39');p.setAttribute('pathLength','100');p.setAttribute('class',cls);return p};
 svg.append(path('health-track'));if(ratio>0){const fill=path('health-fill');fill.setAttribute('stroke-dasharray',(ratio*100)+' 100');svg.append(fill)}return svg;
}
let monsterLifeMode='damage';
function monsterLifeEditor(m,t){
 const wrap=make('div',undefined,'monster-life-editor');
 if(!Array.isArray(t.monster_life)||t.monster_life.length!==81||!t.monster_instance){wrap.append(monsterGrid(m.life,'heal'),make('p','Execute a atualização de vida dos tokens no Supabase para editar este Grid.','sub'));return wrap}
 const current=t.monster_life.slice();const modes=make('div',undefined,'monster-life-modes'),grid=make('div',undefined,'monster-grid editable-monster-grid'),status=make('p','','sub');let editing=false;
 const change=async(next)=>{
  if(editing||boardBusy)return;editing=true;for(const c of grid.children)c.disabled=true;
  const ok=await boardAction('andares_board_monster_life',{p_token:t.token,p_instance:t.monster_instance,p_expected:current,p_life:next});
  if(!$('dialog').open||!wrap.isConnected)return;
  if(ok){const latest=boardRows.find(r=>r.token===t.token&&r.monster_instance===t.monster_instance);if(latest)monsterDetail(m,t.token);else $('dialog').close()}
  else{editing=false;status.textContent=$('boardStatus').textContent||'Não foi possível salvar a vida. Reabra a ficha.';for(let i=0;i<81;i++)grid.children[i].disabled=!m.life[i]}
 };
 const dmg=btn('− Dano',()=>{monsterLifeMode='damage';modeUI()},'monster-life-mode'),heal=btn('+ Cura',()=>{monsterLifeMode='heal';modeUI()},'monster-life-mode');
 const modeUI=()=>{dmg.setAttribute('aria-pressed',String(monsterLifeMode==='damage'));heal.setAttribute('aria-pressed',String(monsterLifeMode==='heal'))};modeUI();modes.append(dmg,heal);
 for(let i=0;i<81;i++){const v=current[i],max=m.life[i],c=btn('',()=>{const next=current.slice();next[i]=Math.min(max,Math.max(0,v+(monsterLifeMode==='heal'?1:-1)));if(next[i]!==v)change(next)},'monster-cell');renderCell(c,v,max,0,'heal');c.disabled=!max;c.setAttribute('aria-label','Casa '+(i+1)+': '+v+' de '+max+' PV');grid.append(c)}
 const restore=btn('Restaurar vida',()=>{if(!editing&&confirm('Restaurar toda a vida deste monstro?'))change(m.life.slice())},'monster-life-reset');
 wrap.append(modes,grid,restore,status);return wrap
}

function monsterDetail(m,token=null){
 const active=token?boardRows.find(t=>t.token===token&&t.monster_id===m.id):null;
 rememberRoomDialog('monster',{id:m.id,token,instance:active?.monster_instance||null});const b=open((token?token+' · ':'')+m.name);const head=make('div',undefined,'monster-detail-head'),info=make('div');info.append(make('h3',m.name),make('p',monsterLevelLabel(m)+' · '+m.type+(m.boss?'':' / '+m.category),'sub'),typesLine(m.types),monsterStats(m),make('p',m.description));head.append(monsterPortrait(m),info);b.append(head);
 const attrs=make('div',undefined,'monster-attrs');for(const k of ['cor','agi','ins','esp']){const cell=make('span');cell.append(make('small',k.toUpperCase()),make('strong',displayAttr(m[k])));attrs.append(cell)}b.append(attrs);
 const grids=make('div',undefined,'monster-detail-grids');const life=make('section'),attack=make('section');
 life.append(make('h3','Grid de vida · '+(active&&Number.isFinite(active.hp)?active.hp+' / ':'')+m.hp+' PV'));const lifeLayout=make('div',undefined,'monster-life-resistances');lifeLayout.append(resistanceList(m.resistances),active&&onlineCtx?.role==='mestre'?monsterLifeEditor(m,active):monsterGrid(m.life,'heal'));life.append(lifeLayout);const renderMonsterAttack=(section,skill,index)=>{section.append(make('h3',skill.name+' · '+skill.damage+' dano'),typeBadge(skill.damageType),monsterGrid(skill.cells,'damage'));if(active&&onlineCtx?.role==='mestre'){const actions=make('div',undefined,'damage-skill-actions monster-attack-actions');const roll=btn('Rolar '+skill.attr,()=>openDiceRoll(skill.name,skill.attr.toLowerCase(),{token:active.token,instance:active.monster_instance}),'dice-launch');const hit=btn('Dar dano',()=>openMonsterTargets(active.token,active.monster_instance,index),'damage-launch');roll.disabled=hit.disabled=!(active.hp>0&&active.monster_instance);actions.append(roll,hit);section.append(actions)}};
 renderMonsterAttack(attack,m.attack,0);grids.append(life,attack);b.append(grids);
 b.append(make('p',m.attack.attr+' · '+(m.attack.range===1?'Corpo a corpo':'Até '+m.attack.range+' espaços')+' · '+m.attack.mana+' Mana · Sem recarga','monster-meta'),make('p','Tipo: '+m.attack.type),make('p','Efeito: '+m.attack.effect),make('p','Traço: '+m.trait),make('p','Iniciativa: 2D6 + AGI ('+displayAttr(m.agi)+') · '+(m.boss?'2 ações principais':'1 ação principal')+' e 1 movimento · '+m.dice+' Dados Pretos · '+m.reward+' Almas','sub'));
 if(m.extraAttack){const extra=make('div',undefined,'monster-detail-grids'),section=make('section'),meta=make('section');renderMonsterAttack(section,m.extraAttack,1);const a=m.extraAttack;meta.append(make('h3','Segundo ataque'),make('p',a.attr+' · Até '+a.range+' espaços · '+a.mana+' Mana · Recarga: '+a.cooldown+' turnos','monster-meta'),make('p','Tipo: '+a.type),make('p','Efeito: '+a.effect));extra.append(section,meta);b.append(extra)}
 if(m.boss&&active)b.append(make('p',active.hp<=0?'Boss derrotado':active.hp<=(m.phaseThreshold??36)?(m.phase2Summary||'FASE II · Mov. 3 · Lamento disponível todo turno'):(m.phase1Summary||'FASE I · Mov. 2'),'skill-summary'));
 if(m.passive&&m.passive!=='—')b.append(make('p','Passiva: '+m.passive));
 const pdf=make('details',undefined,'monster-original-sheet');pdf.append(make('summary','Ver ficha original atualizada'));const img=make('img');img.alt='Ficha original de '+m.name;img.loading='lazy';img.src='./universos/andares/monstros/'+(monsterCatalog.indexOf(m)+1)+'.webp?v=resistencias-1';pdf.append(img);b.append(pdf);
 if(onlineCtx?.role==='mestre'&&!token){const add=btn('+ Colocar no combate',async()=>{if(await addCatalogMonster(m.id))$('dialog').close()},'primary');add.disabled=boardBusy||boardRows.filter(t=>t.kind==='monster').length>=4;b.append(add)}
}
function drawMonsterCatalog(){
 const list=$('monsterCatalog');if(!list||onlineCtx?.role!=='mestre')return;
 const occupied=boardRows.filter(t=>t.kind==='monster').length;$('monsterCount').textContent=occupied+'/4 no combate';
 const query=($('monsterSearch').value||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim(),level=Number($('monsterLevel').value);
 list.replaceChildren();for(const m of monsterCatalog.filter(m=>m.level===level&&m.name.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().includes(query))){
  const card=make('article',undefined,'monster-card'),head=btn('',()=>monsterDetail(m),'monster-card-head'),info=make('div',undefined,'monster-card-info');
  info.append(make('strong',m.name),make('span',monsterLevelLabel(m)+' · '+m.type+(m.boss?'':' / '+m.category),'sub'),monsterStats(m));head.append(monsterPortrait(m),info);
  const add=btn('+ Colocar no combate',()=>addCatalogMonster(m.id),'monster-add');add.disabled=boardBusy||occupied>=4;
  card.append(head,add);list.append(card)
 }
 if(!list.children.length)list.append(make('p','Nenhum monstro encontrado.','sub'))
}
async function addCatalogMonster(id){if(onlineCtx?.role!=='mestre'||!monsterById(id)||boardBusy)return false;if(boardRows.filter(t=>t.kind==='monster').length>=4){boardMessage('O combate já tem quatro monstros.');return false}const ok=await boardAction('andares_board_add_monster',{p_monster:id});if(ok){boardMessage(monsterById(id).name+' colocado no combate.');}return ok}
function drawBoardRoster(){
 const list=$('boardRoster');if(!list)return;list.replaceChildren();const rows=boardRows.filter(t=>t.kind==='monster');if(!rows.length)return;
 const title=make('h2','Monstros em combate');list.append(title);const items=make('div',undefined,'monster-roster-items');
 for(const t of rows){const m=monsterById(t.monster_id),item=make('div',undefined,'monster-roster-item');if(m)item.append(monsterPortrait(m));else item.append(make('span',t.token,'monster-placeholder'));const name=make('div');name.append(make('strong',t.token+' · '+(m?.name||t.name||'Monstro')),make('span',m&&onlineCtx.role==='mestre'?monsterLevelLabel(m)+' · '+(Number.isFinite(t.hp)?t.hp+'/'+m.hp:m.hp)+' PV · Mov. '+(boardMovement(t)??m.move):'','sub'));item.append(name);const initiativeNumber=initiativeBadge(t,'roster-initiative-number');if(initiativeNumber)item.append(initiativeNumber);
 if(onlineCtx.role==='mestre'){if(m)item.append(btn('Ficha',()=>monsterDetail(m,t.token),'monster-roster-detail'));const remove=btn('−',()=>boardMonster(t.token,false),'board-monster-control');remove.disabled=boardBusy;remove.setAttribute('aria-label','Remover '+t.token+' '+(m?.name||''));item.append(remove)}items.append(item)
 }list.append(items)
}


/* Master-controlled allied heroes reuse the same editable sheet, with separate room-only records. */
const controllingBot=()=>onlineCtx?.role==='mestre'&&onlineRecord?.bot===true;
function availableBotClasses(rows,heroes){const used=new Set(rows.filter(t=>t.kind==='hero').map(t=>t.class_id));return heroes.filter(h=>!used.has(h.id))}
async function openBotPicker(){
 if(onlineCtx?.role!=='mestre'||boardBusy)return;
 rememberRoomDialog('botPicker');const b=open('Adicionar bot aliado'),status=make('p','Carregando classes…','sub'),list=make('div',undefined,'online-class-list');b.append(status,list);
 try{await refreshAttackBoard();if(!list.isConnected)return;const available=availableBotClasses(boardRows,pack.heroes);
 if(boardRows.filter(t=>t.kind==='hero').length>=6){status.textContent='As seis vagas de herói estão ocupadas.';return}
 status.textContent=available.length?'Escolha uma classe ainda não usada no combate.':'Nenhuma classe disponível.';
 for(const h of available){const card=btn('',async()=>{
  if(boardBusy)return;for(const c of list.children)c.disabled=true;status.textContent='Adicionando '+h.name+' ao combate…';
  const ok=await boardAction('andares_bot_add',{p_class:h.id});
  if(!list.isConnected)return;
  if(!ok){status.textContent=lastBoardError||$('boardStatus').textContent||'Não foi possível adicionar o bot.';for(const c of list.children)c.disabled=false;return}
  let added=boardRows.find(t=>t.kind==='hero'&&t.bot===true&&t.class_id===h.id);
  if(!added){try{await refreshAttackBoard();added=boardRows.find(t=>t.kind==='hero'&&t.bot===true&&t.class_id===h.id)}catch(e){status.textContent='Não foi possível confirmar a criação: '+window.EdenRooms.message(e)}}
  if(!list.isConnected)return;
  if(added){$('dialog').close();boardDraw();boardMessage('Bot aliado adicionado: '+added.name+' · '+added.token+'.')}
  else{status.textContent='O servidor não retornou o bot no tabuleiro. Execute a versão corrigida de andares-bots-aliados-supabase.sql e tente novamente.';for(const c of list.children)c.disabled=false}
 },'online-char-card');card.append(onlinePortrait(h),make('strong',h.name));list.append(card)}
 }catch(e){if(list.isConnected)status.textContent=window.EdenRooms.message(e)}
}
function drawBotRoster(){
 const host=$('botRoster');if(!host)return;host.replaceChildren();const bots=boardRows.filter(t=>t.kind==='hero'&&t.bot===true);host.hidden=!bots.length;if(!bots.length)return;
 host.append(make('h2','Bots aliados'));const list=make('div',undefined,'monster-roster-items');
 for(const t of bots){const h=pack.heroes.find(h=>h.id===t.class_id),item=make('article',undefined,'bot-roster-item'),info=make('div');if(h)item.append(onlinePortrait(h));info.append(make('strong',t.token+' · '+t.name),make('span',t.hp+'/'+t.hp_max+' PV · Bot aliado','sub'));item.append(info);const number=initiativeBadge(t,'roster-initiative-number');if(number)item.append(number);
 if(onlineCtx.role==='mestre'){const edit=btn('Ficha',()=>openBotSheet(t.character_id),'monster-roster-detail'),remove=btn('−',async()=>{if(confirm('Remover '+t.name+' da sala? A ficha deste bot será excluída.'))await boardAction('andares_bot_remove',{p_id:t.character_id})},'board-monster-control');edit.disabled=remove.disabled=boardBusy||onlineSaving||!!onlinePending;item.append(edit,remove)}list.append(item)}
 host.append(list)
}
function openBotSheet(id){
 if(onlineCtx?.role!=='mestre'||onlineSaving||onlinePending)return false;
 const t=boardRows.find(t=>t.bot===true&&t.character_id===id&&t.own_state),h=pack.heroes.find(h=>h.id===t?.class_id);
 if(!t||!h)return false;
 onlineRecord={id:t.character_id,class_id:t.class_id,name:t.name,state:t.own_state,revision:t.hero_revision,bot:true};hero=h;state=normalize(h,t.own_state);test=null;boardTab='bot';
 $('boardPanel').hidden=true;$('onlineMaster').hidden=true;$('onlineCharacters').hidden=true;$('app').hidden=false;$('boardMainTab').setAttribute('aria-pressed','false');$('boardCombatTab').setAttribute('aria-pressed','true');
 $('onlineSwitch').textContent='← Voltar ao combate';$('onlineSwitch').onclick=()=>boardShow('combat');$('botSheetTitle').hidden=false;$('botSheetTitle').textContent='Bot aliado · '+t.token+' · '+t.name;$('status').textContent='Ficha do bot salva nesta sala.';render();onlineStatus('');return true
}
function closeBotSheet(){if(!controllingBot())return true;if(onlineSaving||onlinePending){onlineStatus('Aguarde salvar a ficha do bot.');return false}if($('dialog').open)$('dialog').close();hero=null;state=null;onlineRecord=null;$('botSheetTitle').hidden=true;return true}

/* Shared Andares board: server-authorized tokens and click/touch movement. */
let boardRows=[],boardSelected=null,boardBusy=false,boardPolling=false,boardTimer=null,boardSignature='',boardTab='main',boardCells=[],boardDragging=null;
let boardArena=null,boardEpoch=0,boardLegacy=false;
// The chest is shared arena state, not an inventory item. The same icon follows
// the token and represents the chest on the floor.
let boardPendingChestDrop=null;
function boardChestIcon(carried){
 const icon=make('span',undefined,carried?'board-chest-badge':'arena-chest-icon');
 icon.innerHTML='<svg viewBox="0 0 48 48" aria-hidden="true"><path d="M5 21V15Q5 7 14 7H34Q43 7 43 15V21" fill="#b47b35" stroke="#4d331c" stroke-width="3"/><rect x="5" y="21" width="38" height="21" rx="3" fill="#865023" stroke="#4d331c" stroke-width="3"/><path d="M12 8V41M36 8V41M5 21H43" stroke="#e8b95e" stroke-width="4"/><rect x="20" y="18" width="8" height="13" rx="2" fill="#f0cc74" stroke="#5b3c1e" stroke-width="2"/></svg>';
 icon.title=carried?'Carregando o baú':'Baú';
 icon.setAttribute('aria-hidden','true');return icon
}
function boardCanCollectChest(t,arena=boardArena){
 return !!arena&&Object.prototype.hasOwnProperty.call(arena,'chest_carrier')&&t?.kind==='hero'&&Number.isFinite(t.hp)&&t.hp>0
}
function boardChestCapture(rows,arena){
 boardPendingChestDrop=null;
 if(!boardMotionVisible()||!boardArena?.chest_carrier||!arena||arena.revision!==boardArena.revision||arena.chest_carrier||arena.chest<0)return;
 const origin=rows.find(t=>t.character_id===boardArena.chest_carrier)?.pos??boardRows.find(t=>t.character_id===boardArena.chest_carrier)?.pos;
 if(Number.isInteger(origin)&&origin!==arena.chest)boardPendingChestDrop={origin,destination:arena.chest};
}
function boardChestAnimateDrop(){
 const drop=boardPendingChestDrop;boardPendingChestDrop=null;
 if(!drop||!boardMotionVisible())return;
 const from=boardCells[drop.origin],to=boardCells[drop.destination],icon=to?.querySelector('.arena-chest-icon');
 if(!from||!to||!icon||typeof icon.animate!=='function')return;
 const dx=from.offsetLeft-to.offsetLeft,dy=from.offsetTop-to.offsetTop,lift=Math.min(65,Math.max(14,to.offsetHeight*.45));
 icon.animate([
  {transform:'translate('+dx+'px,'+dy+'px) scale(.42)',opacity:1,offset:0},
  {transform:'translate('+(dx*.48)+'px,'+(dy*.48-lift)+'px) rotate(12deg) scale(.8)',offset:.45},
  {transform:'translate(0,0) scale(1.07)',offset:.87},
  {transform:'translate(0,0) scale(1)',offset:1}
 ],{duration:Math.min(520,320+Math.hypot(dx,dy)*.4),easing:'ease-out'});
}

/* Preserve the live board snapshot as authoritative; only animate confirmed movement.
   Each token gets a persistent overlay that survives polling and board redraws. */
const boardMotions=new Map();
const boardMotionIdentity=t=>t?.kind==='hero'&&t.character_id?'hero:'+t.character_id:t?.kind==='monster'&&t.monster_instance?'monster:'+t.monster_instance:null;
function boardMotionActive(t){return boardMotions.has(boardMotionIdentity(t))}
function boardMotionVisible(){return boardTab==='combat'&&!document.hidden&&!$('boardPanel')?.hidden&&!window.matchMedia?.('(prefers-reduced-motion: reduce)').matches}
function boardMotionClear(job){
 if(boardMotions.get(job.key)!==job)return;
 boardMotions.delete(job.key);
 for(const animation of job.animations||[])animation.cancel();
 job.carrier?.remove();
 for(const cell of boardCells)if(cell.dataset.motionKey===job.key){cell.classList.remove('board-motion-arrival');delete cell.dataset.motionKey;const t=boardRows.find(t=>t.pos===Number(cell.dataset.pos));cell.draggable=!!t&&boardCanMove(t)}
}
function boardMotionClearAll(){for(const job of [...boardMotions.values()])boardMotionClear(job)}
function boardMotionCapture(rows,arena){
 const signature=a=>a?JSON.stringify([a.revision,a.walls]):null;
 if(!boardCells.length||!boardMotionVisible()||signature(arena)!==signature(boardArena)){boardMotionClearAll();return}
 const before=new Map(boardRows.map(t=>[boardMotionIdentity(t),t]));
 const after=new Map(rows.map(t=>[boardMotionIdentity(t),t]));
 for(const job of [...boardMotions.values()]){
  if(!after.has(job.key)){boardMotionClear(job);continue}
  if(job.key!=='hero:'+arena?.chest_carrier){
   job.visual=job.visual.filter(el=>!el.classList.contains('board-chest-badge'));
   job.carrier?.querySelector('.board-chest-badge')?.remove();
  }
 }
 for(const t of rows){
  const key=boardMotionIdentity(t),old=before.get(key);
  if(!key||!old||old.pos===t.pos)continue;
  if(old.token!==t.token){const stale=boardMotions.get(key);if(stale)boardMotionClear(stale);continue}
  if(boardSelected===t.token)boardSelected=null;
  const blocked=boardRows.filter(other=>boardMotionIdentity(other)!==key&&other.pos!==t.pos).map(other=>other.pos);
  if(arena){blocked.push(...arena.walls);if(arena.chest>=0&&!boardCanCollectChest(t,arena))blocked.push(arena.chest);}
  // The server already validated the move. The shortest valid route uses the same BFS
  // as the range preview; a polling snapshot can combine several confirmed moves.
  const route=window.AndaresMovement.path(old.pos,t.pos,80,blocked);
  if(route.length<2){const stale=boardMotions.get(key);if(stale)boardMotionClear(stale);continue}
  let job=boardMotions.get(key);
  if(job&&job.target===old.pos){job.steps.push(...route.slice(1));job.target=t.pos;continue}
  if(job)boardMotionClear(job);
  const source=boardCells[old.pos];
  const visual=[...source.children].filter(el=>el.matches('.board-token,.board-health-arc,.board-initiative-number,.board-chest-badge')).map(el=>el.cloneNode(true));
  if(!visual.some(el=>el.classList.contains('board-token')))continue;
  job={key,kind:t.kind,character:t.class_id,current:old.pos,target:t.pos,steps:route.slice(1),visual,animations:[],carrier:null,running:false};
  boardMotions.set(key,job)
 }
}
function boardMotionMark(cell,t){
 const key=boardMotionIdentity(t),moving=!!key&&boardMotions.has(key);
 cell.classList.toggle('board-motion-arrival',moving);
 if(moving)cell.dataset.motionKey=key;else delete cell.dataset.motionKey
}
function boardMotionPosition(job,pos){
 const cell=boardCells[pos];
 if(!cell||!cell.offsetWidth||!cell.offsetHeight)return null;
 job.carrier.style.width=cell.offsetWidth+'px';job.carrier.style.height=cell.offsetHeight+'px';
 return 'translate3d('+cell.offsetLeft+'px,'+cell.offsetTop+'px,0)'
}
async function boardMotionRun(job){
 const host=$('combatBoard');
 if(!boardMotionVisible()||!host||typeof host.animate!=='function'){boardMotionClear(job);return}
 job.running=true;
 const carrier=make('div',undefined,'board-motion-carrier'),shadow=make('span',undefined,'board-motion-shadow'),piece=make('div',undefined,'board-motion-piece');
 carrier.setAttribute('aria-hidden','true');carrier.append(shadow,piece);piece.append(...job.visual);host.append(carrier);job.carrier=carrier;
 // If the original hero portrait had not loaded yet, hydrate the animated copy too.
 const img=piece.querySelector('.board-hero img');
 if(img&&!img.getAttribute('src')){const h=pack?.heroes.find(h=>h.id===job.character);if(h)portraitUrl(h).then(url=>{if(url&&img.isConnected)img.src=url}).catch(()=>{})}
 try{
  const initial=boardMotionPosition(job,job.current);if(initial===null)return;
  carrier.style.transform=initial;
  while(job.steps.length&&boardMotions.get(job.key)===job&&boardMotionVisible()){
   const next=job.steps.shift(),from=boardMotionPosition(job,job.current),to=boardMotionPosition(job,next);
   if(!from||!to)break;
   const scale=Math.max(1,job.steps.length+1),duration=Math.max(85,Math.min(220,Math.round(2500/scale)));
   const options={duration,fill:'forwards'};
   const motion=carrier.animate([{transform:from},{transform:to}],{...options,easing:'cubic-bezier(.22,.62,.36,1)'});
   const lift=piece.animate([
    {transform:'translateY(0) scale(1)',offset:0},
    {transform:'translateY(-9%) scale(1.065)',offset:.44},
    {transform:'translateY(1%) scale(.985)',offset:.86},
    {transform:'translateY(0) scale(1)',offset:1}
   ],{...options,easing:'ease-in-out'});
   const ground=shadow.animate([{opacity:.26,transform:'scale(1)'},{opacity:.14,transform:'scale(.72)',offset:.44},{opacity:.29,transform:'scale(1.03)',offset:.86},{opacity:.26,transform:'scale(1)'}],options);
   job.animations=[motion,lift,ground];
   await Promise.all(job.animations.map(a=>a.finished));
   if(boardMotions.get(job.key)!==job)break;
   job.current=next;carrier.style.transform=to;
   for(const animation of job.animations)animation.cancel();
   job.animations=[];
  }
 }catch(e){/* A cancelled animation or a hidden tab simply reveals the confirmed destination. */}
 finally{boardMotionClear(job)}
}
function boardMotionStart(){
 for(const job of [...boardMotions.values()])if(!job.running)void boardMotionRun(job)
}
document.addEventListener('visibilitychange',()=>{if(document.hidden)boardMotionClearAll()});


/* Reuse Eden's exact initiative renderer, normalization and reorder behavior. */
let initiativeOrder=[],initiativeShared=false;
const initiativeKey=x=>x.kind+':'+x.id;
function initiativeEntry(t){
 const kind=t.kind==='hero'?'player':t.kind==='monster'?'monster':null;
 const id=kind==='player'?t.character_id:kind==='monster'?t.monster_instance:null;
 return kind&&typeof id==='string'&&id?{kind,id,name:t.name||t.token}:null
}
function initiativeParticipants(rows){return rows.map(initiativeEntry).filter(Boolean).sort((a,b)=>Number(a.kind==='player')-Number(b.kind==='player'))}
function applyInitiative(data,rows){
 initiativeShared=!Array.isArray(data)&&Array.isArray(data?.initiative);
 const E=window.EdenInitiative;if(!E){initiativeOrder=[];return}
 initiativeOrder=E.reconcile(initiativeShared?data.initiative:initiativeOrder,initiativeParticipants(rows))
}
function initiativePosition(t){const e=initiativeEntry(t);if(!e)return 0;return initiativeOrder.findIndex(x=>initiativeKey(x)===initiativeKey(e))+1}
async function changeInitiative(next){
 if(!initiativeShared||boardBusy||onlineCtx?.role!=='mestre')return;
 const ok=await boardAction('andares_initiative_set',{p_order:next.map(initiativeKey),p_expected:initiativeOrder.map(initiativeKey)});
 if(!ok)await boardRefresh(true)
}
function drawInitiative(){
 const host=$('andaresInitiativeList'),E=window.EdenInitiative;if(!host||!E)return;
 const master=onlineCtx?.role==='mestre';
 E.render(host,initiativeOrder,master&&initiativeShared&&!boardBusy?changeInitiative:undefined);
 $('initiativeHint').textContent=master?(initiativeShared?'Arraste ou use as setas.':'Atualize o SQL para editar a ordem.'): '';
 // The shared renderer uses horizontal arrows. Adapt only labels and visual direction at desktop widths.
 for(const b of host.querySelectorAll('.initiative-move button')){
  const first=b.textContent==='‹';b.title=first?'Mover para posição anterior':'Mover para próxima posição';b.setAttribute('aria-label',b.title+' · '+(b.closest('.initiative-chip')?.querySelector('.initiative-name')?.textContent||''))
 }
}
function initiativeBadge(t,cls){
 const pos=initiativePosition(t);if(!pos)return null;
 const e=initiativeEntry(t),badge=make('span',String(pos),cls+' initiative-'+e.kind);
 badge.title='Posição '+pos+' na iniciativa';badge.setAttribute('aria-label',badge.title);return badge
}

function boardBlocked(pos,t=null){return !!boardArena&&(boardArena.walls.includes(pos)||(boardArena.chest===pos&&!boardCanCollectChest(t)))}
function boardMovement(t){
 if(!t)return null;
 // Effective movement is supplied by the server, including all active buffs.
 if(Number.isInteger(t.movement)&&t.movement>=0)return t.movement;
 // While the database migration is pending, only exact locally known values are used.
 if(t.kind==='monster'){const m=monsterById(t.monster_id);return Number.isInteger(m?.move)?m.move:null}
 if(Number.isInteger(t.own_state?.move))return Math.max(0,t.own_state.move+buffTotals(t.character_id).move);
 return null
}
function boardReachable(t){
 const movement=boardMovement(t);
 if(!t||!boardCanMove(t)||boardMotionActive(t)||movement===null)return new Set();
 const blocked=boardRows.filter(x=>x.token!==t.token).map(x=>x.pos);
 if(boardArena){blocked.push(...boardArena.walls);if(boardArena.chest>=0&&!boardCanCollectChest(t))blocked.push(boardArena.chest);}
 return window.AndaresMovement.reachable(t.pos,movement,blocked)
}
function boardPaintRange(t,reach=boardReachable(t)){
 for(let i=0;i<boardCells.length;i++){
  const cell=boardCells[i],available=reach.has(i);
  cell.classList.toggle('board-destination',available);
  cell.classList.toggle('board-destination-hero',available&&t?.kind==='hero');
  cell.classList.toggle('board-destination-monster',available&&t?.kind==='monster');
  cell.classList.toggle('board-selected',!!t&&t.pos===i);
  cell.classList.toggle('board-unreachable',!!t&&!available&&!boardRows.some(x=>x.pos===i)&&!boardBlocked(i,t));
  if(available||cell.title==='Destino disponível'||cell.title==='Coletar baú'){
   cell.title=available?(boardArena?.chest===i?'Coletar baú':'Destino disponível'):(boardArena?.chest===i?'Baú':cell.querySelector('.arena-spawn')?'Nascimento '+cell.querySelector('.arena-spawn').textContent:'Casa livre');
   cell.setAttribute('aria-label',cell.title+' · linha '+(Math.floor(i/9)+1)+', coluna '+(i%9+1))
  }
 }
 const heroes=boardRows.filter(x=>x.kind==='hero').length,monsters=boardRows.filter(x=>x.kind==='monster').length;
 const movement=boardMovement(t);
 $('boardCount').textContent=heroes+'/6 heróis · '+monsters+'/4 monstros'+(t?(movement===null?' · Atualize o SQL de movimento':' · '+t.token+' · Movimento: '+movement):'')
}

function adoptOwnState(record,remote,message='Ficha atualizada pelo combate.'){
 if(!onlineRecord||onlineRecord!==record||!hero||!remote?.state||!Number.isFinite(remote.revision)||remote.revision<=record.revision)return false;
 record.revision=remote.revision;record.state=remote.state;state=normalize(hero,remote.state);render();
 if($('dialog').open&&roomDialog?.kind==='life'){const scroll=$('dialog').scrollTop;lifeModal();$('dialog').scrollTop=scroll}
 else if($('dialog').open&&roomDialog?.kind==='number'&&roomDialog.field==='hp')editNumber('hp');
 $('status').textContent=message;return true
}
function syncOwnBoardState(){
 if((onlineCtx?.role!=='jogador'&&!controllingBot())||!onlineRecord||onlineSaving||onlinePending)return;
 const t=boardRows.find(t=>t.mine&&t.character_id===onlineRecord.id);if(!t&&controllingBot()){closeBotSheet();boardShow('combat');return}
 if(t?.own_state)adoptOwnState(onlineRecord,{revision:t.hero_revision,state:t.own_state})
}

let damageVisualController=null;
function receiveDamageVisual(data,arena){
 if(!Array.isArray(data?.damage_events)||!window.AndaresDamageVisual||!onlineCtx)return;
 try{damageVisualController??=window.AndaresDamageVisual.create({renderCell,skillRange:event=>{
 const {attacker,attack}=event;
 if(attacker.kind==='monster'){
  const m=monsterById(attacker.monster_id);
  return (attack.monsterSkill===1?m?.extraAttack:m?.attack)?.range;
 }
 return pack?.heroes.find(h=>String(h.id)===String(attacker.class_id))?.skills?.[attack.skill]?.range;
},portrait:person=>{if(person.kind==='monster'){const m=monsterById(person.monster_id);return m?monsterPortrait(m):null}const h=pack?.heroes.find(h=>String(h.id)===String(person.class_id));return h?onlinePortrait(h):null}});damageVisualController.receive(data.damage_events,onlineCtx.room.room,arena?.revision??null)}catch(e){console.warn('Animação de dano indisponível',e)}
}
let boardCameras=[],cameraPositions=new Map();
function drawCameras(){
 cameraPositions.clear();
 if(onlineCtx.role!=='mestre'||!boardCameras.length)return;
 const free=boardCells.map((_,i)=>i).filter(i=>!boardBlocked(i)&&!boardRows.some(t=>t.pos===i));
 const ordered=boardCameras.slice().sort((a,b)=>Number(free.includes(b.pos))-Number(free.includes(a.pos)));
 for(const cam of ordered){
  if(!free.length)break;
  const distance=i=>Math.abs(i%9-cam.pos%9)+Math.abs(Math.floor(i/9)-Math.floor(cam.pos/9));
  free.sort((a,b)=>distance(a)-distance(b)||a-b);
  const pos=free.shift(),cell=boardCells[pos],h=pack.heroes.find(h=>h.id===cam.class_id);
  cameraPositions.set(pos,cam);
  const ghost=make('span',undefined,'board-token board-hero camera-ghost');
  if(h){
   const img=make('img');img.alt='';ghost.append(img);
   portraitUrl(h).then(url=>{if(url)img.src=url});
  }
  ghost.append(make('span',cam.token,'board-token-label'));
  cell.append(ghost,make('span','📷','camera-badge'));
  cell.title=cam.name+' · Câmera · Botão direito para voltar ao jogo';
  cell.setAttribute('aria-label',cell.title);
 }
}
function cameraClick(event,pos){
 if(onlineCtx.role!=='mestre')return;
 const cam=cameraPositions.get(pos),t=cam||boardRows.find(t=>t.pos===pos&&t.kind==='hero'&&!t.bot);
 if(!t)return;
 event.preventDefault();
 if(boardBusy||(!cam&&boardMotionActive(t)))return;
 lastTokenClick=null;boardSelected=null;
 return boardAction('andares_camera_set',{p_token:t.token,p_character:t.character_id,p_enabled:!cam,p_pos:pos});
}
function boardApply(data){const rows=Array.isArray(data)?data:data?.tokens;if(!Array.isArray(rows))throw Error('Tabuleiro inválido');const arena=Array.isArray(data)?boardArena:data.arena;if(arena&&(!Array.isArray(arena.walls)||!Array.isArray(arena.heroes)||!Array.isArray(arena.monsters)||!Number.isInteger(arena.chest)))throw Error('Arena inválida');if(arena?.revision!==boardArena?.revision)boardSelected=null;boardChestCapture(rows,arena);boardMotionCapture(rows,arena);boardCameras=onlineCtx.role==='mestre'&&Array.isArray(data.cameras)?data.cameras:[];boardRows=rows;boardArena=arena||null;applyBuffSnapshot(data);applyInitiative(data,rows);boardSignature=JSON.stringify({tokens:boardRows,cameras:boardCameras,arena:boardArena,initiative:initiativeOrder,initiativeShared,buffs:activeBuffs});syncOwnBoardState();receiveDamageVisual(data,boardArena);if(onlineCtx.role==='mestre')historyClient?.sync(data.historyStamp);}
function boardMessage(t){$('boardStatus').textContent=t||'';if($('monsterStatus'))$('monsterStatus').textContent=t||''}
function boardCanMove(t){return onlineCtx.role==='mestre'||(t.kind==='hero'&&t.mine===true&&t.character_id===onlineRecord?.id)}
let shopController=null;
function boardShow(tab){if(!onlineCtx)return;if(controllingBot()&&!closeBotSheet())return;if(tab==='combat'&&onlineCtx.role==='jogador'&&!onlineRecord)return;lastTokenClick=null;boardTab=tab;if(tab!=='combat')boardMotionClearAll();const master=onlineCtx.role==='mestre';$('boardPanel').hidden=tab!=='combat';$('onlineMaster').hidden=!master||tab!=='main';$('app').hidden=master||!onlineRecord||tab!=='main';if($('shopPanel')){$('shopPanel').hidden=tab!=='shop';$('boardShopTab').setAttribute('aria-pressed',String(tab==='shop'));if(tab==='shop')shopController?.show();else shopController?.hide()}$('boardMainTab').setAttribute('aria-pressed',String(tab==='main'));$('boardCombatTab').setAttribute('aria-pressed',String(tab==='combat'));if(tab==='combat'){boardDraw();boardRefresh(true)}else if(master&&tab==='main')drawMonsterCatalog()}
function boardInit(){if(boardCells.length){$('boardTabs').hidden=false;if(!boardTimer)boardTimer=setInterval(()=>{if(!document.hidden)boardRefresh()},1200);return}$('boardTabs').hidden=false;if(onlineCtx.role==='mestre'){$('monsterSearch').oninput=drawMonsterCatalog;$('monsterLevel').onchange=drawMonsterCatalog;} $('boardMainTab').textContent=onlineCtx.role==='mestre'?'Monstros':'Ficha';$('boardMainTab').onclick=()=>boardShow('main');$('boardCombatTab').onclick=()=>boardShow('combat');if($('boardShopTab'))$('boardShopTab').onclick=()=>boardShow('shop');$('boardControls').hidden=onlineCtx.role!=='mestre';if($('masterRollDice'))$('masterRollDice').hidden=onlineCtx.role!=='mestre';for(let i=0;i<81;i++){const cell=btn('',e=>boardPress(i,e),'board-cell');cell.dataset.pos=String(i);cell.oncontextmenu=e=>cameraClick(e,i);cell.setAttribute('aria-label','Linha '+(Math.floor(i/9)+1)+', coluna '+(i%9+1));cell.ondragover=e=>{if(boardDragging&&boardReachable(boardRows.find(t=>t.token===boardDragging)).has(i)&&!boardBusy)e.preventDefault()};cell.ondrop=e=>{e.preventDefault();if(boardDragging){const id=boardDragging;boardDragging=null;boardMove(id,i)}};$('combatBoard').append(cell);boardCells.push(cell)}boardDraw();boardTimer=setInterval(()=>{if(!document.hidden)boardRefresh()},1200);boardRefresh(true)}
function boardDraw(){if(!boardCells.length)return;const byPos=new Map(boardRows.map(t=>[t.pos,t]));if(boardSelected&&!boardRows.some(t=>t.token===boardSelected&&boardCanMove(t)))boardSelected=null;for(let i=0;i<81;i++){const cell=boardCells[i],t=byPos.get(i),wall=!!boardArena?.walls.includes(i),chest=boardArena?.chest===i;cell.replaceChildren();boardMotionMark(cell,t);cell.classList.toggle('arena-wall',wall);cell.classList.toggle('arena-chest',chest);cell.draggable=!!t&&boardCanMove(t)&&!boardMotionActive(t);cell.ondragstart=e=>{if(!t||!boardCanMove(t)||boardMotionActive(t)){e.preventDefault();return}boardDragging=t.token;boardSelected=t.token;boardPaintRange(t);e.dataTransfer.setData('text/plain',t.token);e.dataTransfer.effectAllowed='move'};cell.ondragend=()=>{boardDragging=null};if(!t){const coordinate=' · linha '+(Math.floor(i/9)+1)+', coluna '+(i%9+1);if(wall){cell.title='Parede';}else if(chest){cell.title='Baú';cell.append(boardChestIcon(false))}else{cell.title='Casa livre';if(boardArena&&onlineCtx.role==='mestre'){const hi=boardArena.heroes.indexOf(i),mi=boardArena.monsters.indexOf(i);const id=hi>=0?'H'+(hi+1):mi>=0?'M'+(mi+1):null;if(id&&!boardRows.some(r=>r.token===id)){cell.append(make('span',id,'arena-spawn '+(hi>=0?'spawn-hero':'spawn-monster')));cell.title='Nascimento '+id}}}cell.setAttribute('aria-label',cell.title+coordinate);continue}const token=make('span',undefined,'board-token '+(t.kind==='hero'?'board-hero':'board-monster'));token.classList.toggle('board-defeated',tokenDefeated(t));const label=make('span',t.token,'board-token-label');if(t.kind==='hero'){const h=pack?.heroes.find(h=>h.id===t.class_id);if(h){const img=make('img');img.alt='';token.append(img);portraitUrl(h).then(url=>{if(url)img.src=url})}}else{const m=monsterById(t.monster_id);if(m){token.classList.add('board-monster-portrait');token.append(monsterPortrait(m,'board-monster-image'))}}token.append(label);cell.append(token);const hpArc=boardHealthArc(t);if(hpArc)cell.append(hpArc);const number=initiativeBadge(t,'board-initiative-number');if(number)cell.append(number);const carrying=t.kind==='hero'&&!!boardArena?.chest_carrier&&boardArena.chest_carrier===t.character_id&&!tokenDefeated(t);if(carrying)cell.append(boardChestIcon(true));cell.title=t.token+' · '+(t.name||t.token)+(onlineCtx.role==='mestre'&&t.kind==='hero'?' · Duplo clique para ver a ficha'+(t.bot?'':' · Botão direito para usar como câmera'):onlineCtx.role==='jogador'&&t.kind==='monster'?' · Dois cliques ou toques para abrir sua ficha':'')+(tokenDefeated(t)?' · Derrotado':'')+(carrying?' · Carregando o baú':'')+(boardCanMove(t)?' · Movimentável':'');cell.setAttribute('aria-label',cell.title+(boardHealthRatio(t)===null?'':' · vida '+Math.round(boardHealthRatio(t)*100)+'%')+' · linha '+(Math.floor(i/9)+1)+', coluna '+(i%9+1))}drawCameras();const heroes=boardCameras.length+boardRows.filter(t=>t.kind==='hero').length,monsters=boardRows.filter(t=>t.kind==='monster').length;boardPaintRange(boardRows.find(t=>t.token===boardSelected));$('boardArenaLegend').hidden=!boardArena;drawInitiative();drawBoardRoster();drawBotRoster();if(onlineCtx.role==='mestre'){drawMonsterCatalog();const c=$('boardControls');c.replaceChildren();const generate=btn('⟳ Gerar nova sala',boardGenerate,'arena-generate');generate.disabled=boardBusy;const count=make('select');count.setAttribute('aria-label','Quantidade de monstros sorteados');for(let n=0;n<=4;n++){if(encounterLevel>=10&&n!==1||encounterLevel===0&&n===1)continue;const o=make('option',encounterLevel>=10?'1 boss':n===0?(encounterLevel===0?'2–4 monstros (aleatório)':'1–4 monstros (aleatório)'):n+' '+(n===1?'monstro':'monstros'));o.value=String(n);count.append(o)}count.value=String(encounterLevel>=10?1:encounterCount);count.disabled=boardBusy||encounterLevel>=10;count.onchange=()=>encounterCount=Number(count.value);const level=make('select');level.setAttribute('aria-label','Nível dos monstros sorteados');for(const n of [1,2,0,10,20]){const o=make('option',n>=10?'Boss · Andar '+n:n===0?'Níveis 1 e 2 (mistos)':'Nível '+n);o.value=String(n);level.append(o)}level.value=String(encounterLevel);level.disabled=boardBusy;level.onchange=()=>{encounterLevel=Number(level.value);if(encounterLevel===0&&encounterCount===1)encounterCount=2;boardDraw()};const add=btn('+ Escolher monstro',()=>boardShow('main'),'board-monster-control');add.disabled=boardBusy||monsters>=4;const bot=btn('+ Bot aliado',openBotPicker,'bot-add');bot.disabled=boardBusy||heroes>=6;c.append(generate,count,level,add,bot)}boardMotionStart();boardChestAnimateDrop()}
async function boardRefresh(force=false){if(!onlineCtx||boardBusy||boardPolling)return;boardPolling=true;const epoch=boardEpoch;try{let data;try{data=await onlineRPC('andares_board_state');boardLegacy=false}catch(e){if(e?.code!=='PGRST202'&&e?.code!=='42883')throw e;data=await onlineRPC('andares_board_read');boardLegacy=true}if(epoch!==boardEpoch||boardBusy)return;const prev=boardSignature;boardApply(data);if(force||prev!==boardSignature)boardDraw();if(boardTab==='combat'&&!boardLegacy)boardMessage('')}catch(e){if(epoch===boardEpoch)boardMessage('Combate indisponível: '+window.EdenRooms.message(e))}finally{boardPolling=false}}
let lastBoardError='',lastAttackResult=null;
async function boardAction(fn,args){if(boardBusy)return false;lastBoardError='';lastAttackResult=null;boardBusy=true;boardEpoch++;boardDraw();try{const data=await onlineRPC(fn,args);lastAttackResult=data?.attack_result||null;boardApply(data);boardMessage('');return true}catch(e){lastBoardError=fn.startsWith('andares_bot_')&&['PGRST202','42883','42703','42702'].includes(e?.code)?'Execute a versão corrigida de andares-bots-aliados-supabase.sql no Supabase. Detalhe: '+(e.message||e.code):window.EdenRooms.message(e);boardMessage(lastBoardError);return false}finally{boardBusy=false;boardDraw()}}
async function boardGenerate(){if(boardBusy||onlineCtx.role!=='mestre')return;if(!confirm('Gerar uma nova sala? Paredes, baú, posições e monstros atuais serão substituídos por um encontro aleatório '+(encounterLevel>=10?'somente com o Boss do Andar '+encounterLevel:encounterLevel===0?'misto de Níveis 1 e 2':'de Nível '+encounterLevel)+'. Os personagens serão preservados.'))return;if(await (encounterLevel>=10?boardAction('andares_board_generate_boss_floor',{p_floor:encounterLevel}):encounterLevel===1?boardAction('andares_board_generate_encounter',{p_count:encounterCount}):boardAction('andares_board_generate_encounter_level',{p_count:encounterCount,p_level:encounterLevel}))){boardSelected=null;boardDraw()}}
let lastTokenClick=null;
function boardPress(pos,event){
 const t=boardRows.find(x=>x.pos===pos),prev=lastTokenClick;
 lastTokenClick=null;
 const inspect=onlineCtx.role==='mestre'&&t?.kind==='hero';
 const toSheet=onlineCtx.role==='jogador'&&onlineRecord&&t?.kind==='monster';
 if(inspect||toSheet){
  const id=boardMotionIdentity(t)||t.kind+':'+t.token+':'+t.monster_id;
  const now=performance.now();
  // Touch browsers can report detail=1 on both taps.
  if(prev&&prev.id===id&&prev.pos===pos&&(event.detail===2||now-prev.time<420)){
   boardSelected=null;
   if(toSheet){
    boardShow('main');
    window.scrollTo({top:0,behavior:'instant'});
   }else{boardDraw();inspectHero(t)}
   return;
  }
  lastTokenClick={id,pos,time:now};
 }
 boardClick(pos);
}
async function inspectHero(t){
 if(onlineCtx.role!=='mestre'||t.kind!=='hero')return;
 rememberRoomDialog('inspect');
 const body=open('Ficha · '+(t.name||t.token)),loading=make('p','Carregando ficha…');
 body.append(loading);
 try{
  const r=await onlineRPC('andares_master_sheet',{p_character:t.character_id,p_token:t.token});
  if(!loading.isConnected||!$('dialog').open)return;
  const h=pack.heroes.find(x=>x.id===r.class_id);
  if(!h)throw Error('Classe indisponível');
  const s=normalize(h,r.state),sheet=make('div',undefined,'sheet inspect-sheet'),img=make('img');
  img.src=h.image.startsWith('./')?h.image+'?v=resistencias-1':h.image;img.alt='Ficha de '+r.name;
  sheet.append(img);
  drawSheetFields(h,s,r.id,(box,title,unused,cls,txt='')=>{
   const field=make('span',txt,'hot '+cls);field.setAttribute('aria-label',title);
   setBox(field,box);sheet.append(field);return field;
  });
  const items=make('div',undefined,'inspect-items');
  for(const item of r.items||[]){
   const card=inventoryCard(item.id),wrap=make('div');
   wrap.append(make('strong',inventoryName(item.id)));
   if(card)wrap.append(inventoryFace(card));
   if(gridValid(item.grid))wrap.append(make('small','Grid de ataque atual'),makeGrid(item.grid,'damage'));
   items.append(wrap);
  }
  const stats=make('p','Vida '+sum(s.life)+'/'+sum(s.max)+' · Proteção '+sum(s.shield)+' · Mana '+s.mana+'/'+s.manaMax+' · Essências '+s.essences);
  body.replaceChildren(btn('Atualizar ficha',()=>inspectHero(t)),make('span','  Somente leitura','dialog-note'),stats,sheet,make('h3','Equipamentos'),items.children.length?items:make('p','Sem equipamentos.'));
  $('dialog').scrollTop=0;
 }catch(e){loading.textContent=window.EdenRooms.message(e)}
}
function boardClick(pos){if(boardBusy||boardBlocked(pos,boardRows.find(t=>t.token===boardSelected)))return;const t=boardRows.find(x=>x.pos===pos);if(t){if(boardCanMove(t)&&!boardMotionActive(t)){boardSelected=boardSelected===t.token?null:t.token;boardDraw()}return}if(boardSelected&&boardReachable(boardRows.find(t=>t.token===boardSelected)).has(pos))boardMove(boardSelected,pos)}
async function boardMove(id,pos){const t=boardRows.find(x=>x.token===id);if(boardBusy||!t||!boardCanMove(t)||boardMotionActive(t)||!boardReachable(t).has(pos))return;const ok=await boardAction('andares_board_move',{p_token:id,p_pos:pos});if(ok){boardSelected=null;boardDraw()}}
async function boardMonster(id,add){if(onlineCtx.role!=='mestre')return;await boardAction('andares_board_monster',{p_token:id,p_add:add})}
async function boardRegister(r,tab='main'){try{boardEpoch++;const data=await onlineRPC('andares_board_select',{p_character:r.id});if(onlineRecord?.id!==r.id)return;boardApply(data);boardInit();boardShow(tab);boardDraw()}catch(e){if(onlineRecord?.id!==r.id)return;$('boardTabs').hidden=false;boardInit();boardShow(tab);boardMessage('Não foi possível posicionar seu herói: '+window.EdenRooms.message(e));onlineStatus('Ficha aberta. Combate: '+window.EdenRooms.message(e))}}


/* Restore navigation after reload; data is always reloaded from the server. */
let roomViewReady=false,roomDialog=null;
function roomViewKey(){return onlineCtx?'paragon.andares.view.v1:'+JSON.stringify([onlineCtx.project?.url||'',onlineCtx.user.id,onlineCtx.room.room,onlineCtx.role]):null}
function readRoomView(){const key=roomViewKey();if(!key)return null;let value=null;try{value=localStorage.getItem(key)}catch{}if(value===null){try{value=sessionStorage.getItem(key)}catch{}}try{const raw=JSON.parse(value||'null');return raw?.version===1?raw:null}catch{return null}}
function saveRoomView(){
 if(!onlineMode||!onlineCtx||!roomViewReady)return;
 const view={version:1,character:onlineRecord?.id||null,tab:boardTab==='bot'?'bot':boardTab==='combat'?'combat':boardTab==='shop'?'shop':'main',shopCategory:shopController?.category(),classes:!$('onlineClassPanel').hidden,search:$('monsterSearch').value,level:$('monsterLevel').value,encounterCount,encounterLevel,scroll:window.scrollY,dialog:$('dialog').open&&roomDialog?{...roomDialog,scroll:$('dialog').scrollTop}:null,roll:null};
 if($('rollDialog').open&&rollSession){const r=rollSession;view.roll={historyId:r.historyId,historyVersion:r.historyVersion,historyRemoved:r.historyRemoved,historyHero:r.historyHero,actor:r.actor||null,isAttack:!!r.isAttack,title:$('rollTitle').textContent,attr:$('rollAttr').value,guard:$('rollGuard').value,pending:r.pending,base:r.base,whites:r.whites,scroll:$('rollDialog').scrollTop}}
 const key=roomViewKey(),serialized=JSON.stringify(view);try{if(localStorage.getItem(key)!==serialized)localStorage.setItem(key,serialized)}catch{}try{sessionStorage.setItem(key,serialized)}catch{}
}
function rememberRoomDialog(kind,details={}){roomDialog={kind,...details}}
function restoreRoomScroll(saved){
 if(!saved)return;
 const apply=()=>{window.scrollTo(0,Math.max(0,Number(saved.scroll)||0));if($('dialog').open&&saved.dialog)$('dialog').scrollTop=Math.max(0,Number(saved.dialog.scroll)||0);if($('rollDialog').open&&saved.roll)$('rollDialog').scrollTop=Math.max(0,Number(saved.roll.scroll)||0)};
 requestAnimationFrame(()=>requestAnimationFrame(apply));
 if(!$('app').hidden&&!$('sheetImage').complete)$('sheetImage').addEventListener('load',apply,{once:true});
}
function restoreRoomRoll(r){
 if(!r||(!hero&&onlineCtx?.role!=='mestre'))return;
 const attr=['cor','agi','ins','esp'].includes(r.attr)?r.attr:'';
 openDiceRoll(typeof r.title==='string'?r.title:'Teste manual',attr,r.actor||null,!!r.isAttack);
 const session=rollSession;if(!session)return;
 if(r.historyId){session.historyId=r.historyId;session.historyVersion=r.historyVersion;session.historyRemoved=r.historyRemoved||[];session.historyHero=r.historyHero}
 session.pending=clamp(r.pending,0,6);$('rollGuard').value=r.guard===''?'':String(clamp(r.guard,1,999));
 const validDie=v=>Number.isInteger(v)&&v>=1&&v<=6;
 session.base=Array.isArray(r.base)&&r.base.length===2&&r.base.every(validDie)?r.base.slice():null;
 session.whites=session.base?Array.from({length:session.pending},(_,i)=>validDie(r.whites?.[i])?r.whites[i]:null):[];
 syncRollDice();
 if(session.base)session.dice.forEach((d,i)=>{const v=i<2?session.base[i]:session.whites[i-2];if(validDie(v)){d.value=v;d.cube.children[0].textContent='1';d.cube.style.transform=dicePose(v);d.tag.textContent=(d.white?extraDieLabel():'D6')+' · '+v;d.slot.setAttribute('aria-label',(d.white?'Remover '+extraDieName():'Dado azul')+': '+v)}});
 refreshRoll()
}
async function restoreRoomDetails(saved){
 if(!saved)return;
 const d=saved.dialog;
 if(saved.tab==='shop'){shopController?.show(saved.shopCategory);if(d?.kind==='shopCard'||d?.kind==='shopDeck')await shopController?.restore(d);restoreRoomScroll(saved);return}
 if(onlineCtx.role==='mestre'&&d?.kind==='botPicker'){await openBotPicker()}
 else if(onlineCtx.role==='mestre'&&['monsterTargets','monsterPlacement'].includes(d?.kind)){try{await refreshAttackBoard();const a=masterAttacker(d.token,d.instance);if(a){const target=d.kind==='monsterPlacement'?liveHeroTargets().find(t=>t.token===d.target&&t.character_id===d.character):null;if(target)openMonsterPlacement(a,target,d,d.attackIndex===1?1:0);else await openMonsterTargets(a.token,a.monster_instance,d.attackIndex===1?1:0)}}catch{}}
 else if(d?.kind==='monster'&&onlineCtx.role==='mestre'){
  const m=monsterById(d.id);
  if(m){if(d.token){try{await refreshAttackBoard();const t=boardRows.find(t=>t.token===d.token&&t.monster_id===d.id&&(!d.instance||t.monster_instance===d.instance));if(t)monsterDetail(m,t.token)}catch{}}else monsterDetail(m)}
 }else if(hero&&onlineRecord&&saved.character===onlineRecord.id&&d){
  const validSkill=Number.isInteger(d.index)&&d.index>=0&&d.index<hero.skills.length;
  if(d.kind==='life'){modalMode=['damage','heal','shield','unshield','maxplus','maxminus'].includes(d.mode)?d.mode:'damage';lifeModal()}
  else if(d.kind==='number'&&Object.hasOwn(fieldNames,d.field))editNumber(d.field);
  else if(d.kind==='buffSkill'&&validSkill&&buffDef(d.index))await openBuffSkill(d.index);
  else if(d.kind==='buffShieldPlacement'&&validSkill&&buffDef(d.index)?.kind==='shield')await restoreBuffShieldPlacement(d);
  else if(d.kind==='skill'&&validSkill){if(hero.skills[d.index].kind==='damage')openDamageSkill(d.index,d);else openSkill(d.index,d)}
  else if(d.kind==='healSkill'&&validSkill&&hero.skills[d.index].kind==='heal')await openHealSkill(d.index);
  else if(d.kind==='healPlacement'&&validSkill&&hero.skills[d.index].kind==='heal'){try{await refreshAttackBoard();const t=healTargets(d.index).find(t=>t.token===d.target&&t.character_id===d.character);if(t)openHealPlacement(d.index,t,d);else await openHealSkill(d.index)}catch{await openHealSkill(d.index)}}
  else if(d.kind==='shieldSkill'&&validSkill&&hero.skills[d.index].kind==='shield')await openShieldSkill(d.index);
  else if(d.kind==='shieldPlacement'&&validSkill&&hero.skills[d.index].kind==='shield'){try{await refreshAttackBoard();const t=shieldTargets(d.index).find(t=>t.token===d.target&&t.character_id===d.character);if(t)openShieldPlacement(d.index,t,d);else await openShieldSkill(d.index)}catch{await openShieldSkill(d.index)}}
  else if(d.kind==='targets'&&validSkill&&hero.skills[d.index].kind==='damage')await openDamageTargets(d.index);
  else if(d.kind==='resistance'&&RST.keys.includes(d.type))editResistance(d.type);
  else if(d.kind==='placement'&&validSkill&&hero.skills[d.index].kind==='damage'){
   try{await refreshAttackBoard();const t=liveAttackTargets().find(t=>t.token===d.token&&t.monster_instance===d.instance);if(t)openDamagePlacement(d.index,t,d);else await openDamageTargets(d.index)}catch{openDamageSkill(d.index)}
  }
 }
 if(saved.roll&&onlineCtx.role==='mestre'){try{await refreshAttackBoard()}catch{}restoreRoomRoll(saved.roll)}else if(hero&&onlineRecord&&saved.character===onlineRecord.id&&saved.roll)restoreRoomRoll(saved.roll);
 restoreRoomScroll(saved)
}
if(onlineMode){
 try{history.scrollRestoration='manual'}catch{}
 window.addEventListener('pagehide',saveRoomView);
 document.addEventListener('visibilitychange',()=>{if(document.hidden)saveRoomView();else if(roomViewReady){boardRefresh(true);inventoryRefresh(true)}});
 setInterval(()=>{if(!document.hidden)saveRoomView()},1500);
 window.addEventListener('pageshow',()=>{if(roomViewReady){boardRefresh(true);inventoryRefresh(true)}})
}

function onlineStatus(t){$('onlineStatus').textContent=t||''}
function onlineRPC(fn,args={}){return window.EdenRooms.rpc(onlineCtx.client,fn,{p_room:onlineCtx.room.room,...args})}
function updateOnlineSaveUI(){if(!onlineMode)return;$('onlineSwitch').disabled=onlineSaving||!!onlinePending;$('onlineRetry').hidden=!onlineError;$('onlineRooms').setAttribute('aria-disabled',String(onlineSaving||!!onlinePending));$('onlineLogout').disabled=onlineSaving||!!onlinePending}
function queueOnlineSave(){if(!onlineRecord)return;onlinePending=JSON.parse(JSON.stringify(state));onlineError=false;updateOnlineSaveUI();flushOnlineSave()}
async function flushOnlineSave(){if(onlineSaving||!onlinePending||!onlineRecord)return;onlineSaving=true;onlineError=false;updateOnlineSaveUI();$('status').textContent='Salvando na conta…';const record=onlineRecord;try{while(onlinePending){const snapshot=onlinePending;onlinePending=null;try{const result=await onlineRPC(record.bot?'andares_bot_save':'andares_character_save',{p_id:record.id,p_revision:record.revision,p_state:snapshot});record.revision=result.revision;record.state=result.state}catch(e){if(!onlinePending)onlinePending=snapshot;throw e}}$('status').textContent=record.bot?'Ficha do bot salva nesta sala.':'Ficha salva na sua conta.'}catch(e){onlineError=true;try{let latest;if(record.bot){const data=await onlineRPC('andares_board_state');const t=data.tokens?.find(t=>t.bot&&t.character_id===record.id);latest=t?{id:t.character_id,revision:t.hero_revision,state:t.own_state}:null}else{const records=await onlineRPC('andares_character_list');latest=Array.isArray(records)?records.find(r=>r.id===record.id):null;}if(latest&&latest.revision>record.revision&&onlineRecord===record){onlinePending=null;onlineError=false;adoptOwnState(record,latest,'Ficha atualizada pelo servidor. Alterações locais em conflito não foram salvas; refaça se necessário.')}}catch{}if(onlineError)$('status').textContent='Não foi possível salvar: '+window.EdenRooms.message(e)+' · Tente novamente.'}finally{onlineSaving=false;updateOnlineSaveUI();syncOwnBoardState()}}

/* Individual portrait framing measured from the original artwork in the PDF.
 * Prefer the independent exported sprite; reconstruct a masked white portrait
 * from the hosted source only if the independent asset has not been uploaded. */
const portraitCrops=[[0.182113,0.191792,0.173145,0.122194],[0.164575,0.156587,0.185163,0.13072],[0.174704,0.156692,0.177363,0.125095],[0.187735,0.160398,0.159015,0.112048],[0.149886,0.166442,0.206733,0.146126],[0.183386,0.193839,0.189217,0.133758],[0.169085,0.176414,0.177788,0.125336],[0.182523,0.161442,0.174201,0.122928],[0.199664,0.166165,0.184725,0.130227],[0.157397,0.156793,0.171817,0.121186],[0.14782,0.15762,0.190222,0.134041],[0.181391,0.17414,0.173326,0.122132],[0.21549,0.156963,0.173481,0.122418],[0.165953,0.156093,0.176507,0.124373],[0.202098,0.155889,0.176029,0.124036],[0.175025,0.144866,0.184817,0.130292]],portraitMasks=["M20,60 21,62 19,63 18,62ZM57,30 58,29 59,31 58,32ZM43,18 47,16 49,19 46,21ZM33,4 31,7 18,12 16,11 20,5 30,2ZM0,2 0,12 6,12 8,14 6,17 7,22 0,26 0,32 4,32 9,28 12,31 19,28 23,29 14,36 9,35 3,37 0,34 0,41 4,44 3,45 7,50 17,52 24,47 30,53 30,55 26,58 23,55 25,54 23,54 16,62 9,58 10,61 14,63 55,63 46,51 49,48 58,57 59,60 57,63 63,63 63,41 53,33 55,30 58,34 61,32 63,21 60,23 59,21 56,21 56,18 55,20 48,16 63,9 63,0 3,0Z","M0,23 0,29 6,34 2,43 3,45 1,50 3,54 1,63 62,63 56,40 49,28 50,21 42,8 34,5 28,6 20,12 18,11 14,15 5,18Z","M6,60 7,57 11,59 8,62ZM11,32 13,34 9,37 7,35ZM0,13 0,22 5,23 1,20 1,17 9,13ZM61,11 63,13 60,16 62,17 63,12ZM0,39 0,53 3,55 5,63 63,63 63,50 56,40 63,35 63,27 60,25 60,21 63,19 58,17 48,21 54,18 59,20 57,25 53,25 58,25 59,28 54,30 47,26 44,27 36,12 30,11 24,16 22,21 15,26 15,28 18,24 20,25 16,31 10,28 7,29 6,31 8,29 11,30 7,33 8,37 5,39 6,44 8,44 6,41 9,39 12,46 11,44 13,42 15,46 18,46 14,53 9,53 1,45ZM63,2 54,9 51,15Z","M24,4 18,12 20,13 16,18 18,21 12,24 15,27 13,29 0,32 2,36 0,41 2,45 0,51 0,63 61,63 62,58 55,48 56,42 53,39 54,33 42,29 45,26 40,23 38,7 33,2Z","M55,29 57,28 58,30 57,31ZM0,32 0,63 4,63 0,56 1,43 12,50 15,57 20,55 23,56 18,59 17,63 63,63 63,38 59,35 60,30 58,28 61,25 60,26 58,23 57,27 54,26 54,22 51,26 47,26 37,19 31,19 23,26 23,37 21,39 16,36 11,36ZM18,2 12,5 7,5 0,10 0,30 4,16 11,10 17,11 15,8Z","M7,47 9,49 8,52 6,50ZM52,41 52,46 49,48 49,53 44,59 46,60 43,62 35,51 35,44 44,44 48,41ZM33,27 36,26 53,30 54,33 40,34 39,32 41,30ZM63,14 63,20 61,21 60,19 59,23 60,28 58,30 54,30 35,25 39,18 30,12 42,0 30,12 19,9 14,17 0,7 0,25 6,33 6,45 3,48 0,40 0,63 48,63 52,56 57,52 55,50 57,43 61,42 63,39Z","M2,54 6,52 9,55 5,57ZM25,48 19,52 14,51 10,53 6,51 18,44ZM3,34 7,31 13,36 13,38 8,39ZM53,23 56,21 60,22 57,25ZM0,15 0,19 1,17 2,18 0,28 4,26 8,30 3,32 1,35 11,40 6,43 0,43 0,63 3,61 9,63 6,61 12,60 9,58 15,55 21,59 14,60 17,61 17,63 63,63 63,54 57,55 55,52 52,52 43,57 39,56 43,52 42,48 44,46 48,45 51,47 51,45 56,44 57,45 53,48 63,41 63,38 60,36 61,33 58,31 61,29 63,30 63,28 55,27 61,22 52,20 54,17 57,18 60,14 63,18 63,6 61,9 55,8 52,6 51,0 34,0 32,2 30,0 24,0 26,2 25,4 23,2 14,2 4,11 2,15Z","M13,34 14,36 10,39 9,37ZM49,27 56,29 53,32 56,37 55,39 52,38 48,29ZM59,23 56,26 52,25 53,23ZM59,22 60,20 63,21 61,23ZM5,20 7,19 8,21 7,22ZM48,18 49,21 47,23 45,21ZM54,17 58,21 53,23 52,19ZM56,17 57,16 58,18 57,19ZM51,15 53,17 51,21 49,19ZM48,15 49,14 50,16 49,17ZM46,15 47,14 48,16 47,17ZM50,14 52,13 53,15 52,16ZM57,12 58,11 60,14 58,15ZM55,7 53,10 49,11 47,9 52,6ZM8,21 10,15 14,11 19,11 25,6 37,6 44,11 43,21 49,27 35,28 41,17 37,10 26,10 21,16 22,20 26,22 24,25 26,24 28,27 22,27 14,33 13,28 17,26 13,27 11,25 17,20 14,22 13,19 10,24ZM0,8 0,22 2,23 0,25 3,26 0,29 0,55 6,56 3,61 0,61 0,63 63,63 62,52 56,45 63,44 53,41 57,38 55,35 58,32 63,31 56,30 63,24 63,17 57,9 59,8 63,12 63,8 58,3 51,4 45,8 32,2 20,6 17,4 13,5 9,8 11,6 13,7 9,11 4,8Z","M48,47 44,52 38,53 43,47ZM46,43 47,42 48,44 47,45ZM63,26 59,28 63,28ZM0,0 0,5 10,11 16,11 18,13 10,16 6,13 0,17 0,63 63,63 62,52 45,51 49,47 49,41 53,38 54,20 55,19 63,23 63,19 54,16 51,8 40,1 26,3 20,10 15,9 7,1Z","M49,16 51,14 53,15 52,17ZM63,9 59,8 51,14 48,13 44,17 38,19 36,17 40,16 38,16 38,14 44,9 53,5 47,5 37,13 37,10 33,10 34,7 30,8 28,5 13,13 15,14 13,18 14,27 19,29 11,34 13,38 7,49 10,56 2,60 0,63 3,63 3,61 7,58 10,59 11,63 53,63 51,55 58,52 63,52 63,42 50,43 48,40 52,34 63,34Z","M63,40 61,45 57,46 52,44 53,42 57,42 61,39ZM58,0 51,2 39,0 47,7 43,10 28,8 19,13 14,4 9,3 1,6 0,11 4,14 0,16 2,19 0,21 11,20 12,23 10,27 4,26 0,28 0,37 3,40 6,38 6,41 11,38 18,48 16,53 13,50 7,49 7,44 1,44 2,47 0,48 2,50 3,63 5,61 5,52 10,52 15,57 9,63 50,63 47,59 48,57 53,58 57,63 55,57 44,49 45,48 61,48 63,63 63,11 61,10 63,5 58,2Z","M8,43 11,46 9,49 7,46ZM40,20 42,19 43,21 41,22ZM54,0 42,0 47,3 45,4 49,5 47,6 53,8 59,13 57,20 52,24 43,27 42,26 47,22 43,23 42,22 44,20 43,18 39,17 41,16 39,11 34,7 30,7 24,14 26,15 23,16 23,19 17,18 20,21 18,25 15,26 12,24 13,26 10,28 5,27 7,30 5,35 8,31 13,31 15,33 5,43 6,48 11,52 8,55 3,53 3,60 1,63 40,63 38,60 38,52 41,48 43,50 43,57 55,63 63,63 57,57 58,50 63,46 63,36 61,42 59,38 57,38 57,44 54,44 51,39 52,35 55,36 53,34 56,30 60,32 54,26 56,24 63,24 63,13ZM0,18 6,18 10,22 11,21 8,18 2,18 1,15 8,9 10,10 13,5 15,7 19,3 35,2 41,4 37,0 0,0Z","M2,12 8,13 17,21 9,13 5,11ZM32,4 29,4 24,8 26,12 22,15 21,20 14,29 8,29 0,22 0,45 3,43 7,50 5,52 5,56 9,59 6,63 49,63 53,60 56,54 55,48 57,46 62,48 57,44 60,43 63,45 63,43 60,42 63,38 63,33 58,32 55,39 51,38 55,41 54,42 46,41 44,43 51,43 53,45 45,60 42,61 39,58 40,47 34,35 36,33 40,35 40,32 42,32 45,28 40,16 37,13 39,11Z","M55,45 56,49 51,51 50,49ZM15,21 17,25 14,28 10,28 9,26ZM4,11 3,14 5,16 5,12 8,10 15,14 9,19 7,28 8,30 10,28 15,32 0,33 0,63 63,63 63,31 60,31 61,33 48,43 48,39 42,38 38,35 44,30 47,30 35,28 42,22 42,17 39,13 39,6 29,6 27,4 26,8 13,5 9,6Z","M44,39 44,44 42,42ZM18,22 19,24 16,26 15,24ZM25,15 25,24 21,27 19,25 22,16ZM57,1 54,2 52,16 37,36 34,33 40,26 40,19 36,15 38,13 38,9 35,6 21,3 13,9 7,9 3,4 1,4 4,7 0,7 0,14 4,13 8,16 5,18 0,16 0,25 2,27 0,28 0,63 13,63 19,58 21,59 17,63 21,63 23,61 24,63 49,63 51,61 49,56 51,54 50,45 52,37 56,33 57,35 59,32 63,33 63,28 60,30 54,29 57,20 56,10 59,4Z","M5,42 8,47 3,49 1,46ZM11,41 12,42 10,45 8,43ZM1,26 0,30 3,36 0,36 0,62 63,63 63,58 55,49 55,45 58,42 47,33 46,34 40,31 42,28 63,19 63,14 39,23 38,21 42,18 37,18 41,13 37,16 35,15 38,8 34,14 32,12 30,13 28,2 28,11 26,14 22,7 24,14 20,15 16,12 20,17 17,18 13,16 19,20 18,22 21,27 19,30 5,33Z"];
const portraitCache=new Map();let portraitSprite;
function portraitLoad(src){return new Promise((resolve,reject)=>{const img=new Image();img.onload=()=>resolve(img);img.onerror=reject;img.src=src})}
async function portraitUrl(h){
 const i=Number(h.id)-1;if(!portraitCache.has(h.id))portraitCache.set(h.id,(async()=>{
  const canvas=document.createElement('canvas');canvas.width=canvas.height=160;
  const ctx=canvas.getContext('2d');ctx.fillStyle='#fff';ctx.fillRect(0,0,160,160);
  portraitSprite??=portraitLoad('./andares-retratos.webp?v=1').catch(()=>null);
  const sprite=await portraitSprite;
  if(sprite&&sprite.naturalWidth>=4&&sprite.naturalHeight>=4){
   const w=sprite.naturalWidth/4,ht=sprite.naturalHeight/4;
   ctx.drawImage(sprite,(i%4)*w,Math.floor(i/4)*ht,w,ht,0,0,160,160);
  }else{
   const img=await portraitLoad(h.image),[x,y,w,ht]=portraitCrops[i],path=new Path2D(portraitMasks[i]);
   ctx.save();ctx.scale(160/64,160/64);ctx.clip(path,'evenodd');ctx.drawImage(img,x*img.naturalWidth,y*img.naturalHeight,w*img.naturalWidth,ht*img.naturalHeight,0,0,64,64);ctx.restore();
  }
  return canvas.toDataURL('image/webp',.9);
 })().catch(()=>null));return portraitCache.get(h.id)
}
function onlinePortrait(h){
 const portrait=make('span',undefined,'online-portrait'),img=make('img');img.alt=h.name;img.decoding='async';img.hidden=true;portrait.append(img);
 portraitUrl(h).then(url=>{if(url){img.src=url;img.hidden=false}});return portrait;
}
function statIcon(kind){const ns='http://www.w3.org/2000/svg',svg=document.createElementNS(ns,'svg'),path=document.createElementNS(ns,'path');svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');path.setAttribute('d',kind==='hp'?'M12 21s-9-5.6-9-12a5 5 0 0 1 9-3 5 5 0 0 1 9 3c0 6.4-9 12-9 12Z':'M12 2C9 7 5 10.5 5 15a7 7 0 1 0 14 0c0-4.5-4-8-7-13Z');path.setAttribute('fill','currentColor');svg.append(path);return svg}
function onlineStat(kind,value){const item=make('span',undefined,'online-stat '+(kind==='hp'?'online-hp':'online-mana'));item.append(statIcon(kind),make('span',value));return item}
function onlineCard(h,record){const b=btn('',()=>{if(onlineCreating)return;return record?.unassigned?claimCharacter(record):record?openOnlineCharacter(record):createOnlineCharacter(h)},'online-char-card');const text=make('span',undefined,'online-char-text');const current=record?normalize(h,record.state):fresh(h);const stats=make('span',undefined,'online-char-stats');stats.append(onlineStat('hp',sum(current.life)+' / '+sum(current.max)+' PV'),onlineStat('mana',current.mana+'/'+current.manaMax+' Mana'));text.append(make('strong',record?.name||h.name),make('span','Nv. '+current.level+(record?.name&&record.name!==h.name?' · '+h.name:''),'online-char-level'),stats);if(!record&&onlineRows.some(r=>!r.unassigned&&r.class_id===h.id))text.append(make('span','Criar outra ficha · Nv. 1','online-char-level'));if(record?.unassigned)text.append(make('strong','Ficha antiga · Vincular a esta sala'));b.append(onlinePortrait(h),text);return b}
function drawOnlineClasses(){
 const list=$('onlineClassList');list.replaceChildren();
 for(const h of pack.heroes)list.append(onlineCard(h,null));
}
function characterIdentity(r){
 const date=r.created_at?new Date(r.created_at).toLocaleDateString('pt-BR')+' · ':'';
 return date+'#'+r.id.slice(0,6).toUpperCase();
}
function characterEntry(h,r){
 const row=make('div',undefined,'character-entry'),card=onlineCard(h,r);
 const info=make('div',undefined,'character-actions');
 const remove=btn('Excluir ficha',()=>deleteCharacter(r,h),'character-delete');
 remove.setAttribute('aria-label','Excluir ficha de '+r.name+' '+characterIdentity(r));
 info.append(make('span',(r.on_board?'Na mesa · ':'')+characterIdentity(r)),remove);
 row.append(card,info);return row;
}
async function deleteCharacter(r,h){
 if(onlineCreating||onlineSaving||onlinePending)return;
 const label=(r.name||h.name)+' · Nv. '+normalize(h,r.state).level+' · '+characterIdentity(r);
 const origin=r.unassigned?'Ficha antiga sem sala':'Ficha desta sala';
 if(!confirm('Excluir definitivamente '+label+'?\n'+origin+'. '+(r.on_board?'O token também sairá da mesa. ':'')+'O progresso e os equipamentos desta ficha serão perdidos. As outras fichas serão mantidas.'))return;
 onlineCreating=true;onlineStatus('Excluindo ficha…');
 try{
  const ok=await onlineRPC('andares_character_delete',{p_id:r.id,p_revision:r.revision,p_unassigned:!!r.unassigned});
  if(!ok)throw Error('Não foi possível excluir a ficha.');
  await showOnlineCharacters();
 }catch(e){onlineStatus(window.EdenRooms.message(e))}finally{onlineCreating=false}
}
async function showOnlineCharacters(saved=null){if(onlineSaving||onlinePending)return;hero=null;state=null;onlineRecord=null;boardTab='main';shopController?.hide();if($('shopPanel'))$('shopPanel').hidden=true;if(boardTimer){clearInterval(boardTimer);boardTimer=null;}$('boardTabs').hidden=true;$('boardPanel').hidden=true;$('app').hidden=true;$('onlineCharacters').hidden=false;$('onlineClassPanel').hidden=true;$('onlineCharacterList').hidden=false;$('onlineCreate').hidden=false;onlineStatus('Carregando personagens…');try{onlineRows=await onlineRPC('andares_character_list');if(!Array.isArray(onlineRows))throw Error('Lista inválida');const previous=saved?.version===1?onlineRows.find(r=>!r.unassigned&&r.id===saved.character):null;if(previous&&pack.heroes.some(h=>h.id===previous.class_id)){await openOnlineCharacter(previous,saved.tab==='shop'?'shop':saved.tab==='combat'?'combat':'main');await restoreRoomDetails(saved);return}const list=$('onlineCharacterList');list.replaceChildren();for(const r of onlineRows){const h=pack.heroes.find(h=>h.id===r.class_id);if(h)list.append(characterEntry(h,r))}onlineStatus('');if(!onlineRows.length||saved?.version===1&&saved.classes){$('onlineClassPanel').hidden=false;$('onlineCharacterList').hidden=true;$('onlineCreate').hidden=true;drawOnlineClasses()}if(saved?.version===1)restoreRoomScroll(saved); }catch(e){onlineStatus(window.EdenRooms.message(e))}}
async function openOnlineCharacter(r,tab='main'){if(onlineSaving||onlinePending)return;const h=pack.heroes.find(h=>h.id===r.class_id);if(!h)return;onlineRecord=r;hero=h;state=normalize(h,r.state);test=null;$('onlineCharacters').hidden=true;$('app').hidden=false;$('status').textContent='Ficha desta sala.';render();onlineStatus('');await boardRegister(r,tab)}
let onlineCreating=false;
async function claimCharacter(record){
 if(onlineCreating||!confirm('Vincular a ficha antiga de '+record.name+' a esta sala? Ela ficará disponível apenas aqui. Para começar do zero, cancele e escolha + Novo personagem.'))return;
 onlineCreating=true;
 try{await openOnlineCharacter(await onlineRPC('andares_character_claim',{p_id:record.id}))}
 catch(e){onlineStatus(window.EdenRooms.message(e))}finally{onlineCreating=false}
}
async function createOnlineCharacter(h){if(onlineCreating)return;if(onlineRows.some(r=>!r.unassigned&&r.class_id===h.id)&&!confirm('Criar outra ficha de '+h.name+' no nível 1 nesta sala? A ficha anterior será mantida.'))return;onlineCreating=true;onlineStatus('Criando personagem…');try{const r=await onlineRPC('andares_character_create',{p_class:h.id});await openOnlineCharacter(r)}catch(e){onlineStatus(window.EdenRooms.message(e))}finally{onlineCreating=false}}
async function onlineStart(){const P=window.EdenPortal,R=window.EdenRooms,role=new URLSearchParams(location.search).get('modo')==='mestre'?'mestre':'jogador';$('onlineRooms').href=role==='mestre'?'./mestre.html?salas=1':'./jogador.html';try{const project=P.config();if(!project){location.replace(P.loginUrl(role));return}const client=await P.connect(project),session=await client.auth.getSession();if(session.error)throw session.error;if(!session.data.session?.user){location.replace(P.loginUrl(role));return}const auth=await client.auth.getUser();if(auth.error){if(auth.error.name==='AuthSessionMissingError'||auth.error.code==='session_not_found'||auth.error.code==='refresh_token_not_found'){location.replace(P.loginUrl(role));return}throw auth.error}if(!auth.data.user){location.replace(P.loginUrl(role));return}const user=auth.data.user,roomId=R.selected(user,project,role);if(!roomId){location.replace(role==='mestre'?'./mestre.html?salas=1':'./jogador.html');return}const room=await R.rpc(client,role==='mestre'?'eden_room_resume_master':'eden_room_resume_player',{p_room:roomId});if(!R.valid(room)||room.world!=='andares-board-game'){R.forget(user,project,role);location.replace(role==='mestre'?'./mestre.html?salas=1':'./jogador.html');return}onlineCtx={client,user,project,room,role};historyClient=window.AndaresHistory?.({rpc:onlineRPC,master:role==='mestre'});window.AndaresCards?.({rpc:onlineRPC,master:role==='mestre'});if(window.AndaresShop)shopController=window.AndaresShop({rpc:onlineRPC,isMaster:()=>onlineCtx.role==='mestre',open,remember:rememberRoomDialog,currentCharacter:()=>onlineRecord?.id,canBuy:()=>!onlineSaving&&!onlinePending,onPurchase:buyer=>{if(onlineRecord?.id===buyer.id)adoptOwnState(onlineRecord,buyer,'Essências atualizadas pela compra.');inventoryEpoch++;inventoryRefresh(true);boardEpoch++;boardRefresh(true)}});const saved=readRoomView();if(saved){$('monsterSearch').value=typeof saved.search==='string'?saved.search:'';if([...$('monsterLevel').options].some(o=>o.value===saved.level))$('monsterLevel').value=saved.level;encounterCount=clamp(saved.encounterCount,0,4);encounterLevel=[0,1,2,10,20].includes(saved.encounterLevel)?saved.encounterLevel:1;if(encounterLevel===0&&encounterCount===1)encounterCount=2}$('onlineRoom').textContent='Andares — Board Game · '+room.name;$('onlineLogout').hidden=false;const leave=async logout=>{if(onlineSaving||onlinePending){onlineStatus('Salve a ficha antes de sair.');return}try{if(role==='jogador')await R.rpc(client,'eden_room_leave_named',{p_room:room.room});roomViewReady=false;try{localStorage.removeItem(roomViewKey());sessionStorage.removeItem(roomViewKey())}catch{}R.forget(user,project,role);if(logout){const r=await client.auth.signOut({scope:'local'});if(r.error)throw r.error;location.replace('./index.html?escolher=1')}else location.replace(role==='mestre'?'./mestre.html?salas=1':'./jogador.html')}catch(e){onlineStatus(R.message(e))}};$('onlineRooms').onclick=e=>{e.preventDefault();leave(false)};$('onlineLogout').onclick=()=>leave(true);client.auth.onAuthStateChange((event,session)=>{if(event==='SIGNED_OUT'||(session?.user&&session.user.id!==user.id)){document.body.hidden=true;location.replace('./index.html?escolher=1')}});const response=await fetch('./andares-fichas.json',{cache:'no-cache'});if(!response.ok)throw Error('Não foi possível carregar as fichas.');pack=validate(await response.json());if(role==='mestre'){boardInit();boardShow(saved?.tab==='shop'?'shop':saved?.tab==='combat'||saved?.tab==='bot'?'combat':'main');if(saved?.tab==='bot'&&saved.character){try{await refreshAttackBoard();openBotSheet(saved.character)}catch{}}$('onlineRetry').onclick=()=>{onlineError=false;flushOnlineSave()};window.addEventListener('beforeunload',e=>{if(onlineSaving||onlinePending){e.preventDefault();e.returnValue=''}});const close=btn('Encerrar sala',async()=>{if(!confirm('Encerrar esta sala?'))return;try{const result=await R.rpc(client,'eden_close_room',{p_room:room.room,p_owner:room.owner});if(!result)throw Error('Sala não encerrada.');roomViewReady=false;try{localStorage.removeItem(roomViewKey());sessionStorage.removeItem(roomViewKey())}catch{}R.forget(user,project,role);location.replace('./mestre.html?salas=1')}catch(e){onlineStatus(R.message(e))}});$('onlineMaster').querySelector('.online-tabs').append(close);await restoreRoomDetails(saved);roomViewReady=true;return}$('onlineSwitch').onclick=()=>showOnlineCharacters();$('onlineRetry').onclick=()=>{onlineError=false;flushOnlineSave()};$('onlineCreate').onclick=()=>{$('onlineClassPanel').hidden=false;$('onlineCharacterList').hidden=true;$('onlineCreate').hidden=true;drawOnlineClasses()};$('onlineCancelCreate').onclick=()=>{$('onlineClassPanel').hidden=true;$('onlineCharacterList').hidden=false;$('onlineCreate').hidden=false};window.addEventListener('beforeunload',e=>{if(onlineSaving||onlinePending){e.preventDefault();e.returnValue=''}});await showOnlineCharacters(saved);roomViewReady=true}catch(e){onlineStatus('Não foi possível recuperar a sessão agora: '+R.message(e)+'. Sua sala foi preservada.');const retry=btn('Tentar novamente',()=>location.reload(),'primary');$('onlineStatus').append(document.createElement('br'),retry)}}

/* Inventário autoritativo por sala. Nenhuma propriedade é armazenada no navegador. */
let inventoryData=null,inventoryOwner=null,inventoryRead=null,inventoryBusy=false,inventoryEpoch=0,inventorySignature='';
const inventoryCard=id=>window.AndaresWeapons?.cards.find(c=>c.id===id);
const inventoryName=id=>inventoryCard(id)?.name||'Carta '+id;
const inventoryHost=()=>document.querySelector('.equipment-sheet');
function inventoryClear(){
 const host=inventoryHost();host?.querySelectorAll('.inventory-card-slot').forEach(e=>e.remove());if(host?.nextElementSibling?.classList.contains('inventory-notices'))host.nextElementSibling.remove();inventorySignature='';
}
function inventoryFace(card){const wrap=make('span',undefined,'inventory-face');wrap.innerHTML=window.AndaresWeapons.cardSVG(card);const img=make('img');img.alt=card.name;img.draggable=false;img.onload=()=>{if(img.parentNode===wrap)wrap.replaceChildren(img)};img.onerror=()=>img.remove();wrap.append(img);img.src=window.AndaresWeapons.cardImage(card);return wrap}
function inventoryRender(force=false){
 const host=inventoryHost();if(!host||!onlineRecord)return;
 const signature=JSON.stringify([onlineRecord.id,inventoryData?.items,inventoryData?.offers]);if(!force&&signature===inventorySignature)return;inventoryClear();inventorySignature=signature;
 if(!inventoryData)return;
 for(const slot of ['melee','ranged']){
  const items=inventoryData.items.filter(i=>i.slot===slot),item=items[0],card=inventoryCard(item?.id);if(!card)continue;
  const b=btn('',()=>inventoryOpen(item.id),'inventory-card-slot '+slot);b.setAttribute('aria-label','Abrir '+card.name);b.append(inventoryFace(card));host.append(b);
 }
 const note=make('div',undefined,'inventory-notices');
 for(const slot of ['melee','ranged'])for(const i of inventoryData.items.filter(i=>i.slot===slot).slice(1)){note.append(make('p','Compra anterior: espaço excedente. Venda ou transfira esta carta.','dialog-note'),btn(inventoryName(i.id),()=>inventoryOpen(i.id)))}
 for(const o of inventoryData.offers){const incoming=o.recipient===onlineRecord.id,box=make('div',undefined,'inventory-offer');box.append(make('strong',incoming?'Proposta de '+o.name:'Proposta enviada a '+o.name),make('p',inventoryName(o.offered)+' ↔ '+inventoryName(o.requested)));
  if(incoming)box.append(btn('Aceitar troca',()=>inventoryReply(o,true),'primary'),btn('Recusar',()=>inventoryReply(o,false)));else box.append(btn('Cancelar proposta',()=>inventoryReply(o,false)));note.append(box)}
 if(note.children.length)host.after(note);
}
async function inventoryRefresh(force=false){
 if(!onlineMode||!onlineCtx||!onlineRecord||!inventoryHost()||$('app').hidden)return;
 const id=onlineRecord.id;if(inventoryOwner!==id){inventoryOwner=id;inventoryData=null;inventoryClear();inventoryEpoch++}
 if(inventoryBusy||inventoryRead)return;const stamp=inventoryEpoch;
 const job={};inventoryRead=job;
 try{const data=await onlineRPC('andares_inventory_read',{p_character:id});if(stamp!==inventoryEpoch||onlineRecord?.id!==id)return;if(!Array.isArray(data?.items)||!Array.isArray(data?.offers)||!Array.isArray(data?.players))throw Error('Inventário inválido');inventoryData=data;inventoryRender(force)}
 catch(e){if(stamp===inventoryEpoch&&onlineRecord?.id===id){inventoryData=null;inventoryClear();const host=inventoryHost(),note=make('div',undefined,'inventory-notices');note.append(make('p',['PGRST202','42883'].includes(e?.code)?'Inventário: execute andares-arsenal-padrao-supabase.sql no Supabase.':window.EdenRooms.message(e),'dialog-note'));host.after(note)}}
 finally{if(inventoryRead===job)inventoryRead=null}
}
async function inventoryAction(fn,args,status){
 if(inventoryBusy||onlineSaving||onlinePending||!onlineRecord){if(status)status.textContent='Aguarde salvar a ficha.';return false}
 const id=onlineRecord.id;inventoryBusy=true;inventoryEpoch++;
 try{const result=await onlineRPC(fn,{p_character:id,...args});if(onlineRecord?.id!==id)return false;if(result?.buyer)adoptOwnState(onlineRecord,result.buyer,'Essências atualizadas pela venda.');if(Array.isArray(result?.items)){inventoryData=result;inventoryRender(true)}else inventoryData=null;return true}
 catch(e){if(status)status.textContent=window.EdenRooms.message(e);else alert(window.EdenRooms.message(e));return false}
 finally{inventoryBusy=false;inventoryEpoch++;if(onlineRecord?.id===id){if(!inventoryData)inventoryClear();inventoryRefresh(true);boardRefresh(true)}}
}
async function inventoryReply(o,accept){if(accept&&!confirm('Confirmar troca de '+inventoryName(o.offered)+' por '+inventoryName(o.requested)+'?'))return;await inventoryAction('andares_inventory_reply',{p_offer:o.id,p_accept:accept})}
function inventoryOpen(id){
 const item=inventoryData?.items.find(i=>i.id===id),card=inventoryCard(id);if(!item||!card)return;
 rememberRoomDialog('weapon',{id});const b=open(card.name);const summary=make('p','','skill-summary'),status=make('p','','dialog-note'),tools=make('div',undefined,'controls'),g=make('div',undefined,'modal-grid damage-edit-grid');let pattern=copy(item.grid),mode=0;
 const standard=card.standard===true,refund=standard?3:Math.floor(item.price*.6);
 b.append(make('p',card.type+' · '+card.attr+' · Alcance '+card.range+' · '+(standard?'Grátis':item.price+' Essências'),'skill-summary'),typeBadge(card.damageType));
 if(card.effect.length)b.append(make('p',card.effect.join(' ')));
 b.append(summary,tools,g);
 const choices=(standard?[['Visualizar',0]]:[['Visualizar',0],['+ Aumentar',1],['− Diminuir',-1]]).map(([n,v])=>{const t=btn(n,()=>{mode=v;draw()});tools.append(t);return [t,v]});
 if(!standard)tools.append(btn('Restaurar original',()=>{pattern=Array.from({length:81},(_,i)=>card.twos.includes(i)?2:card.ones.includes(i)?1:0);draw()}));
 const save=btn('Salvar Grid',async()=>{if(await inventoryAction('andares_inventory_grid',{p_card:id,p_grid:pattern},status)){status.textContent='Grid salvo.';draw()}},'primary');
 const attack=btn('Dar dano',()=>inventoryTargets(inventoryData.items.find(i=>i.id===id)),'damage-launch');
 const actions=make('div',undefined,'controls');if(!standard)actions.append(save);actions.append(btn('Rolar '+card.attr,()=>openDiceRoll(card.name,card.attr.toLowerCase(),null,true),'dice-launch'),attack);
 b.append(actions,legend('damage'),status);
 const sell=btn('Vender · '+refund+' Essências',async()=>{if(!confirm('Vender '+card.name+' por '+refund+' Essências'+(standard?'? A arma padrão será removida definitivamente do kit.':' e devolver ao baralho?')))return;if(await inventoryAction('andares_inventory_sell',{p_card:id},status))$('dialog').close()});
 b.append(make('div',undefined,'controls'));b.lastChild.append(sell);if(!standard)b.lastChild.append(btn('Dar ou trocar',()=>inventoryTransfer(id)));
 function draw(){const latest=inventoryData?.items.find(i=>i.id===id);const changed=JSON.stringify(latest?.grid)!==JSON.stringify(pattern);summary.textContent=sum(pattern)+' DANO POR MOLDE · '+pattern.filter(Boolean).length+' CASAS';save.disabled=!changed||inventoryBusy;attack.disabled=changed||!latest||!sum(pattern)||sum(state.life)<=0;for(const [t,v] of choices){t.classList.toggle('active',mode===v);t.setAttribute('aria-pressed',String(mode===v))}g.replaceChildren();for(let i=0;i<81;i++){const v=pattern[i],cell=btn('',()=>{pattern[i]=clamp(pattern[i]+mode,0,9);draw()},'cell');renderCell(cell,v,v,0,'damage');cell.disabled=!mode;g.append(cell)}}
 draw()
}
async function inventoryTransfer(id){
 await inventoryRefresh(true);const item=inventoryData?.items.find(i=>i.id===id);if(!item||inventoryCard(id)?.standard)return;
 const b=open('Dar ou trocar · '+inventoryName(id)),status=make('p','','dialog-note'),players=make('select'),targetCard=make('select');
 for(const p of inventoryData.players){const o=make('option',p.token+' · '+p.name);o.value=p.id;players.append(o)}
 b.append(btn('← Voltar',()=>inventoryOpen(id)),make('p','Escolha outro jogador. Com espaço livre, você pode dar a arma. Com espaço ocupado, envie proposta de troca.','dialog-note'),label('Jogador',players),label('Carta em troca',targetCard));
 const send=btn('Confirmar',async()=>{const recipient=players.value,requested=targetCard.value?Number(targetCard.value):null;if(!recipient||!confirm(requested?'Enviar proposta de troca?':'Entregar a carta a este jogador?'))return;if(await inventoryAction('andares_inventory_transfer',{p_card:id,p_recipient:recipient,p_requested:requested},status))$('dialog').close()},'primary');b.append(send,status);
 function draw(){const p=inventoryData.players.find(p=>p.id===players.value),compatible=p?.items.filter(i=>i.slot===item.slot)||[];targetCard.replaceChildren();if(compatible.some(i=>inventoryCard(i.id)?.standard)){const o=make('option','O destinatário precisa vender a arma padrão');o.value='';targetCard.append(o);send.disabled=true;return}if(!compatible.length){const o=make('option','Dar sem receber carta');o.value='';targetCard.append(o)}else for(const i of compatible){const o=make('option',inventoryName(i.id));o.value=String(i.id);targetCard.append(o)}send.disabled=!p;send.textContent=compatible.length?'Enviar proposta de troca':'Dar carta'}
 players.onchange=draw;draw()
}
async function inventoryTargets(item){
 if(!item||!onlineRecord)return;
 const card=inventoryCard(item.id);if(!card)return;rememberRoomDialog('weapon',{id:item.id});
 const b=open('Dar dano · '+card.name),status=make('p','Carregando inimigos vivos…','sub'),list=make('div',undefined,'attack-target-list');b.append(btn('← Voltar à arma',()=>inventoryOpen(item.id)),status,list);
 try{await refreshAttackBoard();if(!list.isConnected)return;const targets=liveAttackTargets();status.textContent=targets.length?'Selecione um monstro vivo.':'Nenhum monstro vivo disponível.';for(const t of targets){const m=monsterById(t.monster_id),button=btn('',()=>openDamagePlacement(null,t,null,{item,card}),'attack-target-card'),info=make('span');info.append(make('strong',t.token+' · '+m.name),make('span',t.hp+' / '+t.hp_max+' PV · Guarda '+m.guard,'sub'),resistanceList(m.resistances));button.append(monsterPortrait(m),info);list.append(button)}}catch(e){status.textContent=window.EdenRooms.message(e)}
}
if(onlineMode)setInterval(()=>{if(!document.hidden)inventoryRefresh()},1200);

if(onlineMode)onlineStart();else (async()=>{try{const r=await fetch('./andares-fichas.json',{cache:'no-cache'});if(r.ok){activate(await r.json());return}}catch{}try{const p=await stored();if(p){activate(p);return}}catch{}$('importStatus').textContent='Não foi possível carregar as fichas do servidor. Tente recarregar a página ou importe um pacote local.'})();
})();




