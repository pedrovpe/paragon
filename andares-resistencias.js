/* Andares — fixed resistances, six canonical symbols. */
(function(root){
 'use strict';
 const types=[{"key":"fisico","color":"#58636d","path":"M6 3L17 7L35 26L31 30L12 12ZM42 3L31 7L13 26L17 30L36 12ZM10 24L7 27L21 41L24 38ZM38 24L41 27L27 41L24 38ZM7 38L3 42L6 45L10 41ZM41 38L45 42L42 45L38 41Z"},{"key":"arcano","color":"#7951a9","path":"M24 0L29.5 18.5L48 24L29.5 29.5L24 48L18.5 29.5L0 24L18.5 18.5Z"},{"key":"fogo","color":"#b94628","path":"M25 1C31 12 40 15 41 27C43 38 35 47 24 47C13 47 6 39 7 29C8 20 15 16 16 9C20 12 22 16 21 21C29 17 28 9 25 1ZM25 28C20 34 19 41 25 43C30 41 31 35 25 28Z"},{"key":"gelo","color":"#237da8","path":"M22 0H26V48H22ZM3 10L5 6L45 38L43 42ZM43 6L45 10L5 42L3 38ZM13 2L24 13L35 2L37 5L24 19L11 5ZM13 46L24 35L35 46L37 43L24 29L11 43ZM0 19L13 20L14 8L18 8L16 25L0 23ZM48 29L35 28L34 40L30 40L32 23L48 25Z"},{"key":"raio","color":"#a87310","path":"M28 0L7 28H21L16 48L42 18H27L34 0Z"},{"key":"sombrio","color":"#4c3567","path":"M31 1C15 4 7 18 13 31C19 44 34 47 45 38C38 47 23 51 12 44C0 36-3 22 4 10C10 1 20-1 31 1Z"}];
 const labels={fisico:'Físico',arcano:'Arcano',fogo:'Fogo',gelo:'Gelo',raio:'Raio',sombrio:'Sombrio'};
 const keys=types.map(t=>t.key);
 const blank=()=>Object.fromEntries(keys.map(k=>[k,0]));
 const integer=v=>Number.isSafeInteger(v)&&v>=0?v:0;
 const spent=values=>keys.reduce((n,k)=>n+integer(values?.[k]),0);
 // Existing characters acquire the class's starting values without changing health or inventory.
 const normalize=(values,level)=>{let remaining=Math.max(0,Math.min(11,integer(level)-1)),out=blank();for(const k of keys){out[k]=Math.min(remaining,integer(values?.[k]));remaining-=out[k]}return out};
 const total=(base,bonus)=>Object.fromEntries(keys.map(k=>[k,integer(base?.[k])+integer(bonus?.[k])]));
 function icon(k){const t=types.find(t=>t.key===k);const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');svg.setAttribute('viewBox','0 0 48 48');svg.setAttribute('class','resistance-icon');svg.setAttribute('aria-hidden','true');if(t){const path=document.createElementNS(svg.namespaceURI,'path');path.setAttribute('d',t.path);path.setAttribute('fill',t.color);svg.append(path)}return svg}
 // One point is removed from a randomly chosen nonzero cell at each iteration.
 // Exported for local tests; online damage uses the identically defined server rule.
 function reduce(pattern,resistance,rng=Math.random){const next=pattern.slice();let amount=Math.min(integer(resistance),next.reduce((n,v)=>n+v,0));while(amount--){const candidates=next.flatMap((v,i)=>v>0?[i]:[]);const i=candidates[Math.floor(rng()*candidates.length)];next[i]--}return next}
 const api={types,labels,keys,blank,spent,normalize,total,icon,reduce};
 if(typeof module!=='undefined'&&module.exports)module.exports=api;else root.AndaresResistance=api;
})(typeof window!=='undefined'?window:globalThis);
