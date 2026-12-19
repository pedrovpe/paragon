begin;
alter table eden_private.andares_monster_catalog drop constraint andares_monster_catalog_level_check;
alter table eden_private.andares_monster_catalog add constraint andares_monster_catalog_level_check check (level between 1 and 5 or level between 10 and 100 and level%10=0);
alter table eden_private.andares_monster_catalog add column if not exists secondary_attack_grid jsonb;
alter table eden_private.andares_monster_catalog add column if not exists secondary_attack_type text;
alter table eden_private.andares_monster_catalog add constraint andares_monster_catalog_secondary_attack_check check ((secondary_attack_grid is null and secondary_attack_type is null) or (secondary_attack_grid is not null and secondary_attack_type is not null and eden_private.andares_valid_attack_grid(secondary_attack_grid) and secondary_attack_type in ('fisico','arcano','fogo','gelo','raio','sombrio')));
insert into eden_private.andares_monster_catalog(id,name,level,life,attack_grid,agi,resistances,damage_types,attack_type,movement,secondary_attack_grid,secondary_attack_type)
values ('vhal-zar','Vhal''Zar',10,'[0,0,1,2,1,2,1,0,0,0,1,2,2,2,2,2,1,0,1,1,2,2,2,2,2,1,1,0,1,0,2,3,2,0,1,0,1,1,2,0,3,0,2,1,1,0,0,1,2,2,2,1,0,0,0,1,0,1,2,1,0,1,0,0,0,1,0,1,0,1,0,0,0,0,0,1,0,1,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,1,2,0,1,2,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,1,'{"fisico":2,"arcano":2,"fogo":0,"gelo":1,"raio":0,"sombrio":3}'::jsonb,'["arcano","sombrio"]'::jsonb,'sombrio',2,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,1,0,0,0,0,0,1,2,1,0,0,0,0,0,1,0,3,0,1,0,0,0,0,0,1,2,1,0,0,0,0,0,1,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'arcano')
on conflict(id) do update set name=excluded.name,level=excluded.level,life=excluded.life,attack_grid=excluded.attack_grid,agi=excluded.agi,resistances=excluded.resistances,damage_types=excluded.damage_types,attack_type=excluded.attack_type,movement=excluded.movement,secondary_attack_grid=excluded.secondary_attack_grid,secondary_attack_type=excluded.secondary_attack_type;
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
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',blocked));
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_resistance_preview(p_room uuid, p_kind text, p_actor uuid, p_attack integer, p_target uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor eden_private.andares_characters; target eden_private.andares_characters; source_token eden_private.andares_board_tokens; enemy eden_private.andares_board_tokens; ability eden_private.andares_attack_templates; raw jsonb; typ text; res integer;
begin
 if p_kind='monster' then
  if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode atacar com monstros';end if;
  select * into source_token from eden_private.andares_board_tokens where room_id=p_room and monster_instance=p_actor and monster_id is not null;
  if not found or coalesce(eden_private.andares_grid_total(source_token.monster_life),0)<=0 then raise exception 'Monstro indisponível';end if;
  select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
   where t.room_id=p_room and c.id=p_target and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id));
  if not found or coalesce(eden_private.andares_grid_total(target.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
  if p_attack is null or p_attack not in (0,1) then raise exception 'Ataque inválido';end if;
 if p_attack=0 then
  select attack_grid,attack_type into raw,typ from eden_private.andares_monster_catalog where id=source_token.monster_id;
 else
  select secondary_attack_grid,secondary_attack_type into raw,typ from eden_private.andares_monster_catalog where id=source_token.monster_id;
  if raw is null or typ is null then raise exception 'Ataque secundário indisponível';end if;
 end if;
  res:=coalesce((eden_private.andares_hero_resistances(target.class_id,target.state)->>typ)::integer,0);
  return eden_private.andares_resistance_mold(p_room,p_actor,case when p_attack=0 then 'monster' else 'monster:1' end,p_target,raw,typ,res);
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
   select i.grid into raw from eden_private.andares_inventory_items(p_room,p_actor) i where i.id=p_attack;
   if not found then raise exception 'Arma indisponível';end if;
   typ:=eden_private.andares_weapon_damage_type(p_attack);
  end if;
  select case when p_kind='weapon' then eden_private.andares_weapon_resistance(p_attack,resistances) else coalesce((resistances->>typ)::integer,0) end into res from eden_private.andares_monster_catalog where id=enemy.monster_id;
  return eden_private.andares_resistance_mold(p_room,p_actor,p_kind||':'||p_attack,p_target,raw,typ,res);
 else raise exception 'Ataque inválido';end if;
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_board_read(p_room uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare result jsonb; master boolean;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'bot',t.is_bot,'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token),'movement',eden_private.andares_effective_movement(p_room,c.id,c.state,m.movement+case when m.id='vhal-zar' and eden_private.andares_grid_total(t.monster_life) between 1 and 36 then 1 else 0 end),'hp',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'life') else eden_private.andares_grid_total(t.monster_life) end,'hp_max',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'max') else eden_private.andares_grid_total(m.life) end,'monster_life',t.monster_life,'monster_instance',t.monster_instance,'hero_revision',c.revision,'hero_life',c.state->'life','hero_max',c.state->'max','hero_shield',c.state->'shield','hero_resistances',case when c.id is not null and (master or c.owner_id=auth.uid()) then eden_private.andares_hero_resistances(c.class_id,c.state) else null end,'hero_guard',case when master then c.state->'guard' else null end,'own_state',case when t.owner_id=auth.uid() then c.state else null end) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_board_move(p_room uuid, p_token text, p_pos integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 master boolean:=eden_private.andares_board_access(p_room,true);
 selected_token eden_private.andares_board_tokens;
 actor_state jsonb; base_monster_move integer; movement_limit integer;
 blocked integer[]; occupied integer[]; distances integer[];
 chest_pos integer; eligible boolean:=false;
begin
 perform eden_private.andares_board_clean(p_room);
 if p_pos is null or p_pos not between 0 and 80 then raise exception 'Casa inválida';end if;
 select * into selected_token from eden_private.andares_board_tokens t
 where t.room_id=p_room and t.token=p_token and (master or t.owner_id=auth.uid());
 if not found then raise exception 'Você não pode mover este token';end if;
 if p_pos=selected_token.pos then raise exception 'Escolha outra casa';end if;
 if selected_token.owner_id is not null then
  select c.state into actor_state from eden_private.andares_characters c where c.id=selected_token.character_id for update;
  if not found then raise exception 'Ficha indisponível';end if;
  eligible:=eden_private.andares_grid_total(actor_state->'life')>0;
 else
  select m.movement+case when m.id='vhal-zar' and eden_private.andares_grid_total(selected_token.monster_life) between 1 and 36 then 1 else 0 end into base_monster_move from eden_private.andares_monster_catalog m where m.id=selected_token.monster_id;
  if not found then raise exception 'Monstro indisponível';end if;
 end if;
 movement_limit:=eden_private.andares_effective_movement(p_room,selected_token.character_id,actor_state,base_monster_move);
 select a.walls into blocked from eden_private.andares_board_arenas a where a.room_id=p_room;
 blocked:=coalesce(blocked,array[]::integer[]);
 select c.ground_pos into chest_pos from eden_private.andares_board_chests c where c.room_id=p_room for update;
 if chest_pos is not null and not eligible then blocked:=array_append(blocked,chest_pos);end if;
 if p_pos=any(blocked) then raise exception 'Parede ou baú bloqueia esta casa';end if;
 select coalesce(array_agg(t.pos),array[]::integer[]) into occupied from eden_private.andares_board_tokens t
  where t.room_id=p_room and t.token<>p_token;
 if p_pos=any(occupied) then raise exception 'Casa ocupada';end if;
 distances:=eden_private.andares_arena_dist(selected_token.pos,blocked||occupied);
 if distances[p_pos] is null or distances[p_pos]<1 or distances[p_pos]>movement_limit then
  raise exception 'Destino fora do alcance de movimento (% espaços)',movement_limit;
 end if;
 update eden_private.andares_board_tokens set pos=p_pos where room_id=p_room and token=p_token;
 if eligible and chest_pos=p_pos then
  update eden_private.andares_board_chests set ground_pos=null,carrier_id=selected_token.character_id
  where room_id=p_room and ground_pos=p_pos and carrier_id is null;
 end if;
 return public.andares_board_state(p_room);
end $function$
;
create or replace function public.andares_board_generate_boss(p_room uuid) returns jsonb
language plpgsql security definer set search_path = '' as $function$
declare a eden_private.andares_board_arenas;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode gerar salas';end if;
 if not exists(select 1 from eden_private.andares_monster_catalog where id='vhal-zar' and level=10) then raise exception 'Boss indisponível';end if;
 perform public.andares_board_generate(p_room);
 select * into strict a from eden_private.andares_board_arenas where room_id=p_room;
 delete from eden_private.andares_board_tokens where room_id=p_room and left(token,1)='M';
 insert into eden_private.andares_board_tokens(room_id,token,pos,monster_id) values(p_room,'M1',a.monsters[1],'vhal-zar');
 perform eden_private.andares_reset_initiative(p_room);
 return public.andares_board_state(p_room);
end $function$;
revoke all on function public.andares_monster_attack_selected(uuid,text,uuid,text,uuid,bigint,integer,integer,integer) from public,anon,authenticated;
grant execute on function public.andares_monster_attack_selected(uuid,text,uuid,text,uuid,bigint,integer,integer,integer) to authenticated;
revoke all on function public.andares_board_generate_boss(uuid) from public,anon,authenticated;
grant execute on function public.andares_board_generate_boss(uuid) to authenticated;
notify pgrst,'reload schema';
commit;

