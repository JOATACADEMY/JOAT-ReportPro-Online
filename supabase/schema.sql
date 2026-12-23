
-- ============================================================
-- JOAT-REPORTPRO ONLINE MASTER APP
-- Complete initial database schema
-- School, owner, headteacher, teacher and student management
-- ============================================================

create extension if not exists pgcrypto;

-- ============================================================
-- 1. SCHOOLS
-- ============================================================

create table if not exists public.schools (
    id uuid primary key default gen_random_uuid(),
    school_code text not null unique,
    name text not null,
    status text not null default 'pending'
        check (status in ('pending', 'active', 'suspended')),
    created_at timestamptz not null default now()
);

-- ============================================================
-- 2. USER PROFILES
-- ============================================================

create table if not exists public.profiles (
    id uuid primary key references auth.users(id) on delete cascade,
    email text not null,
    display_name text,
    platform_role text not null default 'teacher'
        check (platform_role in ('owner', 'school_admin', 'teacher', 'student')),
    created_at timestamptz not null default now()
);

-- Ensure the student role is supported if the original
-- profiles table was already created with the old constraint.

alter table public.profiles
drop constraint if exists profiles_platform_role_check;

alter table public.profiles
add constraint profiles_platform_role_check
check (
    platform_role in ('owner', 'school_admin', 'teacher', 'student')
);

-- ============================================================
-- 3. SCHOOL MEMBERS
-- ============================================================

create table if not exists public.school_members (
    id uuid primary key default gen_random_uuid(),
    school_id uuid not null references public.schools(id) on delete cascade,
    user_id uuid not null references public.profiles(id) on delete cascade,
    member_role text not null
        check (member_role in ('school_admin', 'teacher')),
    status text not null default 'pending'
        check (status in ('pending', 'active', 'suspended')),
    created_at timestamptz not null default now(),
    unique (school_id, user_id)
);

-- ============================================================
-- 4. SCHOOL FOLDERS
-- ============================================================

create table if not exists public.school_folders (
    id uuid primary key default gen_random_uuid(),
    school_id uuid not null references public.schools(id) on delete cascade,
    name text not null,
    description text,
    password_hash text not null,
    created_by uuid not null references public.profiles(id),
    is_active boolean not null default true,
    created_at timestamptz not null default now(),
    unique (school_id, name)
);

-- ============================================================
-- 5. OFFICIAL SCHOOL DOCUMENTS
-- ============================================================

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

-- ============================================================
-- 6. TEACHER WORKING DOCUMENTS
-- ============================================================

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

-- ============================================================
-- 7. FOLDER UNLOCKS
-- ============================================================

create table if not exists public.folder_unlocks (
    user_id uuid not null references public.profiles(id) on delete cascade,
    folder_id uuid not null references public.school_folders(id) on delete cascade,
    unlocked_until timestamptz not null,
    primary key (user_id, folder_id)
);

-- ============================================================
-- 8. ACTIVITY LOG
-- ============================================================

create table if not exists public.activity_log (
    id bigint generated always as identity primary key,
    school_id uuid references public.schools(id) on delete cascade,
    actor_id uuid references public.profiles(id) on delete set null,
    action text not null,
    target_type text,
    target_id uuid,
    created_at timestamptz not null default now()
);

-- ============================================================
-- 9. STUDENT RECORDS
-- Headteacher registers students before they create accounts.
-- ============================================================

create table if not exists public.students (
    id uuid primary key default gen_random_uuid(),

    school_id uuid not null
        references public.schools(id) on delete cascade,

    student_number text not null,
    full_name text not null,
    class_name text not null,
    email text,

    user_id uuid unique
        references public.profiles(id) on delete set null,

    status text not null default 'active'
        check (status in ('active', 'inactive')),

    registration_code_hash text,
    registration_code_expires_at timestamptz,

    created_by uuid references public.profiles(id),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),

    unique (school_id, student_number),
    unique (id, school_id)
);

create index if not exists idx_students_school
on public.students(school_id);

create index if not exists idx_students_user
on public.students(user_id);

-- ============================================================
-- 10. EXAMINATION SCRIPTS
-- ============================================================

create table if not exists public.examination_scripts (
    id uuid primary key default gen_random_uuid(),

    school_id uuid not null
        references public.schools(id) on delete cascade,

    student_id uuid not null,

    title text not null,
    subject text,
    academic_year text,
    term text,

    storage_path text not null,
    mime_type text,

    uploaded_by uuid not null
        references public.profiles(id),

    is_published boolean not null default false,
    published_at timestamptz,

    created_at timestamptz not null default now(),

    constraint examination_script_student_school_fk
        foreign key (student_id, school_id)
        references public.students(id, school_id)
        on delete cascade
);

create index if not exists idx_scripts_student
on public.examination_scripts(student_id);

create index if not exists idx_scripts_school
on public.examination_scripts(school_id);

-- ============================================================
-- 11. REPORT CARDS
-- ============================================================

create table if not exists public.report_cards (
    id uuid primary key default gen_random_uuid(),

    school_id uuid not null
        references public.schools(id) on delete cascade,

    student_id uuid not null,

    academic_year text not null,
    term text not null,

    title text not null default 'Student Report Card',

    storage_path text not null,
    mime_type text,

    uploaded_by uuid not null
        references public.profiles(id),

    is_published boolean not null default false,
    published_at timestamptz,

    created_at timestamptz not null default now(),

    constraint report_card_student_school_fk
        foreign key (student_id, school_id)
        references public.students(id, school_id)
        on delete cascade,

    unique (student_id, academic_year, term)
);

create index if not exists idx_report_cards_student
on public.report_cards(student_id);

-- ============================================================
-- 12. INDEXES
-- ============================================================

create index if not exists idx_members_user
on public.school_members(user_id, status);

create index if not exists idx_documents_folder
on public.school_documents(folder_id, is_active);

create index if not exists idx_working_expiry
on public.working_documents(expires_at);

-- ============================================================
-- 13. SECURITY HELPER FUNCTIONS
-- ============================================================

create or replace function public.is_platform_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select exists (
        select 1
        from public.profiles p
        where p.id = (select auth.uid())
          and p.platform_role = 'owner'
    );
$$;

create or replace function public.is_school_admin(target_school uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select public.is_platform_owner()
    or exists (
        select 1
        from public.school_members m
        where m.school_id = target_school
          and m.user_id = (select auth.uid())
          and m.member_role = 'school_admin'
          and m.status = 'active'
    );
$$;

create or replace function public.is_active_member(target_school uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
    select public.is_platform_owner()
    or exists (
        select 1
        from public.school_members m
        where m.school_id = target_school
          and m.user_id = (select auth.uid())
          and m.status = 'active'
    );
$$;

-- ============================================================
-- 14. CHECK FOLDER UNLOCK
-- Folder access lasts eight hours.
-- ============================================================

create or replace function public.unlock_school_folder(
    p_folder_id uuid,
    p_password text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
    f public.school_folders%rowtype;
begin
    if auth.uid() is null or p_password is null then
        return false;
    end if;

    select *
    into f
    from public.school_folders
    where id = p_folder_id
      and is_active = true;

    if not found then
        return false;
    end if;

    if not public.is_active_member(f.school_id) then
        return false;
    end if;

    if crypt(p_password, f.password_hash) <> f.password_hash then
        return false;
    end if;

    insert into public.folder_unlocks (
        user_id,
        folder_id,
        unlocked_until
    )
    values (
        auth.uid(),
        p_folder_id,
        now() + interval '8 hours'
    )
    on conflict (user_id, folder_id)
    do update set unlocked_until = excluded.unlocked_until;

    insert into public.activity_log (
        school_id,
        actor_id,
        action,
        target_type,
        target_id
    )
    values (
        f.school_id,
        auth.uid(),
        'folder_unlocked',
        'folder',
        p_folder_id
    );

    return true;
end;
$$;

-- ============================================================
-- 15. GENERATE STUDENT REGISTRATION CODE
-- Only the authorised school administrator can generate it.
-- The code is returned once and only its hash is stored.
-- ============================================================

create or replace function public.generate_student_registration_code(
    p_student_id uuid
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_school_id uuid;
    v_code text;
begin
    if auth.uid() is null then
        raise exception 'Authentication required';
    end if;

    select school_id
    into v_school_id
    from public.students
    where id = p_student_id
      and status = 'active'
      and user_id is null;

    if not found then
        raise exception 'Student not found, inactive or already registered';
    end if;

    if not public.is_school_admin(v_school_id) then
        raise exception 'Only the school administrator can generate codes';
    end if;

    v_code := upper(encode(gen_random_bytes(8), 'hex'));

    update public.students
    set registration_code_hash = crypt(v_code, gen_salt('bf')),
        registration_code_expires_at = now() + interval '7 days',
        updated_at = now()
    where id = p_student_id
      and user_id is null;

    return v_code;
end;
$$;

-- ============================================================
-- 16. CLAIM STUDENT ACCOUNT
-- The student must first create and sign into an Auth account.
-- The code is checked and consumed in one transaction.
-- ============================================================

create or replace function public.claim_student_account(
    p_school_code text,
    p_student_number text,
    p_registration_code text
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_student public.students%rowtype;
    v_profile_role text;
begin
    if auth.uid() is null then
        raise exception 'Please sign in first';
    end if;

    if p_school_code is null
       or p_student_number is null
       or p_registration_code is null then
        return false;
    end if;

    select st.*
    into v_student
    from public.students st
    join public.schools sc
      on sc.id = st.school_id
    where upper(sc.school_code) = upper(trim(p_school_code))
      and st.student_number = trim(p_student_number)
      and sc.status = 'active'
      and st.status = 'active'
    for update of st;

    if not found then
        return false;
    end if;

    if v_student.user_id is not null then
        return false;
    end if;

    if v_student.registration_code_hash is null
       or v_student.registration_code_expires_at is null
       or v_student.registration_code_expires_at < now() then
        return false;
    end if;

    if crypt(
        upper(trim(p_registration_code)),
        v_student.registration_code_hash
    ) <> v_student.registration_code_hash then
        return false;
    end if;

    select platform_role
    into v_profile_role
    from public.profiles
    where id = auth.uid()
    for update;

    -- A student account must not be an existing owner,
    -- headteacher or teacher account.
    if not found or v_profile_role <> 'teacher' then
        return false;
    end if;

    -- Prevent an existing staff member from being converted
    -- into a student account.
    if exists (
        select 1
        from public.school_members
        where user_id = auth.uid()
    ) then
        return false;
    end if;

    update public.students
    set user_id = auth.uid(),
        registration_code_hash = null,
        registration_code_expires_at = null,
        updated_at = now()
    where id = v_student.id
      and user_id is null;

    if not found then
        return false;
    end if;

    update public.profiles
    set platform_role = 'student'
    where id = auth.uid()
      and platform_role = 'teacher';

    if not found then
        raise exception 'Unable to assign student role';
    end if;

    return true;
end;
$$;

-- ============================================================
-- 17. PROFILE CREATION AFTER AUTH SIGNUP
-- ============================================================

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
    insert into public.profiles (
        id,
        email,
        display_name,
        platform_role
    )
    values (
        new.id,
        new.email,
        coalesce(new.raw_user_meta_data->>'display_name', ''),
        'teacher'
    )
    on conflict (id) do nothing;

    return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;

create trigger on_auth_user_created
after insert on auth.users
for each row
execute procedure public.handle_new_user();

-- ============================================================
-- 18. ENABLE ROW LEVEL SECURITY
-- ============================================================

alter table public.schools enable row level security;
alter table public.profiles enable row level security;
alter table public.school_members enable row level security;
alter table public.school_folders enable row level security;
alter table public.school_documents enable row level security;
alter table public.working_documents enable row level security;
alter table public.folder_unlocks enable row level security;
alter table public.activity_log enable row level security;
alter table public.students enable row level security;
alter table public.examination_scripts enable row level security;
alter table public.report_cards enable row level security;

-- ============================================================
-- 19. REMOVE OLD POLICIES BEFORE RECREATING THEM
-- ============================================================

drop policy if exists "profiles self or owner read" on public.profiles;
drop policy if exists "profiles self update safe" on public.profiles;

drop policy if exists "members see own school members" on public.school_members;

drop policy if exists "schools visible to active members" on public.schools;

drop policy if exists "folders visible to school members" on public.school_folders;
drop policy if exists "admins manage folders" on public.school_folders;

drop policy if exists "documents visible after folder unlock" on public.school_documents;
drop policy if exists "admins manage original documents" on public.school_documents;

drop policy if exists "teachers read own working documents" on public.working_documents;
drop policy if exists "teachers create own working documents" on public.working_documents;
drop policy if exists "teachers update own working documents" on public.working_documents;

drop policy if exists "owner and school admin read activity" on public.activity_log;
drop policy if exists "members insert own activity" on public.activity_log;

drop policy if exists "folder unlocks own read" on public.folder_unlocks;

drop policy if exists "students school access" on public.students;
drop policy if exists "students own record" on public.students;
drop policy if exists "students admin management" on public.students;

drop policy if exists "scripts admin management" on public.examination_scripts;
drop policy if exists "scripts teacher upload" on public.examination_scripts;
drop policy if exists "scripts teacher update" on public.examination_scripts;
drop policy if exists "scripts teacher read own" on public.examination_scripts;
drop policy if exists "scripts student published read" on public.examination_scripts;

drop policy if exists "report cards admin management" on public.report_cards;
drop policy if exists "report cards teacher upload" on public.report_cards;
drop policy if exists "report cards teacher update" on public.report_cards;
drop policy if exists "report cards teacher read own" on public.report_cards;
drop policy if exists "report cards student published read" on public.report_cards;

-- ============================================================
-- 20. PROFILE POLICIES
-- ============================================================

create policy "profiles self or owner read"
on public.profiles
for select
using (
    id = (select auth.uid())
    or public.is_platform_owner()
);

create policy "profiles self update safe"
on public.profiles
for update
using (id = (select auth.uid()))
with check (id = (select auth.uid()));

-- ============================================================
-- 21. SCHOOL MEMBER POLICIES
-- ============================================================

create policy "members see own school members"
on public.school_members
for select
using (
    user_id = (select auth.uid())
    or public.is_school_admin(school_id)
);

-- ============================================================
-- 22. SCHOOL POLICIES
-- ============================================================

create policy "schools visible to active members"
on public.schools
for select
using (public.is_active_member(id));

-- ============================================================
-- 23. FOLDER POLICIES
-- ============================================================

create policy "folders visible to school members"
on public.school_folders
for select
using (
    public.is_active_member(school_id)
    and is_active = true
);

create policy "admins manage folders"
on public.school_folders
for all
using (public.is_school_admin(school_id))
with check (public.is_school_admin(school_id));

-- ============================================================
-- 24. OFFICIAL DOCUMENT POLICIES
-- ============================================================

create policy "documents visible after folder unlock"
on public.school_documents
for select
using (
    public.is_active_member(school_id)
    and is_active = true
    and exists (
        select 1
        from public.folder_unlocks u
        where u.folder_id = school_documents.folder_id
          and u.user_id = (select auth.uid())
          and u.unlocked_until > now()
    )
);

create policy "admins manage original documents"
on public.school_documents
for all
using (public.is_school_admin(school_id))
with check (public.is_school_admin(school_id));

-- ============================================================
-- 25. WORKING DOCUMENT POLICIES
-- ============================================================

create policy "teachers read own working documents"
on public.working_documents
for select
using (
    owner_id = (select auth.uid())
    or public.is_school_admin(school_id)
);

create policy "teachers create own working documents"
on public.working_documents
for insert
with check (
    owner_id = (select auth.uid())
    and public.is_active_member(school_id)
    and exists (
        select 1
        from public.school_folders f
        where f.id = working_documents.folder_id
          and f.school_id = working_documents.school_id
          and f.is_active = true
    )
    and exists (
        select 1
        from public.folder_unlocks u
        where u.folder_id = working_documents.folder_id
          and u.user_id = (select auth.uid())
          and u.unlocked_until > now()
    )
);

create policy "teachers update own working documents"
on public.working_documents
for update
using (
    owner_id = (select auth.uid())
    and public.is_active_member(school_id)
)
with check (
    owner_id = (select auth.uid())
    and public.is_active_member(school_id)
    and exists (
        select 1
        from public.school_folders f
        where f.id = working_documents.folder_id
          and f.school_id = working_documents.school_id
          and f.is_active = true
    )
);

-- ============================================================
-- 26. FOLDER UNLOCK POLICIES
-- Users can read only their own unlock records.
-- Unlocks are created through the secure RPC function.
-- ============================================================

create policy "folder unlocks own read"
on public.folder_unlocks
for select
using (user_id = (select auth.uid()));

-- ============================================================
-- 27. ACTIVITY LOG POLICIES
-- ============================================================

create policy "owner and school admin read activity"
on public.activity_log
for select
using (
    public.is_platform_owner()
    or public.is_school_admin(school_id)
);

create policy "members insert own activity"
on public.activity_log
for insert
with check (
    actor_id = (select auth.uid())
    and public.is_active_member(school_id)
);

-- ============================================================
-- 28. STUDENT POLICIES
-- ============================================================

-- Active school members can view their school's student roster.
create policy "students school access"
on public.students
for select
using (public.is_active_member(school_id));

-- A student can view their own student record.
create policy "students own record"
on public.students
for select
using (user_id = (select auth.uid()));

-- Only the school administrator can manage student records.
create policy "students admin management"
on public.students
for all
using (public.is_school_admin(school_id))
with check (public.is_school_admin(school_id));

-- ============================================================
-- 29. EXAMINATION SCRIPT POLICIES
-- ============================================================

-- School administrators can manage all scripts in their school.
create policy "scripts admin management"
on public.examination_scripts
for all
using (public.is_school_admin(school_id))
with check (public.is_school_admin(school_id));

-- Teachers can upload scripts for students in their school.
create policy "scripts teacher upload"
on public.examination_scripts
for insert
with check (
    uploaded_by = (select auth.uid())
    and public.is_active_member(school_id)
    and exists (
        select 1
        from public.profiles p
        where p.id = (select auth.uid())
          and p.platform_role = 'teacher'
    )
    and exists (
        select 1
        from public.students s
        where s.id = student_id
          and s.school_id = examination_scripts.school_id
    )
);

-- Teachers can read their own uploads.
create policy "scripts teacher read own"
on public.examination_scripts
for select
using (
    uploaded_by = (select auth.uid())
    and public.is_active_member(school_id)
);

-- Teachers can edit their own unpublished uploads.
create policy "scripts teacher update"
on public.examination_scripts
for update
using (
    uploaded_by = (select auth.uid())
    and is_published = false
    and public.is_active_member(school_id)
)
with check (
    uploaded_by = (select auth.uid())
    and is_published = false
    and public.is_active_member(school_id)
);

-- Students can read only their own published scripts.
create policy "scripts student published read"
on public.examination_scripts
for select
using (
    is_published = true
    and exists (
        select 1
        from public.students s
        where s.id = examination_scripts.student_id
          and s.user_id = (select auth.uid())
          and s.school_id = examination_scripts.school_id
    )
);

-- ============================================================
-- 30. REPORT CARD POLICIES
-- ============================================================

create policy "report cards admin management"
on public.report_cards
for all
using (public.is_school_admin(school_id))
with check (public.is_school_admin(school_id));

create policy "report cards teacher upload"
on public.report_cards
for insert
with check (
    uploaded_by = (select auth.uid())
    and public.is_active_member(school_id)
    and exists (
        select 1
        from public.profiles p
        where p.id = (select auth.uid())
          and p.platform_role = 'teacher'
    )
    and exists (
        select 1
        from public.students s
        where s.id = student_id
          and s.school_id = report_cards.school_id
    )
);

create policy "report cards teacher read own"
on public.report_cards
for select
using (
    uploaded_by = (select auth.uid())
    and public.is_active_member(school_id)
);

create policy "report cards teacher update"
on public.report_cards
for update
using (
    uploaded_by = (select auth.uid())
    and is_published = false
    and public.is_active_member(school_id)
)
with check (
    uploaded_by = (select auth.uid())
    and is_published = false
    and public.is_active_member(school_id)
);

create policy "report cards student published read"
on public.report_cards
for select
using (
    is_published = true
    and exists (
        select 1
        from public.students s
        where s.id = report_cards.student_id
          and s.user_id = (select auth.uid())
          and s.school_id = report_cards.school_id
    )
);

-- ============================================================
-- 31. TABLE PERMISSIONS
-- ============================================================

grant usage on schema public to authenticated;

grant select, update on public.profiles to authenticated;

grant select on public.schools to authenticated;
grant select on public.school_members to authenticated;

grant select, insert, update, delete
on public.school_folders to authenticated;

grant select, insert, update, delete
on public.school_documents to authenticated;

grant select, insert, update
on public.working_documents to authenticated;

grant select on public.folder_unlocks to authenticated;

grant select, insert on public.activity_log to authenticated;

grant select, insert, update, delete
on public.students to authenticated;

grant select, insert, update
on public.examination_scripts to authenticated;

grant select, insert, update
on public.report_cards to authenticated;

-- Prevent authenticated users from changing their own platform role.
revoke update on public.profiles from authenticated;

grant update(email, display_name)
on public.profiles to authenticated;

-- ============================================================
-- 32. FUNCTION PERMISSIONS
-- ============================================================

revoke all on function public.is_platform_owner()
from public, anon;

revoke all on function public.is_school_admin(uuid)
from public, anon;

revoke all on function public.is_active_member(uuid)
from public, anon;

revoke all on function public.unlock_school_folder(uuid, text)
from public, anon;

revoke all on function public.generate_student_registration_code(uuid)
from public, anon;

revoke all on function public.claim_student_account(text, text, text)
from public, anon;

grant execute on function public.is_platform_owner()
to authenticated;

grant execute on function public.is_school_admin(uuid)
to authenticated;

grant execute on function public.is_active_member(uuid)
to authenticated;

grant execute on function public.unlock_school_folder(uuid, text)
to authenticated;

grant execute on function public.generate_student_registration_code(uuid)
to authenticated;

grant execute on function public.claim_student_account(text, text, text)
to authenticated;

-- ============================================================
-- END OF JOAT-REPORTPRO ONLINE MASTER SCHEMA
-- ============================================================
