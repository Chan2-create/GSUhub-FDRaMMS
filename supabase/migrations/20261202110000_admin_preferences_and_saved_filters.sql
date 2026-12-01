-- What each administrator sets up for themselves (2026-12-02), kept in the
-- database so it follows them to another computer:
--
--   admin_preferences      one row per administrator, a JSON document of
--                          their choices: the Damage Reports table's hidden
--                          columns (reportColumns), the dashboard's widgets
--                          (dashboardLayout), when they finished or skipped
--                          the first-time tour (tourSeenAt), and the weekly
--                          summary email (weeklySummary).
--   saved_report_filters   named sets of Damage Reports filters, search and
--                          sort, re-applied with one click.
--
-- Each administrator sees only their own rows; nobody else's, another
-- administrator included. Writes go through the functions below, which
-- take whose rows from the sign-in, never from the caller. These are
-- preferences, not records: a saved filter can be removed, and nothing
-- here touches a report.

create table public.admin_preferences (
  user_id text primary key references public.users (id) on delete cascade,
  data jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  updated_at timestamptz not null default now()
);

create table public.saved_report_filters (
  id text primary key default app.new_id(),
  user_id text not null references public.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  query jsonb not null check (jsonb_typeof(query) = 'object'),
  created_at timestamptz not null default now(),
  unique (user_id, name)
);
create index saved_report_filters_user_idx
  on public.saved_report_filters (user_id, created_at);

alter table public.admin_preferences enable row level security;
alter table public.saved_report_filters enable row level security;
revoke all on table public.admin_preferences, public.saved_report_filters
  from public, anon, authenticated;
grant select on table public.admin_preferences, public.saved_report_filters
  to authenticated;
grant all on table public.admin_preferences, public.saved_report_filters
  to service_role;

-- One's own, as an active administrator.
create policy admin_preferences_select on public.admin_preferences
  for select to authenticated
  using (user_id = (select app.uid()) and (select app.is_admin()));

create policy saved_report_filters_select on public.saved_report_filters
  for select to authenticated
  using (user_id = (select app.uid()) and (select app.is_admin()));

alter publication supabase_realtime add table public.admin_preferences;
alter publication supabase_realtime add table public.saved_report_filters;

-- ================================================================ the functions

-- Sets one of the signed-in administrator's preferences, or clears it
-- when [_value] is null. Only the known keys, and a small document each.
create or replace function app.set_admin_preference(_key text, _value jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me text := (select app.uid());
begin
  perform app.require_admin();
  if _key is null or _key not in ('reportColumns', 'dashboardLayout', 'tourSeenAt', 'weeklySummary') then
    perform app.refuse('PT422', 'There is no preference called ' || coalesce(_key, 'that') || '.');
  end if;
  if _value is not null and pg_column_size(_value) > 8192 then
    perform app.refuse('PT422', 'That preference is too large to keep.');
  end if;
  insert into public.admin_preferences as p (user_id, data, updated_at)
  values (
    me,
    case when _value is null or jsonb_typeof(_value) = 'null'
         then '{}'::jsonb else jsonb_build_object(_key, _value) end,
    now()
  )
  on conflict (user_id) do update
    set data = case when _value is null or jsonb_typeof(_value) = 'null'
                    then p.data - _key
                    else p.data || jsonb_build_object(_key, _value) end,
        updated_at = now();
end;
$$;

-- Saves the Damage Reports page's filters under a name, or replaces the
-- filters an earlier one of that name held. The id, either way.
create or replace function app.save_report_filter(_name text, _query jsonb)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  me text := (select app.uid());
  clean_name text := regexp_replace(btrim(coalesce(_name, '')), '\s+', ' ', 'g');
  entry record;
  saved_id text;
begin
  perform app.require_admin();
  if clean_name = '' then
    perform app.refuse('PT422', 'Name the saved filter.');
  end if;
  if char_length(clean_name) > 80 then
    perform app.refuse('PT422', 'Keep the name to 80 characters or fewer.');
  end if;
  if _query is null or jsonb_typeof(_query) <> 'object' then
    perform app.refuse('PT422', 'The filters could not be read.');
  end if;
  -- The page's address parameters: short text, and not many of them.
  if (select count(*) from jsonb_object_keys(_query)) > 20 then
    perform app.refuse('PT422', 'The filters could not be read.');
  end if;
  for entry in select * from jsonb_each(_query) loop
    if jsonb_typeof(entry.value) <> 'string' or char_length(entry.value #>> '{}') > 200
       or char_length(entry.key) > 40 then
      perform app.refuse('PT422', 'The filters could not be read.');
    end if;
  end loop;
  if not exists (
    select 1 from public.saved_report_filters f
    where f.user_id = me and f.name = clean_name
  ) and (select count(*) from public.saved_report_filters f where f.user_id = me) >= 30 then
    perform app.refuse('PT409', 'You have 30 saved filters, the most kept. Remove one first.');
  end if;
  insert into public.saved_report_filters as f (user_id, name, query)
  values (me, clean_name, _query)
  on conflict (user_id, name) do update set query = excluded.query
  returning f.id into saved_id;
  return saved_id;
end;
$$;

-- Removes one of the signed-in administrator's saved filters. Someone
-- else's, or one already gone, is left alone.
create or replace function app.remove_report_filter(_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform app.require_admin();
  delete from public.saved_report_filters f
  where f.id = _id and f.user_id = (select app.uid());
end;
$$;

-- ================================================================ the API

create or replace function public.set_admin_preference(key text, value jsonb)
returns void language sql security invoker set search_path = ''
as $$ select app.set_admin_preference(key, value); $$;

create or replace function public.save_report_filter(name text, query jsonb)
returns text language sql security invoker set search_path = ''
as $$ select app.save_report_filter(name, query); $$;

create or replace function public.remove_report_filter(id text)
returns void language sql security invoker set search_path = ''
as $$ select app.remove_report_filter(id); $$;

revoke execute on function
  public.set_admin_preference(text, jsonb),
  public.save_report_filter(text, jsonb),
  public.remove_report_filter(text),
  app.set_admin_preference(text, jsonb),
  app.save_report_filter(text, jsonb),
  app.remove_report_filter(text)
from public, anon;
grant execute on function
  public.set_admin_preference(text, jsonb),
  public.save_report_filter(text, jsonb),
  public.remove_report_filter(text),
  app.set_admin_preference(text, jsonb),
  app.save_report_filter(text, jsonb),
  app.remove_report_filter(text)
to authenticated, service_role;
