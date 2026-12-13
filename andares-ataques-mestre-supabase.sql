-- Andares — ataque dos monstros contra heróis e atualização das fichas na sala.
-- Executar após andares-ataques-supabase.sql. Não reexecutar migrações anteriores.
begin;
alter table eden_private.andares_monster_catalog add column if not exists attack_grid jsonb;
update eden_private.andares_monster_catalog m set attack_grid=v.cells from (values
 ('slime','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('goblin-comum','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('esqueleto-guerreiro','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('rato-ocultista','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('morcegos','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('aranha-filhote','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('diabrete','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('fungo-viscoso','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('lobo-cinzento','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('marionete-quebrada','[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb)
) v(id,cells) where m.id=v.id;
create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb; master boolean;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token),'hp',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'life') else eden_private.andares_grid_total(t.monster_life) end,'hp_max',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'max') else eden_private.andares_grid_total(m.life) end,'monster_life',t.monster_life,'monster_instance',t.monster_instance,'hero_revision',case when master or t.owner_id=auth.uid() then c.revision else null end,'hero_life',case when master then c.state->'life' else null end,'hero_max',case when master then c.state->'max' else null end,'hero_shield',case when master then c.state->'shield' else null end,'hero_guard',case when master then c.state->'guard' else null end,'own_state',case when t.owner_id=auth.uid() then c.state else null end) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $$;
-- Only the master can damage an active hero. Read the monster's server-side mold,
-- check the exact instance and target revision, then consume protection before PV.
create or replace function public.andares_monster_attack(p_room uuid,p_attacker text,p_instance uuid,p_target text,p_character uuid,p_revision bigint,p_anchor integer,p_rotation integer) returns jsonb
language plpgsql security definer set search_path='' as $$
declare attacker eden_private.andares_board_tokens; target eden_private.andares_characters;
 pattern jsonb; next_life jsonb; next_shield jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; protection integer; absorbed integer; lost integer:=0; blocked integer:=0;
begin
 if not eden_private.andares_board_access(p_room,true) then raise exception 'Somente o mestre pode atacar com monstros';end if;
 if p_attacker is null or p_attacker not in ('M1','M2','M3','M4') or p_instance is null or p_target is null or p_target not in ('H1','H2','H3','H4') or p_character is null then raise exception 'Ataque inválido';end if;
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição inválida';end if;
 select * into attacker from eden_private.andares_board_tokens where room_id=p_room and token=p_attacker and monster_instance=p_instance and monster_id is not null;
 if not found then raise exception 'Monstro removido ou substituído';end if;
 if coalesce(eden_private.andares_grid_total(attacker.monster_life),0)<=0 then raise exception 'Monstro derrotado';end if;
 select attack_grid into pattern from eden_private.andares_monster_catalog where id=attacker.monster_id;
 if not eden_private.andares_valid_attack_grid(pattern) then raise exception 'Molde de ataque inválido';end if;
 select c.* into target from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and t.token=p_target and c.id=p_character
 and exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=c.owner_id) for update of c;
 if not found then raise exception 'Herói não está mais no combate';end if;
 if target.revision is distinct from p_revision then raise exception 'Ficha do herói alterada. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_validate_state(target.state) then raise exception 'Ficha do herói inválida';end if;
 if eden_private.andares_grid_total(target.state->'life')<=0 then raise exception 'Herói derrotado';end if;
 next_life:=target.state->'life'; next_shield:=target.state->'shield';
 for i in 0..80 loop
  v:=(pattern->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;
  if (target.state->'max'->>dest)::integer=0 then continue;end if;
  protection:=(next_shield->>dest)::integer;current_pv:=(next_life->>dest)::integer;
  absorbed:=least(protection,v);blocked:=blocked+absorbed;v:=v-absorbed;
  lost:=lost+least(current_pv,v);
  next_shield:=jsonb_set(next_shield,array[dest::text],to_jsonb(protection-absorbed),false);
  next_life:=jsonb_set(next_life,array[dest::text],to_jsonb(greatest(0,current_pv-v)),false);
 end loop;
 if lost+blocked=0 then raise exception 'O molde não atinge vida ou proteção';end if;
 update eden_private.andares_characters set state=jsonb_set(jsonb_set(state,'{life}',next_life),'{shield}',next_shield),revision=revision+1 where id=target.id;
 return public.andares_board_state(p_room);
end $$;
revoke all on function public.andares_monster_attack(uuid,text,uuid,text,uuid,bigint,integer,integer) from public,anon,authenticated;
grant execute on function public.andares_monster_attack(uuid,text,uuid,text,uuid,bigint,integer,integer) to authenticated;
commit;
