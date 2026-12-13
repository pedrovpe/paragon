-- Andares: moldes de ataque editáveis e dano de heróis contra monstros.
-- Executar após andares-vida-tokens-supabase.sql.
begin;
create or replace function eden_private.andares_valid_attack_grid(g jsonb) returns boolean
language plpgsql immutable set search_path='' as $$
declare i integer;
begin
 if jsonb_typeof(g) is distinct from 'array' then return false;end if;
 if jsonb_array_length(g)<>81 then return false;end if;
 for i in 0..80 loop
  if jsonb_typeof(g->i) is distinct from 'number' or (g->>i) !~ '^[0-9]$' then return false;end if;
 end loop;
 return true;
end $$;
revoke all on function eden_private.andares_valid_attack_grid(jsonb) from public,anon,authenticated;
create or replace function eden_private.andares_validate_state(s jsonb) returns boolean
language plpgsql immutable set search_path='' as $$
declare k text; i integer; n integer; a integer; b integer;
begin
 if s is null or jsonb_typeof(s)<>'object' or octet_length(s::text)>10000 then return false; end if;
 foreach k in array array['max','life','shield'] loop
  if jsonb_typeof(s->k) is distinct from 'array' then return false; end if;
  if jsonb_array_length(s->k)<>81 then return false; end if;
  for i in 0..80 loop
   if jsonb_typeof(s->k->i) is distinct from 'number' or (s->k->>i) !~ '^[0-9]$' then return false; end if;
  end loop;
 end loop;
 for i in 0..80 loop
  a:=(s->'max'->>i)::integer;b:=(s->'life'->>i)::integer;
  if b>a or (a=0 and (s->'shield'->>i)::integer<>0) then return false; end if;
 end loop;
 foreach k in array array['guard','mana','manaMax','cor','agi','ins','esp','level','dice','diceMax','move'] loop
  if jsonb_typeof(s->k) is distinct from 'number' or (s->>k) !~ '^[0-9]{1,3}$' then return false; end if;
  n:=(s->>k)::integer;
  if k='level' and n not between 1 and 12 then return false; end if;
  if k='guard' and n not between 1 and 99 then return false; end if;
  if k='diceMax' and n not between 3 and 6 then return false; end if;
  if k in ('cor','agi','ins','esp','move') and n>99 then return false; end if;
 end loop;
 if s ? 'skillGrids' then
  if jsonb_typeof(s->'skillGrids') is distinct from 'object' then return false;end if;
  for k in select jsonb_object_keys(s->'skillGrids') loop
   if k not in ('0','1','2') or not eden_private.andares_valid_attack_grid(s->'skillGrids'->k) then return false;end if;
  end loop;
 end if;
 return (s->>'mana')::integer<=(s->>'manaMax')::integer and (s->>'dice')::integer<=(s->>'diceMax')::integer;
exception when others then return false;
end $$;
create table if not exists eden_private.andares_attack_templates(
 class_id text not null references eden_private.andares_templates(class_id),
 skill_index integer not null check(skill_index between 0 and 2),
 required_level integer not null check(required_level between 1 and 12),
 cells jsonb not null,
 primary key(class_id,skill_index)
);
alter table eden_private.andares_attack_templates enable row level security;
revoke all on eden_private.andares_attack_templates from public,anon,authenticated;
insert into eden_private.andares_attack_templates(class_id,skill_index,required_level,cells) values
 ('1',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('1',2,12,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,3,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('2',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('2',2,12,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,1,3,2,0,0,0,0,0,1,2,1,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('5',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('5',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,0,0,1,1,0,0,0,0,0,2,3,2,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('5',2,12,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,2,0,1,0,1,0,0,0,2,0,3,0,2,0,0,0,0,0,1,0,2,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('6',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('6',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,1,1,2,3,3,2,2,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('6',2,12,'[0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,2,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('7',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,2,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('7',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,2,0,2,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('7',2,12,'[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,2,2,2,0,0,0,0,1,0,2,3,2,0,1,0,0,0,0,1,0,2,0,0,0,0,0,1,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('8',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('8',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,2,0,0,0,0,0,2,0,0,0,1,0,0,0,0,0,0,3,0,0,0,0,0,0,1,0,0,0,2,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('8',2,12,'[0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,2,0,0,0,0,0,1,2,0,2,0,2,1,0,0,0,0,2,0,2,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('9',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,1,0,0,1,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('9',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('9',2,12,'[0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,3,0,1,0,0,0,1,0,2,0,0,0,1,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('10',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,1,2,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('10',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,2,2,0,0,0,0,0,0,0,0,3,3,0,0,0,0,0,0,1,0,2,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('10',2,12,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,3,2,1,0,0,0,0,0,2,3,2,0,0,0,0,0,0,0,2,0,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('11',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('11',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('11',2,12,'[0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,2,0,0,0,2,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,3,0,0,0,0,0,0,0,2,0,2,0,0,0,0,0,1,0,3,0,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('12',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('12',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,1,0,0,0,0,2,0,0,0,2,0,0,0,0,0,2,3,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('12',2,12,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,2,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('14',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('16',0,1,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb),
 ('16',1,6,'[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,2,2,0,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,2,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]'::jsonb)
on conflict(class_id,skill_index) do update set required_level=excluded.required_level,cells=excluded.cells;
-- Room members can see the current enemy grid for choosing the attack placement.
create or replace function public.andares_board_read(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare result jsonb; master boolean;
begin
 master:=eden_private.andares_board_access(p_room,false);
 select coalesce(jsonb_agg(jsonb_build_object('token',t.token,'pos',t.pos,'kind',case when t.owner_id is null then 'monster' else 'hero' end,'mine',coalesce(t.owner_id=auth.uid(),false),'character_id',t.character_id,'class_id',c.class_id,'monster_id',t.monster_id,'name',coalesce(c.name,m.name,t.token),'hp',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'life') else eden_private.andares_grid_total(t.monster_life) end,'hp_max',case when t.owner_id is not null then eden_private.andares_grid_total(c.state->'max') else eden_private.andares_grid_total(m.life) end,'monster_life',t.monster_life,'monster_instance',t.monster_instance) order by t.token),'[]'::jsonb) into result
 from eden_private.andares_board_tokens t left join eden_private.andares_characters c on c.id=t.character_id
 left join eden_private.andares_monster_catalog m on m.id=t.monster_id
 where t.room_id=p_room and (t.owner_id is null or exists(select 1 from public.eden_health_presence p where p.room_id=p_room and p.owner_id=t.owner_id));
 return result;
end $$;
-- A single authorized attack. Server derives the pattern from the player's saved character,
-- verifies that the actor is on the board and alive, and recomputes damage independently.
create or replace function public.andares_hero_attack(p_room uuid,p_character uuid,p_skill integer,p_token text,p_instance uuid,p_expected jsonb,p_anchor integer,p_rotation integer,p_revision bigint) returns jsonb
language plpgsql security definer set search_path='' as $$
declare actor eden_private.andares_characters; target eden_private.andares_board_tokens; ability eden_private.andares_attack_templates;
 pattern jsonb; next_life jsonb; i integer; x integer; y integer; tmp integer; j integer; dest integer; v integer; current_pv integer; lost integer:=0;
begin
 if eden_private.andares_board_access(p_room,true) then raise exception 'Ataque reservado ao jogador';end if;
 if p_anchor is null or p_anchor not between 0 and 80 or p_rotation is null or p_rotation not between 0 and 3 then raise exception 'Posição de ataque inválida';end if;
 if p_skill is null or p_skill not between 0 and 2 or p_token is null or p_token not in ('M1','M2','M3','M4') or p_instance is null then raise exception 'Ataque inválido';end if;
 select c.* into actor from eden_private.andares_characters c join eden_private.andares_board_tokens t on t.character_id=c.id
 where c.id=p_character and c.owner_id=auth.uid() and t.owner_id=auth.uid() and t.room_id=p_room for update of c;
 if not found then raise exception 'Seu herói precisa estar no combate';end if;
 if actor.revision is distinct from p_revision then raise exception 'Ficha alterada. Reabra a ficha antes de atacar.';end if;
 if coalesce(eden_private.andares_grid_total(actor.state->'life'),0)<=0 then raise exception 'Seu herói está derrotado';end if;
 select * into ability from eden_private.andares_attack_templates where class_id=actor.class_id and skill_index=p_skill;
 if not found then raise exception 'Habilidade de dano inválida';end if;
 if (actor.state->>'level')::integer<ability.required_level then raise exception 'Habilidade ainda não liberada';end if;
 pattern:=coalesce(actor.state->'skillGrids'->(p_skill::text),ability.cells);
 if not eden_private.andares_valid_attack_grid(pattern) then raise exception 'Molde de ataque inválido';end if;
 select * into target from eden_private.andares_board_tokens where room_id=p_room and token=p_token and monster_instance=p_instance and monster_id is not null;
 if not found then raise exception 'Monstro removido ou substituído. Escolha outro alvo.';end if;
 if coalesce(eden_private.andares_grid_total(target.monster_life),0)<=0 then raise exception 'Este monstro já foi derrotado';end if;
 if target.monster_life is distinct from p_expected then raise exception 'A vida do alvo mudou. Confira o novo Grid antes de atacar.';end if;
 if not eden_private.andares_valid_attack_grid(target.monster_life) then raise exception 'Grid do monstro inválido';end if;
 next_life:=target.monster_life;
 for i in 0..80 loop
  v:=(pattern->>i)::integer;
  if v=0 then continue;end if;
  x:=i%9-4;y:=i/9-4;
  for j in 1..p_rotation loop tmp:=x;x:=-y;y:=tmp;end loop;
  x:=x+p_anchor%9;y:=y+p_anchor/9;
  if x not between 0 and 8 or y not between 0 and 8 then continue;end if;
  dest:=y*9+x;current_pv:=(next_life->>dest)::integer;
  lost:=lost+least(current_pv,v);
  next_life:=jsonb_set(next_life,array[dest::text],to_jsonb(greatest(0,current_pv-v)),false);
 end loop;
 if lost=0 then raise exception 'O molde não atinge nenhuma casa com vida';end if;
 update eden_private.andares_board_tokens set monster_life=next_life where room_id=p_room and token=p_token and monster_instance=p_instance;
 return public.andares_board_state(p_room);
end $$;
revoke all on function public.andares_hero_attack(uuid,uuid,integer,text,uuid,jsonb,integer,integer,bigint) from public,anon,authenticated;
grant execute on function public.andares_hero_attack(uuid,uuid,integer,text,uuid,jsonb,integer,integer,bigint) to authenticated;
commit;
