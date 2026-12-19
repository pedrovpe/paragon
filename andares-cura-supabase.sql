begin;
-- Server-authoritative heal molds: same immutable grids as the actual class cards.
create or replace function eden_private.andares_heal_result(p_pattern jsonb,p_life jsonb,p_max jsonb,p_anchor integer,p_rotation integer)
returns jsonb language plpgsql immutable set search_path='' as $$
declare next_life jsonb:=p_life; i integer; j integer; x integer; y integer; tmp integer; dest integer; v integer;
begin
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Molde inválido';end if;
 if not coalesce(eden_private.andares_valid_attack_grid(p_pattern),false) or not coalesce(eden_private.andares_valid_attack_grid(p_life),false) or not coalesce(eden_private.andares_valid_attack_grid(p_max),false) then raise exception 'Grid inválido';end if;
 for i in 0..80 loop
  v:=(p_pattern->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;
  next_life:=jsonb_set(next_life,array[dest::text],to_jsonb(least((p_max->>dest)::integer,(next_life->>dest)::integer+v)),false);
 end loop;
 return next_life;
end $$;
revoke all on function eden_private.andares_heal_result(jsonb,jsonb,jsonb,integer,integer) from public,anon,authenticated;
create or replace function public.andares_hero_heal(p_room uuid,p_character uuid,p_skill integer,p_target text,p_target_character uuid,p_actor_revision bigint,p_target_revision bigint,p_anchor integer,p_rotation integer)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_characters; pattern jsonb; required_level integer; revive boolean; next_life jsonb; gained integer; source_token text; arena_rev text; source_info jsonb; target_info jsonb;
begin
 perform eden_private.andares_board_access(p_room,true);
 if p_target is null or p_target not in ('H1','H2','H3','H4') or p_character is null or p_target_character is null then raise exception 'Alvo inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where c.id=p_character and c.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found or not eden_private.andares_actor_authorized(p_room,p_character) then raise exception 'Personagem não autorizado ou fora do combate';end if;
 if actor.revision is distinct from p_actor_revision then raise exception 'Sua ficha mudou. Confira novamente.';end if;
 if not eden_private.andares_validate_state(actor.state) or coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
 select v.cells,v.min_level,v.can_revive into pattern,required_level,revive from (values
('3',0,1,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('3',2,12,true,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,0,2,0,0,0,0,0,1,2,0,2,1,0,0,0,0,0,1,3,1,0,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('4',0,1,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('4',1,6,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('4',2,12,true,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,3,2,0,0,0,0,0,1,1,0,1,1,0,0,0,0,2,0,3,0,2,0,0,0,0,0,1,3,1,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
('13',2,12,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,2,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb)
 ) as v(class_id,skill_index,min_level,can_revive,cells) where v.class_id=actor.class_id and v.skill_index=p_skill;
 if not found then raise exception 'Habilidade de cura inválida';end if;
 if (actor.state->>'level')::integer<required_level then raise exception 'Habilidade ainda não liberada';end if;
 select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and t.token=p_target and c.id=p_target_character
 and (t.is_bot or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id)) for update of c;
 if not found then raise exception 'Herói não está mais no combate';end if;
 if target.revision is distinct from p_target_revision then raise exception 'A ficha do alvo mudou. Confira o novo Grid.';end if;
 if not eden_private.andares_validate_state(target.state) or (coalesce(eden_private.andares_grid_total(target.state->'life'),0)<=0 and not revive) then raise exception 'Alvo derrotado ou indisponível';end if;
 next_life:=eden_private.andares_heal_result(pattern,target.state->'life',target.state->'max',p_anchor,p_rotation);
 gained:=eden_private.andares_grid_total(next_life)-eden_private.andares_grid_total(target.state->'life');
 if gained<=0 then raise exception 'O molde não recupera nenhuma casa de vida';end if;
 select t.token into source_token from eden_private.andares_board_tokens t where t.room_id=p_room and t.character_id=actor.id;
 source_info:=jsonb_build_object('token',source_token,'kind','hero','name',actor.name,'class_id',actor.class_id);
 target_info:=jsonb_build_object('token',p_target,'kind','hero','name',target.name,'class_id',target.class_id);
 select revision::text into arena_rev from eden_private.andares_board_arenas where room_id=p_room;
 update eden_private.andares_characters set state=jsonb_set(state,'{life}',next_life),revision=revision+1 where id=target.id;
 insert into eden_private.andares_damage_events(room_id,arena_revision,payload)
 values(p_room,arena_rev,jsonb_build_object('kind','heal','attacker',source_info,'target',target_info,'before',target.state->'life','after',next_life,'max',target.state->'max','shieldBefore',target.state->'shield','shieldAfter',target.state->'shield','healed',gained));
 delete from eden_private.andares_damage_events where room_id=p_room and (created_at<clock_timestamp()-interval '2 minutes' or id not in (select id from eden_private.andares_damage_events where room_id=p_room order by id desc limit 40));
 return public.andares_board_state(p_room);
end $$;
revoke all on function public.andares_hero_heal(uuid,uuid,integer,text,uuid,bigint,bigint,integer,integer) from public,anon,authenticated;
grant execute on function public.andares_hero_heal(uuid,uuid,integer,text,uuid,bigint,bigint,integer,integer) to authenticated;
notify pgrst,'reload schema';
commit;
