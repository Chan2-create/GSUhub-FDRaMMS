-- A report whose work GSU has put on hold is still open (2026-12-13).
--
-- On hold came after these checks were written (20261205120000), and they
-- were never told about it:
--
--   1. app.report_is_open left out 'onHold'. GSU could not merge a new
--      report into one whose work is on hold ("not open"), though it is
--      the same damage and the work will resume. Deleting a piece of
--      equipment, which checks for open reports on it, let one with an
--      On Hold report go.
--   2. The weekly summary's buildings with the most open reports did not
--      count reports on hold.
--
-- The phone apps and the console already count On Hold as open
-- (ReportStatus.isOpen). Nothing else changes.

create or replace function app.report_is_open(status text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select status in ('submitted', 'underReview', 'approved', 'assigned', 'inProgress',
    'onHold', 'forReview');
$$;

-- As 20261202120000, but the open reports are app.report_is_open's.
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
      and app.report_is_open(r.status)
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
