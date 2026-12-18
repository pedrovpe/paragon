/* Cartas oficiais — PDF Itens - Andares Paragon, páginas 1–25. */
(function(){
 const cards=[
  {
    "id": 1,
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
      "dano nesta rodada, some +1 de dano a",
      "uma casa atingida."
    ],
    "type": "Arma corpo a corpo · Comum",
    "slot": "melee",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 2,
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
    "type": "Arma corpo a corpo · Comum",
    "slot": "melee",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 3,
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
    "type": "Arma corpo a corpo · Comum",
    "slot": "melee",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 4,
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
    "type": "Arma corpo a corpo · Comum",
    "slot": "melee",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 5,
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
    "type": "Arma corpo a corpo · Comum",
    "slot": "melee",
    "standard": false,
    "damageTypes": [
      "fisico",
      "arcano"
    ],
    "damageType": "fisico+arcano"
  },
  {
    "id": 6,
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
    "type": "Arma corpo a corpo · Comum",
    "slot": "melee",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 7,
    "name": "Grimório Mágico",
    "attr": "ESP",
    "range": 3,
    "price": 38,
    "damage": "6",
    "ones": [
      30,
      32,
      39,
      41
    ],
    "twos": [
      40
    ],
    "effect": [
      "Leitura Arcana: ao acertar, pode gastar",
      "1 Mana para ganhar +1 de Guarda até",
      "o início do próximo turno. Não",
      "acumula."
    ],
    "type": "Arma mágica · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano"
  },
  {
    "id": 8,
    "name": "Varinha Arcana",
    "attr": "ESP",
    "range": 4,
    "price": 35,
    "damage": "5",
    "ones": [
      22
    ],
    "twos": [
      31,
      40
    ],
    "effect": [
      "Centelha Precisa: recebe +1 no teste",
      "de ataque contra alvos a exatamente 4",
      "espaços de distância."
    ],
    "type": "Arma mágica · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano"
  },
  {
    "id": 9,
    "name": "Cajado do Aprendiz",
    "attr": "ESP",
    "range": 3,
    "price": 40,
    "damage": "6 (+1)",
    "ones": [
      22,
      31,
      39,
      49
    ],
    "twos": [
      40
    ],
    "effect": [
      "Canalização: se não se moveu neste",
      "turno, pode gastar 1 Mana para somar",
      "+1 de dano a uma casa atingida."
    ],
    "type": "Arma mágica · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano"
  },
  {
    "id": 10,
    "name": "Orbe de Conjuração",
    "attr": "ESP",
    "range": 3,
    "price": 39,
    "damage": "6",
    "ones": [
      31,
      39,
      41,
      49
    ],
    "twos": [
      40
    ],
    "effect": [
      "Pulso Atrator: se causar 4 ou mais de",
      "dano, pode puxar o alvo 1 espaço livre",
      "em sua direção."
    ],
    "type": "Arma mágica · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano"
  },
  {
    "id": 11,
    "name": "Baralho Mágico",
    "attr": "AGI",
    "range": 3,
    "price": 38,
    "damage": "6",
    "ones": [
      30,
      33
    ],
    "twos": [
      40,
      50
    ],
    "effect": [
      "Carta na Manga: se errar, pode gastar",
      "1 Mana para rerrolar um dos 2D6. Uma",
      "vez por rodada."
    ],
    "type": "Arma mágica · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano"
  },
  {
    "id": 12,
    "name": "Arpa de Ouro",
    "attr": "ESP",
    "range": 3,
    "price": 37,
    "damage": "5",
    "ones": [
      23,
      31,
      39,
      40,
      50
    ],
    "twos": [],
    "effect": [
      "Acorde Harmônico: ao causar dano,",
      "um aliado a até 2 espaços de você",
      "recupera 1 Mana. Uma vez por rodada."
    ],
    "type": "Arma mágica · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano"
  },
  {
    "id": 13,
    "name": "Estilingue",
    "attr": "AGI",
    "range": 3,
    "price": 31,
    "damage": "5",
    "ones": [
      30,
      32,
      48
    ],
    "twos": [
      40
    ],
    "effect": [
      "Tiro Ligeiro: se já tiver se movido neste",
      "turno, recebe +1 no teste de ataque",
      "com esta arma."
    ],
    "type": "Arma à distância · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 14,
    "name": "Bumerangue",
    "attr": "AGI",
    "range": 3,
    "price": 36,
    "damage": "5 (+1)",
    "ones": [
      22,
      30,
      39,
      49,
      50
    ],
    "twos": [],
    "effect": [
      "Retorno Curvo: se causar dano em 3",
      "ou mais casas, some +1 de dano a",
      "uma delas."
    ],
    "type": "Arma à distância · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 15,
    "name": "Escopeta Curta",
    "attr": "COR",
    "range": 2,
    "price": 43,
    "damage": "7 (+1)",
    "ones": [
      30,
      32,
      38,
      39,
      41
    ],
    "twos": [
      40
    ],
    "effect": [
      "Dispersão Curta: contra um alvo",
      "adjacente, some +1 de dano a uma",
      "casa atingida."
    ],
    "type": "Arma à distância · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 16,
    "name": "Revólver",
    "attr": "AGI",
    "range": 3,
    "price": 40,
    "damage": "6",
    "ones": [
      41,
      50
    ],
    "twos": [
      31,
      40
    ],
    "effect": [
      "Disparo Marcado: após causar 4 ou",
      "mais de dano, o próximo aliado que",
      "atacar o alvo nesta rodada recebe +1",
      "no teste."
    ],
    "type": "Arma à distância · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 17,
    "name": "Arco Reforçado",
    "attr": "AGI",
    "range": 4,
    "price": 39,
    "damage": "5",
    "ones": [
      22,
      31,
      49
    ],
    "twos": [
      40
    ],
    "effect": [
      "Tensão do Arco: se não tiver se",
      "movido neste turno, seu alcance",
      "aumenta para 5 espaços."
    ],
    "type": "Arma à distância · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 18,
    "name": "Besta de Mão",
    "attr": "AGI",
    "range": 3,
    "price": 38,
    "damage": "5 (+1)",
    "ones": [
      39
    ],
    "twos": [
      40,
      41
    ],
    "effect": [
      "Virola Perfurante: se uma casa",
      "atingida tiver Proteção, some +1 de",
      "dano nela. Uma vez por ataque."
    ],
    "type": "Arma à distância · Comum",
    "slot": "ranged",
    "standard": false,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico"
  },
  {
    "id": 19,
    "name": "Espada Padrão",
    "attr": "COR",
    "range": 1,
    "price": 0,
    "damage": "3",
    "ones": [
      30,
      40,
      50
    ],
    "twos": [],
    "effect": [],
    "type": "Arma corpo a corpo · Padrão",
    "slot": "melee",
    "standard": true,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico",
    "sellPrice": 3
  },
  {
    "id": 20,
    "name": "Adaga Padrão",
    "attr": "AGI",
    "range": 1,
    "price": 0,
    "damage": "3",
    "ones": [
      30
    ],
    "twos": [
      40
    ],
    "effect": [],
    "type": "Arma corpo a corpo · Padrão",
    "slot": "melee",
    "standard": true,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico",
    "sellPrice": 3
  },
  {
    "id": 21,
    "name": "Cajado Padrão",
    "attr": "ESP",
    "range": 2,
    "price": 0,
    "damage": "3",
    "ones": [
      30,
      32,
      40
    ],
    "twos": [],
    "effect": [],
    "type": "Arma mágica · Padrão",
    "slot": "ranged",
    "standard": true,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano",
    "sellPrice": 3
  },
  {
    "id": 22,
    "name": "Varinha Padrão",
    "attr": "ESP",
    "range": 3,
    "price": 0,
    "damage": "3",
    "ones": [
      42
    ],
    "twos": [
      40
    ],
    "effect": [],
    "type": "Arma mágica · Padrão",
    "slot": "ranged",
    "standard": true,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano",
    "sellPrice": 3
  },
  {
    "id": 23,
    "name": "Foice Padrão",
    "attr": "ESP",
    "range": 2,
    "price": 0,
    "damage": "3",
    "ones": [
      30,
      31,
      41
    ],
    "twos": [],
    "effect": [],
    "type": "Arma corpo a corpo · Padrão",
    "slot": "melee",
    "standard": true,
    "damageTypes": [
      "sombrio"
    ],
    "damageType": "sombrio",
    "sellPrice": 3
  },
  {
    "id": 24,
    "name": "Arco Padrão",
    "attr": "AGI",
    "range": 3,
    "price": 0,
    "damage": "3",
    "ones": [
      31,
      40,
      49
    ],
    "twos": [],
    "effect": [],
    "type": "Arma à distância · Padrão",
    "slot": "ranged",
    "standard": true,
    "damageTypes": [
      "fisico"
    ],
    "damageType": "fisico",
    "sellPrice": 3
  },
  {
    "id": 25,
    "name": "Instrumento Padrão",
    "attr": "ESP",
    "range": 2,
    "price": 0,
    "damage": "3",
    "ones": [
      30,
      41,
      48
    ],
    "twos": [],
    "effect": [],
    "type": "Arma mágica · Padrão",
    "slot": "ranged",
    "standard": true,
    "damageTypes": [
      "arcano"
    ],
    "damageType": "arcano",
    "sellPrice": 3
  }
];
 const esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&apos;'}[c]));
 const cardImage=c=>'./andares-armas/carta-'+c.id+'.webp?v=20261218b';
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
  ${txt(40,124,'TIPO · '+c.type.toUpperCase(),13,mutedStyle)}
  ${rect(455,109,137,25,purple)}${txt(523.5,127,c.standard?'GRÁTIS':c.price+' ALMAS',13,center+' '+bold+' fill="#fff"')}
  ${rect(36,142,558,269,'#f9f8ef',gold,2)}${rect(41,147,548,259,'none',gold,1)}
  <svg x="42.21" y="149.6" width="545.58" height="255.2" viewBox="42 149 546 255" overflow="hidden"><image href="${cardImage(c)}" width="630" height="880"/></svg>
  ${stats}
  ${rect(36,485,558,31,purple)}${txt(46,506,'GRID DE ATAQUE',16,bold+' fill="#fff"')}${txt(337,506,'EFEITO DO ITEM',16,bold+' fill="#fff"')}
  ${cells}${line(302,524,302,776,3)}
  ${txt(317,545,'DANO MÁXIMO',14,mutedStyle)}${txt(317,576,c.damage,26,bold)}
  ${line(317,595,594,595,2)}${txt(317,611,'EFEITO',14,mutedStyle)}
  ${c.effect.map((s,i)=>txt(317,641+i*18,s,13.5)).join('')}
  ${line(317,724,594,724,2)}${txt(317,740,'RESTRIÇÕES',14,mutedStyle)}${txt(317,763,'1 ação principal.',15)}
  ${line(36,787,594,787,2)}${rect(44,797,13,13,'#d9969f')}${txt(64,808,'1 dano',12)}${rect(149,797,13,13,'#ab4b60')}${txt(169,808,'2 danos',12)}
  ${line(36,824,594,824,3)}${txt(38,844,'P A R A G O N',13,bold)}${txt(592,844,'ARMA · '+(c.standard?'PADRÃO':'COMUM'),12,right+' fill="'+muted+'"')}
  </svg>`;
 }
 const classKit={1:19,2:19,3:21,4:21,5:24,6:24,7:22,8:22,9:20,10:20,11:23,12:23,13:25,14:25,15:19,16:19};
 window.AndaresWeapons={cards,shopCards:cards.filter(c=>!c.standard),cardSVG,cardImage,classKit};
})();


