begin;
-- Andares: seis heróis, quatro monstros. Preserva as posições das arenas existentes.
alter table eden_private.andares_board_tokens drop constraint andares_board_tokens_token_check,
 add constraint andares_board_tokens_token_check check(token in ('H1','H2','H3','H4','H5','H6','M1','M2','M3','M4'));
alter table eden_private.andares_board_arenas drop constraint andares_board_arenas_heroes_check;
update eden_private.andares_board_arenas a set heroes=a.heroes||array(
 select n from generate_series(0,80) n where not(n=any(a.walls||a.heroes||a.monsters)) and n<>a.chest
 and not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=a.room_id and t.pos=n)
 and not exists(select 1 from eden_private.andares_board_chests c where c.room_id=a.room_id and c.ground_pos=n)
 order by (select min(abs(n%9-h%9)+abs(n/9-h/9)) from unnest(a.heroes) h),n limit 2)
 where cardinality(a.heroes)=4;
alter table eden_private.andares_board_arenas add constraint andares_board_arenas_heroes_check check(cardinality(heroes)=6);
alter table eden_private.andares_buff_templates drop constraint andares_buff_templates_max_targets_check, add constraint andares_buff_templates_max_targets_check check(max_targets between 1 and 6);
alter table eden_private.andares_buffs drop constraint andares_buffs_targets_check, add constraint andares_buffs_targets_check check(cardinality(targets) between 1 and 6);
update eden_private.andares_buff_templates set max_targets=6 where (class_id,skill_index) in (('14',1),('15',2)) and max_targets=4;
update eden_private.rooms set player_limit=6 where world_id='andares-board-game' and player_limit in (4,5) and expires_at>now();
CREATE OR REPLACE FUNCTION public.eden_room_create_named(p_world text, p_name text, p_password text, p_limit integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=auth.uid(); r eden_private.rooms; k text:=lower(btrim(p_name));
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_world is null or p_world not in ('jardim-do-eden','cidadela-sem-sol','andares-board-game') then raise exception 'Universo indisponível'; end if;
 if p_name is null or char_length(btrim(p_name)) not between 3 and 60 then raise exception 'Nome: 3 a 60 caracteres'; end if;
 if p_password is null or char_length(p_password)<4 or octet_length(p_password)>72 then raise exception 'Senha: mínimo 4 caracteres e máximo 72 bytes'; end if;
 if p_world='andares-board-game' and p_limit>6 then raise exception 'Andares permite até 6 jogadores';end if;
 if p_limit is null or p_limit not between 1 and 20 then raise exception 'Escolha de 1 a 20 jogadores'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(k,0));
 update eden_private.rooms set name_key=null where name_key=k and expires_at<=now();
 if exists(select 1 from eden_private.rooms where name_key=k) then raise exception 'Já existe uma sala com esse nome'; end if;
 insert into eden_private.rooms(master_id,world_id,room_name,name_key,password_hash,player_limit)
 values(u,p_world,btrim(p_name),k,eden_private.room_password(p_password),p_limit) returning * into r;
 return jsonb_build_object('room',r.id,'owner',r.owner_token,'name',r.room_name,'world',r.world_id,'limit',r.player_limit,'snapshot',r.snapshot);
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_board_select(p_room uuid, p_character uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=auth.uid(); slot text; square integer;
begin
 if eden_private.andares_board_access(p_room,true) then raise exception 'Seleção reservada ao jogador';end if;
 if not exists(select 1 from eden_private.andares_characters c where c.id=p_character and c.owner_id=u and c.bot_room is null) then raise exception 'Personagem não autorizado';end if;
 perform eden_private.andares_board_clean(p_room);
 if exists(select 1 from eden_private.andares_board_tokens t join eden_private.andares_characters b on b.id=t.character_id join eden_private.andares_characters c on c.id=p_character where t.room_id=p_room and t.is_bot and b.class_id=c.class_id) then raise exception 'Esta classe está ocupada por um bot aliado. Peça ao mestre para removê-lo.';end if;
 update eden_private.andares_board_tokens set character_id=p_character where room_id=p_room and owner_id=u and not is_bot;
 if found then return public.andares_board_state(p_room);end if;
 select 'H'||n into slot from generate_series(1,6) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem seis heróis';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[65,67,69,71,64,70]);
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id) values(p_room,slot,square,u,p_character);
 return public.andares_board_state(p_room);
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_initiative_set(p_room uuid, p_order jsonb, p_expected jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare snapshot jsonb; current_keys text[]; requested_keys text[]; expected_keys text[];
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode alterar a iniciativa';end if;
 if jsonb_typeof(p_order) is distinct from 'array' or jsonb_typeof(p_expected) is distinct from 'array' then raise exception 'Ordem inválida';end if;
 if jsonb_array_length(p_order)>10 or jsonb_array_length(p_expected)>10 then raise exception 'Ordem inválida';end if;
 if exists(select 1 from jsonb_array_elements(p_order) v where jsonb_typeof(v) is distinct from 'string') or
 exists(select 1 from jsonb_array_elements(p_expected) v where jsonb_typeof(v) is distinct from 'string') then raise exception 'Ordem inválida';end if;
 snapshot:=public.andares_board_state(p_room);
 select coalesce(array_agg((v->>'kind')||':'||(v->>'id') order by ord),array[]::text[]) into current_keys from jsonb_array_elements(snapshot->'initiative') with ordinality x(v,ord);
 select coalesce(array_agg(v order by ord),array[]::text[]) into requested_keys from jsonb_array_elements_text(p_order) with ordinality x(v,ord);
 select coalesce(array_agg(v order by ord),array[]::text[]) into expected_keys from jsonb_array_elements_text(p_expected) with ordinality x(v,ord);
 if current_keys is distinct from expected_keys then raise exception 'A iniciativa mudou. Atualize e tente novamente.';end if;
 if cardinality(requested_keys)<>cardinality(current_keys)
 or (select array(select v from unnest(requested_keys) v order by v)) is distinct from (select array(select v from unnest(current_keys) v order by v)) then raise exception 'Participantes inválidos';end if;
 insert into eden_private.andares_initiative(room_id,participant_keys) values(p_room,requested_keys)
 on conflict(room_id) do update set participant_keys=excluded.participant_keys;
 return public.andares_board_state(p_room);
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_board_generate(p_room uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a eden_private.andares_board_arenas; walls integer[]; hs integer[]; ms integer[]; d integer[]; chest integer; v integer; turn integer; target integer; saved jsonb; attempt integer;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode gerar salas';end if;
 perform eden_private.andares_board_clean(p_room);
 -- Chest near one side. Rotate the entire result so spawn sides vary.
 for attempt in 1..25 loop
  chest:=9+2+floor(random()*5)::integer;
  walls:=array[]::integer[];target:=8+floor(random()*6)::integer;
  -- Small random obstacles, leaving both starting bands open.
  for v in select n from generate_series(18,62) n where n%9 between 1 and 7 and abs(n%9-chest%9)+abs(n/9-chest/9)>1 order by random() loop
   if cardinality(walls)>=target then exit;end if;
   if eden_private.andares_arena_open(array_append(walls,v),chest) then walls:=array_append(walls,v);end if;
  end loop;
  if cardinality(walls)<8 then continue;end if;
  d:=eden_private.andares_arena_dist(chest,walls);
  select array(select n from generate_series(0,26) n where d[n] between 1 and 3 order by random() limit 4) into ms;
  select array(select n from generate_series(63,80) n where d[n]>=6 order by random() limit 6) into hs;
  if cardinality(ms)=4 and cardinality(hs)=6 then exit;end if;
 end loop;
 if cardinality(walls)<8 or cardinality(ms)<>4 or cardinality(hs)<>6 then raise exception 'Não foi possível gerar uma arena válida. Tente novamente.';end if;
 turn:=floor(random()*4)::integer;
 select array(select eden_private.andares_arena_rotate(n,turn) from unnest(walls) n order by 1) into walls;
 select array(select eden_private.andares_arena_rotate(n,turn) from unnest(hs) with ordinality x(n,o) order by o) into hs;
 select array(select eden_private.andares_arena_rotate(n,turn) from unnest(ms) with ordinality x(n,o) order by o) into ms;
 chest:=eden_private.andares_arena_rotate(chest,turn);
 insert into eden_private.andares_board_arenas as arena(room_id,walls,chest,heroes,monsters)
 values(p_room,walls,chest,hs,ms)
 on conflict(room_id) do update set walls=excluded.walls,chest=excluded.chest,heroes=excluded.heroes,monsters=excluded.monsters,revision=arena.revision+1;
 -- Preserve existing participants and monster count; reposition all together.
 select coalesce(jsonb_agg(to_jsonb(t)),'[]'::jsonb) into saved from eden_private.andares_board_tokens t where t.room_id=p_room;
 delete from eden_private.andares_board_tokens where room_id=p_room;
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id,monster_id,monster_life,monster_instance,is_bot)
 select p_room,t.token,case when left(t.token,1)='H' then hs[substring(t.token,2)::integer] else ms[substring(t.token,2)::integer] end,t.owner_id,t.character_id,t.monster_id,t.monster_life,t.monster_instance,t.is_bot
 from jsonb_populate_recordset(null::eden_private.andares_board_tokens,saved) t;
 return public.andares_board_state(p_room);
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_hero_shield(p_room uuid, p_character uuid, p_skill integer, p_target text, p_target_character uuid, p_actor_revision bigint, p_target_revision bigint, p_anchor integer, p_rotation integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor eden_private.andares_characters; target eden_private.andares_characters; ability eden_private.andares_shield_templates;
 next_shield jsonb; i integer; j integer; x integer; y integer; tmp integer; dest integer; v integer; old_value integer; added integer:=0;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_skill is null or p_skill not between 0 and 2 or p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Molde inválido';end if;
 if p_target is null or p_target not in ('H1','H2','H3','H4','H5','H6') or p_character is null or p_target_character is null then raise exception 'Alvo inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where c.id=p_character and c.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if not eden_private.andares_actor_authorized(p_room,actor.id) then raise exception 'Personagem não autorizado';end if;
 if actor.revision is distinct from p_actor_revision then raise exception 'Sua ficha mudou. Confira novamente.';end if;
 if not eden_private.andares_validate_state(actor.state) or coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
 select * into ability from eden_private.andares_shield_templates where class_id=actor.class_id and skill_index=p_skill;
 if not found then raise exception 'Habilidade de proteção inválida';end if;
 if (actor.state->>'level')::integer<ability.required_level then raise exception 'Habilidade ainda não liberada';end if;
 if ability.self_only and p_character<>p_target_character then raise exception 'Esta habilidade é pessoal';end if;
 if not eden_private.andares_valid_attack_grid(ability.cells) then raise exception 'Molde inválido';end if;
 select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and t.token=p_target and c.id=p_target_character
 and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id)) for update of c;
 if not found then raise exception 'Herói não está mais no combate';end if;
 if target.revision is distinct from p_target_revision then raise exception 'A ficha do alvo mudou. Confira o novo Grid.';end if;
 if not eden_private.andares_validate_state(target.state) or coalesce(eden_private.andares_grid_total(target.state->'life'),0)<=0 then raise exception 'Alvo derrotado ou indisponível';end if;
 next_shield:=target.state->'shield';
 for i in 0..80 loop
  v:=(ability.cells->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;
  if (target.state->'max'->>dest)::integer=0 then continue;end if;
  old_value:=(next_shield->>dest)::integer;
  added:=added+least(9-old_value,v);
  next_shield:=jsonb_set(next_shield,array[dest::text],to_jsonb(least(9,old_value+v)),false);
 end loop;
 if added=0 then raise exception 'O molde não adiciona proteção a nenhuma casa';end if;
 update eden_private.andares_characters set state=jsonb_set(state,'{shield}',next_shield),revision=revision+1 where id=target.id;
 return public.andares_board_state(p_room);
end $function$
;
CREATE OR REPLACE FUNCTION public.andares_bot_add(p_room uuid, p_class text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare template eden_private.andares_templates; created_bot eden_private.andares_characters; slot text; square integer; initial jsonb; snapshot jsonb;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode adicionar bots';end if;
 perform eden_private.andares_board_clean(p_room);
 select * into template from eden_private.andares_templates where class_id=p_class;
 if not found then raise exception 'Classe inválida';end if;
 if exists(select 1 from eden_private.andares_board_tokens t join eden_private.andares_characters existing_character on existing_character.id=t.character_id where t.room_id=p_room and existing_character.class_id=p_class) then raise exception 'Classe já escolhida nesta sala';end if;
 select 'H'||n into slot from generate_series(1,6) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem seis heróis';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[65,67,69,71,64,70]);
 -- Latest movement rule: only Ladina and Ladino have 3 spaces.
 initial:=jsonb_set(template.initial_state,'{move}',to_jsonb(case when p_class in ('9','10') then 3 else 2 end));
 insert into eden_private.andares_characters(owner_id,class_id,name,state,bot_room) values(auth.uid(),p_class,template.name,initial,p_room) returning * into created_bot;
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id,is_bot) values(p_room,slot,square,auth.uid(),created_bot.id,true);
 snapshot:=public.andares_board_state(p_room);
 if not exists(select 1 from jsonb_array_elements(snapshot->'tokens') as item(token_data)
  where token_data->>'character_id'=created_bot.id::text and token_data->>'bot'='true') then
  raise exception 'Bot criado, mas não incluído no tabuleiro. A criação foi revertida.';
 end if;
 return snapshot;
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
 if p_attacker is null or p_attacker not in ('M1','M2','M3','M4') or p_instance is null or p_target is null or p_target not in ('H1','H2','H3','H4','H5','H6') or p_character is null then raise exception 'Ataque inválido';end if;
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
CREATE OR REPLACE FUNCTION public.andares_hero_heal(p_room uuid, p_character uuid, p_skill integer, p_target text, p_target_character uuid, p_actor_revision bigint, p_target_revision bigint, p_anchor integer, p_rotation integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor eden_private.andares_characters; target eden_private.andares_characters; pattern jsonb; required_level integer; revive boolean; next_life jsonb; gained integer; source_token text; arena_rev text; source_info jsonb; target_info jsonb;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_target is null or p_target not in ('H1','H2','H3','H4','H5','H6') or p_character is null or p_target_character is null then raise exception 'Alvo inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where c.id=p_character and c.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found or not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado ou fora do combate';end if;
 if actor.revision is distinct from p_actor_revision then raise exception 'Sua ficha mudou. Confira novamente.';end if;
 if not eden_private.andares_validate_state(actor.state) or coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
 select v.cells,v.min_level,v.can_revive into pattern,required_level,revive from (values
('3',0,1,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('3',2,12,true,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,0,2,0,0,0,0,0,1,2,0,2,1,0,0,0,0,0,1,3,1,0,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('4',0,1,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('4',1,6,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('4',2,12,true,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,3,2,0,0,0,0,0,1,1,0,1,1,0,0,0,0,2,0,3,0,2,0,0,0,0,0,1,3,1,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('13',2,12,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,2,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb)
 ) as v(class_id,skill_index,min_level,can_revive,cells) where v.class_id=actor.class_id and v.skill_index=p_skill;
 if not found then raise exception 'Habilidade de cura inválida';end if;
 if (actor.state->>'level')::integer<required_level then raise exception 'Habilidade ainda não liberada';end if;
 select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and t.token=p_target and c.id=p_target_character
 and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id)) for update of c;
 if not found then raise exception 'Herói não está mais no combate';end if;
 if target.revision is distinct from p_target_revision then raise exception 'A ficha do alvo mudou. Confira o novo Grid.';end if;
 if not eden_private.andares_validate_state(target.state) or (coalesce(eden_private.andares_grid_total(target.state->'life'),0)<=0 and not revive) then raise exception 'Alvo derrotado ou indisponível';end if;
 next_life:=eden_private.andares_heal_result(pattern,target.state->'life',target.state->'max',p_anchor,p_rotation);
 gained:=eden_private.andares_grid_total(next_life)-eden_private.andares_grid_total(target.state->'life');
 if gained<=0 then raise exception 'O molde não recupera nenhuma casa de vida';end if;
 select t.token into source_token from eden_private.andares_board_tokens t where t.room_id=p_room and t.character_id=actor.id;
 source_info:=jsonb_build_object('token',source_token,'kind','hero','name',actor.name,'class_id',actor.class_id);
 target_info:=jsonb_build_object('token',p_target,'kind','hero','name',target.name,'class_id',target.class_id);
 select revision::text into arena_rev from eden_private.andares_board_arenas where room_id=p_room;
 update eden_private.andares_characters set state=jsonb_set(state,'{life}',next_life),revision=revision+1 where id=target.id;
 insert into eden_private.andares_damage_events(room_id,arena_revision,payload)
 values(p_room,arena_rev,jsonb_build_object('kind','heal','attacker',source_info,'target',target_info,'before',target.state->'life','after',next_life,'max',target.state->'max','shieldBefore',target.state->'shield','shieldAfter',target.state->'shield','healed',gained));
 delete from eden_private.andares_damage_events where room_id=p_room and (created_at<clock_timestamp()-interval '2 minutes' or id not in (select id from eden_private.andares_damage_events where room_id=p_room order by id desc limit 40));
 return public.andares_board_state(p_room);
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
 if p_attacker is null or p_attacker not in ('M1','M2','M3','M4') or p_instance is null or p_target is null or p_target not in ('H1','H2','H3','H4','H5','H6') or p_character is null then raise exception 'Ataque inválido';end if;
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
commit;
