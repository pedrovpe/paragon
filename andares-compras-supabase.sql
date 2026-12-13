-- Andares: compra de armas por Essências, com registro de propriedade e reposição de espaços.
-- Execute após andares-armas-supabase.sql. Não apaga saldos, baralhos nem compras existentes.
begin;
alter table eden_private.andares_weapons add column if not exists sold integer[] not null default array[]::integer[];
-- A restrição original exigia exatamente 6 cartas ainda disponíveis. Inclua as vendidas.
do $shop_migration$
declare r record;
begin
 for r in select conname from pg_constraint
  where conrelid='eden_private.andares_weapons'::regclass and contype='c'
   and pg_get_constraintdef(oid) like '%cardinality(deck)%'
   and pg_get_constraintdef(oid) not like '%cardinality(sold)%'
 loop
  execute format('alter table eden_private.andares_weapons drop constraint %I',r.conname);
 end loop;
 if not exists(select 1 from pg_constraint where conrelid='eden_private.andares_weapons'::regclass and conname='andares_weapons_total_with_sold') then
  alter table eden_private.andares_weapons add constraint andares_weapons_total_with_sold
   check(cardinality(deck)+cardinality(discard)+cardinality(array_remove(slots,0))+cardinality(sold)=6);
 end if;
end $shop_migration$;
create table if not exists eden_private.andares_shop_purchases(
 room_id uuid not null references eden_private.rooms(id) on delete cascade,
 category text not null check(category='weapons'),
 card_id integer not null check(card_id between 1 and 6),
 buyer_id uuid not null,
 buyer_class text not null,
 buyer_name text not null,
 buyer_owner uuid not null,
 price integer not null check(price>0),
 purchased_at timestamptz not null default now(),
 primary key(room_id,category,card_id)
);
-- A compra continua registrada se um bot for removido. Inventário visual será desenvolvido depois.
alter table eden_private.andares_shop_purchases enable row level security;
revoke all on eden_private.andares_shop_purchases from public,anon,authenticated;
create or replace function eden_private.andares_shop_essences(s jsonb) returns integer
language sql immutable set search_path='' as $essences$
 select case when jsonb_typeof(s->'essences')='number' and (s->>'essences') ~ '^[0-9]{1,9}$'
 then (s->>'essences')::integer else 0 end
$essences$;
create or replace function eden_private.andares_shop_buyers(p_room uuid) returns jsonb
language sql stable security definer set search_path='' as $buyers$
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.name,'token',t.token,'balance',eden_private.andares_shop_essences(c.state),'bot',t.is_bot) order by t.token),'[]'::jsonb)
 from eden_private.andares_board_tokens t
 join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id
 where t.room_id=p_room and eden_private.andares_actor_authorized(p_room,c.id)
$buyers$;
revoke all on function eden_private.andares_shop_essences(jsonb),eden_private.andares_shop_buyers(uuid) from public,anon,authenticated;
create or replace function public.andares_weapons_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $shop_read$
declare master boolean; s eden_private.andares_weapons;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select * into s from eden_private.andares_weapons where room_id=p_room;
 if not found then
  s.deck:=array[1,2,3,4,5,6];s.slots:=array[0,0,0,0];s.discard:=array[]::integer[];s.revision:=0;s.deal_sequence:=0;s.sold:=array[]::integer[];
 end if;
 return jsonb_build_object('slots',s.slots,'count',cardinality(s.deck),'discard_count',cardinality(s.discard),'revision',s.revision,'deal_sequence',s.deal_sequence,'last_action',s.last_action,'sold_count',cardinality(s.sold),'buyers',eden_private.andares_shop_buyers(p_room),'deck',case when master then to_jsonb(s.deck) else null end);
end $shop_read$;
create or replace function public.andares_weapons_action(p_room uuid,p_action text,p_expected bigint) returns jsonb
language plpgsql security definer set search_path='' as $shop_action$
declare s eden_private.andares_weapons; i integer; gaps integer;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre controla o baralho de armas';end if;
 if p_action is null or p_action not in ('shuffle','deal','store') then raise exception 'Ação inválida';end if;
 insert into eden_private.andares_weapons(room_id) values(p_room) on conflict(room_id) do nothing;
 select * into strict s from eden_private.andares_weapons where room_id=p_room for update;
 if s.revision is distinct from p_expected then raise exception 'O baralho de armas mudou. Confira o baralho atualizado.';end if;
 if p_action='store' then
  -- Return displayed cards to the bottom, in slot order. Do not touch the discard.
  if cardinality(array_remove(s.slots,0))=0 then return public.andares_weapons_read(p_room);end if;
  s.deck:=s.deck||array_remove(s.slots,0);
  s.slots:=array[0,0,0,0];
 elsif p_action='shuffle' then
  if cardinality(s.deck)<2 then return public.andares_weapons_read(p_room);end if;
  select coalesce(array_agg(card_id order by random()),array[]::integer[]) into s.deck from unnest(s.deck) card_id;
 else
  -- Fill empty slots only. Never move displayed or sold cards.
  gaps:=cardinality(array_positions(s.slots,0));
  if gaps=0 or cardinality(s.deck)+cardinality(s.discard)=0 then return public.andares_weapons_read(p_room);end if;
  if cardinality(s.deck)<gaps and cardinality(s.discard)>0 then
   select s.deck||coalesce(array_agg(card_id order by random()),array[]::integer[]) into s.deck from unnest(s.discard) card_id;
   s.discard:=array[]::integer[];
  end if;
  for i in 1..4 loop
   exit when cardinality(s.deck)=0;
   if s.slots[i]=0 then
    s.slots[i]:=s.deck[1];
    s.deck:=coalesce(s.deck[2:cardinality(s.deck)],array[]::integer[]);
   end if;
  end loop;
  s.deal_sequence:=s.deal_sequence+1;
 end if;
 update eden_private.andares_weapons sh set deck=s.deck,slots=s.slots,discard=s.discard,revision=s.revision+1,deal_sequence=s.deal_sequence,last_action=p_action where sh.room_id=p_room;
 return public.andares_weapons_read(p_room);
end $shop_action$;
create or replace function public.andares_shop_action(p_room uuid,p_action text,p_expected bigint) returns jsonb
language plpgsql security definer set search_path='' as $shop_action$
declare s eden_private.andares_shop; i integer; gaps integer;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre controla a loja';end if;
 if p_action is null or p_action not in ('shuffle','deal','store') then raise exception 'Ação inválida';end if;
 insert into eden_private.andares_shop(room_id) values(p_room) on conflict(room_id) do nothing;
 select * into strict s from eden_private.andares_shop where room_id=p_room for update;
 if s.revision is distinct from p_expected then raise exception 'A loja mudou. Confira o baralho atualizado.';end if;
 if p_action='store' then
  -- Return displayed cards to the bottom, in slot order. Do not touch the discard.
  if cardinality(array_remove(s.slots,0))=0 then return public.andares_shop_read(p_room);end if;
  s.deck:=s.deck||array_remove(s.slots,0);
  s.slots:=array[0,0,0,0];
 elsif p_action='shuffle' then
  if cardinality(s.deck)<2 then return public.andares_shop_read(p_room);end if;
  select coalesce(array_agg(card_id order by random()),array[]::integer[]) into s.deck from unnest(s.deck) card_id;
 else
  -- Fill empty slots only. Never move displayed or sold cards.
  gaps:=cardinality(array_positions(s.slots,0));
  if gaps=0 or cardinality(s.deck)+cardinality(s.discard)=0 then return public.andares_shop_read(p_room);end if;
  if cardinality(s.deck)<gaps and cardinality(s.discard)>0 then
   select s.deck||coalesce(array_agg(card_id order by random()),array[]::integer[]) into s.deck from unnest(s.discard) card_id;
   s.discard:=array[]::integer[];
  end if;
  for i in 1..4 loop
   exit when cardinality(s.deck)=0;
   if s.slots[i]=0 then
    s.slots[i]:=s.deck[1];
    s.deck:=coalesce(s.deck[2:cardinality(s.deck)],array[]::integer[]);
   end if;
  end loop;
  s.deal_sequence:=s.deal_sequence+1;
 end if;
 update eden_private.andares_shop sh set deck=s.deck,slots=s.slots,discard=s.discard,revision=s.revision+1,deal_sequence=s.deal_sequence,last_action=p_action where sh.room_id=p_room;
 return public.andares_shop_read(p_room);
end $shop_action$;
create or replace function public.andares_weapons_buy(p_room uuid,p_character uuid,p_slot integer,p_card integer,p_expected bigint) returns jsonb
language plpgsql security definer set search_path='' as $buy$
declare s eden_private.andares_weapons; c eden_private.andares_characters; cost integer; balance integer;
begin
 -- Shared room lock serializes all shop actions and combat/bot changes.
 perform eden_private.andares_board_access(p_room,true);
 if p_slot is null or p_slot not between 1 and 4 or p_card is null then raise exception 'Carta inválida';end if;
 cost:=case p_card when 1 then 38 when 2 then 32 when 3 then 35 when 4 then 40 when 5 then 39 when 6 then 42 else null end;
 if cost is null then raise exception 'Carta sem preço válido';end if;
 if not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado nesta sala';end if;
 select * into s from eden_private.andares_weapons where room_id=p_room for update;
 if not found then raise exception 'A carta não está disponível';end if;
 if s.slots[p_slot] is distinct from p_card or p_card=any(s.sold) then raise exception 'Esta carta não está mais disponível';end if;
 if s.revision is distinct from p_expected then raise exception 'A loja mudou. Confira a carta e tente novamente.';end if;
 select * into c from eden_private.andares_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem não autorizado';end if;
 balance:=eden_private.andares_shop_essences(c.state);
 if balance<cost then raise exception 'Essências insuficientes';end if;
 insert into eden_private.andares_shop_purchases(room_id,category,card_id,buyer_id,buyer_class,buyer_name,buyer_owner,price)
 values(p_room,'weapons',p_card,c.id,c.class_id,c.name,c.owner_id,cost);
 update eden_private.andares_characters set state=jsonb_set(state,'{essences}',to_jsonb(balance-cost),true),revision=revision+1
 where id=c.id returning * into c;
 s.slots[p_slot]:=0;
 update eden_private.andares_weapons set slots=s.slots,sold=array_append(s.sold,p_card),revision=s.revision+1,last_action='buy' where room_id=p_room;
 return jsonb_build_object('shop',public.andares_weapons_read(p_room),'buyer',jsonb_build_object('id',c.id,'state',c.state,'revision',c.revision),'card_id',p_card,'price',cost);
end $buy$;
revoke all on function public.andares_weapons_buy(uuid,uuid,integer,integer,bigint) from public,anon,authenticated;
grant execute on function public.andares_weapons_buy(uuid,uuid,integer,integer,bigint) to authenticated;
notify pgrst, 'reload schema';
commit;
