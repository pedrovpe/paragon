-- ANDARES — PARAGON: resistências, tipos e moldes de ataque por alvo.
-- Execute UMA vez no SQL Editor do mesmo Supabase, depois de todas as migrações Andares anteriores.
-- Seguro para reexecutar; não apaga fichas, inventários, salas ou progresso.
begin;
alter table eden_private.andares_templates add column if not exists resistances jsonb not null default '{}'::jsonb;
alter table eden_private.andares_templates add column if not exists damage_types jsonb not null default '[]'::jsonb;
alter table eden_private.andares_monster_catalog add column if not exists resistances jsonb not null default '{}'::jsonb;
alter table eden_private.andares_monster_catalog add column if not exists damage_types jsonb not null default '[]'::jsonb;
alter table eden_private.andares_monster_catalog add column if not exists attack_type text;
alter table eden_private.andares_attack_templates add column if not exists damage_type text;

update eden_private.andares_templates set resistances='{"fisico":1,"arcano":0,"fogo":0,"gelo":0,"raio":1,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='1';
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='1' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='1' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":1,"arcano":0,"fogo":1,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='2';
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='2' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='2' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,damage_types='["fisico","arcano"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='3';
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,damage_types='["fisico","arcano"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='4';
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":0,"fogo":0,"gelo":1,"raio":1,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='5';
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='5' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='5' and skill_index=1;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='5' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":1,"arcano":0,"fogo":0,"gelo":1,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='6';
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='6' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='6' and skill_index=1;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='6' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":1,"fogo":1,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["arcano"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='7';
update eden_private.andares_attack_templates set damage_type='arcano' where class_id='7' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='arcano' where class_id='7' and skill_index=1;
update eden_private.andares_attack_templates set damage_type='arcano' where class_id='7' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":1,"fogo":0,"gelo":0,"raio":1,"sombrio":0}'::jsonb,damage_types='["arcano"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='8';
update eden_private.andares_attack_templates set damage_type='arcano' where class_id='8' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='arcano' where class_id='8' and skill_index=1;
update eden_private.andares_attack_templates set damage_type='arcano' where class_id='8' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":1,"sombrio":1}'::jsonb,damage_types='["fisico"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='9';
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='9' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='9' and skill_index=1;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='9' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":1,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,damage_types='["fisico"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='10';
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='10' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='10' and skill_index=1;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='10' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,damage_types='["sombrio"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='11';
update eden_private.andares_attack_templates set damage_type='sombrio' where class_id='11' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='sombrio' where class_id='11' and skill_index=1;
update eden_private.andares_attack_templates set damage_type='sombrio' where class_id='11' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":0,"fogo":0,"gelo":1,"raio":0,"sombrio":1}'::jsonb,damage_types='["sombrio","fisico"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='12';
update eden_private.andares_attack_templates set damage_type='sombrio' where class_id='12' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='sombrio' where class_id='12' and skill_index=1;
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='12' and skill_index=2;
update eden_private.andares_templates set resistances='{"fisico":0,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,damage_types='["fisico","arcano"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='13';
update eden_private.andares_templates set resistances='{"fisico":1,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico","arcano"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='14';
update eden_private.andares_attack_templates set damage_type='arcano' where class_id='14' and skill_index=0;
update eden_private.andares_templates set resistances='{"fisico":1,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,damage_types='["fisico","arcano"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='15';
update eden_private.andares_templates set resistances='{"fisico":1,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico","arcano"]'::jsonb,initial_state=initial_state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb) where class_id='16';
update eden_private.andares_attack_templates set damage_type='fisico' where class_id='16' and skill_index=0;
update eden_private.andares_attack_templates set damage_type='arcano' where class_id='16' and skill_index=1;
update eden_private.andares_monster_catalog set resistances='{"fisico":1,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,attack_type='fisico' where id='slime';
update eden_private.andares_monster_catalog set resistances='{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,attack_type='fisico' where id='goblin-comum';
update eden_private.andares_monster_catalog set resistances='{"fisico":1,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,damage_types='["fisico","sombrio"]'::jsonb,attack_type='fisico' where id='esqueleto-guerreiro';
update eden_private.andares_monster_catalog set resistances='{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,damage_types='["arcano","sombrio"]'::jsonb,attack_type='sombrio' where id='rato-ocultista';
update eden_private.andares_monster_catalog set resistances='{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,attack_type='fisico' where id='morcegos';
update eden_private.andares_monster_catalog set resistances='{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,attack_type='fisico' where id='aranha-filhote';
update eden_private.andares_monster_catalog set resistances='{"fisico":0,"arcano":0,"fogo":1,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fogo","sombrio"]'::jsonb,attack_type='fogo' where id='diabrete';
update eden_private.andares_monster_catalog set resistances='{"fisico":1,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,attack_type='fisico' where id='fungo-viscoso';
update eden_private.andares_monster_catalog set resistances='{"fisico":0,"arcano":0,"fogo":0,"gelo":1,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico"]'::jsonb,attack_type='fisico' where id='lobo-cinzento';
update eden_private.andares_monster_catalog set resistances='{"fisico":0,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,damage_types='["fisico","arcano"]'::jsonb,attack_type='fisico' where id='marionete-quebrada';

update eden_private.andares_characters set state=state||jsonb_build_object('resistanceBonus','{"fisico":0,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb),revision=revision+1 where not state ? 'resistanceBonus';

create or replace function eden_private.andares_valid_resistance_bonus(b jsonb,lvl integer) returns boolean
language plpgsql immutable set search_path='' as $$
declare k text; n integer:=0;
begin
 if jsonb_typeof(b) is distinct from 'object' or lvl is null or lvl not between 1 and 12 then return false;end if;
 if (select count(*) from jsonb_object_keys(b))<>6 then return false;end if;
 foreach k in array array['fisico','arcano','fogo','gelo','raio','sombrio'] loop
  if jsonb_typeof(b->k) is distinct from 'number' or (b->>k) !~ '^[0-9]{1,2}$' then return false;end if;
  n:=n+(b->>k)::integer;
 end loop;
 return n<=lvl-1;
exception when others then return false;
end $$;

create or replace function eden_private.andares_hero_resistances(p_class text,p_state jsonb) returns jsonb
language sql stable set search_path='' as $$
 select coalesce(jsonb_object_agg(k,coalesce((t.resistances->>k)::integer,0)+coalesce((p_state->'resistanceBonus'->>k)::integer,0)),'{}'::jsonb)
 from eden_private.andares_templates t cross join unnest(array['fisico','arcano','fogo','gelo','raio','sombrio']) k
 where t.class_id=p_class;
$$;
create or replace function eden_private.andares_validate_state(s jsonb) returns boolean
language plpgsql immutable set search_path='' as $$
declare k text; i integer; n integer; a integer; b integer;
begin
 if s is null or jsonb_typeof(s)<>'object' or octet_length(s::text)>10000 then return false; end if;
 foreach k in array array['max','life','shield'] loop
  if jsonb_typeof(s->k) is distinct from 'array' then return false; end if;
  if jsonb_array_length(s->k)<>81 then return false; end if;
  for i in 0..80 loop
   if jsonb_typeof(s->k->i) is distinct from 'number' or (s->k->>i) !~ '^[0-9]$' then return false; end if;
  end loop;
 end loop;
 for i in 0..80 loop
  a:=(s->'max'->>i)::integer;b:=(s->'life'->>i)::integer;
  if b>a or (a=0 and (s->'shield'->>i)::integer<>0) then return false; end if;
 end loop;
 foreach k in array array['guard','mana','manaMax','cor','agi','ins','esp','level','dice','diceMax','move'] loop
  if jsonb_typeof(s->k) is distinct from 'number' or (s->>k) !~ '^[0-9]{1,3}$' then return false; end if;
  n:=(s->>k)::integer;
  if k='level' and n not between 1 and 12 then return false; end if;
  if k='guard' and n not between 1 and 99 then return false; end if;
  if k='diceMax' and n not between 3 and 6 then return false; end if;
  if k in ('cor','agi','ins','esp','move') and n>99 then return false; end if;
 end loop;
 if s ? 'skillGrids' then
  if jsonb_typeof(s->'skillGrids') is distinct from 'object' then return false;end if;
  for k in select jsonb_object_keys(s->'skillGrids') loop
   if k not in ('0','1','2') or not eden_private.andares_valid_attack_grid(s->'skillGrids'->k) then return false;end if;
  end loop;
 end if;
 if not eden_private.andares_valid_resistance_bonus(s->'resistanceBonus',(s->>'level')::integer) then return false; end if;
 return (s->>'mana')::integer<=(s->>'manaMax')::integer and (s->>'dice')::integer<=(s->>'diceMax')::integer;
exception when others then return false;
end $$;
-- A resistance point is subtracted from one uniformly random, currently nonzero
-- cell of the original 9x9 attack mold. Repeat until the budget or damage runs out.
create or replace function eden_private.andares_reduce_mold(g jsonb,r integer) returns jsonb
language plpgsql volatile set search_path='' as $$
declare next_grid jsonb:=g; i integer; chosen integer; points integer;
begin
 if not eden_private.andares_valid_attack_grid(g) then raise exception 'Molde inválido';end if;
 points:=least(greatest(coalesce(r,0),0),eden_private.andares_grid_total(g));
 for i in 1..points loop
  select pos into chosen from generate_series(0,80) pos
  where (next_grid->>pos)::integer>0 order by random() limit 1;
  next_grid:=jsonb_set(next_grid,array[chosen::text],to_jsonb((next_grid->>chosen)::integer-1),false);
 end loop;
 return next_grid;
end $$;

create table if not exists eden_private.andares_resistance_molds(
 room_id uuid not null references eden_private.rooms(id) on delete cascade,
 actor_id uuid not null,
 attack_key text not null,
 target_id uuid not null,
 raw_grid jsonb not null,
 damage_type text not null,
 resistance integer not null,
 reduced_grid jsonb not null,
 primary key(room_id,actor_id,attack_key,target_id)
);
alter table eden_private.andares_resistance_molds enable row level security;
revoke all on eden_private.andares_resistance_molds from public,anon,authenticated;

-- Draft persists when the player rotates, moves, closes or reopens the attack.
-- Only successful confirmation consumes it. No reroll by manipulating the grid UI.
create or replace function eden_private.andares_resistance_mold(p_room uuid,p_actor uuid,p_key text,p_target uuid,p_raw jsonb,p_type text,p_resistance integer,p_consume boolean default false) returns jsonb
language plpgsql volatile set search_path='' as $$
declare d eden_private.andares_resistance_molds; result jsonb;
begin
 if p_type is null or p_type not in ('fisico','arcano','fogo','gelo','raio','sombrio') then raise exception 'Tipo de dano não cadastrado';end if;
 if not eden_private.andares_valid_attack_grid(p_raw) then raise exception 'Molde inválido';end if;
 p_resistance:=greatest(0,coalesce(p_resistance,0));
 -- Lock draft by logical key; when first inserted, exactly one candidate wins.
 insert into eden_private.andares_resistance_molds(room_id,actor_id,attack_key,target_id,raw_grid,damage_type,resistance,reduced_grid)
 values(p_room,p_actor,p_key,p_target,p_raw,p_type,p_resistance,eden_private.andares_reduce_mold(p_raw,p_resistance))
 on conflict(room_id,actor_id,attack_key,target_id) do nothing;
 select * into d from eden_private.andares_resistance_molds where room_id=p_room and actor_id=p_actor and attack_key=p_key and target_id=p_target for update;
 if d.raw_grid is distinct from p_raw or d.damage_type is distinct from p_type or d.resistance is distinct from p_resistance then
  update eden_private.andares_resistance_molds set raw_grid=p_raw,damage_type=p_type,resistance=p_resistance,reduced_grid=eden_private.andares_reduce_mold(p_raw,p_resistance)
  where room_id=p_room and actor_id=p_actor and attack_key=p_key and target_id=p_target returning * into d;
 end if;
 result:=jsonb_build_object('pattern',d.reduced_grid,'raw',d.raw_grid,'damageType',d.damage_type,'resistance',d.resistance,'removed',eden_private.andares_grid_total(d.raw_grid)-eden_private.andares_grid_total(d.reduced_grid));
 if p_consume then delete from eden_private.andares_resistance_molds where room_id=p_room and actor_id=p_actor and attack_key=p_key and target_id=p_target;end if;
 return result;
end $$;

-- A fully resisted attack may deal zero damage; validate placement on the RAW mold.
create or replace function eden_private.andares_raw_hit(g jsonb,l jsonb,s jsonb,a integer,r integer) returns boolean
language plpgsql immutable set search_path='' as $$
declare i integer; j integer; x integer; y integer; t integer; d integer;
begin
 for i in 0..80 loop
  if (g->>i)::integer=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..r loop t:=x;x:=-y;y:=t;end loop;
  x:=x+a%9;y:=y+a/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  d:=y*9+x;
  if coalesce((l->>d)::integer,0)+coalesce((s->>d)::integer,0)>0 then return true;end if;
 end loop;
 return false;
end $$;

create or replace function eden_private.andares_weapon_damage_type(p_card integer) returns text
language sql immutable set search_path='' as $$
 select case when p_card=5 then 'arcano' when p_card between 1 and 6 then 'fisico' else null end;
$$;

-- Authoritative preview. The client never supplies resistance or attack damage.
create or replace function public.andares_resistance_preview(p_room uuid,p_kind text,p_actor uuid,p_attack integer,p_target uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_characters; source_token eden_private.andares_board_tokens; enemy eden_private.andares_board_tokens; ability eden_private.andares_attack_templates; raw jsonb; typ text; res integer;
begin
 if p_kind='monster' then
  if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode atacar com monstros';end if;
  select * into source_token from eden_private.andares_board_tokens where room_id=p_room and monster_instance=p_actor and monster_id is not null;
  if not found or coalesce(eden_private.andares_grid_total(source_token.monster_life),0)<=0 then raise exception 'Monstro indisponível';end if;
  select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
   where t.room_id=p_room and c.id=p_target and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id));
  if not found or coalesce(eden_private.andares_grid_total(target.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
  select attack_grid,attack_type into raw,typ from eden_private.andares_monster_catalog where id=source_token.monster_id;
  res:=coalesce((eden_private.andares_hero_resistances(target.class_id,target.state)->>typ)::integer,0);
  return eden_private.andares_resistance_mold(p_room,p_actor,'monster',p_target,raw,typ,res);
 elsif p_kind in ('skill','weapon') then
  perform eden_private.andares_board_access(p_room,true);
  if not eden_private.andares_actor_authorized(p_room,p_actor) then raise exception 'Personagem não autorizado';end if;
  select * into actor from eden_private.andares_characters where id=p_actor and owner_id=auth.uid();
  if not found or coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
  select * into enemy from eden_private.andares_board_tokens where room_id=p_room and monster_instance=p_target and monster_id is not null;
  if not found or coalesce(eden_private.andares_grid_total(enemy.monster_life),0)<=0 then raise exception 'Monstro indisponível';end if;
  if p_kind='skill' then
   select * into ability from eden_private.andares_attack_templates where class_id=actor.class_id and skill_index=p_attack;
   if not found or (actor.state->>'level')::integer<ability.required_level then raise exception 'Habilidade indisponível';end if;
   raw:=coalesce(actor.state->'skillGrids'->(p_attack::text),ability.cells);typ:=ability.damage_type;
  else
   select coalesce(p.attack_grid,eden_private.andares_weapon_grid(p.card_id)) into raw from eden_private.andares_shop_purchases p where p.room_id=p_room and p.card_id=p_attack and p.buyer_id=p_actor;
   if not found then raise exception 'Arma indisponível';end if;
   typ:=eden_private.andares_weapon_damage_type(p_attack);
  end if;
  select coalesce((resistances->>typ)::integer,0) into res from eden_private.andares_monster_catalog where id=enemy.monster_id;
  return eden_private.andares_resistance_mold(p_room,p_actor,p_kind||':'||p_attack,p_target,raw,typ,res);
 else raise exception 'Ataque inválido';end if;
end $$;

create or replace function public.andares_hero_attack(p_room uuid,p_character uuid,p_skill integer,p_token text,p_instance uuid,p_expected jsonb,p_anchor integer,p_rotation integer,p_revision bigint) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_board_tokens; ability eden_private.andares_attack_templates;
 pattern jsonb; raw_pattern jsonb; dmg_type text; resistance integer; draft jsonb; next_life jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; lost integer:=0;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição de ataque inválida';end if;
 if p_skill is null or p_skill not between 0 and 2 or p_token is null or p_token not in ('M1','M2','M3','M4') or p_instance is null then raise exception 'Ataque inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
 where c.id=p_character and c.owner_id=auth.uid() and t.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if not eden_private.andares_actor_authorized(p_room,actor.id) then raise exception 'Personagem não autorizado';end if;
 if actor.revision is distinct from p_revision then raise exception 'Ficha alterada. Reabra a ficha antes de atacar.';end if;
 if coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Seu herói está derrotado';end if;
 select * into ability from eden_private.andares_attack_templates where class_id=actor.class_id and skill_index=p_skill;
 if not found then raise exception 'Habilidade de dano inválida';end if;
 if (actor.state->>'level')::integer<ability.required_level then raise exception 'Habilidade ainda não liberada';end if;
 pattern:=coalesce(actor.state->'skillGrids'->(p_skill::text),ability.cells);
 if not eden_private.andares_valid_attack_grid(pattern) then raise exception 'Molde de ataque inválido';end if;
 select * into target from eden_private.andares_board_tokens where room_id=p_room and token=p_token and monster_instance=p_instance and monster_id is not null for update;
 if not found then raise exception 'Monstro removido ou substituído. Escolha outro alvo.';end if;
 if coalesce(eden_private.andares_grid_total(target.monster_life),0)<=0 then raise exception 'Este monstro já foi derrotado';end if;
 if target.monster_life is distinct from p_expected then raise exception 'A vida do alvo mudou. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_valid_attack_grid(target.monster_life) then raise exception 'Grid do monstro inválido';end if;
 raw_pattern:=pattern;
 if not eden_private.andares_raw_hit(raw_pattern,target.monster_life,null,p_anchor,p_rotation) then raise exception 'O molde não atinge nenhuma casa com vida';end if;
 dmg_type:=ability.damage_type;
 select coalesce((resistances->>dmg_type)::integer,0) into resistance from eden_private.andares_monster_catalog where id=target.monster_id;
 draft:=eden_private.andares_resistance_mold(p_room,actor.id,'skill:'||p_skill,target.monster_instance,raw_pattern,dmg_type,resistance,true);
 pattern:=draft->'pattern';
 next_life:=target.monster_life;
 for i in 0..80 loop
  v:=(pattern->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;current_pv:=(next_life->>dest)::integer;
  lost:=lost+least(current_pv,v);
  next_life:=jsonb_set(next_life,array[dest::text],to_jsonb(greatest(0,current_pv-v)),false);
 end loop;

 update eden_private.andares_board_tokens set monster_life=next_life where room_id=p_room and token=p_token and monster_instance=p_instance;
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',0));
end $$;

create or replace function public.andares_weapon_attack(p_room uuid,p_character uuid,p_card integer,p_token text,p_instance uuid,p_expected jsonb,p_anchor integer,p_rotation integer,p_revision bigint) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_board_tokens; 
 pattern jsonb; raw_pattern jsonb; dmg_type text; resistance integer; draft jsonb; next_life jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; lost integer:=0;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição de ataque inválida';end if;
 if p_card is null or p_card not between 1 and 6 or p_token is null or p_token not in ('M1','M2','M3','M4') or p_instance is null then raise exception 'Ataque inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
 where c.id=p_character and c.owner_id=auth.uid() and t.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if not eden_private.andares_actor_authorized(p_room,actor.id) then raise exception 'Personagem não autorizado';end if;
 if actor.revision is distinct from p_revision then raise exception 'Ficha alterada. Reabra a ficha antes de atacar.';end if;
 if coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Seu herói está derrotado';end if;
 select coalesce(p.attack_grid,eden_private.andares_weapon_grid(p.card_id)) into pattern from eden_private.andares_shop_purchases p where p.room_id=p_room and p.card_id=p_card and p.buyer_id=p_character;
 if not found then raise exception 'Esta arma não pertence ao herói';end if;
 if not eden_private.andares_valid_attack_grid(pattern) then raise exception 'Molde de ataque inválido';end if;
 select * into target from eden_private.andares_board_tokens where room_id=p_room and token=p_token and monster_instance=p_instance and monster_id is not null for update;
 if not found then raise exception 'Monstro removido ou substituído. Escolha outro alvo.';end if;
 if coalesce(eden_private.andares_grid_total(target.monster_life),0)<=0 then raise exception 'Este monstro já foi derrotado';end if;
 if target.monster_life is distinct from p_expected then raise exception 'A vida do alvo mudou. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_valid_attack_grid(target.monster_life) then raise exception 'Grid do monstro inválido';end if;
 raw_pattern:=pattern;
 if not eden_private.andares_raw_hit(raw_pattern,target.monster_life,null,p_anchor,p_rotation) then raise exception 'O molde não atinge nenhuma casa com vida';end if;
 dmg_type:=eden_private.andares_weapon_damage_type(p_card);
 select coalesce((resistances->>dmg_type)::integer,0) into resistance from eden_private.andares_monster_catalog where id=target.monster_id;
 draft:=eden_private.andares_resistance_mold(p_room,actor.id,'weapon:'||p_card,target.monster_instance,raw_pattern,dmg_type,resistance,true);
 pattern:=draft->'pattern';
 next_life:=target.monster_life;
 for i in 0..80 loop
  v:=(pattern->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;current_pv:=(next_life->>dest)::integer;
  lost:=lost+least(current_pv,v);
  next_life:=jsonb_set(next_life,array[dest::text],to_jsonb(greatest(0,current_pv-v)),false);
 end loop;

 update eden_private.andares_board_tokens set monster_life=next_life where room_id=p_room and token=p_token and monster_instance=p_instance;
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',0));
end $$;

create or replace function public.andares_monster_attack(p_room uuid,p_attacker text,p_instance uuid,p_target text,p_character uuid,p_revision bigint,p_anchor integer,p_rotation integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare attacker eden_private.andares_board_tokens; target eden_private.andares_characters;
 pattern jsonb; raw_pattern jsonb; dmg_type text; resistance integer; draft jsonb; next_life jsonb; next_shield jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; protection integer; absorbed integer; lost integer:=0; blocked integer:=0;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode atacar com monstros';end if;
 if p_attacker is null or p_attacker not in ('M1','M2','M3','M4') or p_instance is null or p_target is null or p_target not in ('H1','H2','H3','H4') or p_character is null then raise exception 'Ataque inválido';end if;
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição inválida';end if;
 select * into attacker from eden_private.andares_board_tokens where room_id=p_room and token=p_attacker and monster_instance=p_instance and monster_id is not null;
 if not found then raise exception 'Monstro removido ou substituído';end if;
 if coalesce(eden_private.andares_grid_total(attacker.monster_life),0)<=0 then raise exception 'Monstro derrotado';end if;
 select attack_grid,attack_type into pattern,dmg_type from eden_private.andares_monster_catalog where id=attacker.monster_id;
 if not eden_private.andares_valid_attack_grid(pattern) then raise exception 'Molde de ataque inválido';end if;
 select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and t.token=p_target and c.id=p_character
 and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id)) for update of c;
 if not found then raise exception 'Herói não está mais no combate';end if;
 if target.revision is distinct from p_revision then raise exception 'Ficha do herói alterada. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_validate_state(target.state) then raise exception 'Ficha do herói inválida';end if;
 if eden_private.andares_grid_total(target.state->'life')<=0 then raise exception 'Herói derrotado';end if;
 raw_pattern:=pattern;
 if not eden_private.andares_raw_hit(raw_pattern,target.state->'life',target.state->'shield',p_anchor,p_rotation) then raise exception 'O molde não atinge vida ou proteção';end if;
 resistance:=coalesce((eden_private.andares_hero_resistances(target.class_id,target.state)->>dmg_type)::integer,0);
 draft:=eden_private.andares_resistance_mold(p_room,attacker.monster_instance,'monster',target.id,raw_pattern,dmg_type,resistance,true);
 pattern:=draft->'pattern';
 next_life:=target.state->'life'; next_shield:=target.state->'shield';
 for i in 0..80 loop
  v:=(pattern->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;
  if (target.state->'max'->>dest)::integer=0 then continue;end if;
  protection:=(next_shield->>dest)::integer;current_pv:=(next_life->>dest)::integer;
  absorbed:=least(protection,v);blocked:=blocked+absorbed;v:=v-absorbed;
  lost:=lost+least(current_pv,v);
  next_shield:=jsonb_set(next_shield,array[dest::text],to_jsonb(protection-absorbed),false);
  next_life:=jsonb_set(next_life,array[dest::text],to_jsonb(greatest(0,current_pv-v)),false);
 end loop;

 update eden_private.andares_characters set state=jsonb_set(jsonb_set(state,'{life}',next_life),'{shield}',next_shield),revision=revision+1 where id=target.id;
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',blocked));
end $$;

create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb; master boolean;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'bot',t.is_bot,'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token),'hp',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'life') else eden_private.andares_grid_total(t.monster_life) end,'hp_max',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'max') else eden_private.andares_grid_total(m.life) end,'monster_life',t.monster_life,'monster_instance',t.monster_instance,'hero_revision',c.revision,'hero_life',c.state->'life','hero_max',c.state->'max','hero_shield',c.state->'shield','hero_resistances',case when c.id is not null and (master or c.owner_id=auth.uid()) then eden_private.andares_hero_resistances(c.class_id,c.state) else null end,'hero_guard',case when master then c.state->'guard' else null end,'own_state',case when t.owner_id=auth.uid() then c.state else null end) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $$;

-- Keep private helpers inaccessible through the API.
revoke all on function eden_private.andares_valid_resistance_bonus(jsonb,integer),eden_private.andares_hero_resistances(text,jsonb),eden_private.andares_reduce_mold(jsonb,integer),eden_private.andares_resistance_mold(uuid,uuid,text,uuid,jsonb,text,integer,boolean),eden_private.andares_raw_hit(jsonb,jsonb,jsonb,integer,integer),eden_private.andares_weapon_damage_type(integer) from public,anon,authenticated;
revoke all on function public.andares_resistance_preview(uuid,text,uuid,integer,uuid) from public,anon,authenticated;
grant execute on function public.andares_resistance_preview(uuid,text,uuid,integer,uuid) to authenticated;
notify pgrst,'reload schema';
commit;
