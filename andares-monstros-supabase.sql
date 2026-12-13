-- Andares: catálogo de monstros e geração de encontros.
-- Executar depois de andares-gerador-supabase.sql. Não reexecutar os arquivos anteriores depois deste.
begin;
create table if not exists eden_private.andares_monster_catalog(
 id text primary key, name text not null, level integer not null check(level between 1 and 5)
);
alter table eden_private.andares_monster_catalog enable row level security;
revoke all on eden_private.andares_monster_catalog from public,anon,authenticated;
insert into eden_private.andares_monster_catalog(id,name,level) values
 ('slime','Slime',1),
 ('goblin-comum','Goblin Comum',1),
 ('esqueleto-guerreiro','Esqueleto Guerreiro',1),
 ('rato-ocultista','Rato Ocultista',1),
 ('morcegos','Morcegos',1),
 ('aranha-filhote','Aranha Filhote',1),
 ('diabrete','Diabrete',1),
 ('fungo-viscoso','Fungo Viscoso',1),
 ('lobo-cinzento','Lobo Cinzento',1),
 ('marionete-quebrada','Marionete Quebrada',1)
on conflict(id) do update set name=excluded.name,level=excluded.level;
alter table eden_private.andares_board_tokens add column if not exists monster_id text references eden_private.andares_monster_catalog(id);
-- Existing anonymous monster tokens remain removable. Hero tokens cannot carry a monster ID.
do $$ begin
 if not exists(select 1 from pg_constraint where conname='andares_board_monster_kind_check' and conrelid='eden_private.andares_board_tokens'::regclass) then
  alter table eden_private.andares_board_tokens add constraint andares_board_monster_kind_check check(monster_id is null or left(token,1)='M');
 end if;
end $$;
create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 perform eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token)) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $$;
-- Reserve a free M1-M4 slot atomically; repeated species are allowed.
create or replace function public.andares_board_add_monster(p_room uuid,p_monster text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare slot text; square integer;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode adicionar monstros';end if;
 if not exists(select 1 from eden_private.andares_monster_catalog where id=p_monster) then raise exception 'Monstro desconhecido';end if;
 perform eden_private.andares_board_clean(p_room);
 select 'M'||n into slot from generate_series(1,4) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='M'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem quatro monstros';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[11,13,15,17]);
 insert into eden_private.andares_board_tokens(room_id,token,pos,monster_id) values(p_room,slot,square,p_monster);
 return public.andares_board_state(p_room);
end $$;
-- One atomic operation: keep the existing arena algorithm and actual hero tokens,
-- replace the encounter with 1–4 randomly selected level-1 monsters.
-- Count 0 requests a random count; 1–4 requests an explicit count.
create or replace function public.andares_board_generate_encounter(p_room uuid,p_count integer default 0) returns jsonb
language plpgsql security definer set search_path='' as $$
declare a eden_private.andares_board_arenas; n integer; i integer; species text;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode gerar salas';end if;
 if p_count is null or p_count not between 0 and 4 then raise exception 'Quantidade inválida';end if;
 if not exists(select 1 from eden_private.andares_monster_catalog where level=1) then raise exception 'Bestiário de nível 1 vazio';end if;
 -- Same transaction and room row lock as the existing arena generator.
 perform public.andares_board_generate(p_room);
 select * into strict a from eden_private.andares_board_arenas where room_id=p_room;
 delete from eden_private.andares_board_tokens where room_id=p_room and left(token,1)='M';
 n:=case when p_count=0 then 1+floor(random()*4)::integer else p_count end;
 for i in 1..n loop
  select id into species from eden_private.andares_monster_catalog where level=1 order by random() limit 1;
  insert into eden_private.andares_board_tokens(room_id,token,pos,monster_id) values(p_room,'M'||i,a.monsters[i],species);
 end loop;
 return public.andares_board_state(p_room);
end $$;
revoke all on function public.andares_board_add_monster(uuid,text),public.andares_board_generate_encounter(uuid,integer) from public,anon,authenticated;
grant execute on function public.andares_board_add_monster(uuid,text),public.andares_board_generate_encounter(uuid,integer) to authenticated;
commit;
