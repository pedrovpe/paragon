begin;
drop index eden_private.andares_real_character_class;
create index andares_player_room_idx on eden_private.andares_characters(owner_id,player_room,class_id) where bot_room is null;

create or replace function public.andares_character_create(p_room uuid,p_class text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); c eden_private.andares_characters;
begin
 insert into eden_private.andares_characters(owner_id,class_id,name,state,player_room)
 select u,t.class_id,t.name,t.initial_state,p_room from eden_private.andares_templates t where t.class_id=p_class
 returning * into c;
 if not found then raise exception 'Classe inválida'; end if;
 return jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'revision',c.revision);
end $$;

create or replace function public.andares_character_list(p_room uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room);
begin
 return (select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,
 'revision',c.revision,'unassigned',c.player_room is null,'created_at',c.created_at,
 'on_board',exists(select from eden_private.andares_board_tokens t where t.room_id=p_room and t.character_id=c.id)
 or exists(select from eden_private.andares_cameras k where k.room_id=p_room and k.character_id=c.id))
 order by c.player_room is null,c.created_at desc,c.id),'[]'::jsonb)
 from eden_private.andares_characters c where c.owner_id=u and c.bot_room is null and (c.player_room=p_room or c.player_room is null));
end $$;

create function public.andares_character_delete(p_room uuid,p_id uuid,p_revision bigint,p_unassigned boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); card integer;
begin
 perform eden_private.andares_board_access(p_room,true);
 perform 1 from eden_private.andares_characters c where c.id=p_id and c.owner_id=u and c.bot_room is null
 and c.revision=p_revision and ((p_unassigned and c.player_room is null) or (not p_unassigned and c.player_room=p_room)) for update;
 if not found then raise exception 'Ficha indisponível ou alterada. Atualize a lista.';end if;
 delete from eden_private.andares_weapon_offers where room_id=p_room and p_id in(sender,recipient);
 for card in delete from eden_private.andares_shop_purchases where room_id=p_room and buyer_id=p_id returning card_id loop
  delete from eden_private.andares_weapon_offers where room_id=p_room and card in(offered,requested);
  update eden_private.andares_weapons set sold=array_remove(sold,card),deck=array_append(deck,card),revision=revision+1,last_action='sell' where room_id=p_room;
 end loop;
 delete from eden_private.andares_buffs where room_id=p_room and (caster_id=p_id or (p_id=any(targets) and cardinality(array_remove(targets,p_id))=0));
 update eden_private.andares_buffs set targets=array_remove(targets,p_id) where room_id=p_room and p_id=any(targets);
 delete from eden_private.andares_resistance_molds where room_id=p_room and p_id in(actor_id,target_id);
 update eden_private.andares_initiative set participant_keys=array_remove(participant_keys,'hero:'||p_id) where room_id=p_room and 'hero:'||p_id=any(participant_keys);
 delete from eden_private.andares_board_tokens where room_id=p_room and character_id=p_id;
 delete from eden_private.andares_characters where id=p_id and owner_id=u;
 return found;
end $$;
revoke all on function public.andares_character_delete(uuid,uuid,bigint,boolean) from public,anon,authenticated;
grant execute on function public.andares_character_delete(uuid,uuid,bigint,boolean) to authenticated;
notify pgrst,'reload schema';
commit;
