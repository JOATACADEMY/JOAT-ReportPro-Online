-- JOAT-ReportPro Online Master App - initial schema
-- Review this script before applying it to a live project.
create extension if not exists pgcrypto;

create table if not exists public.schools (
  id uuid primary key default gen_random_uuid(),
  school_code text not null unique,
  name text not null,
  status text not null default 'pending' check (status in ('pending','active','suspended')),
  created_at timestamptz not null default now()
);

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  display_name text,
  platform_role text not null default 'teacher' check (platform_role in ('owner','school_admin','teacher')),
  created_at timestamptz not null default now()
);

create table if not exists public.school_members (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  member_role text not null check (member_role in ('school_admin','teacher')),
  status text not null default 'pending' check (status in ('pending','active','suspended')),
  created_at timestamptz not null default now(),
  unique(school_id,user_id)
);

create table if not exists public.school_folders (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete cascade,
  name text not null,
  description text,
  password_hash text not null,
  created_by uuid not null references public.profiles(id),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique(school_id,name)
);

create table if not exists public.school_documents (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete cascade,
  folder_id uuid not null references public.school_folders(id) on delete cascade,
  title text not null,
  original_storage_path text not null,
  mime_type text,
  uploaded_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  is_active boolean not null default true
);

create table if not exists public.working_documents (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.schools(id) on delete cascade,
  folder_id uuid not null references public.school_folders(id) on delete cascade,
  source_document_id uuid references public.school_documents(id) on delete set null,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  storage_path text not null,
  expires_at timestamptz not null default (now() + interval '30 days'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.folder_unlocks (
  user_id uuid not null references public.profiles(id) on delete cascade,
  folder_id uuid not null references public.school_folders(id) on delete cascade,
  unlocked_until timestamptz not null,
  primary key(user_id,folder_id)
);

create table if not exists public.activity_log (
  id bigint generated always as identity primary key,
  school_id uuid references public.schools(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  action text not null,
  target_type text,
  target_id uuid,
  created_at timestamptz not null default now()
);

create index if not exists idx_members_user on public.school_members(user_id,status);
create index if not exists idx_documents_folder on public.school_documents(folder_id,is_active);
create index if not exists idx_working_expiry on public.working_documents(expires_at);

create or replace function public.is_platform_owner()
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.profiles p where p.id=auth.uid() and p.platform_role='owner') $$;

create or replace function public.is_school_admin(target_school uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select public.is_platform_owner() or exists(
  select 1 from public.school_members m where m.school_id=target_school and m.user_id=auth.uid()
  and m.member_role='school_admin' and m.status='active'
) $$;

create or replace function public.is_active_member(target_school uuid)
returns boolean language sql stable security definer set search_path=public
as $$ select public.is_platform_owner() or exists(
  select 1 from public.school_members m where m.school_id=target_school and m.user_id=auth.uid() and m.status='active'
) $$;

-- Folder passwords are verified server-side. A successful unlock lasts 8 hours.
create or replace function public.unlock_school_folder(p_folder_id uuid, p_password text)
returns boolean language plpgsql security definer set search_path=public
as $$
declare f public.school_folders%rowtype;
begin
  select * into f from public.school_folders where id=p_folder_id and is_active=true;
  if not found or not public.is_active_member(f.school_id) then return false; end if;
  if crypt(p_password, f.password_hash) <> f.password_hash then return false; end if;
  insert into public.folder_unlocks(user_id,folder_id,unlocked_until)
  values(auth.uid(),p_folder_id,now()+interval '8 hours')
  on conflict(user_id,folder_id) do update set unlocked_until=excluded.unlocked_until;
  insert into public.activity_log(school_id,actor_id,action,target_type,target_id)
  values(f.school_id,auth.uid(),'folder_unlocked','folder',p_folder_id);
  return true;
end $$;

alter table public.schools enable row level security;
alter table public.profiles enable row level security;
alter table public.school_members enable row level security;
alter table public.school_folders enable row level security;
alter table public.school_documents enable row level security;
alter table public.working_documents enable row level security;
alter table public.folder_unlocks enable row level security;
alter table public.activity_log enable row level security;

create policy "profiles self or owner read" on public.profiles for select using (id=auth.uid() or public.is_platform_owner());
create policy "profiles self update safe" on public.profiles for update using (id=auth.uid()) with check (id=auth.uid());
create policy "members see own school members" on public.school_members for select using (user_id=auth.uid() or public.is_school_admin(school_id));
create policy "schools visible to active members" on public.schools for select using (public.is_active_member(id));
create policy "folders visible to school members" on public.school_folders for select using (public.is_active_member(school_id) and is_active);
create policy "admins manage folders" on public.school_folders for all using (public.is_school_admin(school_id)) with check (public.is_school_admin(school_id));
create policy "documents visible after folder unlock" on public.school_documents for select using (
  public.is_active_member(school_id) and is_active and exists(
    select 1 from public.folder_unlocks u where u.folder_id=school_documents.folder_id and u.user_id=auth.uid() and u.unlocked_until>now()
  )
);
create policy "admins manage original documents" on public.school_documents for all using (public.is_school_admin(school_id)) with check (public.is_school_admin(school_id));
create policy "teachers read own working documents" on public.working_documents for select using (owner_id=auth.uid() or public.is_school_admin(school_id));
create policy "teachers create own working documents" on public.working_documents for insert with check (
  owner_id=auth.uid() and public.is_active_member(school_id) and exists(
    select 1 from public.folder_unlocks u where u.folder_id=working_documents.folder_id and u.user_id=auth.uid() and u.unlocked_until>now()
  )
);
create policy "teachers update own working documents" on public.working_documents for update using (owner_id=auth.uid()) with check (owner_id=auth.uid());
create policy "owner and school admin read activity" on public.activity_log for select using (public.is_platform_owner() or public.is_school_admin(school_id));
create policy "members insert own activity" on public.activity_log for insert with check (actor_id=auth.uid() and public.is_active_member(school_id));

-- Prevent ordinary users from promoting their own role via profile update.
revoke update on public.profiles from authenticated;
grant update(email,display_name) on public.profiles to authenticated;

-- Create profile after Auth signup. School membership must be approved/provisioned separately.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
  insert into public.profiles(id,email,display_name,platform_role)
  values(new.id,new.email,coalesce(new.raw_user_meta_data->>'display_name',''),'teacher')
  on conflict(id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

-- IMPORTANT: do not allow public users to create schools or school_admin memberships.
-- Owner-only school provisioning and teacher membership approval will be added via secure RPC/Edge Function.
