-- What the requestor's report page says about the work (2026-12-22,
-- docs/architecture_decisions.md §81).
--
-- 1. Who made each step. Every timeline entry now carries the role of
--    whoever made it, and a technician's name. The faculty app shows
--    "You", "GSU" or the technician, and never an administrator's own
--    name: none is stored. A requestor cannot read other people's
--    accounts, which is why the name is copied here, as personnel_name
--    already is on an assignment.
-- 2. The material steps. A technician asking GSU for materials, and GSU
--    approving them, now show on the report's timeline as "Waiting for
--    materials" and "Materials ready". What was asked for, and how much,
--    stays off it.
-- 3. report_work_details(report_id): the day the work is planned for, and
--    what the technician did (their work description and photos), for the
--    report's own requestor. They cannot read work orders or
--    accomplishment reports, and should not see the rest of them.
--
-- Older phone apps read every entry's status column as a status, and an
-- unknown one would stop them reading the timeline at all. So the material
-- steps go in a new column, step; their status is the report's own at the
-- time, and their note says in words what happened, which is what an older
-- app shows.

-- ---------------------------------------------------------------- who

alter table public.report_status_history
  add column changed_by_role text
    check (changed_by_role in ('requestor', 'maintenancePersonnel', 'admin')),
  add column changed_by_name text,
  add column step text
    check (step in ('waitingForMaterials', 'materialsReady'));

comment on column public.report_status_history.changed_by_role is
  'The role of whoever made the entry, when they made it. Null for one GSUhub made itself (changed_by = ''system'').';
comment on column public.report_status_history.changed_by_name is
  'The name of the technician who made the entry. Null for anyone else: administrators are shown as GSU.';
comment on column public.report_status_history.step is
  'Set on an entry that records a step rather than a move: status is then the report''s status at the time.';

-- Filled from the account, whatever the writer passed: the entry says who
-- made it, and nobody can say otherwise.
create or replace function app.fill_history_actor()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  select u.role, case when u.role = 'maintenancePersonnel' then u.full_name end
  into new.changed_by_role, new.changed_by_name
  from public.users u
  where u.id = new.changed_by;
  if not found then
    new.changed_by_role := null;
    new.changed_by_name := null;
  end if;
  return new;
end;
$$;

create trigger report_status_history_actor
  before insert on public.report_status_history
  for each row execute function app.fill_history_actor();

-- The entries made before today, filled the same way. The history is
-- insert-only (report_status_history_insert_only); this one-time fill of
-- the two new columns is the only change it lets through.
alter table public.report_status_history disable trigger report_status_history_insert_only;

update public.report_status_history h
set changed_by_role = u.role,
    changed_by_name = case when u.role = 'maintenancePersonnel' then u.full_name end
from public.users u
where u.id = h.changed_by;

alter table public.report_status_history enable trigger report_status_history_insert_only;

-- ---------------------------------------------------------------- materials

-- After a technician files a request, or GSU decides one: the step on the
-- timeline of each report the work order is for. "Waiting" once, when the
-- first of a batch is filed; "ready" once nothing is waiting any more and
-- GSU approved at least one of them since. A request GSU declines adds
-- nothing: the technician hears why, and the work goes on or they ask
-- again.
create or replace function app.note_materials_on_timeline()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  linked record;
  waited_since public.report_status_history.changed_at%type;
begin
  if exists (
    select 1 from public.material_requests m
    where m.work_order_id = new.work_order_id and m.status = 'pending' and m.id <> new.id
  ) then
    return null;
  end if;

  for linked in
    select r.id, r.status from public.damage_reports r
    where r.work_order_id = new.work_order_id
      and r.status in ('assigned', 'inProgress', 'onHold', 'forReview')
    order by r.id
  loop
    if tg_op = 'INSERT' then
      if new.status = 'pending' then
        -- At the request's own time: the same as now() when the app files
        -- it, and the right time for a request written in already filed.
        insert into public.report_status_history (report_id, status, changed_at, changed_by, note, step)
        values (linked.id, linked.status, coalesce(new.created_at, now()), new.requested_by,
          'Waiting for materials: the technician asked GSU for what the work needs.',
          'waitingForMaterials');
      end if;
    elsif old.status = 'pending' and new.status in ('approved', 'declined') then
      select max(h.changed_at) into waited_since
      from public.report_status_history h
      where h.report_id = linked.id and h.step = 'waitingForMaterials';

      if waited_since is not null
        and exists (
          select 1 from public.material_requests m
          where m.work_order_id = new.work_order_id and m.status = 'approved'
            and m.reviewed_at >= waited_since
        )
        and not exists (
          select 1 from public.report_status_history h
          where h.report_id = linked.id and h.step = 'materialsReady'
            and h.changed_at >= waited_since
        )
      then
        insert into public.report_status_history (report_id, status, changed_at, changed_by, note, step)
        values (linked.id, linked.status, coalesce(new.reviewed_at, now()), coalesce(new.reviewed_by, 'system'),
          'Materials ready: GSU approved the materials, so the work can go on.',
          'materialsReady');
      end if;
    end if;
  end loop;
  return null;
end;
$$;

create trigger material_requests_on_timeline
  after insert or update of status on public.material_requests
  for each row execute function app.note_materials_on_timeline();

-- ---------------------------------------------------------------- the work

-- The planned day while the work is still to be done, and what the
-- technician did once they have sent it in. For whoever may read the
-- report (app.can_read_report): its requestor, GSU, its technicians.
create or replace function app.report_work_details(_report_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  report public.damage_reports;
  planned public.work_orders.scheduled_for%type;
  done public.accomplishment_reports;
  details jsonb := '{}';
begin
  if not (select app.can_read_report(_report_id)) then
    perform app.refuse('PT404', 'This report could not be found.');
  end if;

  select * into report from public.damage_reports r where r.id = _report_id;
  if report.work_order_id is null then
    return details;
  end if;

  if report.status in ('assigned', 'inProgress') then
    select w.scheduled_for into planned from public.work_orders w where w.id = report.work_order_id;
    if planned is not null then
      details := details || jsonb_build_object('plannedFor', planned);
    end if;
  end if;

  if report.status in ('forReview', 'completed', 'closed') then
    select * into done
    from public.accomplishment_reports a
    where a.work_order_id = report.work_order_id
    order by a.submitted_at desc, a.id desc
    limit 1;
    if found then
      details := details || jsonb_build_object('workDone', jsonb_build_object(
        'description', done.completion_notes,
        'photoUrls', to_jsonb(done.photo_urls),
        'submittedAt', done.submitted_at,
        'technicianName', (select u.full_name from public.users u where u.id = done.submitted_by)));
    end if;
  end if;

  return details;
end;
$$;

create or replace function public.report_work_details(report_id text)
returns jsonb language sql stable security invoker set search_path = ''
as $$ select app.report_work_details(report_id); $$;

-- As every other function: the triggers' run for nobody, the read for any
-- signed-in caller, which decides for itself what they may see.
revoke execute on function
  app.fill_history_actor(),
  app.note_materials_on_timeline(),
  app.report_work_details(text),
  public.report_work_details(text)
from public, anon;

grant execute on function
  app.report_work_details(text),
  public.report_work_details(text)
to authenticated;
