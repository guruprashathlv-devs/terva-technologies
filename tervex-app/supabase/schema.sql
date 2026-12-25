-- TERVEX beta schema
-- Run once in the Supabase SQL editor. Uses the authenticated user's UUID as identity.

create extension if not exists pgcrypto;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  handle text not null unique,
  headline text not null default '',
  bio text not null default '',
  location text not null default '',
  avatar_url text,
  github_url text,
  skills text[] not null default '{}',
  interests text[] not null default '{}',
  intent text not null default 'Project teammate',
  is_open_to_collaborate boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_handle_format check (handle ~ '^[a-zA-Z0-9_]{3,24}$'),
  constraint profiles_full_name_length check (char_length(full_name) between 2 and 80),
  constraint profiles_bio_length check (char_length(bio) <= 500)
);

create table public.swipes (
  id uuid primary key default gen_random_uuid(),
  swiper_id uuid not null references public.profiles(id) on delete cascade,
  target_id uuid not null references public.profiles(id) on delete cascade,
  action text not null check (action in ('like', 'pass')),
  created_at timestamptz not null default now(),
  constraint swipes_not_self check (swiper_id <> target_id),
  constraint swipes_unique_pair unique (swiper_id, target_id)
);

create table public.matches (
  id uuid primary key default gen_random_uuid(),
  user_a uuid not null references public.profiles(id) on delete cascade,
  user_b uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  constraint matches_ordered_users check (user_a < user_b),
  constraint matches_unique_pair unique (user_a, user_b)
);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null unique references public.matches(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now()
);

create index messages_conversation_created_idx on public.messages(conversation_id, created_at);
create index profiles_discovery_idx on public.profiles(is_open_to_collaborate, created_at desc);

create table public.projects (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 4 and 100),
  summary text not null check (char_length(summary) between 20 and 1200),
  project_type text not null default 'Side project',
  skills text[] not null default '{}',
  roles_needed text[] not null default '{}',
  location text not null default 'Remote',
  is_remote boolean not null default true,
  is_open boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.applications (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references public.projects(id) on delete cascade,
  applicant_id uuid not null references public.profiles(id) on delete cascade,
  note text not null default '',
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  constraint applications_one_per_person unique (project_id, applicant_id)
);

create table public.pair_jams (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null references public.matches(id) on delete cascade,
  created_by uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 4 and 120),
  idea text not null default '',
  scheduled_for timestamptz,
  status text not null default 'invited' check (status in ('invited', 'accepted', 'declined', 'completed')),
  created_at timestamptz not null default now()
);

create table public.blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint blocks_not_self check (blocker_id <> blocked_id)
);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reported_id uuid not null references public.profiles(id) on delete cascade,
  reason text not null check (char_length(reason) between 3 and 500),
  created_at timestamptz not null default now(),
  constraint reports_not_self check (reporter_id <> reported_id)
);

-- Turn two independent likes into a match and a private conversation.
create or replace function public.create_match_after_mutual_like()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_a uuid;
  v_user_b uuid;
  v_match_id uuid;
  v_conversation_id uuid;
begin
  if new.action <> 'like' then
    return new;
  end if;

  if exists (
    select 1 from public.swipes
    where swiper_id = new.target_id
      and target_id = new.swiper_id
      and action = 'like'
  ) then
    if new.swiper_id < new.target_id then
      v_user_a := new.swiper_id;
      v_user_b := new.target_id;
    else
      v_user_a := new.target_id;
      v_user_b := new.swiper_id;
    end if;

    insert into public.matches(user_a, user_b)
    values (v_user_a, v_user_b)
    on conflict (user_a, user_b) do nothing;

    select id into v_match_id
    from public.matches
    where user_a = v_user_a and user_b = v_user_b;

    insert into public.conversations(match_id)
    values (v_match_id)
    on conflict (match_id) do nothing;

    select id into v_conversation_id
    from public.conversations
    where match_id = v_match_id;

    insert into public.conversation_members(conversation_id, user_id)
    values (v_conversation_id, v_user_a), (v_conversation_id, v_user_b)
    on conflict do nothing;
  end if;

  return new;
end;
$$;

create trigger swipes_mutual_match
after insert or update of action on public.swipes
for each row execute function public.create_match_after_mutual_like();

-- RLS
alter table public.profiles enable row level security;
alter table public.swipes enable row level security;
alter table public.matches enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.projects enable row level security;
alter table public.applications enable row level security;
alter table public.pair_jams enable row level security;
alter table public.blocks enable row level security;
alter table public.reports enable row level security;

create policy "profiles visible to signed in members" on public.profiles
for select to authenticated
using (is_open_to_collaborate = true or id = auth.uid());

create policy "members create their own profile" on public.profiles
for insert to authenticated
with check (id = auth.uid());

create policy "members update their own profile" on public.profiles
for update to authenticated
using (id = auth.uid()) with check (id = auth.uid());

create policy "members read their sent swipes" on public.swipes
for select to authenticated using (swiper_id = auth.uid());

create policy "members create their own swipes" on public.swipes
for insert to authenticated with check (swiper_id = auth.uid() and target_id <> auth.uid());

create policy "members update their own swipes" on public.swipes
for update to authenticated using (swiper_id = auth.uid()) with check (swiper_id = auth.uid());

create policy "match participants can view matches" on public.matches
for select to authenticated using (user_a = auth.uid() or user_b = auth.uid());

create policy "conversation members can view conversations" on public.conversations
for select to authenticated using (
  exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = id and cm.user_id = auth.uid()
  )
);

create policy "members can view their membership rows" on public.conversation_members
for select to authenticated using (user_id = auth.uid());

create policy "conversation members can read messages" on public.messages
for select to authenticated using (
  exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = conversation_id and cm.user_id = auth.uid()
  )
);

create policy "conversation members can send messages" on public.messages
for insert to authenticated with check (
  sender_id = auth.uid()
  and exists (
    select 1 from public.conversation_members cm
    where cm.conversation_id = conversation_id and cm.user_id = auth.uid()
  )
);

create policy "signed in users can browse open projects" on public.projects
for select to authenticated using (is_open = true or owner_id = auth.uid());

create policy "members can create projects" on public.projects
for insert to authenticated with check (owner_id = auth.uid());

create policy "owners can update projects" on public.projects
for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());

create policy "applicants and project owners can view applications" on public.applications
for select to authenticated using (
  applicant_id = auth.uid()
  or exists (select 1 from public.projects p where p.id = project_id and p.owner_id = auth.uid())
);

create policy "members can apply to projects" on public.applications
for insert to authenticated with check (applicant_id = auth.uid());

create policy "match participants can view pair jams" on public.pair_jams
for select to authenticated using (
  exists (
    select 1 from public.matches m
    where m.id = match_id and (m.user_a = auth.uid() or m.user_b = auth.uid())
  )
);

create policy "match participants can invite to pair jams" on public.pair_jams
for insert to authenticated with check (
  created_by = auth.uid()
  and exists (
    select 1 from public.matches m
    where m.id = match_id and (m.user_a = auth.uid() or m.user_b = auth.uid())
  )
);

create policy "pair jam invite creator can update" on public.pair_jams
for update to authenticated using (
  created_by = auth.uid()
  or exists (
    select 1 from public.matches m
    where m.id = match_id and (m.user_a = auth.uid() or m.user_b = auth.uid())
  )
) with check (
  exists (
    select 1 from public.matches m
    where m.id = match_id and (m.user_a = auth.uid() or m.user_b = auth.uid())
  )
);

create policy "members can view blocks they created" on public.blocks
for select to authenticated using (blocker_id = auth.uid());

create policy "members can block another member" on public.blocks
for insert to authenticated with check (blocker_id = auth.uid() and blocked_id <> auth.uid());

create policy "members can remove their own blocks" on public.blocks
for delete to authenticated using (blocker_id = auth.uid());

create policy "members can submit reports" on public.reports
for insert to authenticated with check (reporter_id = auth.uid() and reported_id <> auth.uid());

create policy "reporters can view their submitted reports" on public.reports
for select to authenticated using (reporter_id = auth.uid());

-- Enable realtime for live messaging.
alter publication supabase_realtime add table public.messages;
alter publication supabase_realtime add table public.matches;
