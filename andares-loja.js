
/* Andares shop prototype. Only the master receives the hidden deck order. */
window.AndaresShop=function({rpc,isMaster,open,remember,currentCharacter,canBuy,onPurchase}){
 const $=id=>document.getElementById(id);
 const make=(tag,text,cls)=>{const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(cls)e.className=cls;return e};
 const button=(text,fn,cls)=>{const e=make('button',text,cls);e.type='button';e.onclick=fn;return e};
 const categories=[['main','Loja'],['magic','Magias'],['clothes','Vestimentas'],['items','Itens'],['weapons','Armas']];
 const demoCards=Array.from({length:12},(_,i)=>({id:i+1,name:'Frente '+String(i+1).padStart(2,'0'),type:['Arma','Magia','Vestimenta','Item utilizável'][i%4],description:'Carta demonstrativa. Nome, arte, regras e custo serão definidos futuramente.'}));
 let data=null,category='main',visible=false,poll=null,busy=false,readJob=null,epoch=0,modal=null,animationTimer=null,purchasePanel=null;
 const active=()=>category==='main'||category==='weapons';
 const cards=()=>category==='weapons'?window.AndaresWeapons.cards:demoCards;
 const endpoint=()=>category==='weapons'?'andares_weapons':'andares_shop';
 function selectCategory(cat){if(cat===category)return;if(!categories.some(x=>x[0]===cat))return;clearAnimation();epoch++;category=cat;data=null;modal=null;$('shopStatus').textContent='';render();refresh()}
 const reducedMotion=()=>window.matchMedia?.('(prefers-reduced-motion: reduce)')?.matches===true;
 function updateControls(){const locked=busy||animationTimer!==null;if($('shopReset'))$('shopReset').disabled=locked||!isMaster();$('shopShuffle').disabled=locked||!data||data.count<2;$('shopDeal').disabled=locked||!data||!data.slots.includes(0)||data.count+data.discard_count===0;$('shopStore').disabled=locked||!data||!data.slots.some(Boolean);$('shopDeck').disabled=!isMaster()||!data||locked;updatePurchase()}
 function clearAnimation(){if(animationTimer!==null){clearTimeout(animationTimer);animationTimer=null}document.querySelectorAll('.shop-flight,.shop-shuffle-packet').forEach(e=>e.remove());$('shopDeck').classList.remove('shop-shuffling');updateControls()}
 function animationLock(ms){if(animationTimer!==null)clearTimeout(animationTimer);animationTimer=setTimeout(()=>{animationTimer=null;document.querySelectorAll('.shop-flight,.shop-shuffle-packet').forEach(e=>e.remove());$('shopDeck').classList.remove('shop-shuffling');updateControls()},ms);updateControls()}
 function captureSlots(previous){return [...$('shopSlots').children].flatMap((el,i)=>{const id=previous.slots[i],rect=el.getBoundingClientRect();return id&&rect.width>0?[{id,rect}]:[]})}
 function storeAnimation(positions){if(reducedMotion()||!positions.length)return;const end=$('shopDeck').getBoundingClientRect();if(!end.width)return;
  positions.forEach(({id,rect},i)=>{const flight=make('div',undefined,'shop-flight'),inner=make('div',undefined,'shop-return-flip');flight.setAttribute('aria-hidden','true');inner.append(face(id),back());flight.append(inner);flight.style.left=rect.left+'px';flight.style.top=rect.top+'px';flight.style.width=rect.width+'px';flight.style.height=rect.height+'px';flight.style.setProperty('--return-x',(end.left+end.width/2-rect.left-rect.width/2)+'px');flight.style.setProperty('--return-y',(end.top+end.height/2-rect.top-rect.height/2)+'px');flight.style.setProperty('--return-scale',String(end.width/rect.width));flight.style.setProperty('--return-delay',i*110+'ms');document.body.append(flight)});animationLock(760+(positions.length-1)*110)
 }
 function shuffleAnimation(){if(reducedMotion())return;const deck=$('shopDeck');if(!deck.getBoundingClientRect().width)return;deck.classList.add('shop-shuffling');for(let i=0;i<2;i++){const packet=make('span',undefined,'shop-shuffle-packet '+(i?'shop-packet-b':'shop-packet-a'));packet.setAttribute('aria-hidden','true');packet.append(back());deck.append(packet)}animationLock(1050)}
 function logo(){const e=make('img');e.src='./paragon-logo.svg';e.alt='';e.draggable=false;return e}
 function back(){const e=make('div',undefined,'shop-card-face shop-back');e.append(logo(),make('span','VERSO','shop-card-caption'));return e}
 function face(id){const c=cards().find(x=>x.id===id),e=make('div',undefined,'shop-card-face shop-front');
  if(!c)return back();
  if(category==='weapons'){
   e.classList.add('shop-weapon-face');
   e.innerHTML=window.AndaresWeapons.cardSVG(c);
   const img=make('img',undefined,'shop-weapon-hd');
   img.alt=c.name;img.draggable=false;img.decoding='async';
   img.onload=()=>{if(img.parentNode===e){e.replaceChildren(img);e.classList.add('shop-weapon-hd-ready')}};
   img.onerror=()=>img.remove();
   e.append(img);img.src='./andares-armas/carta-'+c.id+'.webp';
   return e
  }
  e.append(make('span',c.type,'shop-card-type'),make('div',undefined,'shop-card-art'),make('strong',c.name),make('p',c.description),make('small','DEMONSTRAÇÃO · '+String(id).padStart(2,'0')));e.querySelector('.shop-card-art').append(logo());return e}
 function zoom(id){if(!data?.slots.includes(id))return;
  modal={kind:'shopCard',id};remember('shopCard',{id,category});
  const card=cards().find(x=>x.id===id),b=open(card?.name||'Carta','shop-card-only'),wrap=make('div',undefined,'shop-zoom');
  wrap.append(face(id));b.append(wrap);purchasePanel=null;
  if(category==='weapons'&&Number.isInteger(card?.price)){
   const panel=make('div',undefined,'shop-purchase'),label=make('label','Comprar para','shop-purchase-label'),select=make('select'),balance=make('p','','shop-purchase-balance'),message=make('p','','shop-purchase-message'),buy=button('Comprar · '+card.price+' Essências',()=>purchase(id),'primary shop-buy');
   select.setAttribute('aria-label','Bot que receberá a arma');label.append(select);label.hidden=!isMaster();panel.append(label,balance,buy,message);b.append(panel);
   purchasePanel={panel,select,balance,message,buy,id,card};select.onchange=()=>{message.textContent='';updatePurchase()};updatePurchase()
  }
 }
 function updatePurchase(){
  const p=purchasePanel;if(!p?.panel.isConnected||!$('dialog').open)return;
  const master=isMaster(),all=Array.isArray(data?.buyers)?data.buyers:[],buyers=master?all.filter(x=>x.bot):all.filter(x=>!x.bot&&x.id===currentCharacter?.());
  const selected=p.select.value,signature=JSON.stringify(buyers.map(x=>[x.id,x.name,x.token,x.balance]));
  if(p.signature!==signature){p.signature=signature;p.select.replaceChildren();const opt=make('option',master?'Selecione um bot':'Personagem');opt.value='';p.select.append(opt);for(const x of buyers){const o=make('option',(master?x.token+' · ':'')+x.name+' · '+x.balance+' Essências');o.value=x.id;p.select.append(o)}
   p.select.value=buyers.some(x=>x.id===selected)?selected:(!master&&buyers.length===1?buyers[0].id:'');
  }
  const target=buyers.find(x=>x.id===p.select.value),available=category==='weapons'&&data?.slots.includes(p.id);
  p.select.disabled=busy||!available;
  p.balance.textContent=!Array.isArray(data?.buyers)?'Atualize o SQL de compras.':!available?'Carta indisponível.':!buyers.length?(master?'Nenhum bot aliado disponível.':'Personagem indisponível.'):!target?'Escolha o bot que fará a compra.':target.balance+' Essências disponíveis'+(target.balance>=p.card.price?' · Restarão '+(target.balance-p.card.price):' · Saldo insuficiente');
  p.buy.disabled=busy||animationTimer!==null||!available||!target||target.balance<p.card.price||canBuy?.()===false;
 }
 async function purchase(id){
  const p=purchasePanel;if(!p||p.id!==id||p.buy.disabled||!p.panel.isConnected||!data?.slots.includes(id)||category!=='weapons'||busy||canBuy?.()===false)return;
  const target=p.select.value,slot=data.slots.indexOf(id)+1,revision=data.revision;
  busy=true;const stamp=++epoch;p.message.textContent='';updateControls();
  try{
   const x=await rpc('andares_weapons_buy',{p_character:target,p_slot:slot,p_card:id,p_expected:revision});
   if(!x?.buyer||!x?.shop)throw Error('Resposta inválida da compra.');
   // Adopt authoritative state even if the player closed the preview while the RPC ran.
   onPurchase?.(x.buyer);
   if(stamp===epoch&&visible&&category==='weapons')apply(x.shop);
   if(p.panel.isConnected&&$('dialog').open)$('dialog').close();
  }catch(e){if(p.panel.isConnected)p.message.textContent=error(e);else if(visible)$('shopStatus').textContent=error(e)}
  finally{busy=false;updateControls();if(visible)refresh()}
 }
 function deckList(){if(!isMaster()||!Array.isArray(data?.deck))return;modal={kind:'shopDeck'};remember('shopDeck',{category});const b=open('Baralho · '+data.deck.length+' cartas');b.append(make('p','Ordem atual — a primeira carta é o topo do baralho.','dialog-note'));
  const list=make('div',undefined,'shop-deck-list');data.deck.forEach((id,i)=>{const c=cards().find(x=>x.id===id),row=make('div',undefined,'shop-deck-row'),mini=make('div',undefined,'shop-deck-mini'),info=make('div');mini.append(face(id));info.append(make('strong',String(i+1).padStart(2,'0')+' · '+c.name),make('p',c.type,'sub'));row.append(mini,info);list.append(row)});if(!data.deck.length)list.append(make('p',data.discard_count?'Baralho vazio. O descarte será reaproveitado ao repor espaços.':'Nenhuma carta disponível no baralho.','sub'));b.append(list)}
 function render(animate=false,previousSlots=[]){
  if(!visible)return;
  const nav=$('shopCategories');nav.replaceChildren();for(const [id,name] of categories){const b=button(name,()=>{if(!busy)selectCategory(id)},'shop-tab');b.setAttribute('aria-pressed',String(category===id));nav.append(b)}
  const main=$('shopMain'),pending=$('shopPending');main.hidden=!active();pending.hidden=active();
  if(!active()){pending.textContent='Loja de '+categories.find(x=>x[0]===category)[1].toLowerCase()+' — cartas em preparação.';return}
  const master=isMaster(),controls=$('shopControls');controls.hidden=!master;
  const deck=$('shopDeck');deck.replaceChildren(back());updateControls();deck.setAttribute('aria-label',master?'Ver ordem do baralho':'Baralho da loja');$('shopDeckCount').textContent=data?data.count+' cartas no baralho':'— cartas no baralho';
  $('shopDiscard').textContent=master&&data?(category==='weapons'&&Number.isInteger(data.sold_count)?data.sold_count+' vendidas · ':'')+data.discard_count+' no descarte':'';
  const slots=$('shopSlots');slots.replaceChildren();
  for(let i=0;i<4;i++){const id=data?.slots[i]||0,slot=make('div',undefined,'shop-slot');
   if(id){const c=button('',()=>zoom(id),'shop-card');c.setAttribute('aria-label','Ampliar '+cards().find(x=>x.id===id).name);
    if(animate&&previousSlots[i]!==id){const inner=make('div',undefined,'shop-flip');inner.append(back(),face(id));c.append(inner);slot.classList.add('shop-dealing');slot.style.setProperty('--deal-delay',i*145+'ms')}else c.append(face(id));slot.append(c)
   }else{const e=make('div',undefined,'shop-empty-card');e.append(logo(),make('span','Espaço '+(i+1)));slot.append(e)}slots.append(slot)
  }
  if(animate){const start=deck.getBoundingClientRect();for(const el of slots.querySelectorAll('.shop-dealing')){const end=el.getBoundingClientRect();el.style.setProperty('--deal-x',(start.left+start.width/2-end.left-end.width/2)+'px');el.style.setProperty('--deal-y',(start.top+start.height/2-end.top-end.height/2)+'px')}}
 }
 function valid(x){return x&&Array.isArray(x.slots)&&x.slots.length===4&&x.slots.every(id=>Number.isInteger(id)&&id>=0&&id<=cards().length)&&Number.isInteger(x.revision)&&Number.isInteger(x.deal_sequence)&&Number.isInteger(x.count)&&(!isMaster()||Array.isArray(x.deck)&&x.deck.every(id=>Number.isInteger(id)&&id>=1&&id<=cards().length))}
 function apply(x){
  if(!valid(x))throw Error('Resposta inválida da loja.');if(data&&x.revision<data.revision)return;
  const previous=data,changed=!previous||previous.revision!==x.revision,onTable=visible&&active()&&!document.hidden;
  const event=changed&&previous?(x.last_action|| (previous.deal_sequence!==x.deal_sequence?'deal':null)):null;
  const positions=onTable&&event==='store'?captureSlots(previous):[];
  data=x;
  if(changed){clearAnimation();render(onTable&&event==='deal'&&!reducedMotion(),previous?.slots||[]);if(onTable&&event==='store')storeAnimation(positions);if(onTable&&event==='shuffle')shuffleAnimation();if(onTable&&event==='deal'&&!reducedMotion())animationLock(1500)}
  $('shopStatus').textContent='';updatePurchase()
 }
 function error(e){return ['PGRST202','42883','42703'].includes(e?.code)||e?.message==='Ação inválida'?(category==='weapons'?'Execute andares-compras-supabase.sql no Supabase.':'Execute andares-loja-supabase.sql no Supabase.'):e?.message||String(e)}
 function refresh(){
  if(!visible||!active()||busy)return Promise.resolve();
  if(readJob?.stamp===epoch)return readJob.promise;
  const stamp=epoch,fn=endpoint()+'_read',job={stamp,promise:null};
  readJob=job;
  job.promise=(async()=>{try{const x=await rpc(fn);if(stamp===epoch&&visible&&!busy)apply(x)}catch(e){if(stamp===epoch&&visible)$('shopStatus').textContent=error(e)}finally{if(readJob===job)readJob=null}})();
  return job.promise
 }
 async function action(kind){
  if(!active()||!isMaster()||busy||animationTimer!==null||!data||(kind==='store'&&!data.slots.some(Boolean))||(kind==='shuffle'&&data.count<2)||(kind==='deal'&&(!data.slots.includes(0)||data.count+data.discard_count===0)))return;
  busy=true;const stamp=++epoch,fn=endpoint()+'_action',revision=data.revision;updateControls();try{const x=await rpc(fn,{p_action:kind,p_expected:revision});if(stamp===epoch&&visible)apply(x)}catch(e){if(stamp===epoch&&visible)$('shopStatus').textContent=error(e)}finally{busy=false;updateControls();if(stamp!==epoch&&visible)refresh()}
 }
 async function resetShop(){if(!isMaster()||busy||animationTimer!==null)return;if(!confirm('Resetar toda a loja desta sala? Todas as cartas compradas sairão das fichas e voltarão aos baralhos.'))return;if(!confirm('CONFIRMAÇÃO FINAL: as propostas e melhorias das cartas serão apagadas, sem devolver Essências. Deseja continuar?'))return;busy=true;const stamp=++epoch;updateControls();try{const ok=await rpc('andares_inventory_reset');if(ok!==true)throw Error('Reset não confirmado pelo servidor.');data=null;modal=null;render();}catch(e){$('shopStatus').textContent=['PGRST202','42883'].includes(e?.code)?'Execute andares-inventario-supabase.sql no Supabase.':error(e)}finally{busy=false;updateControls();if(visible)refresh()}}
 if($('shopReset'))$('shopReset').onclick=resetShop;
 $('shopDeck').onclick=deckList;$('shopShuffle').onclick=()=>action('shuffle');$('shopDeal').onclick=()=>action('deal');$('shopStore').onclick=()=>action('store');
 return {show(cat){visible=true;if(categories.some(x=>x[0]===cat)&&cat!==category)selectCategory(cat);else{render();refresh()}if(!poll)poll=setInterval(()=>{if(!document.hidden)refresh()},1200)},hide(){visible=false;clearAnimation();epoch++;if(poll){clearInterval(poll);poll=null}},category:()=>category,async restore(d){if(d?.category&&d.category!==category)return;if(!active())return;await refresh();if(d?.kind==='shopDeck')deckList();else if(d?.kind==='shopCard'&&Number.isInteger(d.id))zoom(d.id)}}
};
