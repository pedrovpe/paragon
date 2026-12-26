/* Andares · Votação da sala. O servidor só envia a face vencedora. */
window.AndaresCards=function({rpc,master}){
 const byId=id=>document.getElementById(id);
 const launch=byId('cardsLaunch'),modal=byId('cardsVote'),title=byId('cardsTitle'),
 hint=byId('cardsHint'),clock=byId('cardsTime'),bar=byId('cardsBar'),cancel=byId('cardsCancel'),
 cards=Array.from(modal.querySelectorAll('.vote-card'));
 const faces={
  chest:['Baú','<path d="M12 44V33Q12 17 28 17H72Q88 17 88 33V44ZM12 49V82H88V49M25 18V44M75 18V44M25 50V82M75 50V82"/><path fill="#241707" d="M40 40H60V60L50 67L40 60Z"/><circle cx="50" cy="49" r="3" fill="currentColor"/><path d="M50 50V56"/>'],
  combat:['Combate','<path d="M32 68L77 14L90 10L86 25L40 72ZM14 59L42 86M12 88L28 72M9 85L15 91"/><path fill="#35151a" d="M68 68L23 14L10 10L14 25L60 72Z"/><path d="M86 59L58 86M88 88L72 72M91 85L85 91"/>'],
  rest:['Descanso','<path d="M9 49L49 13L91 49L84 56L49 26L16 56ZM20 55V85H80V55M62 24V13H74V35M32 84V57H48V84M58 56H70V68H58ZM10 85H90M65 6Q59 1 69 1"/>']
 };
 let state=null,end=0,hideAt=0,reading=false,writing=false,serial=0,next=0,lastPhase='',errorUntil=0;
 launch.hidden=!master;cancel.hidden=!master;
 modal.addEventListener('cancel',event=>event.preventDefault());
 const read=()=>request('read');
 async function request(action,choice){
  const poll=action==='read';
  if(writing||(poll&&reading))return;
  if(poll)reading=true;else writing=true;
  const seq=++serial,started=performance.now();
  if(!poll)launch.disabled=true;
  try{
   const data=await rpc('andares_cards',{p_action:action,p_choice:choice??null,p_round:state?.round??null});
   if(seq!==serial)return;
   const now=performance.now(),lag=Math.min(600,(now-started)/2);
   next=now+(data.active&&!data.winner?350:1200);
   if(data.active)byId('cardsError').textContent='';
   if(!data.active){closeVote();return}
   const newRound=data.round!==state?.round;
   if(newRound){
    lastPhase='';
    for(const c of cards){
     c.classList.remove('chosen','turned','dealing');
     c.querySelector('.vote-face').replaceChildren();
    }
    if(!modal.open)modal.showModal();
    void modal.offsetWidth;
    if(data.remaining>12000)for(const c of cards)c.classList.add('dealing');
   }
   if(data.winner&&(!state?.winner||newRound)){
    const [label,art]=faces[data.face],winner=cards[data.winner-1];
    winner.querySelector('.vote-face').innerHTML='<svg viewBox="0 0 100 100" fill="none" stroke="currentColor" stroke-width="4" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true">'+art+'</svg><strong>'+label+'</strong>';
    winner.classList.add('turned');
   }
   state=data;
   end=now+data.remaining-lag;
   hideAt=now+data.revealLeft-lag;
   errorUntil=0;
   if(data.remaining<=0&&!data.winner)next=now+120;
   update();
  }catch(e){
   if(seq!==serial)return;
   next=performance.now()+1000;
   if(modal.open){errorUntil=performance.now()+1500;hint.textContent=poll?'Reconectando…':'Não foi possível confirmar. Tente novamente.'}
   else if(!poll)byId('cardsError').textContent='Não foi possível abrir a votação. Tente novamente.';
  }finally{
   if(poll)reading=false;else writing=false;
   launch.disabled=writing||!!state;
  }
 }
 function closeVote(){
  state=null;lastPhase='';launch.disabled=false;
  if(modal.open)modal.close();
 }
 function update(){
  if(!state)return;
  const now=performance.now(),remaining=end-now;
  if(state.winner&&now>=hideAt){closeVote();return}
  const phase=state.winner?'reveal':remaining>12000?'deal':remaining>0?'vote':'count';
  if(phase==='count'&&lastPhase!=='count')next=0;
  const changed=phase!==lastPhase;
  lastPhase=phase;
  const open=phase==='vote',dealing=phase==='deal',won=phase==='reveal';
  cancel.hidden=!master||won;
  if(changed)title.textContent=won?'Carta escolhida':dealing?(state.attempt>1?'Empate! Embaralhando…':'Embaralhando…'):open?'Escolha do próximo andar':'Contando votos…';
  const time=won?faces[state.face][0]:dealing?'Rodada '+state.attempt:Math.max(0,Math.ceil(remaining/1000))+' s';
  if(clock.textContent!==time)clock.textContent=time;
  bar.style.transform='scaleX('+(won?0:Math.max(0,Math.min(1,remaining/12000)))+')';
  if(now>=errorUntil){
   const message=won?'A carta '+state.winner+' venceu.':dealing?'As três cartas estão viradas para baixo.':!open?'Aguarde o resultado.':!state.canVote?'Acompanhe a votação dos jogadores.':state.mine?'Voto na carta '+state.mine+'. Você pode mudar enquanto faltarem votos.':'Escolha uma das três cartas.';
   if(hint.textContent!==message)hint.textContent=message;
  }
  cards.forEach((card,i)=>{
   const selected=!won&&state.mine===i+1;
   card.classList.toggle('chosen',selected);
   card.setAttribute('aria-pressed',String(selected));
   card.setAttribute('aria-label','Carta '+(i+1)+(state.winner===i+1?' · '+faces[state.face][0]:''));
   card.disabled=!open||!state.canVote||writing;
  });
 }
 cards.forEach((card,i)=>card.onclick=()=>{
  if(!state?.canVote||state.winner||performance.now()>=end||end-performance.now()>12000)return;
  request('vote',i+1);
 });
 launch.onclick=()=>{byId('cardsError').textContent='';request('start')};
 cancel.onclick=()=>request('cancel');
 document.addEventListener('visibilitychange',()=>{if(!document.hidden)read()});
 setInterval(()=>{
  if(document.hidden)return;
  update();
  if(performance.now()>=next)read();
 },100);
 read();
};