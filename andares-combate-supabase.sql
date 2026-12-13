-- Andares: shared 9x9 combat board. Run after andares-online-supabase.sql.
begin;
create table if not exists eden_private.andares_board_tokens(
 room_id uuid not null references eden_private.rooms(id) on delete cascade,
 token text not null check(token in ('H1','H2','H3','H4','M1','M2','M3','M4')),
 pos integer not null check(pos between 0 and 80),
 owner_id uuid references auth.users(id) on delete cascade,
 character_id uuid references eden_private.andares_characters(id) on delete cascade,
 primary key(room_id,token),unique(room_id,pos),unique(room_id,owner_id),
 check((left(token,1)='H' and owner_id is not null and character_id is not null) or (left(token,1)='M' and owner_id is null and character_id is null))
);
alter table eden_private.andares_board_tokens enable row level security;
revoke all on eden_private.andares_board_tokens from public,anon,authenticated;
-- Serialize every write per room. Authorize with actual authenticated membership.
create or replace function eden_private.andares_board_access(p_room uuid,p_write boolean default false) returns boolean
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); m uuid;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_write then
  select master_id into m from eden_private.rooms where id=p_room and world_id='andares-board-game' and expires_at>now() for update;
 else
  select master_id into m from eden_private.rooms where id=p_room and world_id='andares-board-game' and expires_at>now();
 end if;
 if not found then raise exception 'Sala indisponível'; end if;
 if m is distinct from u and not exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=u) then raise exception 'Entre na sala primeiro';end if;
 return m=u;
end $$;
create or replace function eden_private.andares_board_clean(p_room uuid) returns void
language sql security definer set search_path='' as $$
 delete from eden_private.andares_board_tokens t where t.room_id=p_room and t.owner_id is not null and not exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id);
$$;
create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 perform eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'character_id',t.character_id,'class_id',c.class_id,'name',coalesce(c.name,t.token)) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 where t.room_id=p_room and (t.owner_id is null or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $$;
create or replace function public.andares_board_select(p_room uuid,p_character uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); slot text; square integer;
begin
 if eden_private.andares_board_access(p_room,true) then raise exception 'Seleção reservada ao jogador';end if;
 if not exists(select 1 from eden_private.andares_characters c where c.id=p_character and c.owner_id=u) then raise exception 'Personagem não autorizado';end if;
 perform eden_private.andares_board_clean(p_room);
 update eden_private.andares_board_tokens set character_id=p_character where room_id=p_room and owner_id=u;
 if found then return public.andares_board_read(p_room);end if;
 select 'H'||n into slot from generate_series(1,4) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem quatro heróis';end if;
 select n into square from unnest(array[65,67,69,71]||array(select generate_series(0,80))) with ordinality a(n,ord) where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.pos=n) order by ord limit 1;
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id) values(p_room,slot,square,u,p_character);
 return public.andares_board_read(p_room);
end $$;
create or replace function public.andares_board_move(p_room uuid,p_token text,p_pos integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare master boolean:=eden_private.andares_board_access(p_room,true);
begin
 perform eden_private.andares_board_clean(p_room);
 if p_pos is null or p_pos not between 0 and 80 then raise exception 'Casa inválida';end if;
 if not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token=p_token and (master or t.owner_id=auth.uid())) then raise exception 'Você não pode mover este token';end if;
 if exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.pos=p_pos and t.token<>p_token) then raise exception 'Casa ocupada';end if;
 update eden_private.andares_board_tokens set pos=p_pos where room_id=p_room and token=p_token;
 return public.andares_board_read(p_room);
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
   select n into square from unnest(array[11,13,15,17]||array(select generate_series(0,80))) with ordinality a(n,ord) where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.pos=n) order by ord limit 1;
   insert into eden_private.andares_board_tokens(room_id,token,pos) values(p_room,p_token,square);
  end if;
 else delete from eden_private.andares_board_tokens where room_id=p_room and token=p_token;
 end if;
 return public.andares_board_read(p_room);
end $$;
revoke all on function eden_private.andares_board_access(uuid,boolean),eden_private.andares_board_clean(uuid) from public,anon,authenticated;
revoke all on function public.andares_board_read(uuid),public.andares_board_select(uuid,uuid),public.andares_board_move(uuid,text,integer),public.andares_board_monster(uuid,text,boolean) from public,anon,authenticated;
grant execute on function public.andares_board_read(uuid),public.andares_board_select(uuid,uuid),public.andares_board_move(uuid,text,integer),public.andares_board_monster(uuid,text,boolean) to authenticated;
commit;
