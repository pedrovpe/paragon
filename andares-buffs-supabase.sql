-- Andares: efeitos positivos temporários, ativação e encerramento manual.
-- Executar depois de andares-protecao-aliados-supabase.sql.
begin;
create table if not exists eden_private.andares_buff_templates(
 class_id text not null references eden_private.andares_templates(class_id),
 skill_index integer not null check(skill_index between 0 and 2),
 name text not null, required_level integer not null check(required_level between 1 and 12),
 target_scope text not null check(target_scope in ('self','others','party')),
 max_targets integer not null check(max_targets between 1 and 4),
 attack_bonus integer not null, guard_bonus integer not null, move_bonus integer not null,
 duration text not null, note text not null, primary key(class_id,skill_index)
);
alter table eden_private.andares_buff_templates enable row level security;
revoke all on eden_private.andares_buff_templates from public,anon,authenticated;
insert into eden_private.andares_buff_templates(class_id,skill_index,name,required_level,target_scope,max_targets,attack_bonus,guard_bonus,move_bonus,duration,note) values
 ('1',1,'Postura da Valquíria',6,'self',1,0,0,0,'3 turnos','Dano físico +50%; proteção expira após 3 turnos.'),
 ('2',1,'Fúria Inabalável',6,'self',1,0,0,0,'3 turnos','Dano físico +50%; proteção expira após 3 turnos.'),
 ('9',2,'Valsa das Lâminas',12,'self',1,0,2,0,'Até o próximo turno','Ative somente se acertar pelo menos um dos ataques.'),
 ('13',1,'Sinfonia da Coragem',6,'others',2,1,0,0,'3 rodadas','+1 nos testes de ataque e movimento (não aumenta automaticamente os espaços).'),
 ('14',1,'Marcha dos Heróis',6,'party',4,2,1,1,'3 rodadas','+2 nos testes de ataque, +1 Guarda e +1 espaço de movimento.'),
 ('15',1,'Escudo da Aurora',6,'party',1,0,2,0,'Até acabar a proteção / 3 rodadas','+2 Guarda enquanto restar a proteção desta habilidade.'),
 ('15',2,'Último Bastião',12,'party',4,0,0,0,'2 rodadas','Vida não pode cair abaixo de 1 PV durante o efeito; resolver manualmente.'),
 ('16',0,'Golpe Consagrado',1,'self',1,0,1,0,'Até o próximo turno','Ative somente após acertar o golpe.'),
 ('16',1,'Retaliação Sagrada',6,'self',1,0,0,0,'3 rodadas','Até 2 contra-ataques contra inimigo adjacente; controlar manualmente.'),
 ('16',2,'Fortaleza Sagrada',12,'self',1,0,0,0,'2 rodadas','Aliados a até 2 espaços sofrem metade do dano por casa (arredondado para cima); resolver manualmente.')
on conflict(class_id,skill_index) do update set name=excluded.name,required_level=excluded.required_level,target_scope=excluded.target_scope,max_targets=excluded.max_targets,attack_bonus=excluded.attack_bonus,guard_bonus=excluded.guard_bonus,move_bonus=excluded.move_bonus,duration=excluded.duration,note=excluded.note;

create table if not exists eden_private.andares_buffs(
 id uuid primary key default gen_random_uuid(), room_id uuid not null references eden_private.rooms(id) on delete cascade,
 arena_revision bigint not null, caster_id uuid not null references eden_private.andares_characters(id) on delete cascade,
 class_id text not null, skill_index integer not null, targets uuid[] not null check(cardinality(targets) between 1 and 4),
 foreign key(class_id,skill_index) references eden_private.andares_buff_templates(class_id,skill_index),
 unique(room_id,arena_revision,caster_id,skill_index)
);
alter table eden_private.andares_buffs enable row level security;
revoke all on eden_private.andares_buffs from public,anon,authenticated;
-- The buff is separate from character.state, so edits and removals never corrupt base stats.
create or replace function eden_private.andares_buffs_read(p_room uuid) returns jsonb
language sql stable set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',b.id,'caster',b.caster_id,'caster_name',c.name,'index',b.skill_index,'targets',b.targets,'name',d.name,'attack',d.attack_bonus,'guard',d.guard_bonus,'move',d.move_bonus,'duration',d.duration,'note',d.note) order by b.id),'[]'::jsonb)
 from eden_private.andares_buffs b join eden_private.andares_buff_templates d on d.class_id=b.class_id and d.skill_index=b.skill_index
 join eden_private.andares_characters c on c.id=b.caster_id
 where b.room_id=p_room and b.arena_revision=coalesce((select a.revision from eden_private.andares_board_arenas a where a.room_id=p_room),0);
$$;
revoke all on function eden_private.andares_buffs_read(uuid) from public,anon,authenticated;
create or replace function public.andares_board_state(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare tokens jsonb; a jsonb;
begin
 tokens:=public.andares_board_read(p_room);
 select jsonb_build_object('walls',walls,'chest',chest,'heroes',heroes,'monsters',monsters,'revision',revision) into a from eden_private.andares_board_arenas where room_id=p_room;
 return jsonb_build_object('tokens',tokens,'arena',a,'initiative',eden_private.andares_initiative_order(p_room,tokens),'buffs',eden_private.andares_buffs_read(p_room));
end $$;
create or replace function public.andares_buff_activate(p_room uuid,p_character uuid,p_skill integer,p_targets uuid[]) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; d eden_private.andares_buff_templates; rev bigint; n integer;
begin
 if eden_private.andares_board_access(p_room,true) then raise exception 'Ativação reservada ao jogador';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id and t.owner_id=c.owner_id
 where t.room_id=p_room and c.id=p_character and c.owner_id=auth.uid() for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Herói derrotado';end if;
 select * into d from eden_private.andares_buff_templates where class_id=actor.class_id and skill_index=p_skill;
 if not found then raise exception 'Habilidade sem buff temporário';end if;
 if (actor.state->>'level')::integer<d.required_level then raise exception 'Habilidade ainda não liberada';end if;
 n:=coalesce(cardinality(p_targets),0);
 if n<1 or n>d.max_targets or n<>(select count(distinct v) from unnest(p_targets) v) then raise exception 'Alvos inválidos';end if;
 if d.target_scope='self' and (n<>1 or not p_character=any(p_targets)) then raise exception 'Habilidade pessoal';end if;
 if d.target_scope='others' and p_character=any(p_targets) then raise exception 'Escolha somente aliados';end if;
 if n<>(select count(*) from eden_private.andares_board_tokens t join eden_private.andares_characters c on c.id=t.character_id and c.owner_id=t.owner_id
 where t.room_id=p_room and c.id=any(p_targets) and eden_private.andares_grid_total(c.state->'life')>0
 and exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id)) then raise exception 'Um alvo não está disponível';end if;
 select coalesce((select a.revision from eden_private.andares_board_arenas a where a.room_id=p_room),0) into rev;
 delete from eden_private.andares_buffs where room_id=p_room and arena_revision<>rev;
 if exists(select 1 from eden_private.andares_buffs where room_id=p_room and arena_revision=rev and caster_id=p_character and skill_index=p_skill) then raise exception 'Buff já ativo. Retire o efeito primeiro.';end if;
 insert into eden_private.andares_buffs(room_id,arena_revision,caster_id,class_id,skill_index,targets) values(p_room,rev,p_character,actor.class_id,p_skill,p_targets);
 return public.andares_board_state(p_room);
end $$;
create or replace function public.andares_buff_remove(p_room uuid,p_buff uuid,p_target uuid default null) returns jsonb
language plpgsql security definer set search_path='' as $$
declare master boolean; b eden_private.andares_buffs; caster_owner uuid; remaining uuid[];
begin
 master:=eden_private.andares_board_access(p_room,true);
 select * into b from eden_private.andares_buffs where id=p_buff and room_id=p_room and arena_revision=coalesce((select a.revision from eden_private.andares_board_arenas a where a.room_id=p_room),0);
 if not found then return public.andares_board_state(p_room);end if;
 select owner_id into caster_owner from eden_private.andares_characters where id=b.caster_id;
 if p_target is null then
  if not master and caster_owner is distinct from auth.uid() then raise exception 'Somente o conjurador ou mestre pode retirar de todos';end if;
  delete from eden_private.andares_buffs where id=b.id;
 else
  if not master and caster_owner is distinct from auth.uid() and not exists(select 1 from eden_private.andares_characters where id=p_target and owner_id=auth.uid()) then raise exception 'Alvo não autorizado';end if;
  remaining:=array_remove(b.targets,p_target);
  if cardinality(remaining)=0 then delete from eden_private.andares_buffs where id=b.id;
  else update eden_private.andares_buffs set targets=remaining where id=b.id;end if;
 end if;
 return public.andares_board_state(p_room);
end $$;
revoke all on function public.andares_buff_activate(uuid,uuid,integer,uuid[]),public.andares_buff_remove(uuid,uuid,uuid) from public,anon,authenticated;
grant execute on function public.andares_buff_activate(uuid,uuid,integer,uuid[]),public.andares_buff_remove(uuid,uuid,uuid) to authenticated;
commit;
