-- SEL-MALI : installation de la base de donnees (a coller UNE SEULE FOIS dans Supabase > SQL Editor > Run)
-- Cree : textes/contact, photos et videos, stockage, et le compte admin (nom 0000 / mot de passe 0000).

create table if not exists public.sel_content(key text primary key check(char_length(key)<=80), value text not null check(char_length(value)<=700), updated_at timestamptz default now());
create table if not exists public.sel_admins(email text primary key);
create table if not exists public.sel_media(id uuid primary key default gen_random_uuid(), kind text not null check(kind in ('photo','video')), url text not null check(char_length(url)<=400), caption text check(char_length(caption)<=120), visible boolean not null default true, created_at timestamptz not null default now());

create or replace function public.sel_is_admin() returns boolean language sql security definer set search_path=public stable as $$ select exists(select 1 from public.sel_admins where lower(email)=lower(coalesce(auth.jwt()->>'email',''))) $$;
revoke execute on function public.sel_is_admin() from public, anon;
grant execute on function public.sel_is_admin() to authenticated;

alter table public.sel_content enable row level security;
alter table public.sel_admins enable row level security;
alter table public.sel_media enable row level security;

drop policy if exists "lecture publique" on public.sel_content;
drop policy if exists "admin ajoute" on public.sel_content;
drop policy if exists "admin modifie" on public.sel_content;
drop policy if exists "admin supprime" on public.sel_content;
create policy "lecture publique" on public.sel_content for select to anon, authenticated using (true);
create policy "admin ajoute" on public.sel_content for insert to authenticated with check (public.sel_is_admin());
create policy "admin modifie" on public.sel_content for update to authenticated using (public.sel_is_admin()) with check (public.sel_is_admin());
create policy "admin supprime" on public.sel_content for delete to authenticated using (public.sel_is_admin());

drop policy if exists "public voit visibles" on public.sel_media;
drop policy if exists "connecte voit" on public.sel_media;
drop policy if exists "admin ajoute" on public.sel_media;
drop policy if exists "admin modifie" on public.sel_media;
drop policy if exists "admin supprime" on public.sel_media;
create policy "public voit visibles" on public.sel_media for select to anon using (visible);
create policy "connecte voit" on public.sel_media for select to authenticated using (visible or public.sel_is_admin());
create policy "admin ajoute" on public.sel_media for insert to authenticated with check (public.sel_is_admin());
create policy "admin modifie" on public.sel_media for update to authenticated using (public.sel_is_admin()) with check (public.sel_is_admin());
create policy "admin supprime" on public.sel_media for delete to authenticated using (public.sel_is_admin());

grant select on public.sel_content, public.sel_media to anon, authenticated;
grant insert, update, delete on public.sel_content, public.sel_media to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values ('sel-media','sel-media',true,52428800,array['image/jpeg','image/png','image/webp','video/mp4','video/webm','video/quicktime']) on conflict (id) do nothing;
drop policy if exists "sel admin envoie" on storage.objects;
drop policy if exists "sel admin voit" on storage.objects;
drop policy if exists "sel admin modifie" on storage.objects;
drop policy if exists "sel admin supprime" on storage.objects;
create policy "sel admin envoie" on storage.objects for insert to authenticated with check (bucket_id='sel-media' and public.sel_is_admin());
create policy "sel admin voit" on storage.objects for select to authenticated using (bucket_id='sel-media');
create policy "sel admin modifie" on storage.objects for update to authenticated using (bucket_id='sel-media' and public.sel_is_admin());
create policy "sel admin supprime" on storage.objects for delete to authenticated using (bucket_id='sel-media' and public.sel_is_admin());

-- Compte admin : nom d'utilisateur 0000, mot de passe 0000 (modifiable ensuite depuis le site : cadenas > Contact)
insert into public.sel_admins(email) values ('0000@sel-admin.com') on conflict do nothing;
do $$
declare uid uuid := gen_random_uuid();
begin
  if not exists (select 1 from auth.users where email='0000@sel-admin.com') then
    insert into auth.users(instance_id,id,aud,role,email,encrypted_password,email_confirmed_at,raw_app_meta_data,raw_user_meta_data,created_at,updated_at,confirmation_token,recovery_token,email_change_token_new,email_change)
    values('00000000-0000-0000-0000-000000000000',uid,'authenticated','authenticated','0000@sel-admin.com',extensions.crypt('0000',extensions.gen_salt('bf')),now(),'{"provider":"email","providers":["email"]}'::jsonb,'{"must_change":false}'::jsonb,now(),now(),'','','','');
    insert into auth.identities(id,user_id,provider_id,identity_data,provider,last_sign_in_at,created_at,updated_at)
    values(gen_random_uuid(),uid,uid::text,jsonb_build_object('sub',uid::text,'email','0000@sel-admin.com','email_verified',true),'email',now(),now(),now());
  end if;
end $$;
select 'Installation terminee';
