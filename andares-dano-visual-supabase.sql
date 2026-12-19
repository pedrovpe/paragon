begin;
create table if not exists eden_private.andares_damage_events (
 id bigint generated always as identity primary key,
 room_id uuid not null references eden_private.rooms(id) on delete cascade,
 arena_revision text,
 created_at timestamptz not null default clock_timestamp(),
 payload jsonb not null
);
create index if not exists andares_damage_events_room_id_idx on eden_private.andares_damage_events(room_id,id desc);
alter table eden_private.andares_damage_events enable row level security;
revoke all on table eden_private.andares_damage_events from public,anon,authenticated;
create or replace function eden_private.andares_record_damage(
 p_room uuid,p_attacker text,p_target text,p_before jsonb,p_after jsonb,p_max jsonb,p_shield_before jsonb,p_shield_after jsonb
) returns void language plpgsql set search_path = '' as $function$
declare source_info jsonb; target_info jsonb; arena_rev text; zero_grid jsonb; lost integer; blocked integer;
begin
 if not eden_private.andares_valid_attack_grid(p_before) or not eden_private.andares_valid_attack_grid(p_after) or not eden_private.andares_valid_attack_grid(p_max) then return;end if;
 select jsonb_agg(0) into zero_grid from generate_series(1,81);
 p_shield_before:=coalesce(p_shield_before,zero_grid);p_shield_after:=coalesce(p_shield_after,zero_grid);
 if not eden_private.andares_valid_attack_grid(p_shield_before) or not eden_private.andares_valid_attack_grid(p_shield_after) then return;end if;
 lost:=eden_private.andares_grid_total(p_before)-eden_private.andares_grid_total(p_after);
 blocked:=eden_private.andares_grid_total(p_shield_before)-eden_private.andares_grid_total(p_shield_after);
 if lost<0 or blocked<0 or lost+blocked<=0 then return;end if;
 select jsonb_build_object('token',t.token,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'name',coalesce(c.name,m.name,t.token),'class_id',c.class_id,'monster_id',t.monster_id) into source_info
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and t.token=p_attacker;
 select jsonb_build_object('token',t.token,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'name',coalesce(c.name,m.name,t.token),'class_id',c.class_id,'monster_id',t.monster_id) into target_info
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and t.token=p_target;
 if source_info is null or target_info is null then return;end if;
 select revision::text into arena_rev from eden_private.andares_board_arenas where room_id=p_room;
 insert into eden_private.andares_damage_events(room_id,arena_revision,payload)
 values(p_room,arena_rev,jsonb_build_object('attacker',source_info,'target',target_info,'before',p_before,'after',p_after,'max',p_max,'shieldBefore',p_shield_before,'shieldAfter',p_shield_after,'lost',lost,'blocked',blocked));
 -- Keep the transient stream small; every attack is serialized by the existing room lock.
 delete from eden_private.andares_damage_events where room_id=p_room and (created_at<clock_timestamp()-interval '2 minutes' or id not in (select id from eden_private.andares_damage_events where room_id=p_room order by id desc limit 40));
end $function$;
revoke all on function eden_private.andares_record_damage(uuid,text,text,jsonb,jsonb,jsonb,jsonb,jsonb) from public,anon,authenticated;
CREATE OR REPLACE FUNCTION public.andares_hero_attack(p_room uuid, p_character uuid, p_skill integer, p_token text, p_instance uuid, p_expected jsonb, p_anchor integer, p_rotation integer, p_revision bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
 if lost>0 then
  perform eden_private.andares_record_damage(p_room,(select t.token from eden_private.andares_board_tokens t where t.room_id=p_room and t.character_id=actor.id limit 1),p_token,target.monster_life,next_life,(select m.life from eden_private.andares_monster_catalog m where m.id=target.monster_id),null,null);
 end if;
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',0));
end $function$
;

CREATE OR REPLACE FUNCTION public.andares_weapon_attack(p_room uuid, p_character uuid, p_card integer, p_token text, p_instance uuid, p_expected jsonb, p_anchor integer, p_rotation integer, p_revision bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor eden_private.andares_characters; target eden_private.andares_board_tokens; 
 pattern jsonb; raw_pattern jsonb; dmg_type text; resistance integer; draft jsonb; next_life jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; lost integer:=0;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição de ataque inválida';end if;
 if p_card is null or p_card not between 1 and 25 or p_token is null or p_token not in ('M1','M2','M3','M4') or p_instance is null then raise exception 'Ataque inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
 where c.id=p_character and c.owner_id=auth.uid() and t.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if not eden_private.andares_actor_authorized(p_room,actor.id) then raise exception 'Personagem não autorizado';end if;
 if actor.revision is distinct from p_revision then raise exception 'Ficha alterada. Reabra a ficha antes de atacar.';end if;
 if coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Seu herói está derrotado';end if;
 select i.grid into pattern from eden_private.andares_inventory_items(p_room,p_character) i where i.id=p_card;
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
 select eden_private.andares_weapon_resistance(p_card,resistances) into resistance from eden_private.andares_monster_catalog where id=target.monster_id;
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
 if lost>0 then
  perform eden_private.andares_record_damage(p_room,(select t.token from eden_private.andares_board_tokens t where t.room_id=p_room and t.character_id=actor.id limit 1),p_token,target.monster_life,next_life,(select m.life from eden_private.andares_monster_catalog m where m.id=target.monster_id),null,null);
 end if;
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',0));
end $function$
;

CREATE OR REPLACE FUNCTION public.andares_monster_attack(p_room uuid, p_attacker text, p_instance uuid, p_target text, p_character uuid, p_revision bigint, p_anchor integer, p_rotation integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
 if lost+blocked>0 then
  perform eden_private.andares_record_damage(p_room,p_attacker,p_target,target.state->'life',next_life,target.state->'max',target.state->'shield',next_shield);
 end if;
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',blocked));
end $function$
;

CREATE OR REPLACE FUNCTION public.andares_monster_attack_selected(p_room uuid, p_attacker text, p_instance uuid, p_target text, p_character uuid, p_revision bigint, p_anchor integer, p_rotation integer, p_attack integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare attacker eden_private.andares_board_tokens; target eden_private.andares_characters;
 pattern jsonb; raw_pattern jsonb; dmg_type text; resistance integer; draft jsonb; next_life jsonb; next_shield jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; protection integer; absorbed integer; lost integer:=0; blocked integer:=0;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode atacar com monstros';end if;
 if p_attacker is null or p_attacker not in ('M1','M2','M3','M4') or p_instance is null or p_target is null or p_target not in ('H1','H2','H3','H4') or p_character is null then raise exception 'Ataque inválido';end if;
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição inválida';end if;
 select * into attacker from eden_private.andares_board_tokens where room_id=p_room and token=p_attacker and monster_instance=p_instance and monster_id is not null;
 if not found then raise exception 'Monstro removido ou substituído';end if;
 if coalesce(eden_private.andares_grid_total(attacker.monster_life),0)<=0 then raise exception 'Monstro derrotado';end if;
 if p_attack is null or p_attack not in (0,1) then raise exception 'Ataque inválido';end if;
 if p_attack=0 then
  select attack_grid,attack_type into pattern,dmg_type from eden_private.andares_monster_catalog where id=attacker.monster_id;
 else
  select secondary_attack_grid,secondary_attack_type into pattern,dmg_type from eden_private.andares_monster_catalog where id=attacker.monster_id;
  if pattern is null or dmg_type is null then raise exception 'Ataque secundário indisponível';end if;
 end if;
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
 draft:=eden_private.andares_resistance_mold(p_room,attacker.monster_instance,case when p_attack=0 then 'monster' else 'monster:1' end,target.id,raw_pattern,dmg_type,resistance,true);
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
 if lost+blocked>0 then
  perform eden_private.andares_record_damage(p_room,p_attacker,p_target,target.state->'life',next_life,target.state->'max',target.state->'shield',next_shield);
 end if;
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',blocked));
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_board_state(p_room uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare tokens jsonb; a jsonb; events jsonb;
begin
 tokens:=public.andares_board_read(p_room);
 select jsonb_build_object('walls',ar.walls,'chest',case when c.carrier_id is not null then -1 else coalesce(c.ground_pos,ar.chest) end,'chest_carrier',c.carrier_id,'heroes',ar.heroes,'monsters',ar.monsters,'revision',ar.revision) into a
 from eden_private.andares_board_arenas ar left join eden_private.andares_board_chests c on c.room_id=ar.room_id and c.arena_revision=ar.revision where ar.room_id=p_room;
 select coalesce(jsonb_agg(jsonb_build_object('id',e.id,'at',e.created_at)||e.payload order by e.id),'[]'::jsonb) into events
 from (select id,created_at,payload from eden_private.andares_damage_events where room_id=p_room and arena_revision is not distinct from (a->>'revision') and created_at>clock_timestamp()-interval '45 seconds' order by id desc limit 40) e;
 return jsonb_build_object('damage_events',events,'tokens',tokens,'arena',a,'initiative',eden_private.andares_initiative_order(p_room,tokens),'buffs',eden_private.andares_buffs_read(p_room));
end $function$
;
notify pgrst,'reload schema';
commit;

