-- Andares — iniciativa automática por AGI ao gerar uma nova sala.
-- Executar após andares-iniciativa-supabase.sql.
begin;
alter table eden_private.andares_monster_catalog add column if not exists agi integer not null default 0;
update eden_private.andares_monster_catalog m set agi=v.agi from (values
 ('slime',0),
 ('goblin-comum',2),
 ('esqueleto-guerreiro',1),
 ('rato-ocultista',1),
 ('morcegos',2),
 ('aranha-filhote',1),
 ('diabrete',2),
 ('fungo-viscoso',0),
 ('lobo-cinzento',2),
 ('marionete-quebrada',1)
) v(id,agi) where m.id=v.id;

-- Roll only within an equal-AGI group. Keep the order of different scores,
-- and repeat the 2D6 + AGI roll only for participants still tied.
create or replace function eden_private.andares_initiative_tiebreak(p_keys text[],p_agi integer,p_depth integer default 0) returns text[]
language plpgsql volatile set search_path='' as $$
declare g record; result text[]:=array[]::text[];
begin
 if coalesce(cardinality(p_keys),0)<=1 then return coalesce(p_keys,array[]::text[]);end if;
 -- Defensive termination for an extraordinarily unlikely sequence of 32 equal rolls.
 if p_depth>=32 then return array(select k from unnest(p_keys) k order by random());end if;
 for g in
  select score,array_agg(k order by k) as keys
  from (select k,2+floor(random()*6)::integer+floor(random()*6)::integer+p_agi as score
        from unnest(p_keys) k) rolls
  group by score order by score desc
 loop
  if cardinality(g.keys)=1 then result:=result||g.keys;
  else result:=result||eden_private.andares_initiative_tiebreak(g.keys,p_agi,p_depth+1);end if;
 end loop;
 return result;
end $$;

-- Run within the generator's existing room lock and transaction, after spawning.
-- Never recalculate on refresh, movement, healing, or manual reorder.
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
    and exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id)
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
revoke all on function eden_private.andares_initiative_tiebreak(text[],integer,integer),eden_private.andares_reset_initiative(uuid) from public,anon,authenticated;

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
 perform eden_private.andares_reset_initiative(p_room);
 return public.andares_board_state(p_room);
end $$;
commit;
