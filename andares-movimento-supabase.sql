-- ANDARES — PARAGON: alcance de movimento por token, validado pelo servidor.
-- Rodar uma vez no SQL Editor após andares-resistencias-supabase.sql.
-- Não modifica fichas salvas, posições, inventários, buffs ou salas existentes.
begin;

alter table eden_private.andares_monster_catalog add column if not exists movement integer not null default 0 check(movement between 0 and 99);
update eden_private.andares_monster_catalog as m set movement=v.movement
from (values
 ('slime',1),
 ('goblin-comum',2),
 ('esqueleto-guerreiro',2),
 ('rato-ocultista',2),
 ('morcegos',3),
 ('aranha-filhote',2),
 ('diabrete',2),
 ('fungo-viscoso',1),
 ('lobo-cinzento',2),
 ('marionete-quebrada',1)
) as v(id,movement) where m.id=v.id;

-- Same effective movement shown on the hero sheet: the saved stat plus active buffs.
create or replace function eden_private.andares_effective_movement(p_room uuid,p_character uuid,p_hero_state jsonb,p_monster_move integer) returns integer
language sql stable set search_path='' as $$
 select case when p_character is null then greatest(0,coalesce(p_monster_move,0))
 else greatest(0,coalesce((p_hero_state->>'move')::integer,0)+coalesce((
  select sum(d.move_bonus)::integer
  from eden_private.andares_buffs b
  join eden_private.andares_buff_templates d on d.class_id=b.class_id and d.skill_index=b.skill_index
  where b.room_id=p_room
    and p_character=any(b.targets)
    and b.arena_revision=coalesce((select a.revision from eden_private.andares_board_arenas a where a.room_id=p_room),0)
 ),0)) end;
$$;
revoke all on function eden_private.andares_effective_movement(uuid,uuid,jsonb,integer) from public,anon,authenticated;

-- Preserve all existing board/attack/resistance fields; add the effective movement.
create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb; master boolean;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'bot',t.is_bot,'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token),'movement',eden_private.andares_effective_movement(p_room,c.id,c.state,m.movement),'hp',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'life') else eden_private.andares_grid_total(t.monster_life) end,'hp_max',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'max') else eden_private.andares_grid_total(m.life) end,'monster_life',t.monster_life,'monster_instance',t.monster_instance,'hero_revision',c.revision,'hero_life',c.state->'life','hero_max',c.state->'max','hero_shield',c.state->'shield','hero_resistances',case when c.id is not null and (master or c.owner_id=auth.uid()) then eden_private.andares_hero_resistances(c.class_id,c.state) else null end,'hero_guard',case when master then c.state->'guard' else null end,'own_state',case when t.owner_id=auth.uid() then c.state else null end) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $$;


-- Reuse the existing orthogonal BFS for the actual path, not just the destination distance.
-- The room lock serializes board actions; the character row lock serializes sheet edits.
create or replace function public.andares_board_move(p_room uuid,p_token text,p_pos integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 master boolean:=eden_private.andares_board_access(p_room,true);
 selected_token eden_private.andares_board_tokens;
 actor_state jsonb;
 base_monster_move integer;
 movement_limit integer;
 blocked integer[];
 occupied integer[];
 distances integer[];
begin
 perform eden_private.andares_board_clean(p_room);
 if p_pos is null or p_pos not between 0 and 80 then raise exception 'Casa inválida';end if;
 select * into selected_token from eden_private.andares_board_tokens t
 where t.room_id=p_room and t.token=p_token and (master or t.owner_id=auth.uid());
 if not found then raise exception 'Você não pode mover este token';end if;
 if p_pos=selected_token.pos then raise exception 'Escolha outra casa';end if;
 if selected_token.owner_id is not null then
  select c.state into actor_state from eden_private.andares_characters c where c.id=selected_token.character_id for update;
  if not found then raise exception 'Ficha indisponível';end if;
 else
  select m.movement into base_monster_move from eden_private.andares_monster_catalog m where m.id=selected_token.monster_id;
  if not found then raise exception 'Monstro indisponível';end if;
 end if;
 movement_limit:=eden_private.andares_effective_movement(p_room,selected_token.character_id,actor_state,base_monster_move);
 select a.walls||array[a.chest] into blocked from eden_private.andares_board_arenas a where a.room_id=p_room;
 blocked:=coalesce(blocked,array[]::integer[]);
 if p_pos=any(blocked) then raise exception 'Parede ou baú bloqueia esta casa';end if;
 select coalesce(array_agg(t.pos),array[]::integer[]) into occupied from eden_private.andares_board_tokens t
  where t.room_id=p_room and t.token<>p_token;
 if p_pos=any(occupied) then raise exception 'Casa ocupada';end if;
 distances:=eden_private.andares_arena_dist(selected_token.pos,blocked||occupied);
 if distances[p_pos] is null or distances[p_pos]<1 or distances[p_pos]>movement_limit then
  raise exception 'Destino fora do alcance de movimento (% espaços)',movement_limit;
 end if;
 update eden_private.andares_board_tokens set pos=p_pos where room_id=p_room and token=p_token;
 return public.andares_board_state(p_room);
end $$;

-- Verify the path solver before committing the migration.
do $check$
declare d integer[];
begin
 d:=eden_private.andares_arena_dist(40,array[41]);
 if d[40]<>0 or d[41]<>-1 or d[42]<>4 or d[39]<>1 then
  raise exception 'Falha na verificação do alcance ortogonal';
 end if;
 d:=eden_private.andares_arena_dist(0,array[]::integer[]);
 if d[1]<>1 or d[9]<>1 or d[10]<>2 or d[80]<>16 then
  raise exception 'Falha na verificação dos limites do tabuleiro';
 end if;
end $check$;

revoke all on function public.andares_board_move(uuid,text,integer) from public,anon,authenticated;
grant execute on function public.andares_board_move(uuid,text,integer) to authenticated;
notify pgrst,'reload schema';
commit;
