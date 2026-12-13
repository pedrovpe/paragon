-- Andares — gerador de salas. Executar após andares-combate-supabase.sql.
-- Migração aditiva; preserva contas, fichas e tabuleiros anteriores.
begin;
create table if not exists eden_private.andares_board_arenas(
 room_id uuid primary key references eden_private.rooms(id) on delete cascade,
 walls integer[] not null, chest integer not null check(chest between 0 and 80),
 heroes integer[] not null check(cardinality(heroes)=4),
 monsters integer[] not null check(cardinality(monsters)=4),
 revision bigint not null default 1
);
alter table eden_private.andares_board_arenas enable row level security;
revoke all on eden_private.andares_board_arenas from public,anon,authenticated;
-- Distâncias em quatro direções; -1 significa inacessível.
create or replace function eden_private.andares_arena_dist(p_start integer,p_blocked integer[]) returns integer[]
language plpgsql immutable set search_path='' as $$
declare d integer[]:=array_fill(-1,array[81],array[0]); q integer[]:=array[p_start]; idx integer:=1; v integer; n integer; adjacent integer[];
begin
 if p_start=any(p_blocked) then return d;end if;
 d[p_start]:=0;
 while idx<=cardinality(q) loop
  v:=q[idx];idx:=idx+1;adjacent:=array[]::integer[];
  if v%9>0 then adjacent:=array_append(adjacent,v-1);end if;
  if v%9<8 then adjacent:=array_append(adjacent,v+1);end if;
  if v>=9 then adjacent:=array_append(adjacent,v-9);end if;
  if v<72 then adjacent:=array_append(adjacent,v+9);end if;
  foreach n in array adjacent loop
   if d[n]=-1 and not(n=any(p_blocked)) then d[n]:=d[v]+1;q:=array_append(q,n);end if;
  end loop;
 end loop;
 return d;
end $$;
-- All free floor squares must remain connected even when the chest is an obstacle.
-- Reject dead ends with fewer than two orthogonal free neighbors.
create or replace function eden_private.andares_arena_open(p_walls integer[],p_chest integer) returns boolean
language plpgsql immutable set search_path='' as $$
declare blocked integer[]:=array_append(p_walls,p_chest);d integer[]; start_pos integer; v integer; degree integer;
begin
 select n into start_pos from generate_series(0,80) n where not(n=any(blocked)) limit 1;
 d:=eden_private.andares_arena_dist(start_pos,blocked);
 for v in 0..80 loop
  if v=any(blocked) then continue;end if;
  if d[v]<0 then return false;end if;
  degree:=0;
  if v%9>0 and not((v-1)=any(blocked)) then degree:=degree+1;end if;
  if v%9<8 and not((v+1)=any(blocked)) then degree:=degree+1;end if;
  if v>=9 and not((v-9)=any(blocked)) then degree:=degree+1;end if;
  if v<72 and not((v+9)=any(blocked)) then degree:=degree+1;end if;
  if degree<2 then return false;end if;
 end loop;
 return true;
end $$;
create or replace function eden_private.andares_arena_rotate(p integer,p_turn integer) returns integer
language plpgsql immutable set search_path='' as $$
declare v integer:=p; i integer;
begin
 for i in 1..p_turn loop v:=(v%9)*9+8-v/9;end loop;
 return v;
end $$;
create or replace function public.andares_board_state(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare tokens jsonb; a jsonb;
begin
 tokens:=public.andares_board_read(p_room);
 select jsonb_build_object('walls',walls,'chest',chest,'heroes',heroes,'monsters',monsters,'revision',revision) into a from eden_private.andares_board_arenas where room_id=p_room;
 return jsonb_build_object('tokens',tokens,'arena',a);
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
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id)
 select p_room,t.token,case when left(t.token,1)='H' then hs[substring(t.token,2)::integer] else ms[substring(t.token,2)::integer] end,t.owner_id,t.character_id
 from jsonb_populate_recordset(null::eden_private.andares_board_tokens,saved) t;
 return public.andares_board_state(p_room);
end $$;
create or replace function eden_private.andares_board_spawn(p_room uuid,p_token text,p_defaults integer[]) returns integer
language plpgsql security definer set search_path='' as $$
declare a eden_private.andares_board_arenas; preferred integer; square integer; candidates integer[];
begin
 select * into a from eden_private.andares_board_arenas where room_id=p_room;
 if found then
  preferred:=case when left(p_token,1)='H' then a.heroes[substring(p_token,2)::integer] else a.monsters[substring(p_token,2)::integer] end;
  candidates:=array[preferred]||case when left(p_token,1)='H' then a.heroes else a.monsters end||array(select n from generate_series(0,80) n order by abs(n%9-preferred%9)+abs(n/9-preferred/9),n);
 else candidates:=p_defaults||array(select generate_series(0,80));end if;
 select n into square from unnest(candidates) with ordinality x(n,o)
 where (a.room_id is null or (n<>a.chest and not(n=any(a.walls))))
 and not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.pos=n)
 order by o limit 1;
 if square is null then raise exception 'Nenhuma casa livre';end if;return square;
end $$;
create or replace function public.andares_board_select(p_room uuid,p_character uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); slot text; square integer;
begin
 if eden_private.andares_board_access(p_room,true) then raise exception 'Seleção reservada ao jogador';end if;
 if not exists(select 1 from eden_private.andares_characters c where c.id=p_character and c.owner_id=u) then raise exception 'Personagem não autorizado';end if;
 perform eden_private.andares_board_clean(p_room);
 update eden_private.andares_board_tokens set character_id=p_character where room_id=p_room and owner_id=u;
 if found then return public.andares_board_state(p_room);end if;
 select 'H'||n into slot from generate_series(1,4) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem quatro heróis';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[65,67,69,71]);
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id) values(p_room,slot,square,u,p_character);
 return public.andares_board_state(p_room);
end $$;

create or replace function public.andares_board_move(p_room uuid,p_token text,p_pos integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare master boolean:=eden_private.andares_board_access(p_room,true);
begin
 perform eden_private.andares_board_clean(p_room);
 if p_pos is null or p_pos not between 0 and 80 then raise exception 'Casa inválida';end if;
 if exists(select 1 from eden_private.andares_board_arenas a where a.room_id=p_room and (p_pos=a.chest or p_pos=any(a.walls))) then raise exception 'Parede ou baú bloqueia esta casa';end if;
 if not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token=p_token and (master or t.owner_id=auth.uid())) then raise exception 'Você não pode mover este token';end if;
 if exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.pos=p_pos and t.token<>p_token) then raise exception 'Casa ocupada';end if;
 update eden_private.andares_board_tokens set pos=p_pos where room_id=p_room and token=p_token;
 return public.andares_board_state(p_room);
end $$;

create or replace function public.andares_board_monster(p_room uuid,p_token text,p_add boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare square integer;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode gerenciar monstros';end if;
 if p_token is null or p_token not in ('M1','M2','M3','M4') or p_add is null then raise exception 'Monstro inválido';end if;
 perform eden_private.andares_board_clean(p_room);
 if p_add then
  if not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token=p_token) then
   square:=eden_private.andares_board_spawn(p_room,p_token,array[11,13,15,17]);
   insert into eden_private.andares_board_tokens(room_id,token,pos) values(p_room,p_token,square);
  end if;
 else delete from eden_private.andares_board_tokens where room_id=p_room and token=p_token;
 end if;
 return public.andares_board_state(p_room);
end $$;

revoke all on function eden_private.andares_arena_dist(integer,integer[]),eden_private.andares_arena_open(integer[],integer),eden_private.andares_arena_rotate(integer,integer),eden_private.andares_board_spawn(uuid,text,integer[]) from public,anon,authenticated;
revoke all on function public.andares_board_state(uuid),public.andares_board_generate(uuid) from public,anon,authenticated;
grant execute on function public.andares_board_state(uuid),public.andares_board_generate(uuid) to authenticated;
commit;
