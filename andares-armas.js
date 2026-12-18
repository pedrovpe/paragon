/* Cartas oficiais — PDF Andares — Paragon Carta de Item, páginas 1–6.
 * Arte extraída do PDF e compactada para web. Texto e grid vetoriais. */
(function(){
 const cards=[
  {
    "name": "Espada Rubra",
    "attr": "COR",
    "range": 1,
    "price": 38,
    "damage": "6 (+1)",
    "ones": [
      30,
      31,
      41,
      50
    ],
    "twos": [
      40
    ],
    "effect": [
      "Sede Escarlate: se o alvo já sofreu",
      "dano nesta rodada, some +1 de dano",
      "a uma casa atingida."
    ],
    "id": 1,
    "type": "Arma corpo a corpo · Comum"
  },
  {
    "name": "Bastão do Monge",
    "attr": "AGI",
    "range": 2,
    "price": 32,
    "damage": "5",
    "ones": [
      22,
      31,
      40,
      49,
      58
    ],
    "twos": [],
    "effect": [
      "Passo Sereno: ao causar dano, pode",
      "recuar 1 espaço livre sem gastar",
      "movimento, uma vez por rodada."
    ],
    "id": 2,
    "type": "Arma corpo a corpo · Comum"
  },
  {
    "name": "Estoque de Aço",
    "attr": "AGI",
    "range": 1,
    "price": 35,
    "damage": "5",
    "ones": [
      39
    ],
    "twos": [
      40,
      41
    ],
    "effect": [
      "Estocada Precisa: se não tiver se",
      "movido neste turno, recebe +1 no teste",
      "de ataque com esta arma."
    ],
    "id": 3,
    "type": "Arma corpo a corpo · Comum"
  },
  {
    "name": "Maça de Ouro",
    "attr": "COR",
    "range": 1,
    "price": 40,
    "damage": "7",
    "ones": [
      30,
      31,
      32,
      39,
      41
    ],
    "twos": [
      40
    ],
    "effect": [
      "Impacto Dourado: se causar 4 ou mais",
      "de dano em um ataque, o alvo perde 1",
      "de Guarda até o início do seu próximo",
      "turno. Não acumula."
    ],
    "id": 4,
    "type": "Arma corpo a corpo · Comum"
  },
  {
    "name": "Lâmina Rúnica",
    "attr": "ESP",
    "range": 1,
    "price": 39,
    "damage": "6",
    "ones": [
      22,
      32,
      48,
      58
    ],
    "twos": [
      40
    ],
    "effect": [
      "Runa Pulsante: ao causar dano, pode",
      "gastar 1 de Mana para recuperar 1 PV",
      "em uma casa ferida do próprio Grid.",
      "Uma vez por rodada."
    ],
    "id": 5,
    "type": "Arma corpo a corpo · Comum"
  },
  {
    "name": "Kanabô do Oni",
    "attr": "COR",
    "range": 1,
    "price": 42,
    "damage": "8",
    "ones": [
      39,
      41,
      48,
      58
    ],
    "twos": [
      40,
      49
    ],
    "effect": [
      "Peso do Oni: -1 no teste de ataque. Se",
      "causar 4 ou mais de dano, pode",
      "empurrar o alvo 1 espaço livre."
    ],
    "id": 6,
    "type": "Arma corpo a corpo · Comum"
  }
];
 const esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&apos;'}[c]));
 function cardSVG(c){
  const purple='#392f48',gold='#bba366', muted='#756d5d';
  const rect=(x,y,w,h,fill,stroke='none',sw=1)=>`<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}"/>`;
  const line=(x,y,x2,y2,w=2)=>`<path d="M${x} ${y}L${x2} ${y2}" stroke="${gold}" stroke-width="${w}"/>`;
  const txt=(x,y,s,sz=14,opts='')=>`<text x="${x}" y="${y}" font-size="${sz}" ${opts}>${esc(s)}</text>`;
  const bold='font-weight="700"',center='text-anchor="middle"',right='text-anchor="end"',mutedStyle='fill="'+muted+'" font-weight="700"';
  const diamond=(x,y)=>`<path d="M${x} ${y-4}l4 4-4 4-4-4z" fill="${purple}"/>`;
  const cells=Array.from({length:81},(_,i)=>{const v=c.twos.includes(i)?2:c.ones.includes(i)?1:0,x=36+i%9*28,y=526+Math.floor(i/9)*28;return rect(x,y,26.5,26.5,['#e7e5d8','#d9969f','#ab4b60'][v],'#c4baa1',.8)+(v===2?txt(x+13.25,y+19,'2',15,center+' '+bold+' fill="#fff"'):'')}).join('');
  const stats=[['ATRIBUTO',c.attr],['ALCANCE',c.range+(c.range===1?' espaço':' espaços')],['USOS / COMBATE','Livre']].map(([a,b],i)=>{const x=36+i*187;return rect(x,418,184,56,'#e8e2d0',gold,1)+txt(x+92,436,a,12,center+' '+mutedStyle)+txt(x+92,467,b,23,center+' '+bold)}).join('');
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 630 880" width="100%" height="100%" role="img" aria-label="${esc(c.name)} — ${c.price} almas. ${esc(c.attr)}. Dano máximo ${esc(c.damage)}. ${esc(c.effect.join(' '))}" font-family="Arial, sans-serif" fill="${purple}">
  ${rect(0,0,630,880,'#f1f0e0')}${rect(9,8,612,864,'none',gold,3)}${rect(17,18,596,843,'none',gold,1.3)}
  ${diamond(28,27)}${diamond(602,27)}${diamond(28,843)}${diamond(602,843)}
  ${txt(38,37,'A N D A R E S  —  P A R A G O N',13,bold)}${txt(592,37,'CARTA DE ITEM',12,bold+' '+right)}
  ${line(36,49,594,49,3)}${diamond(315,49)}
  ${txt(38,100,c.name,c.name.length>14?38:42,'font-family="Georgia, serif" '+bold)}
  ${txt(40,124,'TIPO · ARMA CORPO A CORPO · COMUM',13,mutedStyle)}
  ${rect(455,109,137,25,purple)}${txt(523.5,127,c.price+' ALMAS',13,center+' '+bold+' fill="#fff"')}
  ${rect(36,142,558,269,'#f9f8ef',gold,2)}${rect(41,147,548,259,'none',gold,1)}
  <image href="./andares-armas/arte-${c.id}.webp" x="42.21" y="149.6" width="545.58" height="255.2" preserveAspectRatio="none"/>
  ${stats}
  ${rect(36,485,558,31,purple)}${txt(46,506,'GRID DE ATAQUE',16,bold+' fill="#fff"')}${txt(337,506,'EFEITO DO ITEM',16,bold+' fill="#fff"')}
  ${cells}${line(302,524,302,776,3)}
  ${txt(317,545,'DANO MÁXIMO',14,mutedStyle)}${txt(317,576,c.damage,26,bold)}
  ${line(317,595,594,595,2)}${txt(317,611,'EFEITO',14,mutedStyle)}
  ${c.effect.map((s,i)=>txt(317,641+i*18,s,13.5)).join('')}
  ${line(317,724,594,724,2)}${txt(317,740,'RESTRIÇÕES',14,mutedStyle)}${txt(317,763,'1 ação principal.',15)}
  ${line(36,787,594,787,2)}${rect(44,797,13,13,'#d9969f')}${txt(64,808,'1 dano',12)}${rect(149,797,13,13,'#ab4b60')}${txt(169,808,'2 danos',12)}
  ${line(36,824,594,824,3)}${txt(38,844,'P A R A G O N',13,bold)}${txt(592,844,'ARMA · COMUM',12,right+' fill="'+muted+'"')}
  </svg>`;
 }
 for(const card of cards)card.damageType=card.id===5?'arcano':'fisico';
 window.AndaresWeapons={cards,cardSVG};
})();

