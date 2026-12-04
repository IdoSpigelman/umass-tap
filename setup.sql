-- UMass Tap: daily scores table and ranking function.
-- Paste this whole file into Supabase > SQL Editor > New query, then click Run.

create table if not exists public.daily_scores (
  id         bigint generated always as identity primary key,
  day        date        not null,
  player     uuid        not null,
  total      int         not null check (total between 0 and 400),
  rounds     int[]       not null default '{}',
  created_at timestamptz not null default now(),
  unique (day, player)
);

-- Lock the table down. Nobody can read, edit or delete rows from the website.
alter table public.daily_scores enable row level security;

-- The website may add one score per player per day, only for (roughly) today.
drop policy if exists "submit today's score" on public.daily_scores;
create policy "submit today's score" on public.daily_scores
  for insert to anon, authenticated
  with check (
    day between (now() at time zone 'America/New_York')::date - 1
            and (now() at time zone 'America/New_York')::date + 1
    and total between 0 and 400
    and cardinality(rounds) = 3
  );

grant insert on public.daily_scores to anon, authenticated;

-- Rankings: returns only counts for a day, never anyone's individual row.
create or replace function public.day_rank(p_day date, p_total int)
returns json
language sql
stable
security definer
set search_path = public
as $$
  select json_build_object(
    'players', count(*),
    'below',   count(*) filter (where total < p_total),
    'ties',    count(*) filter (where total = p_total)
  )
  from public.daily_scores
  where day = p_day;
$$;

grant execute on function public.day_rank(date, int) to anon, authenticated;
