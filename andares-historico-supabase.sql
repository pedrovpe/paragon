begin;
create table eden_private.andares_history(
 id bigint generated always as identity primary key,
 room_id uuid not null references eden_private.rooms(id) on delete cascade,
 created timestamptz not null default clock_timestamp(),
 changed timestamptz not null default clock_timestamp(),
 roller uuid, roll_id uuid, version integer, entry jsonb not null,
 unique(room_id,roller,roll_id)
);
create index andares_history_page on eden_private.andares_history(room_id,id desc);
create index andares_history_stamp on eden_private.andares_history(room_id,changed desc,id desc);
alter table eden_private.andares_history enable row level security;
revoke all on eden_private.andares_history from public,anon,authenticated;

create function eden_private.andares_history_hit() returns trigger language plpgsql set search_path='' as $$
declare e jsonb:=new.payload;
begin
 insert into eden_private.andares_history(room_id,entry) values(new.room_id,jsonb_build_object(
 'kind',coalesce(e->>'kind','damage'),'source',e->'attacker','target',e->'target','lost',e->'lost',
 'blocked',e->'blocked','healed',e->'healed','fatal',coalesce((e->>'lost')::integer,0)>0 and eden_private.andares_grid_total(e->'after')=0));
 return new;
end $$;
revoke all on function eden_private.andares_history_hit() from public,anon,authenticated;
create trigger andares_history_hit after insert on eden_private.andares_damage_events for each row execute function eden_private.andares_history_hit();

create function public.andares_history_read(p_room uuid,p_before bigint default null)
returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not eden_private.andares_board_access(p_room,false) then raise exception 'Histórico reservado ao mestre';end if;
 return (select coalesce(jsonb_agg(h.entry||jsonb_build_object('id',h.id,'at',h.created) order by h.id desc),'[]'::jsonb)
 from (select id,created,entry from eden_private.andares_history
 where room_id=p_room and (p_before is null or id<p_before) order by id desc limit 40) h);
end $$;

create function public.andares_history_roll(p_room uuid,p_roll uuid,p_version integer,p_hero uuid,p_monster uuid,p_data jsonb)
returns boolean language plpgsql security definer set search_path='' as $$
declare
 master boolean:=eden_private.andares_board_access(p_room,false);
 actor jsonb; dice jsonb:=p_data->'dice'; removed jsonb:=coalesce(p_data->'removed','[]'::jsonb); attr text:=coalesce(p_data->>'attr','');
 bonus integer:=coalesce((p_data->>'bonus')::integer,0); buff integer:=coalesce((p_data->>'buff')::integer,0);
 guard integer:=(p_data->>'guard')::integer; points integer;
begin
 if p_roll is null or p_version is null or p_version<1 or jsonb_typeof(dice) is distinct from 'array'
 or jsonb_array_length(dice) not between 2 and 8 or exists(select from jsonb_array_elements(dice) d where d::text !~ '^[1-6]$')
 or jsonb_typeof(removed)<>'array' or jsonb_array_length(removed)+jsonb_array_length(dice)>8 or exists(select from jsonb_array_elements(removed) d where d::text !~ '^[1-6]$')
 or attr not in ('','cor','agi','ins','esp') or bonus not between -999 and 999 or buff not between -9999 and 9999
 or guard not between 1 and 999 then raise exception 'Rolagem inválida';end if;
 if p_hero is not null and eden_private.andares_actor_authorized(p_room,p_hero) then
  select jsonb_build_object('kind','hero','name',c.name,'token',t.token) into actor
  from eden_private.andares_board_tokens t join eden_private.andares_characters c on c.id=t.character_id
  where t.room_id=p_room and t.character_id=p_hero;
 elsif master and p_hero is null then
  if p_monster is null then actor:='{"kind":"master","name":"Mestre"}'::jsonb;
  else
   select jsonb_build_object('kind','monster','name',m.name,'token',t.token) into actor
   from eden_private.andares_board_tokens t join eden_private.andares_monster_catalog m on m.id=t.monster_id
   where t.room_id=p_room and t.monster_instance=p_monster;
  end if;
 end if;
 if actor is null then raise exception 'Personagem indisponível para rolagem';end if;
 select sum(n::integer) into points from jsonb_array_elements_text(dice) n;
 insert into eden_private.andares_history as h(room_id,roller,roll_id,version,entry)
 values(p_room,auth.uid(),p_roll,p_version,jsonb_build_object('kind','roll','source',actor,
 'title',left(p_data->>'title',100),'dice',dice,'removed',removed,'attr',attr,'bonus',bonus,'buff',buff,'guard',guard,'total',points+bonus+buff))
 on conflict(room_id,roller,roll_id) do update set version=excluded.version,entry=excluded.entry,changed=clock_timestamp()
 where h.version<excluded.version;
 return true;
end $$;
revoke all on function public.andares_history_read(uuid,bigint),public.andares_history_roll(uuid,uuid,integer,uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.andares_history_read(uuid,bigint),public.andares_history_roll(uuid,uuid,integer,uuid,uuid,jsonb) to authenticated;
CREATE OR REPLACE FUNCTION public.andares_board_state(p_room uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare tokens jsonb; a jsonb; events jsonb;
begin
 tokens:=public.andares_board_read(p_room);
 select jsonb_build_object('walls',ar.walls,'chest',case when c.carrier_id is not null then -1 else coalesce(c.ground_pos,ar.chest) end,'chest_carrier',c.carrier_id,'heroes',ar.heroes,'monsters',ar.monsters,'revision',ar.revision) into a
 from eden_private.andares_board_arenas ar left join eden_private.andares_board_chests c on c.room_id=ar.room_id and c.arena_revision=ar.revision where ar.room_id=p_room;
 select coalesce(jsonb_agg(jsonb_build_object('id',e.id,'at',e.created_at)||e.payload order by e.id),'[]'::jsonb) into events
 from (select id,created_at,payload from eden_private.andares_damage_events where room_id=p_room and arena_revision is not distinct from (a->>'revision') and created_at>clock_timestamp()-interval '45 seconds' order by id desc limit 40) e;
 return (case when eden_private.andares_board_access(p_room,false) then
 jsonb_build_object('historyStamp',coalesce((select changed::text||'/'||id::text from eden_private.andares_history where room_id=p_room order by changed desc,id desc limit 1),'empty'))
 else '{}'::jsonb end) || jsonb_build_object('cameras',case when eden_private.andares_board_access(p_room,false) then
 (select coalesce(jsonb_agg(jsonb_build_object('token',k.token,'pos',k.pos,'character_id',c.id,'class_id',c.class_id,'name',c.name) order by k.token),'[]'::jsonb)
 from eden_private.andares_cameras k join eden_private.andares_characters c on c.id=k.character_id
 join public.eden_health_presence p on p.owner_id=k.owner_id and p.room_id=k.room_id where k.room_id=p_room)
 else '[]'::jsonb end,'damage_events',events,'tokens',tokens,'arena',a,'initiative',eden_private.andares_initiative_order(p_room,tokens),'buffs',eden_private.andares_buffs_read(p_room));
end $function$;
notify pgrst,'reload schema';
commit;
