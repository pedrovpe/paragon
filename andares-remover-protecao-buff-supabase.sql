-- Andares: ao encerrar um buff, remover somente a proteção restante concedida por ele.
-- Execute após andares-protecao-buff-supabase.sql. Pode reexecutar esta migração.
-- Buffs já ativos antes desta migração não possuem origem de proteção registrada.
begin;

create table if not exists eden_private.andares_buff_shields(
 buff_id uuid not null references eden_private.andares_buffs(id) on delete cascade,
 target_id uuid not null references eden_private.andares_characters(id) on delete cascade,
 remaining_grid jsonb not null,
 grant_order bigint generated always as identity,
 primary key(buff_id,target_id),
 check(jsonb_typeof(remaining_grid)='array' and jsonb_array_length(remaining_grid)=81)
);
create index if not exists andares_buff_shields_target_idx on eden_private.andares_buff_shields(target_id,grant_order);
alter table eden_private.andares_buff_shields enable row level security;
revoke all on eden_private.andares_buff_shields from public,anon,authenticated;

-- Shield reductions (damage, manual edits, life-grid resizing) consume ordinary
-- protection first, then the oldest registered buff shield, cell by cell.
-- This also covers saves through the existing player and allied-bot RPCs.
create or replace function eden_private.andares_track_shield_consumption() returns trigger
language plpgsql security definer set search_path='' as $track_shield$
declare
 i integer; old_value integer; new_value integer; tracked integer; loss integer;
 source record; available integer; consumed integer;
begin
 if old.state->'shield' is not distinct from new.state->'shield' then return new;end if;
 if not exists(select 1 from eden_private.andares_buff_shields s where s.target_id=old.id) then return new;end if;
 for i in 0..80 loop
  old_value:=coalesce((old.state->'shield'->>i)::integer,0);
  new_value:=coalesce((new.state->'shield'->>i)::integer,0);
  if new_value>=old_value then continue;end if;
  select coalesce(sum((s.remaining_grid->>i)::integer),0)::integer into tracked
   from eden_private.andares_buff_shields s where s.target_id=old.id;
  loss:=greatest(0,old_value-new_value-greatest(0,old_value-tracked));
  if loss=0 then continue;end if;
  for source in select s.buff_id,s.remaining_grid from eden_private.andares_buff_shields s
    where s.target_id=old.id and (s.remaining_grid->>i)::integer>0
    order by s.grant_order for update
  loop
   available:=(source.remaining_grid->>i)::integer;
   consumed:=least(available,loss);
   update eden_private.andares_buff_shields s
    set remaining_grid=jsonb_set(s.remaining_grid,array[i::text],to_jsonb(available-consumed),false)
    where s.buff_id=source.buff_id and s.target_id=old.id;
   loss:=loss-consumed;
   exit when loss=0;
  end loop;
 end loop;
 return new;
end $track_shield$;
drop trigger if exists andares_track_shield_consumption on eden_private.andares_characters;
create trigger andares_track_shield_consumption before update of state on eden_private.andares_characters
 for each row execute function eden_private.andares_track_shield_consumption();

-- Expiration/removal of a buff (or of just one recipient) subtracts its
-- unspent contribution, not the full shield grid. Delete the ledger entry
-- before the character update so its removal is not charged to other buffs.
create or replace function eden_private.andares_release_buff_shields() returns trigger
language plpgsql security definer set search_path='' as $release_shield$
declare
 target_ids uuid[]; target_uuid uuid; current_state jsonb; remaining jsonb;
 next_grid jsonb; old_value integer; amount integer; removed integer; i integer;
begin
 if tg_op='DELETE' then target_ids:=old.targets;
 else
  select coalesce(array_agg(v),array[]::uuid[]) into target_ids from unnest(old.targets) v where not(v=any(new.targets));
 end if;
 for target_uuid in select distinct v from unnest(target_ids) v order by v loop
  select c.state into current_state from eden_private.andares_characters c where c.id=target_uuid for update;
  if not found then continue;end if;
  delete from eden_private.andares_buff_shields s where s.buff_id=old.id and s.target_id=target_uuid returning s.remaining_grid into remaining;
  if not found then continue;end if;
  next_grid:=current_state->'shield';removed:=0;
  for i in 0..80 loop
   old_value:=(next_grid->>i)::integer;
   amount:=least(old_value,(remaining->>i)::integer);
   if amount>0 then
    next_grid:=jsonb_set(next_grid,array[i::text],to_jsonb(old_value-amount),false);
    removed:=removed+amount;
   end if;
  end loop;
  if removed>0 then
   update eden_private.andares_characters c set state=jsonb_set(c.state,'{shield}',next_grid),revision=c.revision+1 where c.id=target_uuid;
  end if;
 end loop;
 if tg_op='DELETE' then return old;end if;
 return new;
end $release_shield$;
drop trigger if exists andares_release_buff_shields_delete on eden_private.andares_buffs;
create trigger andares_release_buff_shields_delete before delete on eden_private.andares_buffs
 for each row execute function eden_private.andares_release_buff_shields();
drop trigger if exists andares_release_buff_shields_targets on eden_private.andares_buffs;
create trigger andares_release_buff_shields_targets before update of targets on eden_private.andares_buffs
 for each row execute function eden_private.andares_release_buff_shields();

-- New arenas already expire the old buffs visually; release their shields too.
create or replace function eden_private.andares_release_previous_arena_buffs() returns trigger
language plpgsql security definer set search_path='' as $arena_shield$
begin
 delete from eden_private.andares_buffs b where b.room_id=new.room_id and b.arena_revision<>new.revision;
 return new;
end $arena_shield$;
drop trigger if exists andares_release_previous_arena_buffs on eden_private.andares_board_arenas;
create trigger andares_release_previous_arena_buffs after insert or update of revision on eden_private.andares_board_arenas
 for each row execute function eden_private.andares_release_previous_arena_buffs();
revoke all on function eden_private.andares_track_shield_consumption(),eden_private.andares_release_buff_shields(),eden_private.andares_release_previous_arena_buffs() from public,anon,authenticated;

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
 before_grid jsonb;
 after_grid jsonb;
 granted_grid jsonb;
 grants jsonb:='[]'::jsonb;
 grant_item jsonb;
 active_id uuid;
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
  target_id:=(placement->>'character')::uuid;
  select state->'shield' into before_grid from eden_private.andares_characters where id=target_id for update;
  perform public.andares_hero_shield(p_room,p_character,p_skill,placement->>'token',target_id,actor_rev,(placement->>'revision')::bigint,(placement->>'anchor')::integer,(placement->>'rotation')::integer);
  select state->'shield' into after_grid from eden_private.andares_characters where id=target_id;
  select jsonb_agg(greatest(0,(after_grid->>i)::integer-(before_grid->>i)::integer) order by i) into granted_grid from generate_series(0,80) i;
  grants:=grants||jsonb_build_array(jsonb_build_object('target',target_id,'grid',granted_grid));
 end loop;
 perform public.andares_buff_activate(p_room,p_character,p_skill,targets);
 select b.id into strict active_id from eden_private.andares_buffs b where b.room_id=p_room and b.arena_revision=rev and b.caster_id=p_character and b.skill_index=p_skill;
 for grant_item in select value from jsonb_array_elements(grants) loop
  insert into eden_private.andares_buff_shields(buff_id,target_id,remaining_grid)
  values(active_id,(grant_item->>'target')::uuid,grant_item->'grid');
 end loop;
 return public.andares_board_state(p_room);
end $shield_buff$;

revoke all on function public.andares_shield_buff_apply(uuid,uuid,integer,bigint,jsonb) from public,anon,authenticated;
grant execute on function public.andares_shield_buff_apply(uuid,uuid,integer,bigint,jsonb) to authenticated;
notify pgrst, 'reload schema';
commit;
