begin;
create table eden_private.andares_cameras(
 room_id uuid references eden_private.rooms(id) on delete cascade,
 owner_id uuid not null references auth.users(id) on delete cascade,
 character_id uuid not null references eden_private.andares_characters(id) on delete cascade,
 token text not null, pos int not null check(pos between 0 and 80),
 primary key(room_id,owner_id),unique(room_id,token)
);
alter table eden_private.andares_cameras enable row level security;
revoke all on eden_private.andares_cameras from public,anon,authenticated;
CREATE OR REPLACE FUNCTION eden_private.andares_board_clean(p_room uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
 delete from eden_private.andares_cameras k where k.room_id=p_room and not exists(select from public.eden_health_presence p where p.room_id=p_room and p.owner_id=k.owner_id);
 delete from eden_private.andares_board_tokens t where t.room_id=p_room and not t.is_bot and t.owner_id is not null and not exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id);
$function$;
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
 return jsonb_build_object('cameras',case when eden_private.andares_board_access(p_room,false) then
 (select coalesce(jsonb_agg(jsonb_build_object('token',k.token,'pos',k.pos,'character_id',c.id,'class_id',c.class_id,'name',c.name) order by k.token),'[]'::jsonb)
 from eden_private.andares_cameras k join eden_private.andares_characters c on c.id=k.character_id
 join public.eden_health_presence p on p.owner_id=k.owner_id and p.room_id=k.room_id where k.room_id=p_room)
 else '[]'::jsonb end,'damage_events',events,'tokens',tokens,'arena',a,'initiative',eden_private.andares_initiative_order(p_room,tokens),'buffs',eden_private.andares_buffs_read(p_room));
end $function$;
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
 update eden_private.andares_cameras set character_id=p_character where room_id=p_room and owner_id=u;
 if found then return public.andares_board_state(p_room);end if;
 update eden_private.andares_board_tokens set character_id=p_character where room_id=p_room and owner_id=u and not is_bot;
 if found then return public.andares_board_state(p_room);end if;
 select 'H'||n into slot from generate_series(1,6) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) and not exists(select from eden_private.andares_cameras k where k.room_id=p_room and k.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem seis heróis';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[65,67,69,71,64,70]);
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id) values(p_room,slot,square,u,p_character);
 return public.andares_board_state(p_room);
end $function$;
CREATE OR REPLACE FUNCTION public.andares_bot_add(p_room uuid, p_class text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare template eden_private.andares_templates; created_bot eden_private.andares_characters; slot text; square integer; initial jsonb; snapshot jsonb;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode adicionar bots';end if;
 perform eden_private.andares_board_clean(p_room);
 select * into template from eden_private.andares_templates where class_id=p_class;
 if not found then raise exception 'Classe inválida';end if;
 if exists(select 1 from eden_private.andares_board_tokens t join eden_private.andares_characters existing_character on existing_character.id=t.character_id where t.room_id=p_room and existing_character.class_id=p_class) or exists(select from eden_private.andares_cameras k join eden_private.andares_characters c on c.id=k.character_id where k.room_id=p_room and c.class_id=p_class) then raise exception 'Classe já escolhida nesta sala';end if;
 select 'H'||n into slot from generate_series(1,6) n where not exists(select 1 from eden_private.andares_board_tokens t where t.room_id=p_room and t.token='H'||n) and not exists(select from eden_private.andares_cameras k where k.room_id=p_room and k.token='H'||n) order by n limit 1;
 if slot is null then raise exception 'O combate já tem seis heróis';end if;
 square:=eden_private.andares_board_spawn(p_room,slot,array[65,67,69,71,64,70]);
 -- Latest movement rule: only Ladina and Ladino have 3 spaces.
 initial:=jsonb_set(template.initial_state,'{move}',to_jsonb(case when p_class in ('9','10') then 3 else 2 end));
 insert into eden_private.andares_characters(owner_id,class_id,name,state,bot_room) values(auth.uid(),p_class,template.name,initial,p_room) returning * into created_bot;
 insert into eden_private.andares_board_tokens(room_id,token,pos,owner_id,character_id,is_bot) values(p_room,slot,square,auth.uid(),created_bot.id,true);
 snapshot:=public.andares_board_state(p_room);
 if not exists(select 1 from jsonb_array_elements(snapshot->'tokens') as item(token_data)
  where token_data->>'character_id'=created_bot.id::text and token_data->>'bot'='true') then
  raise exception 'Bot criado, mas não incluído no tabuleiro. A criação foi revertida.';
 end if;
 return snapshot;
end $function$;

create function public.andares_camera_set(p_room uuid,p_character uuid,p_token text,p_enabled boolean,p_pos integer)
returns jsonb language plpgsql security definer set search_path='' as $$
declare k eden_private.andares_cameras; square integer;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Apenas o mestre controla as câmeras';end if;
 perform eden_private.andares_board_clean(p_room);
 if p_enabled then
  with removed as (
   delete from eden_private.andares_board_tokens where room_id=p_room and character_id=p_character and token=p_token and not is_bot and owner_id is not null
    returning room_id,owner_id,character_id,token,pos)
  insert into eden_private.andares_cameras(room_id,owner_id,character_id,token,pos) select * from removed;
  if not found then raise exception 'Token de jogador indisponível';end if;
 else
  delete from eden_private.andares_cameras where room_id=p_room and character_id=p_character and token=p_token returning * into k;
  if not found then raise exception 'Câmera indisponível';end if;
  if p_pos between 0 and 80 and not exists(select from eden_private.andares_board_tokens where room_id=p_room and pos=p_pos)
   and not exists(select from eden_private.andares_board_arenas a left join eden_private.andares_board_chests c on c.room_id=a.room_id and c.arena_revision=a.revision
    where a.room_id=p_room and (p_pos=any(a.walls) or (c.carrier_id is null and p_pos=coalesce(c.ground_pos,a.chest)))) then square:=p_pos;
  else square:=eden_private.andares_board_spawn(p_room,k.token,array[k.pos]);end if;
  insert into eden_private.andares_board_tokens(room_id,owner_id,character_id,token,pos) values(p_room,k.owner_id,k.character_id,k.token,square);
 end if;
 return public.andares_board_state(p_room);
end $$;
revoke all on function public.andares_camera_set(uuid,uuid,text,boolean,integer) from public,anon,authenticated;
grant execute on function public.andares_camera_set(uuid,uuid,text,boolean,integer) to authenticated;
notify pgrst,'reload schema';
commit;
