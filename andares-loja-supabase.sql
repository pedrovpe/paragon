-- Andares: loja de cartas compartilhada, com baralho privado do mestre.
-- Executar depois de andares-remover-protecao-buff-supabase.sql.
-- Versão 2: guardar cartas e sincronizar o tipo da última animação. Pode reexecutar sem reiniciar a loja.
begin;
create table if not exists eden_private.andares_shop(
 room_id uuid primary key references eden_private.rooms(id) on delete cascade,
 deck integer[] not null default array[1,2,3,4,5,6,7,8,9,10,11,12],
 slots integer[] not null default array[0,0,0,0],
 discard integer[] not null default array[]::integer[],
 revision bigint not null default 0,
 deal_sequence bigint not null default 0,
 check(cardinality(slots)=4),
 check(cardinality(deck)+cardinality(discard)+cardinality(array_remove(slots,0))=12)
);
alter table eden_private.andares_shop add column if not exists last_action text;
alter table eden_private.andares_shop enable row level security;
revoke all on eden_private.andares_shop from public,anon,authenticated;
create or replace function public.andares_shop_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $shop_read$
declare master boolean; s eden_private.andares_shop;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select * into s from eden_private.andares_shop where room_id=p_room;
 if not found then
  s.deck:=array[1,2,3,4,5,6,7,8,9,10,11,12];s.slots:=array[0,0,0,0];s.discard:=array[]::integer[];s.revision:=0;s.deal_sequence:=0;
 end if;
 return jsonb_build_object('slots',s.slots,'count',cardinality(s.deck),'discard_count',cardinality(s.discard),'revision',s.revision,'deal_sequence',s.deal_sequence,'last_action',s.last_action,'deck',case when master then to_jsonb(s.deck) else null end);
end $shop_read$;
create or replace function public.andares_shop_action(p_room uuid,p_action text,p_expected bigint) returns jsonb
language plpgsql security definer set search_path='' as $shop_action$
declare s eden_private.andares_shop;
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
  -- Old displayed cards go to discard. Recycle when the remaining deck cannot deal four.
  s.discard:=s.discard||array_remove(s.slots,0);
  if cardinality(s.deck)<4 then
   select s.deck||coalesce(array_agg(card_id order by random()),array[]::integer[]) into s.deck from unnest(s.discard) card_id;
   s.discard:=array[]::integer[];
  end if;
  s.slots:=s.deck[1:4];
  s.deck:=coalesce(s.deck[5:cardinality(s.deck)],array[]::integer[]);
  s.deal_sequence:=s.deal_sequence+1;
 end if;
 update eden_private.andares_shop sh set deck=s.deck,slots=s.slots,discard=s.discard,revision=s.revision+1,deal_sequence=s.deal_sequence,last_action=p_action where sh.room_id=p_room;
 return public.andares_shop_read(p_room);
end $shop_action$;
revoke all on function public.andares_shop_read(uuid),public.andares_shop_action(uuid,text,bigint) from public,anon,authenticated;
grant execute on function public.andares_shop_read(uuid),public.andares_shop_action(uuid,text,bigint) to authenticated;
notify pgrst, 'reload schema';
commit;
