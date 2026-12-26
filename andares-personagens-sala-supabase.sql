begin;
alter table eden_private.andares_characters add column player_room uuid references eden_private.rooms(id) on delete set null, add check (bot_room is null or player_room is null);
drop index eden_private.andares_real_character_class;
create unique index andares_real_character_class on eden_private.andares_characters(owner_id,player_room,class_id) where bot_room is null;

do $split$
declare c record; rid uuid; nid uuid; assigned boolean;
begin
 for c in select * from eden_private.andares_characters where bot_room is null loop
  assigned:=false;
  for rid in
   select r.id from eden_private.rooms r where r.world_id='andares-board-game' and r.id in (
    select room_id from eden_private.andares_board_tokens where character_id=c.id
    union select room_id from eden_private.andares_board_chests where carrier_id=c.id
    union select room_id from eden_private.andares_shop_purchases where buyer_id=c.id
    union select room_id from eden_private.andares_weapon_offers where c.id in(sender,recipient)
    union select room_id from eden_private.andares_buffs where caster_id=c.id or c.id=any(targets)
   ) order by exists(select from public.eden_health_presence p where p.room_id=r.id and p.owner_id=c.owner_id) desc,
    exists(select from eden_private.andares_board_tokens t where t.room_id=r.id and t.character_id=c.id) desc,r.id
  loop
   if not assigned then
    update eden_private.andares_characters set player_room=rid where id=c.id;
    assigned:=true; continue;
   end if;
   insert into eden_private.andares_characters(owner_id,class_id,name,state,revision,created_at,player_room)
    values(c.owner_id,c.class_id,c.name,c.state,c.revision,c.created_at,rid) returning id into nid;
   update eden_private.andares_starter_kits k set status=o.status from eden_private.andares_starter_kits o where k.character_id=nid and o.character_id=c.id;
   update eden_private.andares_board_chests set carrier_id=nid where room_id=rid and carrier_id=c.id;
   update eden_private.andares_board_tokens set character_id=nid where room_id=rid and character_id=c.id;
   update eden_private.andares_shop_purchases set buyer_id=nid where room_id=rid and buyer_id=c.id;
   update eden_private.andares_weapon_offers set sender=nid where room_id=rid and sender=c.id;
   update eden_private.andares_weapon_offers set recipient=nid where room_id=rid and recipient=c.id;
   update eden_private.andares_buff_shields set target_id=nid where target_id=c.id and buff_id in(select id from eden_private.andares_buffs where room_id=rid);
   update eden_private.andares_buffs set targets=array_replace(targets,c.id,nid) where room_id=rid and c.id=any(targets);
   update eden_private.andares_buffs set caster_id=nid where room_id=rid and caster_id=c.id;
   update eden_private.andares_resistance_molds set actor_id=nid where room_id=rid and actor_id=c.id;
   update eden_private.andares_resistance_molds set target_id=nid where room_id=rid and target_id=c.id;
   update eden_private.andares_initiative set participant_keys=array_replace(participant_keys,'hero:'||c.id,'hero:'||nid) where room_id=rid;
  end loop;
 end loop;
end $split$;
CREATE OR REPLACE FUNCTION eden_private.andares_actor_authorized(p_room uuid, p_character uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from eden_private.andares_board_tokens t
 join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id
 join eden_private.rooms r on r.id=t.room_id
 where t.room_id=p_room and c.id=p_character and c.owner_id=auth.uid()
 and ((t.is_bot and c.bot_room=p_room and r.master_id=auth.uid())
 or (not t.is_bot and c.player_room=p_room and c.bot_room is null and r.master_id<>auth.uid()
 and exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=auth.uid()))));
$function$;
CREATE OR REPLACE FUNCTION public.andares_board_select(p_room uuid, p_character uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=auth.uid(); slot text; square integer;
begin
 if eden_private.andares_board_access(p_room,true) then raise exception 'Seleção reservada ao jogador';end if;
 if not exists(select 1 from eden_private.andares_characters c where c.id=p_character and c.owner_id=u and c.bot_room is null and c.player_room=p_room) then raise exception 'Personagem não autorizado';end if;
 perform eden_private.andares_board_clean(p_room);
 if exists(select 1 from eden_private.andares_board_tokens t join eden_private.andares_characters b on b.id=t.character_id join eden_private.andares_characters c on c.id=p_character where t.room_id=p_room and t.is_bot and b.class_id=c.class_id) then raise exception 'Esta classe está ocupada por um bot aliado. Peça ao mestre para removê-lo.';end if;
 update eden_private.andares_board_tokens set character_id=p_character where room_id=p_room and owner_id=u and not is_bot;
 if found then return public.andares_board_state(p_room);end if;
 select 'H'||n into slot from generate_series(1,6) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem seis heróis';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[65,67,69,71,64,70]);
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id) values(p_room,slot,square,u,p_character);
 return public.andares_board_state(p_room);
end $function$;
CREATE OR REPLACE FUNCTION public.andares_character_create(p_room uuid, p_class text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=eden_private.andares_require_room(p_room); t eden_private.andares_templates; c eden_private.andares_characters;
begin
 select * into t from eden_private.andares_templates where class_id=p_class;if not found then raise exception 'Classe inválida';end if;
 insert into eden_private.andares_characters(owner_id,class_id,name,state,player_room) values(u,t.class_id,t.name,t.initial_state,p_room) on conflict(owner_id,player_room,class_id) where bot_room is null do nothing;
 select * into c from eden_private.andares_characters where owner_id=u and class_id=p_class and player_room=p_room and bot_room is null;
 return jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'revision',c.revision);
end $function$;
CREATE OR REPLACE FUNCTION public.andares_character_save(p_room uuid, p_id uuid, p_revision bigint, p_state jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=eden_private.andares_require_room(p_room); c eden_private.andares_characters;
begin
 if not eden_private.andares_validate_state(p_state) then raise exception 'Ficha inválida';end if;
 update eden_private.andares_characters set state=p_state,revision=revision+1 where id=p_id and owner_id=u and bot_room is null and player_room=p_room and revision=p_revision returning * into c;
 if not found then raise exception 'Ficha alterada em outro dispositivo ou indisponível. Reabra a ficha.';end if;
 return jsonb_build_object('revision',c.revision,'state',c.state);
end $function$;
CREATE OR REPLACE FUNCTION public.andares_character_list(p_room uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare u uuid:=eden_private.andares_require_room(p_room); result jsonb;
begin
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'revision',c.revision,'unassigned',c.player_room is null) order by c.created_at),'[]'::jsonb) into result from eden_private.andares_characters c where c.owner_id=u and c.bot_room is null and (c.player_room=p_room or (c.player_room is null and not exists(select from eden_private.andares_characters a where a.owner_id=u and a.player_room=p_room and a.class_id=c.class_id)));return result;
end $function$;
create function public.andares_character_claim(p_room uuid,p_id uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); c eden_private.andares_characters;
begin
 update eden_private.andares_characters set player_room=p_room where id=p_id and owner_id=u and bot_room is null and player_room is null returning * into c;
 if not found then raise exception 'Ficha indisponível. Atualize a lista.'; end if;
 return jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'revision',c.revision);
exception when unique_violation then raise exception 'Você já tem essa classe nesta sala.';
end $$;
create function public.andares_master_sheet(p_room uuid,p_character uuid,p_token text) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if not eden_private.andares_board_access(p_room,false) then raise exception 'Somente o mestre pode consultar fichas'; end if;
 select jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'items',eden_private.andares_inventory_items_json(p_room,c.id))
 into result from eden_private.andares_board_tokens t join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id
 where t.room_id=p_room and t.token=p_token and c.id=p_character and ((t.is_bot and c.bot_room=p_room) or
 (not t.is_bot and c.player_room=p_room and exists(select from public.eden_health_presence p where p.owner_id=c.owner_id and p.room_id=p_room)));
 if result is null then raise exception 'Herói indisponível nesta sala'; end if;
 return result;
end $$;
revoke all on function public.andares_master_sheet(uuid,uuid,text),public.andares_character_claim(uuid,uuid) from public,anon,authenticated;
grant execute on function public.andares_master_sheet(uuid,uuid,text),public.andares_character_claim(uuid,uuid) to authenticated;
notify pgrst,'reload schema';
commit;
