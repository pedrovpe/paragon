begin;
insert into eden_private.andares_monster_catalog(id,name,level,life,attack_grid,agi,resistances,damage_types,attack_type,movement) values
('orc-combatente','Orc Combatente',2,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,2,1,2,1,0,0,0,0,1,1,1,1,1,0,0,0,0,0,1,1,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,1,3,1,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,1,'{"fisico":2,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,'["fisico"]'::jsonb,'fisico',2),
('serpente-venenosa','Serpente Venenosa',2,'[0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,2,0,0,1,0,0,0,0,1,0,0,0,3,0,0,0,0,1,0,0,0,1,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,1,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,3,'{"fisico":1,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,'["fisico"]'::jsonb,'fisico',3),
('guarda-do-reino','Guarda do Reino',2,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,2,1,1,0,0,0,0,0,1,1,1,1,1,0,0,0,0,1,3,1,1,1,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,1,'{"fisico":2,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,'["fisico"]'::jsonb,'fisico',1),
('besouro-gigante','Besouro Gigante',2,'[0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,1,2,1,1,1,0,0,0,0,1,1,3,1,1,0,0,0,0,1,1,2,1,1,0,0,0,0,0,1,1,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,1,0,0,0,0,0,0,3,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,1,'{"fisico":2,"arcano":0,"fogo":0,"gelo":1,"raio":0,"sombrio":0}'::jsonb,'["fisico"]'::jsonb,'fisico',2),
('cacador-das-sombras','Caçador das Sombras',2,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,1,3,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,0,0,1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,1,0,0,0,0,0,0,1,1,3,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,3,'{"fisico":0,"arcano":1,"fogo":0,"gelo":0,"raio":0,"sombrio":2}'::jsonb,'["fisico","sombrio"]'::jsonb,'sombrio',3),
('golem-de-pedra','Golem de Pedra',2,'[0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,1,3,1,1,0,0,0,0,1,1,2,1,1,0,0,0,0,1,1,1,1,1,0,0,0,0,1,1,1,1,1,0,0,0,0,1,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,1,3,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,0,'{"fisico":3,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":0}'::jsonb,'["fisico"]'::jsonb,'fisico',1),
('troll-musgoso','Troll Musgoso',2,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,2,1,1,0,0,0,0,0,1,1,3,1,0,0,0,0,0,1,1,2,1,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,1,1,1,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,1,3,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,0,'{"fisico":1,"arcano":0,"fogo":0,"gelo":1,"raio":0,"sombrio":0}'::jsonb,'["fisico"]'::jsonb,'fisico',2),
('homem-rato','Homem Rato',2,'[0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,1,1,1,1,0,0,0,0,0,0,1,3,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,0,1,1,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,3,'{"fisico":1,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,'["fisico"]'::jsonb,'fisico',3),
('carcereiro','Carcereiro',2,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,2,1,1,0,0,0,0,0,1,1,3,1,0,0,0,0,0,0,1,2,1,1,0,0,0,0,1,1,1,1,0,0,0,0,0,1,0,1,1,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,1,'{"fisico":2,"arcano":0,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,'["fisico","sombrio"]'::jsonb,'fisico',2),
('olho-profano','Olho Profano',2,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,1,1,1,0,0,0,0,1,2,3,2,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb,2,'{"fisico":0,"arcano":2,"fogo":0,"gelo":0,"raio":0,"sombrio":1}'::jsonb,'["arcano","sombrio"]'::jsonb,'arcano',2)
on conflict (id) do update set name=excluded.name,level=excluded.level,life=excluded.life,attack_grid=excluded.attack_grid,agi=excluded.agi,resistances=excluded.resistances,damage_types=excluded.damage_types,attack_type=excluded.attack_type,movement=excluded.movement where eden_private.andares_monster_catalog.level=2;
CREATE OR REPLACE FUNCTION public.andares_board_generate_encounter_level(p_room uuid, p_count integer, p_level integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a eden_private.andares_board_arenas; n integer; i integer; species text;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode gerar salas';end if;
 if p_count is null or p_count not between 0 and 4 then raise exception 'Quantidade inválida';end if;
 if p_level is null or p_level not between 1 and 5 then raise exception 'Nível inválido';end if;
 if not exists(select 1 from eden_private.andares_monster_catalog where level=p_level) then raise exception 'Bestiário vazio para o nível indicado';end if;
 -- Same transaction and room row lock as the existing arena generator.
 perform public.andares_board_generate(p_room);
 select * into strict a from eden_private.andares_board_arenas where room_id=p_room;
 delete from eden_private.andares_board_tokens where room_id=p_room and left(token,1)='M';
 n:=case when p_count=0 then 1+floor(random()*4)::integer else p_count end;
 for i in 1..n loop
  select id into species from eden_private.andares_monster_catalog where level=p_level order by random() limit 1;
  insert into eden_private.andares_board_tokens(room_id,token,pos,monster_id) values(p_room,'M'||i,a.monsters[i],species);
 end loop;
 perform eden_private.andares_reset_initiative(p_room);
 return public.andares_board_state(p_room);
end $function$
;
revoke all on function public.andares_board_generate_encounter_level(uuid,integer,integer) from public,anon,authenticated;
grant execute on function public.andares_board_generate_encounter_level(uuid,integer,integer) to authenticated;
notify pgrst,'reload schema';
commit;

