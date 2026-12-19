CREATE OR REPLACE FUNCTION public.andares_board_generate_encounter_level(p_room uuid, p_count integer, p_level integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a eden_private.andares_board_arenas; n integer; i integer; species text; chosen_level integer; first_level integer;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode gerar salas';end if;
 if p_count is null or p_count not between 0 and 4 then raise exception 'Quantidade inválida';end if;
 if p_level is null or p_level not between 0 and 5 then raise exception 'Nível inválido';end if;
 if p_level=0 then
  if p_count=1 then raise exception 'Encontros mistos precisam de pelo menos dois monstros';end if;
  if (select count(distinct level) from eden_private.andares_monster_catalog where level in (1,2))<>2 then raise exception 'Bestiário incompleto para encontro misto';end if;
 elsif not exists(select 1 from eden_private.andares_monster_catalog where level=p_level) then raise exception 'Bestiário vazio para o nível indicado';end if;
 -- Same transaction and room row lock as the existing arena generator.
 perform public.andares_board_generate(p_room);
 select * into strict a from eden_private.andares_board_arenas where room_id=p_room;
 delete from eden_private.andares_board_tokens where room_id=p_room and left(token,1)='M';
 n:=case when p_count=0 and p_level=0 then 2+floor(random()*3)::integer when p_count=0 then 1+floor(random()*4)::integer else p_count end;
 first_level:=1+floor(random()*2)::integer;
 for i in 1..n loop
  chosen_level:=case when p_level<>0 then p_level when i=1 then first_level when i=2 then 3-first_level else 1+floor(random()*2)::integer end;
  select id into species from eden_private.andares_monster_catalog where level=chosen_level order by random() limit 1;
  insert into eden_private.andares_board_tokens(room_id,token,pos,monster_id) values(p_room,'M'||i,a.monsters[i],species);
 end loop;
 perform eden_private.andares_reset_initiative(p_room);
 return public.andares_board_state(p_room);
end $function$
;
revoke all on function public.andares_board_generate_encounter_level(uuid,integer,integer) from public,anon,authenticated;
grant execute on function public.andares_board_generate_encounter_level(uuid,integer,integer) to authenticated;
notify pgrst,'reload schema';

