-- ANDARES — baú compartilhado do combate: coleta, queda e reset por arena.
-- Estado privado, isolado de inventários e recompensas. A posição original da arena
-- continua sendo usada pelo gerador; o baú efetivo pertence à revisão atual.
begin;
create table if not exists eden_private.andares_board_chests (
 room_id uuid primary key references eden_private.andares_board_arenas(room_id) on delete cascade,
 arena_revision bigint not null,
 ground_pos integer check(ground_pos between 0 and 80),
 carrier_id uuid,
 check ((ground_pos is null) <> (carrier_id is null))
);
alter table eden_private.andares_board_chests enable row level security;
revoke all on eden_private.andares_board_chests from public,anon,authenticated;
insert into eden_private.andares_board_chests(room_id,arena_revision,ground_pos)
 select room_id,revision,chest from eden_private.andares_board_arenas
 on conflict(room_id) do nothing;

-- Run after the existing arena-buff release trigger. Every generated room gets
-- its own new chest, no matter which token carried the previous chest.
create or replace function eden_private.andares_chest_reset() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if tg_op='INSERT' or new.revision is distinct from old.revision then
  insert into eden_private.andares_board_chests(room_id,arena_revision,ground_pos,carrier_id)
   values(new.room_id,new.revision,new.chest,null)
   on conflict(room_id) do update set arena_revision=excluded.arena_revision,ground_pos=excluded.ground_pos,carrier_id=null;
 end if;
 return new;
end $$;
drop trigger if exists zz_andares_chest_reset on eden_private.andares_board_arenas;
create trigger zz_andares_chest_reset after insert or update of revision on eden_private.andares_board_arenas
 for each row execute function eden_private.andares_chest_reset();

-- A throw uses the nearest available ring by Manhattan distance, with random
-- choice between ties: orthogonal neighbors first, then further free positions.
-- No wall, occupied token, or off-board position is a legal landing spot.
create or replace function eden_private.andares_chest_landing(p_room uuid,p_origin integer) returns integer
language sql volatile set search_path='' as $$
 select n from generate_series(0,80) n
 join eden_private.andares_board_arenas a on a.room_id=p_room
 where n<>p_origin and not(n=any(a.walls))
  and not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.pos=n)
 order by abs(n%9-p_origin%9)+abs(n/9-p_origin/9),random() limit 1;
$$;
create or replace function eden_private.andares_chest_drop(p_room uuid,p_carrier uuid,p_origin integer) returns void
language plpgsql security definer set search_path='' as $$
declare landing integer;
begin
 -- The conditional row lock makes retries and simultaneous events idempotent.
 perform 1 from eden_private.andares_board_chests c where c.room_id=p_room and c.carrier_id=p_carrier for update;
 if not found then return;end if;
 landing:=eden_private.andares_chest_landing(p_room,p_origin);
 -- A normally generated 9x9 arena always has available floor. In a fully
 -- occupied/corrupted custom board preserve the chest at the former holder.
 update eden_private.andares_board_chests set ground_pos=coalesce(landing,p_origin),carrier_id=null
 where room_id=p_room and carrier_id=p_carrier;
end $$;

-- Trap every health update, including edits on the character sheet, monster
-- attacks and allied bots (only red/max-life grid, not temporary blue shield).
create or replace function eden_private.andares_chest_on_defeat() returns trigger
language plpgsql security definer set search_path='' as $$
declare t record;
begin
 if new.state->'life' is not distinct from old.state->'life' or eden_private.andares_grid_total(new.state->'life')>0 then return new;end if;
 for t in select c.room_id,b.pos from eden_private.andares_board_chests c
  join eden_private.andares_board_tokens b on b.room_id=c.room_id and b.character_id=new.id
  where c.carrier_id=new.id order by c.room_id
 loop
  perform eden_private.andares_chest_drop(t.room_id,new.id,t.pos);
 end loop;
 return new;
end $$;
drop trigger if exists andares_chest_on_defeat on eden_private.andares_characters;
create trigger andares_chest_on_defeat after update of state on eden_private.andares_characters
 for each row execute function eden_private.andares_chest_on_defeat();

-- A player leaving, changing characters, or a deleted bot cannot strand the
-- chest on a token no longer present. Arena generation resets before removals.
create or replace function eden_private.andares_chest_on_token_exit() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if old.character_id is not null and (tg_op='DELETE' or new.character_id is distinct from old.character_id) then
  perform eden_private.andares_chest_drop(old.room_id,old.character_id,old.pos);
 end if;
 if tg_op='DELETE' then return old;end if;return new;
end $$;
drop trigger if exists andares_chest_on_token_exit on eden_private.andares_board_tokens;
create trigger andares_chest_on_token_exit before delete or update of character_id on eden_private.andares_board_tokens
 for each row execute function eden_private.andares_chest_on_token_exit();

-- Keep the existing shared board payload; -1 is a backward-compatible hidden
-- chest coordinate while carried (old clients expect an integer coordinate).
create or replace function public.andares_board_state(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare tokens jsonb; a jsonb;
begin
 tokens:=public.andares_board_read(p_room);
 select jsonb_build_object('walls',ar.walls,'chest',case when c.carrier_id is not null then -1 else coalesce(c.ground_pos,ar.chest) end,'chest_carrier',c.carrier_id,'heroes',ar.heroes,'monsters',ar.monsters,'revision',ar.revision) into a
 from eden_private.andares_board_arenas ar left join eden_private.andares_board_chests c on c.room_id=ar.room_id and c.arena_revision=ar.revision where ar.room_id=p_room;
 return jsonb_build_object('tokens',tokens,'arena',a,'initiative',eden_private.andares_initiative_order(p_room,tokens),'buffs',eden_private.andares_buffs_read(p_room));
end $$;

-- Spawning uses the current ground position, not the old arena seed.
create or replace function eden_private.andares_board_spawn(p_room uuid,p_token text,p_defaults integer[]) returns integer
language plpgsql security definer set search_path='' as $$
declare a eden_private.andares_board_arenas; preferred integer; square integer; candidates integer[]; chest_pos integer;
begin
 select * into a from eden_private.andares_board_arenas where room_id=p_room;
 if found then
  select ground_pos into chest_pos from eden_private.andares_board_chests where room_id=p_room and arena_revision=a.revision for update;
  if not found then chest_pos:=a.chest;end if;
  preferred:=case when left(p_token,1)='H' then a.heroes[substring(p_token,2)::integer] else a.monsters[substring(p_token,2)::integer] end;
  candidates:=array[preferred]||case when left(p_token,1)='H' then a.heroes else a.monsters end||array(select n from generate_series(0,80) n order by abs(n%9-preferred%9)+abs(n/9-preferred/9),n);
 else candidates:=p_defaults||array(select generate_series(0,80));end if;
 select n into square from unnest(candidates) with ordinality x(n,o)
 where (a.room_id is null or (n is distinct from chest_pos and not(n=any(a.walls))))
 and not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.pos=n)
 order by o limit 1;
 if square is null then raise exception 'Nenhuma casa livre';end if;return square;
end $$;

-- Retain server-validated movement, permissions, room lock, movement bonus,
-- occupied cells and path solver. A living hero may finish on the chest.
create or replace function public.andares_board_move(p_room uuid,p_token text,p_pos integer) returns jsonb
language plpgsql security definer set search_path='' as $$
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
  select m.movement into base_monster_move from eden_private.andares_monster_catalog m where m.id=selected_token.monster_id;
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
end $$;
revoke all on function eden_private.andares_chest_reset(),eden_private.andares_chest_landing(uuid,integer),eden_private.andares_chest_drop(uuid,uuid,integer),eden_private.andares_chest_on_defeat(),eden_private.andares_chest_on_token_exit() from public,anon,authenticated;
notify pgrst,'reload schema';
commit;
