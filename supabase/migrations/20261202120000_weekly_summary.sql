-- The weekly summary email for administrators (2026-12-02).
--
--   app.weekly_summary(until)      what the week held: new reports,
--                                  completed work, overdue work orders,
--                                  stuck reports, low-stock materials and
--                                  the buildings with the most open reports.
--                                  The same rules as the console's dashboard
--                                  and Damage Reports.
--   public.weekly_summary_preview  the same, for the administrator looking
--                                  at Settings → Weekly summary.
--   app.weekly_summary_recipients  the administrators who asked for it on
--                                  today's weekday (their preference
--                                  weeklySummary: {enabled, day}). For the
--                                  weekly-summary Edge Function only, under
--                                  the service role.
--
-- Nothing here sends anything. The Edge Function (supabase/functions/
-- weekly-summary) builds and sends the emails, and a daily job calls it:
-- see docs/weekly_summary.md for the email service and the schedule.

-- For the scheduled summary only: the service role, or the database itself
-- (pg_cron, the SQL editor). A signed-in or signed-out caller of the API is
-- refused: the recipients' addresses are not theirs to read.
create or replace function app.require_service_caller()
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb ->> 'role'
     in ('authenticated', 'anon') then
    perform app.refuse('PT403', 'This is for the scheduled weekly summary only.');
  end if;
end;
$$;

-- Working days after [_from], up to and including [_to]: 1 the next
-- working day. As the console's workingDaysBetween.
create or replace function app.working_days_between(_from date, _to date)
returns integer
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::integer
  from generate_series(_from + 1, _to, interval '1 day') as d(day)
  where app.is_working_day(d.day::date);
$$;

-- The figures, for any caller: app.weekly_summary_preview and the
-- service-only public.weekly_summary check who is asking.
create or replace function app.weekly_summary(_until timestamptz default now())
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  since timestamp with time zone := _until - interval '7 days';
  today date := app.local_day(_until);
  limits jsonb := coalesce(
    (select c.data from public.app_config c where c.id = 'stuck_reports'),
    '{"pendingDays": 2, "underReviewDays": 2, "assignedDays": 3}'::jsonb
  );
  result jsonb;
begin
  with
  new_reports as (
    select count(*)::integer as n from public.damage_reports r
    where r.submitted_at >= since and r.submitted_at < _until
  ),
  completed as (
    select count(*)::integer as n from public.work_orders w
    where w.completed_at >= since and w.completed_at < _until
  ),
  -- Past the end of its target day and not finished: WorkOrder.isOverdueAt.
  overdue as (
    select count(*)::integer as n from public.work_orders w
    where w.archived_at is null
      and w.scheduled_for is not null
      and w.created_at <= _until
      and not (w.completed_at is not null and w.completed_at <= _until)
      and not (w.completed_at is null and w.status = 'completed')
      and today > app.local_day(w.scheduled_for)
  ),
  -- Waiting longer than Settings allows: stuckReportOf.
  stuck as (
    select count(*)::integer as n from public.damage_reports r
    left join public.work_orders w on w.id = r.work_order_id
    where r.archived_at is null and (
      (r.status = 'submitted'
        and app.working_days_between(app.local_day(r.submitted_at), today)
            > coalesce((limits ->> 'pendingDays')::integer, 2))
      or (r.status = 'underReview'
        and app.working_days_between(app.local_day(r.updated_at), today)
            > coalesce((limits ->> 'underReviewDays')::integer, 2))
      or (r.status = 'assigned' and w.status = 'pending'
        and app.working_days_between(app.local_day(w.created_at), today)
            > coalesce((limits ->> 'assignedDays')::integer, 3))
      or (r.status = 'inProgress' and w.scheduled_for is not null
        and w.completed_at is null
        and today > app.local_day(w.scheduled_for))
    )
  ),
  low_stock as (
    select coalesce(jsonb_agg(jsonb_build_object(
      'name', i.name,
      'quantity', i.quantity_available,
      'unit', i.unit_of_measurement,
      'threshold', i.minimum_threshold
    ) order by i.quantity_available - i.minimum_threshold, i.name), '[]'::jsonb) as items
    from public.inventory_items i
    where i.deleted_at is null and i.quantity_available <= i.minimum_threshold
  ),
  open_by_building as (
    select coalesce(b.name, nullif(f.building_name, ''), 'No building on record') as building,
           count(*)::integer as n
    from public.damage_reports r
    left join public.facilities f on f.id = r.facility_id
    left join public.buildings b on b.id = f.building_id
    where r.archived_at is null
      and r.status in ('submitted', 'underReview', 'approved', 'assigned', 'inProgress', 'forReview')
    group by 1
  ),
  top_buildings as (
    select coalesce(jsonb_agg(jsonb_build_object('building', t.building, 'open', t.n)
      order by t.n desc, t.building), '[]'::jsonb) as items
    from (select * from open_by_building order by n desc, building limit 5) t
  )
  select jsonb_build_object(
    'from', since,
    'until', _until,
    'newReports', (select n from new_reports),
    'completed', (select n from completed),
    'overdue', (select n from overdue),
    'stuck', (select n from stuck),
    'lowStock', (select items from low_stock),
    'topBuildings', (select items from top_buildings)
  ) into result;
  return result;
end;
$$;

-- The administrators who asked for the summary on [_day] ('monday' …
-- 'sunday'), with where to send it. Active administrators only.
create or replace function app.weekly_summary_recipients(_day text)
returns table (user_id text, full_name text, email text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform app.require_service_caller();
  return query
  select u.id, u.full_name, u.email
  from public.admin_preferences p
  join public.users u on u.id = p.user_id
  where u.role = 'admin'
    and u.account_status = 'active'
    and coalesce((p.data -> 'weeklySummary' ->> 'enabled')::boolean, false)
    and lower(coalesce(p.data -> 'weeklySummary' ->> 'day', 'monday')) = lower(_day)
  order by u.full_name;
end;
$$;

-- What this week's summary would say, for the administrator's preview.
create or replace function app.weekly_summary_preview()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform app.require_admin();
  return app.weekly_summary(now());
end;
$$;

create or replace function public.weekly_summary_preview()
returns jsonb language sql security invoker set search_path = ''
as $$ select app.weekly_summary_preview(); $$;

-- The Edge Function's two, under the service role.
create or replace function app.weekly_summary_for_service(_until timestamptz)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform app.require_service_caller();
  return app.weekly_summary(_until);
end;
$$;

create or replace function public.weekly_summary(until timestamptz default now())
returns jsonb language sql security invoker set search_path = ''
as $$ select app.weekly_summary_for_service(until); $$;

create or replace function public.weekly_summary_recipients(day text)
returns table (user_id text, full_name text, email text)
language sql security invoker set search_path = ''
as $$ select * from app.weekly_summary_recipients(day); $$;

-- Each decides who may: callable by any signed-in caller, as every API
-- function is (supabase/tests/function_privileges.test.sql), never by
-- one signed out.
revoke execute on function
  app.require_service_caller(),
  app.working_days_between(date, date),
  app.weekly_summary(timestamptz),
  app.weekly_summary_for_service(timestamptz),
  app.weekly_summary_recipients(text),
  app.weekly_summary_preview(),
  public.weekly_summary(timestamptz),
  public.weekly_summary_recipients(text),
  public.weekly_summary_preview()
from public, anon;
grant execute on function
  app.require_service_caller(),
  app.working_days_between(date, date),
  app.weekly_summary(timestamptz),
  app.weekly_summary_for_service(timestamptz),
  app.weekly_summary_recipients(text),
  app.weekly_summary_preview(),
  public.weekly_summary(timestamptz),
  public.weekly_summary_recipients(text),
  public.weekly_summary_preview()
to authenticated, service_role;
