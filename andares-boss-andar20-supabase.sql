begin;
insert into eden_private.andares_monster_catalog(id,name,level,life,attack_grid,agi,resistances,damage_types,attack_type,movement,secondary_attack_grid,secondary_attack_type)
values ('fungor','Fungor, o Apóstolo',20,'[0,0,1,2,2,2,1,0,0,0,1,2,2,2,2,2,1,0,1,2,2,2,3,2,2,2,1,0,1,1,2,3,2,1,1,0,0,0,1,2,3,2,1,0,0,0,0,1,2,3,2,1,0,0,0,1,2,2,2,2,2,1,0,0,0,1,2,2,2,1,0,0,0,1,2,2,2,1,1,1,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,1,2,3,2,0,0,0,0,0,0,2,3,2,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,1,'{"fisico":3,"arcano":2,"fogo":0,"gelo":1,"raio":1,"sombrio":2}'::jsonb,'["fisico","arcano"]'::jsonb,'fisico',2,'[0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,1,0,1,0,0,0,0,1,0,2,1,2,0,1,0,0,0,1,0,2,0,1,0,0,0,1,0,1,0,1,0,1,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'arcano')
on conflict(id) do update set name=excluded.name,level=excluded.level,life=excluded.life,attack_grid=excluded.attack_grid,agi=excluded.agi,resistances=excluded.resistances,damage_types=excluded.damage_types,attack_type=excluded.attack_type,movement=excluded.movement,secondary_attack_grid=excluded.secondary_attack_grid,secondary_attack_type=excluded.secondary_attack_type where eden_private.andares_monster_catalog.level=20;
create or replace function public.andares_board_generate_boss_floor(p_room uuid,p_floor integer) returns jsonb
language plpgsql security definer set search_path = '' as $function$
declare a eden_private.andares_board_arenas; species text;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode gerar salas';end if;
 if p_floor is null or p_floor not between 10 and 100 or p_floor%10<>0 then raise exception 'Andar de boss inválido';end if;
 select id into species from eden_private.andares_monster_catalog where level=p_floor order by random() limit 1;
 if species is null then raise exception 'Boss indisponível';end if;
 perform public.andares_board_generate(p_room);
 select * into strict a from eden_private.andares_board_arenas where room_id=p_room;
 delete from eden_private.andares_board_tokens where room_id=p_room and left(token,1)='M';
 insert into eden_private.andares_board_tokens(room_id,token,pos,monster_id) values(p_room,'M1',a.monsters[1],species);
 perform eden_private.andares_reset_initiative(p_room);
 return public.andares_board_state(p_room);
end $function$;
revoke all on function public.andares_board_generate_boss_floor(uuid,integer) from public,anon,authenticated;
grant execute on function public.andares_board_generate_boss_floor(uuid,integer) to authenticated;
notify pgrst,'reload schema';
commit;

