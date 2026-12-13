-- Andares online: migração aditiva. Execute uma vez no SQL Editor, após salas-portal-supabase.sql e personagens-supabase.sql.
begin;
create or replace function public.eden_room_create_named(p_world text,p_name text,p_password text,p_limit integer)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); r eden_private.rooms; k text:=lower(btrim(p_name));
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_world is null or p_world not in ('jardim-do-eden','cidadela-sem-sol','andares-board-game') then raise exception 'Universo indisponível'; end if;
 if p_name is null or char_length(btrim(p_name)) not between 3 and 60 then raise exception 'Nome: 3 a 60 caracteres'; end if;
 if p_password is null or char_length(p_password)<4 or octet_length(p_password)>72 then raise exception 'Senha: mínimo 4 caracteres e máximo 72 bytes'; end if;
 if p_limit is null or p_limit not between 1 and 20 then raise exception 'Escolha de 1 a 20 jogadores'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(k,0));
 update eden_private.rooms set name_key=null where name_key=k and expires_at<=now();
 if exists(select 1 from eden_private.rooms where name_key=k) then raise exception 'Já existe uma sala com esse nome'; end if;
 insert into eden_private.rooms(master_id,world_id,room_name,name_key,password_hash,player_limit)
 values(u,p_world,btrim(p_name),k,eden_private.room_password(p_password),p_limit) returning * into r;
 return jsonb_build_object('room',r.id,'owner',r.owner_token,'name',r.room_name,'world',r.world_id,'limit',r.player_limit,'snapshot',r.snapshot);
end $$;


create table if not exists eden_private.andares_templates(class_id text primary key,name text not null,initial_state jsonb not null);
insert into eden_private.andares_templates(class_id,name,initial_state) values
('1','Guerreira','{"hp":14,"guard":10,"mana":8,"cor":1,"agi":2,"ins":1,"esp":0,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,1,2,2,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,1,2,2,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":8,"diceMax":3}'::jsonb),
('2','Guerreiro','{"hp":16,"guard":9,"mana":8,"cor":2,"agi":1,"ins":1,"esp":0,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,2,1,2,0,0,0,0,0,0,2,1,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,2,1,2,0,0,0,0,0,0,2,1,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":8,"diceMax":3}'::jsonb),
('3','Clériga','{"hp":12,"guard":9,"mana":12,"cor":0,"agi":1,"ins":1,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('4','Clérigo','{"hp":14,"guard":9,"mana":12,"cor":1,"agi":1,"ins":0,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,2,1,2,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,2,1,2,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('5','Arqueira','{"hp":12,"guard":10,"mana":8,"cor":0,"agi":2,"ins":2,"esp":0,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,1,0,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,1,0,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":8,"diceMax":3}'::jsonb),
('6','Arqueiro','{"hp":14,"guard":10,"mana":8,"cor":1,"agi":2,"ins":1,"esp":0,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,1,2,1,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,1,1,2,1,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":8,"diceMax":3}'::jsonb),
('7','Maga','{"hp":12,"guard":9,"mana":12,"cor":0,"agi":1,"ins":1,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('8','Mago','{"hp":12,"guard":8,"mana":12,"cor":0,"agi":0,"ins":2,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('9','Ladina','{"hp":12,"guard":10,"mana":8,"cor":0,"agi":2,"ins":2,"esp":0,"move":4,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,2,1,1,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,0,2,1,1,0,0,0,0,0,0,0,2,1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":8,"diceMax":3}'::jsonb),
('10','Ladino','{"hp":12,"guard":10,"mana":8,"cor":0,"agi":2,"ins":2,"esp":0,"move":4,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,2,1,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,2,1,1,0,0,0,0,0,0,0,2,0,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":8,"diceMax":3}'::jsonb),
('11','Necromante F','{"hp":12,"guard":9,"mana":12,"cor":0,"agi":1,"ins":1,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,2,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,2,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('12','Necromante M','{"hp":14,"guard":8,"mana":12,"cor":1,"agi":0,"ins":1,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,2,1,1,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,1,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,2,1,1,0,0,0,0,0,1,0,2,0,1,0,0,0,0,0,1,0,2,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('13','Bardo F','{"hp":12,"guard":9,"mana":12,"cor":0,"agi":1,"ins":1,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0,0,2,1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('14','Bardo M','{"hp":14,"guard":9,"mana":12,"cor":1,"agi":1,"ins":0,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,1,0,0,0,0,0,0,2,1,2,0,0,0,0,0,0,1,1,0,1,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,1,1,0,0,0,0,0,0,2,1,2,0,0,0,0,0,0,1,1,0,1,0,0,0,0,0,0,2,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('15','Paladina','{"hp":14,"guard":9,"mana":12,"cor":1,"agi":1,"ins":0,"esp":2,"move":3,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,2,1,0,0,0,0,0,1,2,1,1,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,2,1,0,0,0,0,0,1,2,1,1,0,0,0,0,0,0,1,2,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb),
('16','Paladino','{"hp":16,"guard":8,"mana":12,"cor":2,"agi":0,"ins":0,"esp":2,"move":2,"level":1,"dice":0,"max":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,2,1,0,0,0,0,1,1,2,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"life":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,2,1,2,1,0,0,0,0,1,1,2,1,0,0,0,0,0,0,1,2,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"shield":[0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0],"manaMax":12,"diceMax":3}'::jsonb)
on conflict(class_id) do update set name=excluded.name,initial_state=excluded.initial_state;
create table if not exists eden_private.andares_characters(
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 class_id text not null references eden_private.andares_templates(class_id),
 name text not null,
 state jsonb not null,
 revision bigint not null default 0,
 created_at timestamptz not null default now(),
 unique(owner_id,class_id)
);
alter table eden_private.andares_templates enable row level security;
alter table eden_private.andares_characters enable row level security;
revoke all on eden_private.andares_templates,eden_private.andares_characters from public,anon,authenticated;
create or replace function eden_private.andares_require_room(p_room uuid) returns uuid
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();
begin
 if u is null or not exists(select 1 from eden_private.rooms r join public.eden_health_presence p on p.room_id=r.id where r.id=p_room and r.world_id='andares-board-game' and r.expires_at>now() and p.owner_id=u) then raise exception 'Entre em uma sala de Andares primeiro'; end if;
 return u;
end $$;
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
 return (s->>'mana')::integer<=(s->>'manaMax')::integer and (s->>'dice')::integer<=(s->>'diceMax')::integer;
exception when others then return false;
end $$;
create or replace function public.andares_character_list(p_room uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); result jsonb;
begin
 select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'revision',c.revision) order by c.created_at),'[]'::jsonb) into result from eden_private.andares_characters c where c.owner_id=u;return result;
end $$;
create or replace function public.andares_character_create(p_room uuid,p_class text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); t eden_private.andares_templates; c eden_private.andares_characters;
begin
 select * into t from eden_private.andares_templates where class_id=p_class;if not found then raise exception 'Classe inválida';end if;
 insert into eden_private.andares_characters(owner_id,class_id,name,state) values(u,t.class_id,t.name,t.initial_state) on conflict(owner_id,class_id) do nothing;
 select * into c from eden_private.andares_characters where owner_id=u and class_id=p_class;
 return jsonb_build_object('id',c.id,'class_id',c.class_id,'name',c.name,'state',c.state,'revision',c.revision);
end $$;
create or replace function public.andares_character_save(p_room uuid,p_id uuid,p_revision bigint,p_state jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare u uuid:=eden_private.andares_require_room(p_room); c eden_private.andares_characters;
begin
 if not eden_private.andares_validate_state(p_state) then raise exception 'Ficha inválida';end if;
 update eden_private.andares_characters set state=p_state,revision=revision+1 where id=p_id and owner_id=u and revision=p_revision returning * into c;
 if not found then raise exception 'Ficha alterada em outro dispositivo ou indisponível. Reabra a ficha.';end if;
 return jsonb_build_object('revision',c.revision,'state',c.state);
end $$;
revoke all on function eden_private.andares_require_room(uuid),eden_private.andares_validate_state(jsonb) from public,anon,authenticated;
revoke all on function public.andares_character_list(uuid),public.andares_character_create(uuid,text),public.andares_character_save(uuid,uuid,bigint,jsonb) from public,anon,authenticated;
grant execute on function public.andares_character_list(uuid),public.andares_character_create(uuid,text),public.andares_character_save(uuid,uuid,bigint,jsonb) to authenticated;
revoke all on function public.eden_room_create_named(text,text,text,integer) from public,anon,authenticated;
grant execute on function public.eden_room_create_named(text,text,text,integer) to authenticated;
commit;
