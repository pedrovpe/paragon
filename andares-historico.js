/* Private history. The board supplies only a change marker to the room master. */
window.AndaresHistory=function({rpc,master}){
 const el=(tag,cls,text)=>{
  const node=document.createElement(tag);node.className=cls;
  if(text!==undefined)node.textContent=text;
  return node;
 };
 const host=document.getElementById('masterHistory');
 let list,more,note,stamp=null,loading=false,older=false,oldest=null;
 const entries=new Map();
 if(master){
  host.hidden=false;
  host.closest('.andares-combat-layout').classList.add('has-history');
  list=el('div','history-list');list.tabIndex=0;
  more=el('button','history-more','Ver anteriores');more.type='button';more.hidden=true;
  note=el('small','history-note','Sem rolagens ou golpes nesta sala.');
  more.onclick=()=>fetchPage(null,true);
  host.append(el('h2','','Histórico'),note,list,more);
 }
 function person(p){
  return el('span','history-'+p.kind,(p.token?p.token+' · ':'')+p.name);
 }
 function item(row){
  const box=el('article','history-row'),top=el('div','history-top');
  top.append(person(row.source),el('time','',new Date(row.at).toLocaleTimeString('pt-BR',{hour:'2-digit',minute:'2-digit',second:'2-digit'})));
  box.append(top);
  if(row.kind==='roll'){
   const dice=el('div','history-dice'),extra=row.source.kind==='hero'?'white':'black';
   const die=(n,color,removed=false)=>{
    const e=el('span','history-die '+color+(removed?' removed':''),String(n));
    e.title='Dado '+({blue:'azul',black:'preto',white:'branco'}[color])+(removed?' removido':'');
    e.setAttribute('aria-label',e.title+' · '+n);dice.append(e);
   };
   row.dice.forEach((n,i)=>die(n,i<2?'blue':extra));
   for(const n of row.removed||[])die(n,extra,true);
   const sum=a=>a.reduce((s,n)=>s+n,0);
   const base=row.dice.slice(0,2),added=row.dice.slice(2);
   box.append(el('div','history-label',row.title||'Teste'),dice,
    el('div','history-sum','Base · '+base.join(' + ')+' = '+sum(base)));
   if(added.length)box.append(el('div','history-sum','Extra · '+added.join(' + ')+' = '+sum(added)));
   const signed=n=>n<0?' − '+Math.abs(n):' + '+n;
   const math=sum(base)+(added.length?' + '+sum(added):'')+(row.attr?signed(row.bonus)+' '+row.attr.toUpperCase():'')+(row.buff?signed(row.buff)+' buff':'');
   const total=el('div','history-total',math+' = ');
   total.append(el('strong','',String(row.total)));box.append(total);
   if(row.guard!=null){
    const ok=row.total>=row.guard;
    box.append(el('div',ok?'history-ok':'history-loss',(ok?'Sucesso':'Falha')+' · Guarda '+row.guard));
   }
  }else{
   const heal=row.kind==='heal',to=el('div','history-target',heal?'Curou → ':'Atacou → ');
   to.append(person(row.target));box.append(to);
   const result=heal?'+'+row.healed+' PV':'−'+row.lost+' PV'+(row.blocked?' · −'+row.blocked+' proteção':'')+(row.fatal?' · Fatal':'');
   box.append(el('strong',heal?'history-ok':'history-loss',result));
  }
  return box;
 }
 async function fetchPage(mark,append=false){
  if(!master||loading||(!append&&(!mark||stamp===mark)))return;
  loading=true;more.disabled=true;
  try{
   const rows=await rpc('andares_history_read',{p_before:append?oldest:null});
   const previous=list.scrollTop,height=list.scrollHeight;
   if(!append&&rows.length===40&&!rows.some(r=>entries.has(r.id)))entries.clear();
   for(const row of rows)entries.set(row.id,row);
   const sorted=Array.from(entries.values()).sort((a,b)=>b.id-a.id);
   if(!append)stamp=mark;
   if(append||sorted.length===rows.length)older=rows.length===40;
   oldest=sorted.at(-1)?.id;
   list.replaceChildren(...sorted.map(item));
   if(previous>5)list.scrollTop=previous+(append?0:list.scrollHeight-height);
   more.hidden=!older;note.hidden=!!sorted.length;
   note.textContent='Sem rolagens ou golpes nesta sala.';
  }catch{
   note.hidden=false;note.textContent='Falha ao atualizar o histórico.';
  }finally{more.disabled=false;loading=false}
 }
 async function send(args){
  for(let i=0;i<3;i++){
   try{await rpc('andares_history_roll',args);return}
   catch{if(i<2)await new Promise(resolve=>setTimeout(resolve,600*(i+1)))}
  }
  const msg=document.getElementById('onlineStatus');
  if(msg)msg.textContent='Não foi possível sincronizar uma rolagem com o mestre.';
 }
 return {sync:fetchPage,send};
};