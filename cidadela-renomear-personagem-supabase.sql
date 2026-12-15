-- Cidadela sem Sol: alteração do nome do próprio personagem.
-- Execute após personagens-supabase.sql. Não altera dados existentes.
begin;
create or replace function public.eden_character_rename(p_room uuid,p_character uuid,p_name text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); c public.eden_characters;
begin
 if u is null then raise exception 'Login obrigatório'; end if;
 if p_name is null or char_length(btrim(p_name)) not between 1 and 60 then
  raise exception 'Informe um nome de 1 a 60 caracteres';
 end if;
 perform eden_private.require_character(p_room,p_character);
 if not exists(select 1 from eden_private.rooms where id=p_room and world_id='cidadela-sem-sol' and expires_at>now()) then
  raise exception 'Esta opção é exclusiva da Cidadela sem Sol';
 end if;
 update public.eden_characters set name=btrim(p_name)
 where id=p_character and owner_id=u and world_id='cidadela-sem-sol'
 returning * into c;
 if not found then raise exception 'Personagem indisponível'; end if;
 return jsonb_build_object('id',c.id,'name',c.name);
end $$;
revoke all on function public.eden_character_rename(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.eden_character_rename(uuid,uuid,text) to authenticated;
notify pgrst,'reload schema';
commit;
