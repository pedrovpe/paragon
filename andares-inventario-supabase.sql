-- Andares: inventário de armas por sala, trocas, vendas, grid editável, reset.
-- Executar APÓS andares-compras-supabase.sql e andares-bots-aliados-supabase.sql.
begin;
alter table eden_private.andares_shop_purchases add column if not exists attack_grid jsonb;
create table if not exists eden_private.andares_weapon_offers(
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references eden_private.rooms(id) on delete cascade,
 sender uuid not null, recipient uuid not null, offered integer not null, requested integer not null,
 created_at timestamptz not null default now(),
 check(sender<>recipient and offered<>requested)
);
alter table eden_private.andares_weapon_offers enable row level security;
revoke all on eden_private.andares_weapon_offers from public,anon,authenticated;
create or replace function eden_private.andares_weapon_slot(p_card integer) returns text
language sql immutable set search_path='' as $$ select case when p_card between 1 and 6 then 'melee' else null end $$;
create or replace function eden_private.andares_weapon_grid(p_card integer) returns jsonb
language sql immutable set search_path='' as $$ select case p_card when 1 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 2 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 3 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 4 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 5 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb
 when 6 then '[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb else null end $$;
revoke all on function eden_private.andares_weapon_slot(integer),eden_private.andares_weapon_grid(integer) from public,anon,authenticated;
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
 if exists(select 1 from eden_private.andares_shop_purchases p where p.room_id=p_room and p.buyer_id=c.id and eden_private.andares_weapon_slot(p.card_id)=eden_private.andares_weapon_slot(p_card)) then raise exception 'Espaço de arma ocupado. Venda ou transfira a carta antes de comprar.';end if;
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
 'items',(select coalesce(jsonb_agg(jsonb_build_object('id',p.card_id,'slot',eden_private.andares_weapon_slot(p.card_id),'price',p.price,'grid',coalesce(p.attack_grid,eden_private.andares_weapon_grid(p.card_id))) order by p.card_id),'[]'::jsonb) from eden_private.andares_shop_purchases p where p.room_id=p_room and p.buyer_id=p_character),
 'players',(select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'name',c.name||case when t.is_bot then ' (Bot aliado)' else '' end,'bot',t.is_bot,'token',t.token,'items',(select coalesce(jsonb_agg(jsonb_build_object('id',p.card_id,'slot',eden_private.andares_weapon_slot(p.card_id))),'[]'::jsonb) from eden_private.andares_shop_purchases p where p.room_id=p_room and p.buyer_id=c.id)) order by t.token),'[]'::jsonb) from eden_private.andares_board_tokens t join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id where t.room_id=p_room and c.id<>p_character and ((t.is_bot and c.bot_room=p_room) or (not t.is_bot and c.bot_room is null and exists(select 1 from public.eden_health_presence h where h.room_id=p_room and h.owner_id=c.owner_id)))),
 'offers',(select coalesce(jsonb_agg(jsonb_build_object('id',o.id,'sender',o.sender,'recipient',o.recipient,'offered',o.offered,'requested',o.requested,'name',c.name||case when c.bot_room=p_room then ' (Bot aliado)' else '' end) order by o.created_at),'[]'::jsonb) from eden_private.andares_weapon_offers o join eden_private.andares_characters c on c.id=case when o.recipient=p_character then o.sender else o.recipient end where o.room_id=p_room and (o.recipient=p_character or o.sender=p_character)));
end $$;
create or replace function public.andares_inventory_grid(p_room uuid,p_character uuid,p_card integer,p_grid jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 perform eden_private.andares_board_access(p_room,true);
 if not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado';end if;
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
 select * into own from eden_private.andares_shop_purchases where room_id=p_room and buyer_id=p_character and card_id=p_card;
 if not found then raise exception 'Carta indisponível';end if;
 select c.* into dst from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id where t.room_id=p_room and c.id=p_recipient and ((t.is_bot and c.bot_room=p_room) or (not t.is_bot and c.bot_room is null and exists(select 1 from public.eden_health_presence h where h.room_id=p_room and h.owner_id=c.owner_id)));
 if not found then raise exception 'Jogador ou bot aliado indisponível';end if;
 if p_requested is null then
  if exists(select 1 from eden_private.andares_shop_purchases p where p.room_id=p_room and p.buyer_id=p_recipient and eden_private.andares_weapon_slot(p.card_id)=eden_private.andares_weapon_slot(p_card)) then raise exception 'O espaço do destinatário está ocupado';end if;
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
 update eden_private.andares_weapons set deck=array[1,2,3,4,5,6],slots=array[0,0,0,0],discard=array[]::integer[],sold=array[]::integer[],revision=revision+1,last_action='reset' where room_id=p_room;
 update eden_private.andares_shop set deck=array[1,2,3,4,5,6,7,8,9,10,11,12],slots=array[0,0,0,0],discard=array[]::integer[],revision=revision+1,last_action='reset' where room_id=p_room;
 return true;
end $$;
create or replace function public.andares_weapon_attack(p_room uuid,p_character uuid,p_card integer,p_token text,p_instance uuid,p_expected jsonb,p_anchor integer,p_rotation integer,p_revision bigint) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_board_tokens; 
 pattern jsonb; next_life jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; lost integer:=0;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição de ataque inválida';end if;
 if p_card is null or p_card not between 1 and 6 or p_token is null or p_token not in ('M1','M2','M3','M4') or p_instance is null then raise exception 'Ataque inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
 where c.id=p_character and c.owner_id=auth.uid() and t.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if not eden_private.andares_actor_authorized(p_room,actor.id) then raise exception 'Personagem não autorizado';end if;
 if actor.revision is distinct from p_revision then raise exception 'Ficha alterada. Reabra a ficha antes de atacar.';end if;
 if coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Seu herói está derrotado';end if;
 select coalesce(p.attack_grid,eden_private.andares_weapon_grid(p.card_id)) into pattern from eden_private.andares_shop_purchases p where p.room_id=p_room and p.card_id=p_card and p.buyer_id=p_character;
 if not found then raise exception 'Esta arma não pertence ao herói';end if;
 if not eden_private.andares_valid_attack_grid(pattern) then raise exception 'Molde de ataque inválido';end if;
 select * into target from eden_private.andares_board_tokens where room_id=p_room and token=p_token and monster_instance=p_instance and monster_id is not null;
 if not found then raise exception 'Monstro removido ou substituído. Escolha outro alvo.';end if;
 if coalesce(eden_private.andares_grid_total(target.monster_life),0)<=0 then raise exception 'Este monstro já foi derrotado';end if;
 if target.monster_life is distinct from p_expected then raise exception 'A vida do alvo mudou. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_valid_attack_grid(target.monster_life) then raise exception 'Grid do monstro inválido';end if;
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
 if lost=0 then raise exception 'O molde não atinge nenhuma casa com vida';end if;
 update eden_private.andares_board_tokens set monster_life=next_life where room_id=p_room and token=p_token and monster_instance=p_instance;
 return public.andares_board_state(p_room);
end $$;

revoke all on function public.andares_inventory_read(uuid,uuid),public.andares_inventory_grid(uuid,uuid,integer,jsonb),public.andares_inventory_sell(uuid,uuid,integer),public.andares_inventory_transfer(uuid,uuid,integer,uuid,integer),public.andares_inventory_reply(uuid,uuid,uuid,boolean),public.andares_inventory_reset(uuid),public.andares_weapon_attack(uuid,uuid,integer,text,uuid,jsonb,integer,integer,bigint) from public,anon,authenticated;
grant execute on function public.andares_inventory_read(uuid,uuid),public.andares_inventory_grid(uuid,uuid,integer,jsonb),public.andares_inventory_sell(uuid,uuid,integer),public.andares_inventory_transfer(uuid,uuid,integer,uuid,integer),public.andares_inventory_reply(uuid,uuid,uuid,boolean),public.andares_inventory_reset(uuid),public.andares_weapon_attack(uuid,uuid,integer,text,uuid,jsonb,integer,integer,bigint) to authenticated;
notify pgrst,'reload schema';
commit;
