
/* Andares shop prototype. Only the master receives the hidden deck order. */
window.AndaresShop=function({rpc,isMaster,open,remember}){
 const $=id=>document.getElementById(id);
 const make=(tag,text,cls)=>{const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(cls)e.className=cls;return e};
 const button=(text,fn,cls)=>{const e=make('button',text,cls);e.type='button';e.onclick=fn;return e};
 const categories=[['main','Loja'],['magic','Magias'],['clothes','Vestimentas'],['items','Itens'],['weapons','Armas']];
 const cards=Array.from({length:12},(_,i)=>({id:i+1,name:'Frente '+String(i+1).padStart(2,'0'),type:['Arma','Magia','Vestimenta','Item utilizável'][i%4],description:'Carta demonstrativa. Nome, arte, regras e custo serão definidos futuramente.'}));
 let data=null,category='main',visible=false,poll=null,busy=false,reading=false,epoch=0,modal=null;
 function logo(){const e=make('img');e.src='./paragon-logo.svg';e.alt='';e.draggable=false;return e}
 function back(){const e=make('div',undefined,'shop-card-face shop-back');e.append(logo(),make('span','VERSO','shop-card-caption'));return e}
 function face(id){const c=cards.find(x=>x.id===id),e=make('div',undefined,'shop-card-face shop-front');
  if(!c)return back();
  e.append(make('span',c.type,'shop-card-type'),make('div',undefined,'shop-card-art'),make('strong',c.name),make('p',c.description),make('small','DEMONSTRAÇÃO · '+String(id).padStart(2,'0')));e.querySelector('.shop-card-art').append(logo());return e}
 function zoom(id){if(!data?.slots.includes(id))return;modal={kind:'shopCard',id};remember('shopCard',{id});const b=open(cards.find(x=>x.id===id)?.name||'Carta');const wrap=make('div',undefined,'shop-zoom');wrap.append(face(id));b.append(wrap)}
 function deckList(){if(!isMaster()||!Array.isArray(data?.deck))return;modal={kind:'shopDeck'};remember('shopDeck');const b=open('Baralho · '+data.deck.length+' cartas');b.append(make('p','Ordem atual — a primeira carta é o topo do baralho.','dialog-note'));
  const list=make('div',undefined,'shop-deck-list');data.deck.forEach((id,i)=>{const c=cards.find(x=>x.id===id),row=make('div',undefined,'shop-deck-row'),mini=make('div',undefined,'shop-deck-mini'),info=make('div');mini.append(face(id));info.append(make('strong',String(i+1).padStart(2,'0')+' · '+c.name),make('p',c.type,'sub'));row.append(mini,info);list.append(row)});if(!data.deck.length)list.append(make('p','Baralho vazio. Ao distribuir novamente, o descarte será reaproveitado.','sub'));b.append(list)}
 function render(animate=false){
  if(!visible)return;
  const nav=$('shopCategories');nav.replaceChildren();for(const [id,name] of categories){const b=button(name,()=>{category=id;render(false)},'shop-tab');b.setAttribute('aria-pressed',String(category===id));nav.append(b)}
  const main=$('shopMain'),pending=$('shopPending');main.hidden=category!=='main';pending.hidden=category==='main';
  if(category!=='main'){pending.textContent='Loja de '+categories.find(x=>x[0]===category)[1].toLowerCase()+' — cartas em preparação.';return}
  const master=isMaster(),controls=$('shopControls');controls.hidden=!master;
  $('shopShuffle').disabled=busy||!data||!data.count;$('shopDeal').disabled=busy||!data;
  const deck=$('shopDeck');deck.replaceChildren(back());deck.disabled=!master||!data||busy;deck.setAttribute('aria-label',master?'Ver ordem do baralho':'Baralho da loja');$('shopDeckCount').textContent=data?data.count+' cartas no baralho':'Carregando baralho…';
  $('shopDiscard').textContent=master&&data?data.discard_count+' no descarte':'';
  const slots=$('shopSlots');slots.replaceChildren();
  for(let i=0;i<4;i++){const id=data?.slots[i]||0,slot=make('div',undefined,'shop-slot');
   if(id){const c=button('',()=>zoom(id),'shop-card');c.setAttribute('aria-label','Ampliar '+cards.find(x=>x.id===id).name);
    if(animate){const inner=make('div',undefined,'shop-flip');inner.append(back(),face(id));c.append(inner);slot.classList.add('shop-dealing');slot.style.setProperty('--deal-delay',i*145+'ms')}else c.append(face(id));slot.append(c)
   }else{const e=make('div',undefined,'shop-empty-card');e.append(logo(),make('span','Espaço '+(i+1)));slot.append(e)}slots.append(slot)
  }
  if(animate){const start=deck.getBoundingClientRect();for(const el of slots.querySelectorAll('.shop-dealing')){const end=el.getBoundingClientRect();el.style.setProperty('--deal-x',(start.left+start.width/2-end.left-end.width/2)+'px');el.style.setProperty('--deal-y',(start.top+start.height/2-end.top-end.height/2)+'px')}}
 }
 function valid(x){return x&&Array.isArray(x.slots)&&x.slots.length===4&&x.slots.every(id=>Number.isInteger(id)&&id>=0&&id<=12)&&Number.isInteger(x.revision)&&Number.isInteger(x.deal_sequence)&&Number.isInteger(x.count)&&(!isMaster()||Array.isArray(x.deck)&&x.deck.every(id=>Number.isInteger(id)&&id>=1&&id<=12))}
 function apply(x){if(!valid(x))throw Error('Resposta inválida da loja.');if(data&&x.revision<data.revision)return;const changed=!data||data.revision!==x.revision,animate=!!data&&data.deal_sequence!==x.deal_sequence;data=x;if(changed)render(animate);$('shopStatus').textContent=''}
 function error(e){return ['PGRST202','42883','42703'].includes(e?.code)?'Execute andares-loja-supabase.sql no Supabase.':e?.message||String(e)}
 async function refresh(){if(!visible||reading||busy)return;reading=true;const stamp=epoch;try{const x=await rpc('andares_shop_read');if(stamp===epoch&&visible&&!busy)apply(x)}catch(e){if(stamp===epoch&&visible)$('shopStatus').textContent=error(e)}finally{reading=false}}
 async function action(kind){if(!isMaster()||busy||!data)return;busy=true;epoch++;$('shopShuffle').disabled=$('shopDeal').disabled=true;$('shopDeck').disabled=true;try{const x=await rpc('andares_shop_action',{p_action:kind,p_expected:data.revision});apply(x);$('shopStatus').textContent=kind==='shuffle'?'Baralho embaralhado.':'Quatro cartas distribuídas.'}catch(e){$('shopStatus').textContent=error(e)}finally{busy=false;$('shopShuffle').disabled=!data?.count;$('shopDeal').disabled=!data;$('shopDeck').disabled=!isMaster()||!data}}
 $('shopDeck').onclick=deckList;$('shopShuffle').onclick=()=>action('shuffle');$('shopDeal').onclick=()=>action('deal');
 return {show(cat){visible=true;if(categories.some(x=>x[0]===cat))category=cat;render();refresh();if(!poll)poll=setInterval(()=>{if(!document.hidden)refresh()},1200)},hide(){visible=false;epoch++;if(poll){clearInterval(poll);poll=null}},category:()=>category,async restore(d){if(!data)await refresh();if(d?.kind==='shopDeck')deckList();else if(d?.kind==='shopCard'&&Number.isInteger(d.id))zoom(d.id)}}
};
