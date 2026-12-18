-- Andares — Paragon: catálogo oficial (PDF 25 páginas), loja com 18 cartas comuns, kits padrão por classe.
-- Execute uma vez após andares-resistencias-supabase.sql e andares-inventario-supabase.sql.
-- Reexecutável: não reseta loja, compras, saldos, fichas, ofertas, kits previamente vendidos ou grids customizados.
begin;
-- Preserve as seis armas existentes, amplie as restrições e adicione apenas as cartas ausentes.
alter table eden_private.andares_weapons alter column deck set default array[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18];
do $catalog_migration$
declare r record;
begin
 for r in select conname from pg_constraint
 where conrelid='eden_private.andares_weapons'::regclass and contype='c'
   and pg_get_constraintdef(oid) like '%cardinality(deck)%'
   and conname<>'andares_weapons_total_18'
 loop
  execute format('alter table eden_private.andares_weapons drop constraint %I',r.conname);
 end loop;
 for r in select conname from pg_constraint
 where conrelid='eden_private.andares_shop_purchases'::regclass and contype='c'
   and pg_get_constraintdef(oid) like '%card_id%' and conname<>'andares_weapons_purchase_card_18'
 loop
  execute format('alter table eden_private.andares_shop_purchases drop constraint %I',r.conname);
 end loop;
 if not exists(select 1 from pg_constraint where conrelid='eden_private.andares_shop_purchases'::regclass and conname='andares_weapons_purchase_card_18') then
  alter table eden_private.andares_shop_purchases add constraint andares_weapons_purchase_card_18 check(card_id between 1 and 18);
 end if;
end $catalog_migration$;
update eden_private.andares_weapons as w
 set deck=w.deck||array(select n from generate_series(1,18) as g(n)
   where n<>all(w.deck||w.slots||w.discard||w.sold) order by n),
   revision=w.revision+1,last_action='catalog'
 where exists(select 1 from generate_series(1,18) as g(n) where n<>all(w.deck||w.slots||w.discard||w.sold));
do $catalog_constraint$
begin
 if not exists(select 1 from pg_constraint where conrelid='eden_private.andares_weapons'::regclass and conname='andares_weapons_total_18') then
  alter table eden_private.andares_weapons add constraint andares_weapons_total_18
   check(cardinality(deck)+cardinality(discard)+cardinality(array_remove(slots,0))+cardinality(sold)=18);
 end if;
end $catalog_constraint$;

-- Os IDs correspondem exatamente à ordem das páginas do PDF. Padrão nunca faz parte do baralho.
create or replace function eden_private.andares_weapon_slot(p_card integer) returns text
language sql immutable set search_path='' as $$
 select case when p_card between 1 and 6 or p_card in (19,20,23) then 'melee'
  when p_card between 7 and 18 or p_card in (21,22,24,25) then 'ranged' end;
$$;
create or replace function eden_private.andares_weapon_price(p_card integer) returns integer
language sql immutable set search_path='' as $$
 select case p_card when 1 then 38 when 2 then 32 when 3 then 35 when 4 then 40 when 5 then 39 when 6 then 42 when 7 then 38 when 8 then 35 when 9 then 40 when 10 then 39 when 11 then 38 when 12 then 37 when 13 then 31 when 14 then 36 when 15 then 43 when 16 then 40 when 17 then 39 when 18 then 38 end;
$$;
create or replace function eden_private.andares_weapon_grid(p_card integer) returns jsonb
language sql immutable set search_path='' as $$
 select case p_card
 when 1 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 2 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 3 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 4 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 5 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 6 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 7 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 8 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 9 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 10 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 11 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 12 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 13 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 14 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 15 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,1,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 16 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 17 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 18 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 19 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 20 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 21 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 22 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 23 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 24 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 25 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 else null end;
$$;
create or replace function eden_private.andares_weapon_damage_type(p_card integer) returns text
language sql immutable set search_path='' as $$
 select case p_card
 when 1 then 'fisico'
 when 2 then 'fisico'
 when 3 then 'fisico'
 when 4 then 'fisico'
 when 5 then 'fisico+arcano'
 when 6 then 'fisico'
 when 7 then 'arcano'
 when 8 then 'arcano'
 when 9 then 'arcano'
 when 10 then 'arcano'
 when 11 then 'arcano'
 when 12 then 'arcano'
 when 13 then 'fisico'
 when 14 then 'fisico'
 when 15 then 'fisico'
 when 16 then 'fisico'
 when 17 then 'fisico'
 when 18 then 'fisico'
 when 19 then 'fisico'
 when 20 then 'fisico'
 when 21 then 'arcano'
 when 22 then 'arcano'
 when 23 then 'sombrio'
 when 24 then 'fisico'
 when 25 then 'arcano'
 else null end;
$$;
create or replace function eden_private.andares_starter_card(p_class text) returns integer
language sql immutable set search_path='' as $$
 select case when p_class in ('1','2','15','16') then 19 when p_class in ('9','10') then 20
  when p_class in ('3','4') then 21 when p_class in ('7','8') then 22 when p_class in ('11','12') then 23
  when p_class in ('5','6') then 24 when p_class in ('13','14') then 25 end;
$$;

-- Um kit por personagem (não por baralho/sala). Vender nunca recria o kit ao abrir a ficha.
-- Personagens da mesma classe podem possuir a mesma carta padrão sem conflito.
create table if not exists eden_private.andares_starter_kits(
 character_id uuid primary key references eden_private.andares_characters(id) on delete cascade,
 card_id integer not null check(card_id between 19 and 25),
 status text not null default 'held' check(status in ('held','sold','skipped')),
 created_at timestamptz not null default now()
);
alter table eden_private.andares_starter_kits enable row level security;
revoke all on eden_private.andares_starter_kits from public,anon,authenticated;

-- Não sobrepor armas compradas: verificar o espaço correspondente na sala ativa.
-- Sem token ativo, preservar qualquer compra anterior no mesmo espaço.
insert into eden_private.andares_starter_kits(character_id,card_id,status)
select c.id,k.card,
 case when exists(
  select 1 from eden_private.andares_shop_purchases p
  where p.buyer_id=c.id and eden_private.andares_weapon_slot(p.card_id)=eden_private.andares_weapon_slot(k.card)
  and (exists(select 1 from eden_private.andares_board_tokens t where t.character_id=c.id and t.room_id=p.room_id)
       or not exists(select 1 from eden_private.andares_board_tokens t where t.character_id=c.id))
 ) then 'skipped' else 'held' end
from eden_private.andares_characters c cross join lateral (select eden_private.andares_starter_card(c.class_id) as card) k
where k.card is not null
on conflict(character_id) do nothing;

create or replace function eden_private.andares_starter_on_create() returns trigger
language plpgsql security definer set search_path='' as $$
declare starter integer:=eden_private.andares_starter_card(new.class_id);
begin
 if starter is not null then
  insert into eden_private.andares_starter_kits(character_id,card_id) values(new.id,starter) on conflict(character_id) do nothing;
 end if;
 return new;
end $$;
drop trigger if exists andares_starter_on_create on eden_private.andares_characters;
create trigger andares_starter_on_create after insert on eden_private.andares_characters
 for each row execute function eden_private.andares_starter_on_create();

-- Uma interface comum para cartas compradas e kits. Em salas diferentes, uma arma já equipada
-- sempre tem prioridade sobre o kit, sem alterar compras nem seu grid personalizado.
create or replace function eden_private.andares_inventory_items(p_room uuid,p_character uuid)
returns table(id integer,slot text,price integer,grid jsonb,standard boolean)
language sql stable set search_path='' as $$
 select p.card_id,eden_private.andares_weapon_slot(p.card_id),p.price,
  coalesce(p.attack_grid,eden_private.andares_weapon_grid(p.card_id)),false
 from eden_private.andares_shop_purchases p where p.room_id=p_room and p.buyer_id=p_character
 union all
 select k.card_id,eden_private.andares_weapon_slot(k.card_id),0,eden_private.andares_weapon_grid(k.card_id),true
 from eden_private.andares_starter_kits k where k.character_id=p_character and k.status='held'
 and not exists(select 1 from eden_private.andares_shop_purchases p
  where p.room_id=p_room and p.buyer_id=p_character and eden_private.andares_weapon_slot(p.card_id)=eden_private.andares_weapon_slot(k.card_id));
$$;
create or replace function eden_private.andares_inventory_items_json(p_room uuid,p_character uuid) returns jsonb
language sql stable set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(i) order by i.id),'[]'::jsonb)
 from eden_private.andares_inventory_items(p_room,p_character) i;
$$;
create or replace function eden_private.andares_shop_buyers(p_room uuid) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.name,'token',t.token,
  'balance',eden_private.andares_shop_essences(c.state),'bot',t.is_bot,
  'occupiedSlots',coalesce((select jsonb_agg(distinct i.slot) from eden_private.andares_inventory_items(p_room,c.id) i),'[]'::jsonb)) order by t.token),'[]'::jsonb)
 from eden_private.andares_board_tokens t join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id
 where t.room_id=p_room and eden_private.andares_actor_authorized(p_room,c.id);
$$;
create or replace function public.andares_weapons_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $shop_read$
declare master boolean; s eden_private.andares_weapons;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select * into s from eden_private.andares_weapons where room_id=p_room;
 if not found then
  s.deck:=array[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18];s.slots:=array[0,0,0,0];s.discard:=array[]::integer[];s.revision:=0;s.deal_sequence:=0;s.sold:=array[]::integer[];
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
create or replace function public.andares_weapons_buy(p_room uuid,p_character uuid,p_slot integer,p_card integer,p_expected bigint) returns jsonb
language plpgsql security definer set search_path='' as $buy$
declare s eden_private.andares_weapons; c eden_private.andares_characters; cost integer; balance integer;
begin
 -- Shared room lock serializes all shop actions and combat/bot changes.
 perform eden_private.andares_board_access(p_room,true);
 if p_slot is null or p_slot not between 1 and 4 or p_card is null then raise exception 'Carta inválida';end if;
 cost:=eden_private.andares_weapon_price(p_card);
 if cost is null then raise exception 'Carta sem preço válido';end if;
 if not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado nesta sala';end if;
 select * into s from eden_private.andares_weapons where room_id=p_room for update;
 if not found then raise exception 'A carta não está disponível';end if;
 if s.slots[p_slot] is distinct from p_card or p_card=any(s.sold) then raise exception 'Esta carta não está mais disponível';end if;
 if s.revision is distinct from p_expected then raise exception 'A loja mudou. Confira a carta e tente novamente.';end if;
 select * into c from eden_private.andares_characters where id=p_character and owner_id=auth.uid() for update;
 if not found then raise exception 'Personagem não autorizado';end if;
 if exists(select 1 from eden_private.andares_inventory_items(p_room,c.id) p where p.slot=eden_private.andares_weapon_slot(p_card)) then raise exception 'Espaço de arma ocupado. Venda ou transfira a carta antes de comprar.';end if;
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
create or replace function public.andares_inventory_read(p_room uuid,p_character uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 perform eden_private.andares_board_access(p_room,false);
 if not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado';end if;
 return jsonb_build_object(
 'items',eden_private.andares_inventory_items_json(p_room,p_character),
 'players',(select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.name||case when t.is_bot then ' (Bot aliado)' else '' end,'bot',t.is_bot,'token',t.token,'items',(select coalesce(jsonb_agg(jsonb_build_object('id',i.id,'slot',i.slot,'standard',i.standard) order by i.id),'[]'::jsonb) from eden_private.andares_inventory_items(p_room,c.id) i)) order by t.token),'[]'::jsonb) from eden_private.andares_board_tokens t join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id where t.room_id=p_room and c.id<>p_character and ((t.is_bot and c.bot_room=p_room) or (not t.is_bot and c.bot_room is null and exists(select 1 from public.eden_health_presence h where h.room_id=p_room and h.owner_id=c.owner_id)))),
 'offers',(select coalesce(jsonb_agg(jsonb_build_object('id',o.id,'sender',o.sender,'recipient',o.recipient,'offered',o.offered,'requested',o.requested,'name',c.name||case when c.bot_room=p_room then ' (Bot aliado)' else '' end) order by o.created_at),'[]'::jsonb) from eden_private.andares_weapon_offers o join eden_private.andares_characters c on c.id=case when o.recipient=p_character then o.sender else o.recipient end where o.room_id=p_room and (o.recipient=p_character or o.sender=p_character)));
end $$;
create or replace function public.andares_inventory_grid(p_room uuid,p_character uuid,p_card integer,p_grid jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 perform eden_private.andares_board_access(p_room,true);
 if not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado';end if;
 if p_card between 19 and 25 then raise exception 'O grid da arma padrão é fixo (máximo 3 de dano)';end if;
 if p_grid is null or not eden_private.andares_valid_attack_grid(p_grid) then raise exception 'Grid inválido';end if;
 update eden_private.andares_shop_purchases set attack_grid=p_grid where room_id=p_room and buyer_id=p_character and card_id=p_card;
 if not found then raise exception 'Carta indisponível';end if;
 return public.andares_inventory_read(p_room,p_character);
end $$;
create or replace function public.andares_inventory_sell(p_room uuid,p_character uuid,p_card integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare p eden_private.andares_shop_purchases; c eden_private.andares_characters; refund integer;
begin
 perform eden_private.andares_board_access(p_room,true);
 if not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado';end if;
 if p_card between 19 and 25 then
  select * into strict c from eden_private.andares_characters where id=p_character for update;
  if not exists(select 1 from eden_private.andares_inventory_items(p_room,p_character) i where i.id=p_card and i.standard) then raise exception 'Arma padrão indisponível';end if;
  if eden_private.andares_shop_essences(c.state)+3>999999999 then raise exception 'Saldo máximo excedido';end if;
  update eden_private.andares_starter_kits set status='sold' where character_id=p_character and card_id=p_card and status='held';
  if not found then raise exception 'Arma padrão indisponível';end if;
  update eden_private.andares_characters set state=jsonb_set(state,'{essences}',to_jsonb(eden_private.andares_shop_essences(c.state)+3),true),revision=revision+1 where id=c.id returning * into c;
  return jsonb_build_object('buyer',jsonb_build_object('id',c.id,'state',c.state,'revision',c.revision),'refund',3);
 end if;
 select * into p from eden_private.andares_shop_purchases where room_id=p_room and card_id=p_card and buyer_id=p_character for update;
 if not found then raise exception 'Carta indisponível';end if;
 select * into strict c from eden_private.andares_characters where id=p_character for update;
 refund:=p.price*60/100;
 if eden_private.andares_shop_essences(c.state)+refund>999999999 then raise exception 'Saldo máximo excedido';end if;
 update eden_private.andares_characters set state=jsonb_set(state,'{essences}',to_jsonb(eden_private.andares_shop_essences(c.state)+refund),true),revision=revision+1 where id=c.id returning * into c;
 delete from eden_private.andares_weapon_offers where room_id=p_room and (offered=p_card or requested=p_card);
 delete from eden_private.andares_shop_purchases where room_id=p_room and card_id=p_card;
 update eden_private.andares_weapons set sold=array_remove(sold,p_card),deck=array_append(deck,p_card),revision=revision+1,last_action='sell' where room_id=p_room;
 return jsonb_build_object('buyer',jsonb_build_object('id',c.id,'state',c.state,'revision',c.revision),'refund',refund);
end $$;
create or replace function public.andares_inventory_transfer(p_room uuid,p_character uuid,p_card integer,p_recipient uuid,p_requested integer default null) returns jsonb
language plpgsql security definer set search_path='' as $$
declare dst eden_private.andares_characters; own eden_private.andares_shop_purchases; other eden_private.andares_shop_purchases;
begin
 perform eden_private.andares_board_access(p_room,true);
 if not eden_private.andares_actor_authorized(p_room,p_character) or p_character=p_recipient then raise exception 'Personagem não autorizado';end if;
 if p_card between 19 and 25 or p_requested between 19 and 25 then raise exception 'Armas padrão não podem ser dadas ou trocadas';end if;
 select * into own from eden_private.andares_shop_purchases where room_id=p_room and buyer_id=p_character and card_id=p_card;
 if not found then raise exception 'Carta indisponível';end if;
 select c.* into dst from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id where t.room_id=p_room and c.id=p_recipient and ((t.is_bot and c.bot_room=p_room) or (not t.is_bot and c.bot_room is null and exists(select 1 from public.eden_health_presence h where h.room_id=p_room and h.owner_id=c.owner_id)));
 if not found then raise exception 'Jogador ou bot aliado indisponível';end if;
 if p_requested is null then
  if exists(select 1 from eden_private.andares_inventory_items(p_room,p_recipient) p where p.slot=eden_private.andares_weapon_slot(p_card)) then raise exception 'O espaço do destinatário está ocupado';end if;
  delete from eden_private.andares_weapon_offers where room_id=p_room and (offered=p_card or requested=p_card);
  update eden_private.andares_shop_purchases set buyer_id=dst.id,buyer_class=dst.class_id,buyer_name=dst.name,buyer_owner=dst.owner_id where room_id=p_room and card_id=p_card;
 else
  select * into other from eden_private.andares_shop_purchases where room_id=p_room and buyer_id=p_recipient and card_id=p_requested;
  if not found or eden_private.andares_weapon_slot(p_card) is distinct from eden_private.andares_weapon_slot(p_requested) then raise exception 'Escolha uma carta do mesmo espaço';end if;
  delete from eden_private.andares_weapon_offers where room_id=p_room and sender=p_character and offered=p_card;
  insert into eden_private.andares_weapon_offers(room_id,sender,recipient,offered,requested) values(p_room,p_character,p_recipient,p_card,p_requested);
 end if;
 return public.andares_inventory_read(p_room,p_character);
end $$;
create or replace function public.andares_inventory_reply(p_room uuid,p_character uuid,p_offer uuid,p_accept boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare o eden_private.andares_weapon_offers; a eden_private.andares_characters; b eden_private.andares_characters;
begin
 perform eden_private.andares_board_access(p_room,true);
 if not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado';end if;
 select * into o from eden_private.andares_weapon_offers where room_id=p_room and id=p_offer for update;
 if not found or (p_character<>o.recipient and p_character<>o.sender) then raise exception 'Proposta indisponível';end if;
 if p_accept then
  if o.offered between 19 and 25 or o.requested between 19 and 25 then raise exception 'Armas padrão não podem ser trocadas';end if;
  if p_character<>o.recipient then raise exception 'Somente o destinatário pode aceitar';end if;
  if not exists(select 1 from eden_private.andares_board_tokens t join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id where t.room_id=p_room and c.id=o.sender and ((t.is_bot and c.bot_room=p_room) or (not t.is_bot and c.bot_room is null and exists(select 1 from public.eden_health_presence h where h.room_id=p_room and h.owner_id=c.owner_id)))) then raise exception 'O remetente não está mais disponível nesta sala';end if;
  if not exists(select 1 from eden_private.andares_shop_purchases where room_id=p_room and buyer_id=o.sender and card_id=o.offered) or not exists(select 1 from eden_private.andares_shop_purchases where room_id=p_room and buyer_id=o.recipient and card_id=o.requested) then raise exception 'Uma carta não está mais disponível';end if;
  if exists(select 1 from eden_private.andares_shop_purchases p where p.room_id=p_room and ((p.buyer_id=o.sender and p.card_id<>o.offered) or (p.buyer_id=o.recipient and p.card_id<>o.requested)) and eden_private.andares_weapon_slot(p.card_id)=eden_private.andares_weapon_slot(o.offered)) then raise exception 'Espaço ocupado por outra carta';end if;
  select * into strict a from eden_private.andares_characters where id=o.sender;
  select * into strict b from eden_private.andares_characters where id=o.recipient;
  update eden_private.andares_shop_purchases set buyer_id=b.id,buyer_class=b.class_id,buyer_name=b.name,buyer_owner=b.owner_id where room_id=p_room and card_id=o.offered;
  update eden_private.andares_shop_purchases set buyer_id=a.id,buyer_class=a.class_id,buyer_name=a.name,buyer_owner=a.owner_id where room_id=p_room and card_id=o.requested;
  delete from eden_private.andares_weapon_offers where room_id=p_room and (offered in (o.offered,o.requested) or requested in (o.offered,o.requested));
 else delete from eden_private.andares_weapon_offers where room_id=p_room and id=p_offer;end if;
 return public.andares_inventory_read(p_room,p_character);
end $$;
create or replace function public.andares_inventory_reset(p_room uuid) returns boolean
language plpgsql security definer set search_path='' as $$
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode resetar a loja';end if;
 delete from eden_private.andares_weapon_offers where room_id=p_room;
 delete from eden_private.andares_shop_purchases where room_id=p_room;
 update eden_private.andares_weapons set deck=array[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18],slots=array[0,0,0,0],discard=array[]::integer[],sold=array[]::integer[],revision=revision+1,last_action='reset' where room_id=p_room;
 return true;
end $$;
create or replace function eden_private.andares_weapon_resistance(p_card integer,p_resistances jsonb) returns integer
language sql immutable set search_path='' as $$
 select coalesce(sum(greatest(0,coalesce((p_resistances->>t)::integer,0))),0)::integer
 from unnest(string_to_array(eden_private.andares_weapon_damage_type(p_card),'+')) as types(t);
$$;
create or replace function eden_private.andares_resistance_mold(p_room uuid,p_actor uuid,p_key text,p_target uuid,p_raw jsonb,p_type text,p_resistance integer,p_consume boolean default false) returns jsonb
language plpgsql volatile set search_path='' as $$
declare d eden_private.andares_resistance_molds; result jsonb;
begin
 if p_type is null or p_type not in ('fisico','arcano','fogo','gelo','raio','sombrio','fisico+arcano') then raise exception 'Tipo de dano não cadastrado';end if;
 if not eden_private.andares_valid_attack_grid(p_raw) then raise exception 'Molde inválido';end if;
 p_resistance:=greatest(0,coalesce(p_resistance,0));
 -- Lock draft by logical key; when first inserted, exactly one candidate wins.
 insert into eden_private.andares_resistance_molds(room_id,actor_id,attack_key,target_id,raw_grid,damage_type,resistance,reduced_grid)
 values(p_room,p_actor,p_key,p_target,p_raw,p_type,p_resistance,eden_private.andares_reduce_mold(p_raw,p_resistance))
 on conflict(room_id,actor_id,attack_key,target_id) do nothing;
 select * into d from eden_private.andares_resistance_molds where room_id=p_room and actor_id=p_actor and attack_key=p_key and target_id=p_target for update;
 if d.raw_grid is distinct from p_raw or d.damage_type is distinct from p_type or d.resistance is distinct from p_resistance then
  update eden_private.andares_resistance_molds set raw_grid=p_raw,damage_type=p_type,resistance=p_resistance,reduced_grid=eden_private.andares_reduce_mold(p_raw,p_resistance)
  where room_id=p_room and actor_id=p_actor and attack_key=p_key and target_id=p_target returning * into d;
 end if;
 result:=jsonb_build_object('pattern',d.reduced_grid,'raw',d.raw_grid,'damageType',d.damage_type,'resistance',d.resistance,'removed',eden_private.andares_grid_total(d.raw_grid)-eden_private.andares_grid_total(d.reduced_grid));
 if p_consume then delete from eden_private.andares_resistance_molds where room_id=p_room and actor_id=p_actor and attack_key=p_key and target_id=p_target;end if;
 return result;
end $$;
create or replace function public.andares_resistance_preview(p_room uuid,p_kind text,p_actor uuid,p_attack integer,p_target uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_characters; source_token eden_private.andares_board_tokens; enemy eden_private.andares_board_tokens; ability eden_private.andares_attack_templates; raw jsonb; typ text; res integer;
begin
 if p_kind='monster' then
  if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode atacar com monstros';end if;
  select * into source_token from eden_private.andares_board_tokens where room_id=p_room and monster_instance=p_actor and monster_id is not null;
  if not found or coalesce(eden_private.andares_grid_total(source_token.monster_life),0)<=0 then raise exception 'Monstro indisponível';end if;
  select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
   where t.room_id=p_room and c.id=p_target and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id));
  if not found or coalesce(eden_private.andares_grid_total(target.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
  select attack_grid,attack_type into raw,typ from eden_private.andares_monster_catalog where id=source_token.monster_id;
  res:=coalesce((eden_private.andares_hero_resistances(target.class_id,target.state)->>typ)::integer,0);
  return eden_private.andares_resistance_mold(p_room,p_actor,'monster',p_target,raw,typ,res);
 elsif p_kind in ('skill','weapon') then
  perform eden_private.andares_board_access(p_room,true);
  if not eden_private.andares_actor_authorized(p_room,p_actor) then raise exception 'Personagem não autorizado';end if;
  select * into actor from eden_private.andares_characters where id=p_actor and owner_id=auth.uid();
  if not found or coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
  select * into enemy from eden_private.andares_board_tokens where room_id=p_room and monster_instance=p_target and monster_id is not null;
  if not found or coalesce(eden_private.andares_grid_total(enemy.monster_life),0)<=0 then raise exception 'Monstro indisponível';end if;
  if p_kind='skill' then
   select * into ability from eden_private.andares_attack_templates where class_id=actor.class_id and skill_index=p_attack;
   if not found or (actor.state->>'level')::integer<ability.required_level then raise exception 'Habilidade indisponível';end if;
   raw:=coalesce(actor.state->'skillGrids'->(p_attack::text),ability.cells);typ:=ability.damage_type;
  else
   select i.grid into raw from eden_private.andares_inventory_items(p_room,p_actor) i where i.id=p_attack;
   if not found then raise exception 'Arma indisponível';end if;
   typ:=eden_private.andares_weapon_damage_type(p_attack);
  end if;
  select case when p_kind='weapon' then eden_private.andares_weapon_resistance(p_attack,resistances) else coalesce((resistances->>typ)::integer,0) end into res from eden_private.andares_monster_catalog where id=enemy.monster_id;
  return eden_private.andares_resistance_mold(p_room,p_actor,p_kind||':'||p_attack,p_target,raw,typ,res);
 else raise exception 'Ataque inválido';end if;
end $$;
create or replace function public.andares_weapon_attack(p_room uuid,p_character uuid,p_card integer,p_token text,p_instance uuid,p_expected jsonb,p_anchor integer,p_rotation integer,p_revision bigint) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_board_tokens; 
 pattern jsonb; raw_pattern jsonb; dmg_type text; resistance integer; draft jsonb; next_life jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; lost integer:=0;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição de ataque inválida';end if;
 if p_card is null or p_card not between 1 and 25 or p_token is null or p_token not in ('M1','M2','M3','M4') or p_instance is null then raise exception 'Ataque inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
 where c.id=p_character and c.owner_id=auth.uid() and t.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if not eden_private.andares_actor_authorized(p_room,actor.id) then raise exception 'Personagem não autorizado';end if;
 if actor.revision is distinct from p_revision then raise exception 'Ficha alterada. Reabra a ficha antes de atacar.';end if;
 if coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Seu herói está derrotado';end if;
 select i.grid into pattern from eden_private.andares_inventory_items(p_room,p_character) i where i.id=p_card;
 if not found then raise exception 'Esta arma não pertence ao herói';end if;
 if not eden_private.andares_valid_attack_grid(pattern) then raise exception 'Molde de ataque inválido';end if;
 select * into target from eden_private.andares_board_tokens where room_id=p_room and token=p_token and monster_instance=p_instance and monster_id is not null for update;
 if not found then raise exception 'Monstro removido ou substituído. Escolha outro alvo.';end if;
 if coalesce(eden_private.andares_grid_total(target.monster_life),0)<=0 then raise exception 'Este monstro já foi derrotado';end if;
 if target.monster_life is distinct from p_expected then raise exception 'A vida do alvo mudou. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_valid_attack_grid(target.monster_life) then raise exception 'Grid do monstro inválido';end if;
 raw_pattern:=pattern;
 if not eden_private.andares_raw_hit(raw_pattern,target.monster_life,null,p_anchor,p_rotation) then raise exception 'O molde não atinge nenhuma casa com vida';end if;
 dmg_type:=eden_private.andares_weapon_damage_type(p_card);
 select eden_private.andares_weapon_resistance(p_card,resistances) into resistance from eden_private.andares_monster_catalog where id=target.monster_id;
 draft:=eden_private.andares_resistance_mold(p_room,actor.id,'weapon:'||p_card,target.monster_instance,raw_pattern,dmg_type,resistance,true);
 pattern:=draft->'pattern';
 next_life:=target.monster_life;
 for i in 0..80 loop
  v:=(pattern->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;current_pv:=(next_life->>dest)::integer;
  lost:=lost+least(current_pv,v);
  next_life:=jsonb_set(next_life,array[dest::text],to_jsonb(greatest(0,current_pv-v)),false);
 end loop;

 update eden_private.andares_board_tokens set monster_life=next_life where room_id=p_room and token=p_token and monster_instance=p_instance;
 return public.andares_board_state(p_room)||jsonb_build_object('attack_result',draft||jsonb_build_object('lifeLost',lost,'shieldLost',0));
end $$;
-- Private helpers must not be exposed directly as RPCs.
revoke all on function eden_private.andares_weapon_slot(integer),eden_private.andares_weapon_price(integer),eden_private.andares_weapon_grid(integer),eden_private.andares_weapon_damage_type(integer),eden_private.andares_starter_card(text),eden_private.andares_starter_on_create(),eden_private.andares_inventory_items(uuid,uuid),eden_private.andares_inventory_items_json(uuid,uuid),eden_private.andares_weapon_resistance(integer,jsonb),eden_private.andares_shop_buyers(uuid) from public,anon,authenticated;
-- CREATE OR REPLACE retains the previously established security-definer RPC grants.
notify pgrst,'reload schema';
commit;
