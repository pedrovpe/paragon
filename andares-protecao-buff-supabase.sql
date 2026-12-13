-- Andares: proteção e buff em uma única transação, inclusive para bots aliados.
-- Execute após a versão corrigida de andares-bots-aliados-supabase.sql.
begin;
create or replace function public.andares_shield_buff_apply(p_room uuid,p_character uuid,p_skill integer,p_actor_revision bigint,p_placements jsonb) returns jsonb
language plpgsql security definer set search_path='' as $shield_buff$
declare
 actor eden_private.andares_characters;
 d eden_private.andares_buff_templates;
 rev bigint;
 actor_rev bigint;
 placement jsonb;
 targets uuid[]:=array[]::uuid[];
 target_id uuid;
 target_slot text;
 target_revision bigint;
 anchor_pos integer;
 rotation_count integer;
 n integer;
begin
 perform eden_private.andares_board_access(p_room,true);
 if not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado';end if;
 select * into actor from eden_private.andares_characters where id=p_character for update;
 if not found or actor.revision is distinct from p_actor_revision then raise exception 'Sua ficha mudou. Reabra a habilidade.';end if;
 select * into d from eden_private.andares_buff_templates where class_id=actor.class_id and skill_index=p_skill;
 if not found or not exists(select 1 from eden_private.andares_shield_templates s where s.class_id=actor.class_id and s.skill_index=p_skill) then raise exception 'Habilidade de proteção com buff inválida';end if;
 if (actor.state->>'level')::integer<d.required_level or eden_private.andares_grid_total(actor.state->'life')<=0 then raise exception 'Herói indisponível';end if;
 rev:=coalesce((select a.revision from eden_private.andares_board_arenas a where a.room_id=p_room),0);
 if exists(select 1 from eden_private.andares_buffs b where b.room_id=p_room and b.arena_revision=rev and b.caster_id=p_character and b.skill_index=p_skill) then raise exception 'Buff já ativo. Retire o efeito primeiro.';end if;
 if jsonb_typeof(p_placements) is distinct from 'array' then raise exception 'Posições inválidas';end if;
 n:=jsonb_array_length(p_placements);
 if n<1 or n>d.max_targets then raise exception 'Quantidade de alvos inválida';end if;
 -- Validate every target before applying any mold. Existing protected-target and
 -- revision checks are repeated by andares_hero_shield in this same transaction.
 for placement in select value from jsonb_array_elements(p_placements) loop
  if jsonb_typeof(placement) is distinct from 'object' then raise exception 'Posição inválida';end if;
  target_id:=(placement->>'character')::uuid;
  target_slot:=placement->>'token';
  target_revision:=(placement->>'revision')::bigint;
  anchor_pos:=(placement->>'anchor')::integer;
  rotation_count:=(placement->>'rotation')::integer;
  if target_id is null or target_slot is null or target_revision is null or anchor_pos is null or rotation_count is null or target_id=any(targets) then raise exception 'Alvo ou posição inválida';end if;
  if d.target_scope='self' and target_id<>p_character then raise exception 'Habilidade pessoal';end if;
  if d.target_scope='others' and target_id=p_character then raise exception 'Escolha somente aliados';end if;
  targets:=array_append(targets,target_id);
 end loop;
 -- Both the grid updates and the buff insertion either succeed together or roll back together.
 for placement in select value from jsonb_array_elements(p_placements) loop
  select revision into actor_rev from eden_private.andares_characters where id=p_character;
  perform public.andares_hero_shield(p_room,p_character,p_skill,placement->>'token',(placement->>'character')::uuid,actor_rev,(placement->>'revision')::bigint,(placement->>'anchor')::integer,(placement->>'rotation')::integer);
 end loop;
 return public.andares_buff_activate(p_room,p_character,p_skill,targets);
end $shield_buff$;
revoke all on function public.andares_shield_buff_apply(uuid,uuid,integer,bigint,jsonb) from public,anon,authenticated;
grant execute on function public.andares_shield_buff_apply(uuid,uuid,integer,bigint,jsonb) to authenticated;
notify pgrst, 'reload schema';
commit;
