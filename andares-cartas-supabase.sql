begin;
create table eden_private.andares_card_rounds (
 room_id uuid primary key references eden_private.rooms(id) on delete cascade,
 round_id uuid not null default gen_random_uuid(),
 attempt integer not null default 1,
 faces text[] not null,
 votes jsonb not null default '{}'::jsonb,
 starts timestamptz not null,
 winner integer,
 revealed timestamptz,
 check(cardinality(faces)=3 and winner between 1 and 3)
);
alter table eden_private.andares_card_rounds enable row level security;
revoke all on eden_private.andares_card_rounds from public,anon,authenticated;

create function public.andares_cards(p_room uuid,p_action text default 'read',p_round uuid default null,p_choice integer default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 m boolean:=eden_private.andares_board_access(p_room,false);
 u uuid:=auth.uid();
 r eden_private.andares_card_rounds;
 ts timestamptz;
 counts integer[];
 best integer;
 eligible boolean;
 voters integer;
 cast_count integer;
begin
 if p_action in ('start','cancel') and not m then raise exception 'Somente o mestre controla a votação';end if;
 if p_action='start' then
  perform eden_private.andares_board_access(p_room,true);
  insert into eden_private.andares_card_rounds(room_id,faces,starts)
  values(p_room,array(select f from unnest(array['chest','combat','rest']) f order by random()),clock_timestamp()+interval '2 seconds')
  on conflict(room_id) do update set round_id=excluded.round_id,faces=excluded.faces,starts=excluded.starts,
    votes='{}',attempt=1,winner=null,revealed=null
    where andares_card_rounds.revealed<=clock_timestamp()-interval '7 seconds';
 end if;
 if p_action='cancel' then
  delete from eden_private.andares_card_rounds where room_id=p_room and round_id=p_round and winner is null;
 end if;
 select * into r from eden_private.andares_card_rounds where room_id=p_room
  and (revealed is null or revealed>clock_timestamp()-interval '7 seconds') for update;
 if not found then return jsonb_build_object('active',false);end if;
 ts:=clock_timestamp();
 eligible:=not m and not exists(select from eden_private.andares_cameras where room_id=p_room and owner_id=u);
 if r.winner is null then
  if p_action='vote' and p_round=r.round_id and ts>=r.starts and ts<r.starts+interval '12 seconds' then
   if not eligible then raise exception 'Somente os jogadores podem votar';end if;
   if p_choice is null or p_choice not between 1 and 3 then raise exception 'Carta inválida';end if;
   update eden_private.andares_card_rounds set votes=jsonb_set(votes,array[u::text],to_jsonb(p_choice)) where room_id=p_room returning * into r;
  end if;
  -- Count each current voter once, after recording the vote under the round lock.
  select count(*),count(v.choice),
    array[count(*) filter(where v.choice='1'),count(*) filter(where v.choice='2'),count(*) filter(where v.choice='3')]::integer[]
  into voters,cast_count,counts
  from (
   select distinct p.owner_id,r.votes->>p.owner_id::text as choice
   from public.eden_health_presence p join eden_private.rooms rm on rm.id=p.room_id
   where p.room_id=p_room and p.owner_id<>rm.master_id
    and not exists(select from eden_private.andares_cameras k where k.room_id=p_room and k.owner_id=p.owner_id)
  ) v;
  if ts>=r.starts+interval '12 seconds' or (voters>0 and cast_count=voters) then
   best:=greatest(counts[1],counts[2],counts[3]);
   if cardinality(array_positions(counts,best))>1 then
    update eden_private.andares_card_rounds set round_id=gen_random_uuid(),attempt=attempt+1,
     faces=array(select f from unnest(array['chest','combat','rest']) f order by random()),
     votes='{}',starts=ts+interval '2.4 seconds' where room_id=p_room returning * into r;
   else
    update eden_private.andares_card_rounds set winner=array_position(counts,best),revealed=ts
     where room_id=p_room returning * into r;
   end if;
  end if;
 end if;
 return jsonb_build_object('active',true,'round',r.round_id,'attempt',r.attempt,'canVote',eligible,
 'mine',case when eligible then r.votes->(u::text) end,
 'remaining',ceil(extract(epoch from (r.starts+interval '12 seconds'-ts))*1000),
 'winner',r.winner,'face',r.faces[r.winner],
 'revealLeft',ceil(extract(epoch from (r.revealed+interval '7 seconds'-ts))*1000));
end $$;
revoke all on function public.andares_cards(uuid,text,uuid,integer) from public,anon,authenticated;
grant execute on function public.andares_cards(uuid,text,uuid,integer) to authenticated;
notify pgrst,'reload schema';
commit;
