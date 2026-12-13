-- Andares: vida sincronizada dos tokens e controle individual dos monstros.
-- Executar depois de andares-monstros-supabase.sql; não reexecutar migrações anteriores.
begin;
alter table eden_private.andares_monster_catalog add column if not exists life jsonb;
update eden_private.andares_monster_catalog m set life=v.life
from (values
 ('slime','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,1,2,2,1,0,0,0,0,0,0,1,2,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('goblin-comum','[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('esqueleto-guerreiro','[0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('rato-ocultista','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('morcegos','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,1,0,1,0,0,0,1,1,0,0,0,0,0,0,0,1,1,0,0,1,0,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('aranha-filhote','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('diabrete','[0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('fungo-viscoso','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,2,1,2,1,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('lobo-cinzento','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,1,2,2,1,1,0,0,0,0,1,0,0,1,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('marionete-quebrada','[0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,1,2,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb)
) as v(id,life) where m.id=v.id;
alter table eden_private.andares_board_tokens add column if not exists monster_life jsonb;
alter table eden_private.andares_board_tokens add column if not exists monster_instance uuid;
create or replace function eden_private.andares_grid_total(p_grid jsonb) returns integer
language sql immutable set search_path='' as $$
 select case when jsonb_typeof(p_grid)='array' then
 (select coalesce(sum((v#>>'{}')::integer),0)::integer from jsonb_array_elements(p_grid) v)
 else null end;
$$;
-- Populate fresh monsters, including the existing random room generator.
-- Existing damage stays intact when the board is merely repositioned.
create or replace function eden_private.andares_init_monster_life() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.monster_id is not null and left(new.token,1)='M' then
  if new.monster_life is null then
   select life into new.monster_life from eden_private.andares_monster_catalog where id=new.monster_id;
  end if;
  if new.monster_instance is null then new.monster_instance:=gen_random_uuid();end if;
 else new.monster_life:=null;new.monster_instance:=null;
 end if;
 return new;
end $$;
drop trigger if exists andares_init_monster_life on eden_private.andares_board_tokens;
create trigger andares_init_monster_life before insert on eden_private.andares_board_tokens
for each row execute function eden_private.andares_init_monster_life();
update eden_private.andares_board_tokens t set monster_life=coalesce(t.monster_life,m.life),monster_instance=coalesce(t.monster_instance,gen_random_uuid())
from eden_private.andares_monster_catalog m where m.id=t.monster_id and left(t.token,1)='M'
and (t.monster_life is null or t.monster_instance is null);
create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb; master boolean;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token),'hp',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'life') else eden_private.andares_grid_total(t.monster_life) end,'hp_max',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'max') else eden_private.andares_grid_total(m.life) end,'monster_life',case when master then t.monster_life else null end,'monster_instance',case when master then t.monster_instance else null end) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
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
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id,monster_id,monster_life,monster_instance)
 select p_room,t.token,case when left(t.token,1)='H' then hs[substring(t.token,2)::integer] else ms[substring(t.token,2)::integer] end,t.owner_id,t.character_id,t.monster_id,t.monster_life,t.monster_instance
 from jsonb_populate_recordset(null::eden_private.andares_board_tokens,saved) t;
 return public.andares_board_state(p_room);
end $$;
-- Only the room master can edit a monster. Each token has its own grid.
-- Instance and expected grid prevent stale dialogs from changing a replacement or overwriting a newer edit.
create or replace function public.andares_board_monster_life(p_room uuid,p_token text,p_instance uuid,p_expected jsonb,p_life jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare t eden_private.andares_board_tokens; maximum jsonb; i integer; v integer;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode editar a vida dos monstros';end if;
 if p_token is null or p_token not in ('M1','M2','M3','M4') or p_instance is null then raise exception 'Monstro inválido';end if;
 select * into t from eden_private.andares_board_tokens where room_id=p_room and token=p_token and monster_instance=p_instance;
 if not found then raise exception 'Monstro substituído ou removido. Reabra a ficha.';end if;
 if t.monster_life is distinct from p_expected then raise exception 'Vida alterada. Reabra a ficha.';end if;
 select life into maximum from eden_private.andares_monster_catalog where id=t.monster_id;
 if jsonb_typeof(maximum) is distinct from 'array' or jsonb_typeof(p_life) is distinct from 'array' then raise exception 'Grid inválido';end if;
 if jsonb_array_length(p_life)<>81 or jsonb_array_length(maximum)<>81 then raise exception 'Grid inválido';end if;
 for i in 0..80 loop
  if jsonb_typeof(p_life->i) is distinct from 'number' or (p_life->>i) !~ '^[0-9]$' then raise exception 'Casa inválida';end if;
  v:=(p_life->>i)::integer;
  if v>(maximum->>i)::integer then raise exception 'Vida acima do máximo';end if;
 end loop;
 update eden_private.andares_board_tokens set monster_life=p_life where room_id=p_room and token=p_token and monster_instance=p_instance;
 return public.andares_board_state(p_room);
end $$;
revoke all on function eden_private.andares_grid_total(jsonb),eden_private.andares_init_monster_life() from public,anon,authenticated;
revoke all on function public.andares_board_monster_life(uuid,text,uuid,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.andares_board_monster_life(uuid,text,uuid,jsonb,jsonb) to authenticated;
commit;
