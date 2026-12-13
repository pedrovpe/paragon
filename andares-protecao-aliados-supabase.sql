-- Andares: habilidades de proteção aplicadas aos heróis da sala.
-- Executar após andares-iniciativa-automatica-supabase.sql.
begin;
create table if not exists eden_private.andares_shield_templates(
 class_id text not null references eden_private.andares_templates(class_id),
 skill_index integer not null check(skill_index between 0 and 2),
 required_level integer not null check(required_level between 1 and 12),
 self_only boolean not null,
 cells jsonb not null,
 primary key(class_id,skill_index)
);
alter table eden_private.andares_shield_templates enable row level security;
revoke all on eden_private.andares_shield_templates from public,anon,authenticated;
insert into eden_private.andares_shield_templates(class_id,skill_index,required_level,self_only,cells) values
 ('1',1,6,true,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('2',1,6,true,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('3',1,6,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,1,2,0,2,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('13',1,6,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('15',0,1,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('15',1,6,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,2,1,0,0,0,0,0,0,2,2,1,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('15',2,12,false,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,2,1,1,0,0,0,0,1,2,2,2,1,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('16',2,12,true,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,2,1,1,0,0,0,0,2,2,2,2,1,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb)
on conflict(class_id,skill_index) do update set required_level=excluded.required_level,self_only=excluded.self_only,cells=excluded.cells;
-- Room members see only the shared combat grids and revisions of other heroes, not their full character state.
create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb; master boolean;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token),'hp',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'life') else eden_private.andares_grid_total(t.monster_life) end,'hp_max',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'max') else eden_private.andares_grid_total(m.life) end,'monster_life',t.monster_life,'monster_instance',t.monster_instance,'hero_revision',c.revision,'hero_life',c.state->'life','hero_max',c.state->'max','hero_shield',c.state->'shield','hero_guard',case when master then c.state->'guard' else null end,'own_state',case when t.owner_id=auth.uid() then c.state else null end) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $$;
create or replace function public.andares_hero_shield(p_room uuid,p_character uuid,p_skill integer,p_target text,p_target_character uuid,p_actor_revision bigint,p_target_revision bigint,p_anchor integer,p_rotation integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_characters; ability eden_private.andares_shield_templates;
 next_shield jsonb; i integer; j integer; x integer; y integer; tmp integer; dest integer; v integer; old_value integer; added integer:=0;
begin
 if eden_private.andares_board_access(p_room,true) then raise exception 'Proteção reservada ao jogador';end if;
 if p_skill is null or p_skill not between 0 and 2 or p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Molde inválido';end if;
 if p_target is null or p_target not in ('H1','H2','H3','H4') or p_character is null or p_target_character is null then raise exception 'Alvo inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where c.id=p_character and c.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if actor.revision is distinct from p_actor_revision then raise exception 'Sua ficha mudou. Confira novamente.';end if;
 if not eden_private.andares_validate_state(actor.state) or coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Herói indisponível';end if;
 select * into ability from eden_private.andares_shield_templates where class_id=actor.class_id and skill_index=p_skill;
 if not found then raise exception 'Habilidade de proteção inválida';end if;
 if (actor.state->>'level')::integer<ability.required_level then raise exception 'Habilidade ainda não liberada';end if;
 if ability.self_only and p_character<>p_target_character then raise exception 'Esta habilidade é pessoal';end if;
 if not eden_private.andares_valid_attack_grid(ability.cells) then raise exception 'Molde inválido';end if;
 select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and t.token=p_target and c.id=p_target_character
 and exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id) for update of c;
 if not found then raise exception 'Herói não está mais no combate';end if;
 if target.revision is distinct from p_target_revision then raise exception 'A ficha do alvo mudou. Confira o novo Grid.';end if;
 if not eden_private.andares_validate_state(target.state) or coalesce(eden_private.andares_grid_total(target.state->'life'),0)<=0 then raise exception 'Alvo derrotado ou indisponível';end if;
 next_shield:=target.state->'shield';
 for i in 0..80 loop
  v:=(ability.cells->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;
  if (target.state->'max'->>dest)::integer=0 then continue;end if;
  old_value:=(next_shield->>dest)::integer;
  added:=added+least(9-old_value,v);
  next_shield:=jsonb_set(next_shield,array[dest::text],to_jsonb(least(9,old_value+v)),false);
 end loop;
 if added=0 then raise exception 'O molde não adiciona proteção a nenhuma casa';end if;
 update eden_private.andares_characters set state=jsonb_set(state,'{shield}',next_shield),revision=revision+1 where id=target.id;
 return public.andares_board_state(p_room);
end $$;
revoke all on function public.andares_hero_shield(uuid,uuid,integer,text,uuid,bigint,bigint,integer,integer) from public,anon,authenticated;
grant execute on function public.andares_hero_shield(uuid,uuid,integer,text,uuid,bigint,bigint,integer,integer) to authenticated;
commit;
