-- Andares: ordem de iniciativa compartilhada, igual ao Jardim do Éden.
-- Executar após andares-ataques-mestre-supabase.sql.
begin;
create table if not exists eden_private.andares_initiative(
 room_id uuid primary key references eden_private.rooms(id) on delete cascade,
 participant_keys text[] not null default array[]::text[]
);
alter table eden_private.andares_initiative enable row level security;
revoke all on eden_private.andares_initiative from public,anon,authenticated;

-- Stable participant IDs prevent a newly spawned monster from inheriting a removed one's position.
-- Reconcile existing participants, then append newcomers (monsters first, like Eden).
create or replace function eden_private.andares_initiative_order(p_room uuid,p_tokens jsonb) returns jsonb
language sql stable set search_path='' as $$
 with roster as (
  select case when v->>'kind'='hero' then 'player' else 'monster' end as kind,
   case when v->>'kind'='hero' then v->>'character_id' else v->>'monster_instance' end as id,
   coalesce(v->>'name',v->>'token') as name, v->>'token' as token
  from jsonb_array_elements(p_tokens) v
  where (v->>'kind'='hero' and v->>'character_id' is not null)
     or (v->>'kind'='monster' and v->>'monster_instance' is not null)
 ), ordered as (
  select r.*, array_position(i.participant_keys,r.kind||':'||r.id) as old_pos
  from roster r left join eden_private.andares_initiative i on i.room_id=p_room
 )
 select coalesce(jsonb_agg(jsonb_build_object('kind',kind,'id',id,'name',name)
 order by old_pos nulls last,case when kind='monster' then 0 else 1 end,token),'[]'::jsonb)
 from ordered
$$;
revoke all on function eden_private.andares_initiative_order(uuid,jsonb) from public,anon,authenticated;

-- All existing board RPCs keep returning the same token/arena payload, plus initiative.
create or replace function public.andares_board_state(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare tokens jsonb; a jsonb;
begin
 tokens:=public.andares_board_read(p_room);
 select jsonb_build_object('walls',walls,'chest',chest,'heroes',heroes,'monsters',monsters,'revision',revision) into a from eden_private.andares_board_arenas where room_id=p_room;
 return jsonb_build_object('tokens',tokens,'arena',a,'initiative',eden_private.andares_initiative_order(p_room,tokens));
end $$;

-- Only the master may reorder, and only current participants may appear exactly once.
create or replace function public.andares_initiative_set(p_room uuid,p_order jsonb,p_expected jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare snapshot jsonb; current_keys text[]; requested_keys text[]; expected_keys text[];
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode alterar a iniciativa';end if;
 if jsonb_typeof(p_order) is distinct from 'array' or jsonb_typeof(p_expected) is distinct from 'array' then raise exception 'Ordem inválida';end if;
 if jsonb_array_length(p_order)>8 or jsonb_array_length(p_expected)>8 then raise exception 'Ordem inválida';end if;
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
end $$;
revoke all on function public.andares_initiative_set(uuid,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.andares_initiative_set(uuid,jsonb,jsonb) to authenticated;
commit;
