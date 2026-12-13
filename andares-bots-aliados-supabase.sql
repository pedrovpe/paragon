-- Andares: bots aliados controlados pelo mestre, com fichas isoladas por sala.
-- Execute depois de andares-buffs-supabase.sql. Versão corrigida: pode ser reexecutada inteira com segurança.
-- Corrige conflito de nomes na criação do bot e verifica a inclusão no tabuleiro.
begin;
alter table eden_private.andares_characters add column if not exists bot_room uuid references eden_private.rooms(id) on delete cascade;
alter table eden_private.andares_characters drop constraint if exists andares_characters_owner_id_class_id_key;
create unique index if not exists andares_real_character_class on eden_private.andares_characters(owner_id,class_id) where bot_room is null;
create unique index if not exists andares_bot_room_class on eden_private.andares_characters(bot_room,class_id) where bot_room is not null;
alter table eden_private.andares_board_tokens add column if not exists is_bot boolean not null default false;
alter table eden_private.andares_board_tokens drop constraint if exists andares_board_tokens_room_id_owner_id_key;
create unique index if not exists andares_real_player_slot on eden_private.andares_board_tokens(room_id,owner_id) where not is_bot and owner_id is not null;
alter table eden_private.andares_board_tokens drop constraint if exists andares_bot_kind;
alter table eden_private.andares_board_tokens add constraint andares_bot_kind check(not is_bot or (left(token,1)='H' and owner_id is not null and character_id is not null));

-- Keep bots out of account character lists and never delete them for lack of a player presence.
create or replace function public.andares_character_list(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); result jsonb;
begin
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'revision',c.revision) order by c.created_at),'[]'::jsonb) into result from eden_private.andares_characters c where c.owner_id=u and c.bot_room is null;return result;
end $$;
create or replace function public.andares_character_create(p_room uuid,p_class text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); t eden_private.andares_templates; c eden_private.andares_characters;
begin
 select * into t from eden_private.andares_templates where class_id=p_class;if not found then raise exception 'Classe inválida';end if;
 insert into eden_private.andares_characters(owner_id,class_id,name,state) values(u,t.class_id,t.name,t.initial_state) on conflict(owner_id,class_id) where bot_room is null do nothing;
 select * into c from eden_private.andares_characters where owner_id=u and class_id=p_class and bot_room is null;
 return jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'revision',c.revision);
end $$;
create or replace function public.andares_character_save(p_room uuid,p_id uuid,p_revision bigint,p_state jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); c eden_private.andares_characters;
begin
 if not eden_private.andares_validate_state(p_state) then raise exception 'Ficha inválida';end if;
 update eden_private.andares_characters set state=p_state,revision=revision+1 where id=p_id and owner_id=u and bot_room is null and revision=p_revision returning * into c;
 if not found then raise exception 'Ficha alterada em outro dispositivo ou indisponível. Reabra a ficha.';end if;
 return jsonb_build_object('revision',c.revision,'state',c.state);
end $$;
create or replace function eden_private.andares_board_clean(p_room uuid) returns void
language sql security definer set search_path='' as $$
 delete from eden_private.andares_board_tokens t where t.room_id=p_room and not t.is_bot and t.owner_id is not null and not exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id);
$$;
create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb; master boolean;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'bot',t.is_bot,'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token),'hp',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'life') else eden_private.andares_grid_total(t.monster_life) end,'hp_max',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'max') else eden_private.andares_grid_total(m.life) end,'monster_life',t.monster_life,'monster_instance',t.monster_instance,'hero_revision',c.revision,'hero_life',c.state->'life','hero_max',c.state->'max','hero_shield',c.state->'shield','hero_guard',case when master then c.state->'guard' else null end,'own_state',case when t.owner_id=auth.uid() then c.state else null end) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $$;
create or replace function public.andares_board_select(p_room uuid,p_character uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); slot text; square integer;
begin
 if eden_private.andares_board_access(p_room,true) then raise exception 'Seleção reservada ao jogador';end if;
 if not exists(select 1 from eden_private.andares_characters c where c.id=p_character and c.owner_id=u and c.bot_room is null) then raise exception 'Personagem não autorizado';end if;
 perform eden_private.andares_board_clean(p_room);
 if exists(select 1 from eden_private.andares_board_tokens t join eden_private.andares_characters b on b.id=t.character_id join eden_private.andares_characters c on c.id=p_character where t.room_id=p_room and t.is_bot and b.class_id=c.class_id) then raise exception 'Esta classe está ocupada por um bot aliado. Peça ao mestre para removê-lo.';end if;
 update eden_private.andares_board_tokens set character_id=p_character where room_id=p_room and owner_id=u and not is_bot;
 if found then return public.andares_board_state(p_room);end if;
 select 'H'||n into slot from generate_series(1,4) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem quatro heróis';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[65,67,69,71]);
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id) values(p_room,slot,square,u,p_character);
 return public.andares_board_state(p_room);
end $$;
create or replace function public.andares_board_generate(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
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
  select array(select n from generate_series(63,80) n where d[n]>=6 order by random() limit 4) into hs;
  if cardinality(ms)=4 and cardinality(hs)=4 then exit;end if;
 end loop;
 if cardinality(walls)<8 or cardinality(ms)<>4 or cardinality(hs)<>4 then raise exception 'Não foi possível gerar uma arena válida. Tente novamente.';end if;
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
end $$;
create or replace function eden_private.andares_reset_initiative(p_room uuid) returns void
language plpgsql volatile security definer set search_path='' as $$
declare g record; result text[]:=array[]::text[];
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode gerar a iniciativa';end if;
 for g in
  select agi,array_agg(participant_key order by participant_key) as keys
  from (
   select 'player:'||c.id::text as participant_key,coalesce((c.state->>'agi')::integer,0) as agi
   from eden_private.andares_board_tokens t
   join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id
   where t.room_id=p_room and t.owner_id is not null
    and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id))
   union all
   select 'monster:'||t.monster_instance::text,m.agi
   from eden_private.andares_board_tokens t
   join eden_private.andares_monster_catalog m on m.id=t.monster_id
   where t.room_id=p_room and t.monster_instance is not null
  ) roster
  group by agi order by agi desc
 loop
  result:=result||eden_private.andares_initiative_tiebreak(g.keys,g.agi,0);
 end loop;
 insert into eden_private.andares_initiative(room_id,participant_keys) values(p_room,result)
 on conflict(room_id) do update set participant_keys=excluded.participant_keys;
end $$;

create or replace function eden_private.andares_actor_authorized(p_room uuid,p_character uuid) returns boolean
language sql stable security definer set search_path='' as $$
 select exists(select 1 from eden_private.andares_board_tokens t
 join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id
 join eden_private.rooms r on r.id=t.room_id
 where t.room_id=p_room and c.id=p_character and c.owner_id=auth.uid()
 and ((t.is_bot and c.bot_room=p_room and r.master_id=auth.uid())
 or (not t.is_bot and c.bot_room is null and r.master_id<>auth.uid()
 and exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=auth.uid()))));
$$;
revoke all on function eden_private.andares_actor_authorized(uuid,uuid) from public,anon,authenticated;

create or replace function public.andares_board_state(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare tokens jsonb; a jsonb;
begin
 tokens:=public.andares_board_read(p_room);
 select jsonb_build_object('walls',walls,'chest',chest,'heroes',heroes,'monsters',monsters,'revision',revision) into a from eden_private.andares_board_arenas where room_id=p_room;
 return jsonb_build_object('tokens',tokens,'arena',a,'initiative',eden_private.andares_initiative_order(p_room,tokens),'buffs',eden_private.andares_buffs_read(p_room));
end $$;

create or replace function public.andares_bot_add(p_room uuid,p_class text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare template eden_private.andares_templates; created_bot eden_private.andares_characters; slot text; square integer; initial jsonb; snapshot jsonb;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode adicionar bots';end if;
 perform eden_private.andares_board_clean(p_room);
 select * into template from eden_private.andares_templates where class_id=p_class;
 if not found then raise exception 'Classe inválida';end if;
 if exists(select 1 from eden_private.andares_board_tokens t join eden_private.andares_characters existing_character on existing_character.id=t.character_id where t.room_id=p_room and existing_character.class_id=p_class) then raise exception 'Classe já escolhida nesta sala';end if;
 select 'H'||n into slot from generate_series(1,4) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem quatro heróis';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[65,67,69,71]);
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
end $$;
create or replace function public.andares_bot_save(p_room uuid,p_id uuid,p_revision bigint,p_state jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare c eden_private.andares_characters;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode editar bots';end if;
 if not eden_private.andares_actor_authorized(p_room,p_id) then raise exception 'Bot indisponível';end if;
 if not eden_private.andares_validate_state(p_state) then raise exception 'Ficha inválida';end if;
 update eden_private.andares_characters set state=p_state,revision=revision+1 where id=p_id and owner_id=auth.uid() and bot_room=p_room and revision=p_revision returning * into c;
 if not found then raise exception 'Ficha alterada. Confira a versão atual.';end if;
 return jsonb_build_object('revision',c.revision,'state',c.state);
end $$;
create or replace function public.andares_bot_remove(p_room uuid,p_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode remover bots';end if;
 if not eden_private.andares_actor_authorized(p_room,p_id) then raise exception 'Bot indisponível';end if;
 delete from eden_private.andares_buffs where room_id=p_room and caster_id=p_id;
 delete from eden_private.andares_buffs where room_id=p_room and cardinality(targets)=1 and p_id=any(targets);
 update eden_private.andares_buffs set targets=array_remove(targets,p_id) where room_id=p_room and p_id=any(targets);
 delete from eden_private.andares_characters where id=p_id and bot_room=p_room and owner_id=auth.uid();
 return public.andares_board_state(p_room);
end $$;
create or replace function public.andares_hero_attack(p_room uuid,p_character uuid,p_skill integer,p_token text,p_instance uuid,p_expected jsonb,p_anchor integer,p_rotation integer,p_revision bigint) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_board_tokens; ability eden_private.andares_attack_templates;
 pattern jsonb; next_life jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; lost integer:=0;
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
 select * into target from eden_private.andares_board_tokens where room_id=p_room and token=p_token and monster_instance=p_instance and monster_id is not null;
 if not found then raise exception 'Monstro removido ou substituído. Escolha outro alvo.';end if;
 if coalesce(eden_private.andares_grid_total(target.monster_life),0)<=0 then raise exception 'Este monstro já foi derrotado';end if;
 if target.monster_life is distinct from p_expected then raise exception 'A vida do alvo mudou. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_valid_attack_grid(target.monster_life) then raise exception 'Grid do monstro inválido';end if;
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
 if lost=0 then raise exception 'O molde não atinge nenhuma casa com vida';end if;
 update eden_private.andares_board_tokens set monster_life=next_life where room_id=p_room and token=p_token and monster_instance=p_instance;
 return public.andares_board_state(p_room);
end $$;
create or replace function public.andares_hero_shield(p_room uuid,p_character uuid,p_skill integer,p_target text,p_target_character uuid,p_actor_revision bigint,p_target_revision bigint,p_anchor integer,p_rotation integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_characters; ability eden_private.andares_shield_templates;
 next_shield jsonb; i integer; j integer; x integer; y integer; tmp integer; dest integer; v integer; old_value integer; added integer:=0;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_skill is null or p_skill not between 0 and 2 or p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Molde inválido';end if;
 if p_target is null or p_target not in ('H1','H2','H3','H4') or p_character is null or p_target_character is null then raise exception 'Alvo inválido';end if;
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
end $$;
create or replace function public.andares_monster_attack(p_room uuid,p_attacker text,p_instance uuid,p_target text,p_character uuid,p_revision bigint,p_anchor integer,p_rotation integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare attacker eden_private.andares_board_tokens; target eden_private.andares_characters;
 pattern jsonb; next_life jsonb; next_shield jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; protection integer; absorbed integer; lost integer:=0; blocked integer:=0;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode atacar com monstros';end if;
 if p_attacker is null or p_attacker not in ('M1','M2','M3','M4') or p_instance is null or p_target is null or p_target not in ('H1','H2','H3','H4') or p_character is null then raise exception 'Ataque inválido';end if;
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição inválida';end if;
 select * into attacker from eden_private.andares_board_tokens where room_id=p_room and token=p_attacker and monster_instance=p_instance and monster_id is not null;
 if not found then raise exception 'Monstro removido ou substituído';end if;
 if coalesce(eden_private.andares_grid_total(attacker.monster_life),0)<=0 then raise exception 'Monstro derrotado';end if;
 select attack_grid into pattern from eden_private.andares_monster_catalog where id=attacker.monster_id;
 if not eden_private.andares_valid_attack_grid(pattern) then raise exception 'Molde de ataque inválido';end if;
 select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and t.token=p_target and c.id=p_character
 and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id)) for update of c;
 if not found then raise exception 'Herói não está mais no combate';end if;
 if target.revision is distinct from p_revision then raise exception 'Ficha do herói alterada. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_validate_state(target.state) then raise exception 'Ficha do herói inválida';end if;
 if eden_private.andares_grid_total(target.state->'life')<=0 then raise exception 'Herói derrotado';end if;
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
 if lost+blocked=0 then raise exception 'O molde não atinge vida ou proteção';end if;
 update eden_private.andares_characters set state=jsonb_set(jsonb_set(state,'{life}',next_life),'{shield}',next_shield),revision=revision+1 where id=target.id;
 return public.andares_board_state(p_room);
end $$;
create or replace function public.andares_buff_activate(p_room uuid,p_character uuid,p_skill integer,p_targets uuid[]) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; d eden_private.andares_buff_templates; rev bigint; n integer;
begin
 perform eden_private.andares_board_access(p_room,true);
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and c.id=p_character and c.owner_id=auth.uid() for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if not eden_private.andares_actor_authorized(p_room,actor.id) then raise exception 'Personagem não autorizado';end if;
 if coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Herói derrotado';end if;
 select * into d from eden_private.andares_buff_templates where class_id=actor.class_id and skill_index=p_skill;
 if not found then raise exception 'Habilidade sem buff temporário';end if;
 if (actor.state->>'level')::integer<d.required_level then raise exception 'Habilidade ainda não liberada';end if;
 n:=coalesce(cardinality(p_targets),0);
 if n<1 or n>d.max_targets or n<>(select count(distinct v) from unnest(p_targets) v) then raise exception 'Alvos inválidos';end if;
 if d.target_scope='self' and (n<>1 or not p_character=any(p_targets)) then raise exception 'Habilidade pessoal';end if;
 if d.target_scope='others' and p_character=any(p_targets) then raise exception 'Escolha somente aliados';end if;
 if n<>(select count(*) from eden_private.andares_board_tokens t join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id
 where t.room_id=p_room and c.id=any(p_targets) and eden_private.andares_grid_total(c.state->'life')>0
 and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id))) then raise exception 'Um alvo não está disponível';end if;
 select coalesce((select a.revision from eden_private.andares_board_arenas a where a.room_id=p_room),0) into rev;
 delete from eden_private.andares_buffs where room_id=p_room and arena_revision<>rev;
 if exists(select 1 from eden_private.andares_buffs where room_id=p_room and arena_revision=rev and caster_id=p_character and skill_index=p_skill) then raise exception 'Buff já ativo. Retire o efeito primeiro.';end if;
 insert into eden_private.andares_buffs(room_id,arena_revision,caster_id,class_id,skill_index,targets) values(p_room,rev,p_character,actor.class_id,p_skill,p_targets);
 return public.andares_board_state(p_room);
end $$;
revoke all on function public.andares_bot_add(uuid,text),public.andares_bot_save(uuid,uuid,bigint,jsonb),public.andares_bot_remove(uuid,uuid) from public,anon,authenticated;
grant execute on function public.andares_bot_add(uuid,text),public.andares_bot_save(uuid,uuid,bigint,jsonb),public.andares_bot_remove(uuid,uuid) to authenticated;
notify pgrst, 'reload schema';
commit;
