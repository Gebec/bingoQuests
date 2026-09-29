-- BingoQuests initial schema: tables, constraints, RLS policies, predefined task seed data.
-- See .scratch/bingoquest-app/issues/01-supabase-schema.md for the ticket this implements.

-- ============================================================================
-- Enums
-- ============================================================================

create type public.board_size as enum ('3x3', '4x4', '5x5');
create type public.game_state as enum ('draft', 'ready', 'active', 'ended');

-- ============================================================================
-- Tables
-- ============================================================================

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null,
  avatar_url text,
  created_at timestamptz not null default now()
);

create table public.teams (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  invite_code text not null unique,
  leader_id uuid not null references public.profiles (id),
  created_at timestamptz not null default now()
);

create table public.team_memberships (
  team_id uuid not null references public.teams (id) on delete cascade,
  member_id uuid not null references public.profiles (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (team_id, member_id)
);
create index team_memberships_member_id_idx on public.team_memberships (member_id);

create table public.games (
  id uuid primary key default gen_random_uuid(),
  team_id uuid not null references public.teams (id) on delete cascade,
  name text not null,
  board_size public.board_size not null,
  start_date timestamptz not null,
  end_date timestamptz not null,
  board_visible_before_start boolean not null default true,
  state public.game_state not null default 'draft',
  created_at timestamptz not null default now(),
  constraint games_end_after_start check (end_date > start_date)
);
create index games_team_id_idx on public.games (team_id);

create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  game_id uuid not null references public.games (id) on delete cascade,
  text text not null,
  board_row int,
  board_col int,
  constraint tasks_board_position_together
    check ((board_row is null) = (board_col is null))
);
create index tasks_game_id_idx on public.tasks (game_id);
-- A board position can only be occupied by one Task per Game once assigned.
create unique index tasks_game_board_position_key
  on public.tasks (game_id, board_row, board_col)
  where board_row is not null and board_col is not null;

create table public.completions (
  id uuid primary key default gen_random_uuid(),
  game_id uuid not null references public.games (id) on delete cascade,
  task_id uuid not null references public.tasks (id) on delete cascade,
  member_id uuid not null references public.profiles (id),
  completed_at timestamptz not null default now(),
  note text,
  photo_url text,
  unique (task_id, member_id)
);
create index completions_game_id_idx on public.completions (game_id);
create index completions_member_id_idx on public.completions (member_id);

create table public.push_tokens (
  id uuid primary key default gen_random_uuid(),
  member_id uuid not null references public.profiles (id) on delete cascade,
  expo_push_token text not null,
  created_at timestamptz not null default now(),
  unique (member_id, expo_push_token)
);
create index push_tokens_member_id_idx on public.push_tokens (member_id);

create table public.predefined_tasks (
  id uuid primary key default gen_random_uuid(),
  text text not null,
  category text
);

-- ============================================================================
-- Helper functions (SECURITY DEFINER to avoid recursive RLS on team tables)
-- ============================================================================

create function public.is_team_member(_team_id uuid, _user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.team_memberships
    where team_id = _team_id and member_id = _user_id
  );
$$;

create function public.is_team_leader(_team_id uuid, _user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.teams
    where id = _team_id and leader_id = _user_id
  );
$$;

-- ============================================================================
-- RLS
-- ============================================================================

alter table public.profiles enable row level security;
alter table public.teams enable row level security;
alter table public.team_memberships enable row level security;
alter table public.games enable row level security;
alter table public.tasks enable row level security;
alter table public.completions enable row level security;
alter table public.push_tokens enable row level security;
alter table public.predefined_tasks enable row level security;

-- profiles: anyone signed in can read any profile; a user can only update their own
create policy profiles_select on public.profiles
  for select to authenticated using (true);
create policy profiles_update_own on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- teams: any signed-in user can read (covers both team members and the invite-code
-- join flow, where the reader isn't a member yet); only the leader can insert/update
create policy teams_select on public.teams
  for select to authenticated using (true);
create policy teams_insert_self_as_leader on public.teams
  for insert to authenticated with check (leader_id = auth.uid());
create policy teams_update_leader on public.teams
  for update to authenticated
  using (leader_id = auth.uid())
  with check (leader_id = auth.uid());

-- team_memberships: members of a team can read its roster; a user can only insert
-- their own membership row (joining); no updates or deletes in v1
create policy team_memberships_select on public.team_memberships
  for select to authenticated using (public.is_team_member(team_id, auth.uid()));
create policy team_memberships_insert_self on public.team_memberships
  for insert to authenticated with check (member_id = auth.uid());

-- games: team members can read; only the team's leader can insert/update
create policy games_select_team_member on public.games
  for select to authenticated using (public.is_team_member(team_id, auth.uid()));
create policy games_insert_leader on public.games
  for insert to authenticated with check (public.is_team_leader(team_id, auth.uid()));
create policy games_update_leader on public.games
  for update to authenticated
  using (public.is_team_leader(team_id, auth.uid()))
  with check (public.is_team_leader(team_id, auth.uid()));

-- tasks: team members can read; only the game's team leader can insert/update/delete
create policy tasks_select_team_member on public.tasks
  for select to authenticated using (
    exists (
      select 1 from public.games g
      where g.id = tasks.game_id and public.is_team_member(g.team_id, auth.uid())
    )
  );
create policy tasks_insert_leader on public.tasks
  for insert to authenticated with check (
    exists (
      select 1 from public.games g
      where g.id = tasks.game_id and public.is_team_leader(g.team_id, auth.uid())
    )
  );
create policy tasks_update_leader on public.tasks
  for update to authenticated
  using (
    exists (
      select 1 from public.games g
      where g.id = tasks.game_id and public.is_team_leader(g.team_id, auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.games g
      where g.id = tasks.game_id and public.is_team_leader(g.team_id, auth.uid())
    )
  );
create policy tasks_delete_leader on public.tasks
  for delete to authenticated using (
    exists (
      select 1 from public.games g
      where g.id = tasks.game_id and public.is_team_leader(g.team_id, auth.uid())
    )
  );

-- completions: team members can read all completions for their game; a member can
-- only insert their own completion; no updates or deletes
create policy completions_select_team_member on public.completions
  for select to authenticated using (
    exists (
      select 1 from public.games g
      where g.id = completions.game_id and public.is_team_member(g.team_id, auth.uid())
    )
  );
create policy completions_insert_own on public.completions
  for insert to authenticated with check (member_id = auth.uid());

-- push_tokens: each user can read/insert/delete only their own tokens
create policy push_tokens_select_own on public.push_tokens
  for select to authenticated using (member_id = auth.uid());
create policy push_tokens_insert_own on public.push_tokens
  for insert to authenticated with check (member_id = auth.uid());
create policy push_tokens_delete_own on public.push_tokens
  for delete to authenticated using (member_id = auth.uid());

-- predefined_tasks: all authenticated users can read; no client writes (service_role only)
create policy predefined_tasks_select_all on public.predefined_tasks
  for select to authenticated using (true);

-- ============================================================================
-- Seed data: predefined task library
-- ============================================================================

insert into public.predefined_tasks (text, category) values
  ('Run a 5K', 'sport'),
  ('Try a new sport for the first time', 'sport'),
  ('Play a pickup game with strangers', 'sport'),
  ('Swim 20 laps', 'sport'),
  ('Complete a home workout streak (7 days)', 'sport'),
  ('Bike 10 miles', 'sport'),
  ('Attend a live sporting event', 'sport'),
  ('Beat a personal record in any activity', 'sport'),
  ('Visit a new city', 'travel'),
  ('Take a day trip somewhere you have never been', 'travel'),
  ('Try a local dish in a different neighborhood', 'travel'),
  ('Visit a landmark and take a photo', 'travel'),
  ('Take public transit somewhere new', 'travel'),
  ('Go on a hike with a scenic view', 'travel'),
  ('Visit a museum or gallery', 'travel'),
  ('Camp outdoors for a night', 'travel'),
  ('Read 50 pages of a book', 'reading'),
  ('Finish an entire book', 'reading'),
  ('Read an article on a topic you know nothing about', 'reading'),
  ('Listen to a full audiobook chapter', 'reading'),
  ('Read a poem out loud', 'reading'),
  ('Visit a library', 'reading'),
  ('Read the news from a source you do not normally use', 'reading'),
  ('Cook a meal from a new recipe', 'food'),
  ('Try a cuisine you have never had before', 'food'),
  ('Bake something from scratch', 'food'),
  ('Eat at a restaurant you have never been to', 'food'),
  ('Go a full day without processed sugar', 'food'),
  ('Make a meal entirely from what is in your fridge', 'food'),
  ('Try a food you have always been hesitant about', 'food'),
  ('Host a potluck or shared meal', 'food'),
  ('Call a friend you have not spoken to in a while', 'social'),
  ('Have a meal with someone new', 'social'),
  ('Compliment a stranger', 'social'),
  ('Volunteer for a local cause', 'social'),
  ('Organize a group hangout', 'social'),
  ('Write a thank-you note to someone', 'social'),
  ('Introduce two friends who do not know each other', 'social'),
  ('Attend a community event', 'social'),
  ('Draw or sketch something', 'creative'),
  ('Write a short story or poem', 'creative'),
  ('Learn three chords on an instrument', 'creative'),
  ('Take an artistic photo', 'creative'),
  ('Try a DIY project', 'creative'),
  ('Design something (logo, poster, playlist cover)', 'creative'),
  ('Write and record a short song or jingle', 'creative'),
  ('Make something with your hands (craft, woodworking, etc.)', 'creative'),
  ('Learn a new word in another language and use it', 'creative'),
  ('Take an improv or creative writing prompt and finish it', 'creative'),
  ('Rearrange or redecorate a room', 'creative');
