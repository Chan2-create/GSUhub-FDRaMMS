# Archiving the test reports on the live database

The live dashboard shows reports filed while testing ("Test", "Test only",
"Test 111", "lights"). Nothing in this repository creates them:
`supabase/seed.sql` and `tool/seed.dart` hold only the demo data for a
local stack, and `tool/storage_api_test.mjs` and the end-to-end tests in
`test/e2e/` refuse to run against anything but `localhost`. These reports
were filed through the faculty app by people testing it (between
2026-10-20 and 2026-11-26).

Archive them; do not delete them. An archived report keeps its timeline,
photos and audit trail, leaves every console list and every dashboard
count, and appears under **Closed Out → Archived** on the dashboard. It can
be restored (the undo at the end).

## Why the console's Archive is not enough

The console archives only a **closed, merged or rejected** report, and
only a **completed** work order (`app.set_report_archived` and
`app.set_work_order_archived`). Most of the test reports are still
approved, assigned or in progress, so Archive refuses them, and an
approved report cannot be rejected any more. So:

- A test report that is **rejected or closed**: archive it from the
  console. Work Order Reports, open the row's **⋮** menu, then **Archive**.
- Every **other** test report: use the SQL below in the Supabase
  dashboard, **SQL Editor**, on the GSUhub project.

## 1. Preview what would be archived

Run this first. It changes nothing. Check every row is a test, and note
any you want to keep.

```sql
-- The reports that look like tests, their work orders, and anything
-- still open on those work orders.
select r.id,
       r.title,
       r.status,
       r.submitted_at,
       r.archived_at,
       r.work_order_id,
       w.status       as work_order_status,
       w.archived_at  as work_order_archived_at,
       (select count(*) from public.tool_loans l
         where l.work_order_id = w.id and l.returned_at is null) as tools_still_out
from public.damage_reports r
left join public.work_orders w on w.id = r.work_order_id
where r.archived_at is null
  and (r.title ilike 'test%' or r.title in ('lights'))
order by r.submitted_at;
```

On 2026-12-01 this listed eight reports: four "Test only", two "Test",
one "Test 111" and one "lights". Three more look like tests but are not
matched, so decide on them yourself: "aircon", "airconditioned low cold"
and "Guba sa utok". To include any, add its title to the `in (...)` list
here and in step 2.

If `tools_still_out` is above 0 for a row, return that tool first
(Inventory, **Tools**). An archived work order no longer appears in the
utility app, so the technician could not scan the tool back.

## 2. Archive them, in one transaction

```sql
begin;

-- The test reports to archive: the same rule as the preview. Run the
-- preview again if anything changed since.
create temporary table cleanup_reports on commit drop as
select r.id, r.work_order_id
from public.damage_reports r
where r.archived_at is null
  and (r.title ilike 'test%' or r.title in ('lights'));

-- Their work orders, unless a work order also covers a report being
-- kept (a merged duplicate).
create temporary table cleanup_work_orders on commit drop as
select w.id
from public.work_orders w
where w.archived_at is null
  and w.id in (select work_order_id from cleanup_reports where work_order_id is not null)
  and not exists (
    select 1 from unnest(w.report_ids) as rid
    where rid not in (select id from cleanup_reports)
  );

update public.damage_reports r
set archived_at = now()
where r.id in (select id from cleanup_reports);

update public.work_orders w
set archived_at = now()
where w.id in (select id from cleanup_work_orders);

-- The audit trail, as the console would write it. The SQL editor has no
-- signed-in user, so the actor is named for what this was.
insert into public.audit_logs (actor_id, actor_name, action, entity_type, entity_id, description, changes)
select 'sql-editor', 'Test data cleanup (SQL editor)', 'updated', 'damage_reports', id,
       'Archived test report ' || app.display_id(id, 'DR'),
       '{"archived": {"from": false, "to": true}}'::jsonb
from cleanup_reports
union all
select 'sql-editor', 'Test data cleanup (SQL editor)', 'updated', 'work_orders', id,
       'Archived test work order ' || app.display_id(id, 'WO'),
       '{"archived": {"from": false, "to": true}}'::jsonb
from cleanup_work_orders;

-- Check before committing: how many of each were archived.
select (select count(*) from cleanup_reports)     as reports_archived,
       (select count(*) from cleanup_work_orders) as work_orders_archived;

commit;   -- or: rollback;  if the counts are not what the preview showed
```

The SQL Editor runs the whole block at once. To check the counts before
committing, run it with the last line changed to `rollback;` first, read
the counts, then run it again with `commit;`.

## 3. Check

Open the admin dashboard. The test reports are gone from Recent Reports,
Work Order Reports and Work Order Management; the Total and the charts no
longer count them; **Closed Out → Archived** counts them. The faculty who
filed them still see them in their own My Reports, with their history.

## Undo

Each archived row keeps its `archived_at`. To restore everything this
cleanup archived:

```sql
begin;

update public.damage_reports r
set archived_at = null
where r.id in (
  select entity_id from public.audit_logs
  where actor_id = 'sql-editor' and entity_type = 'damage_reports'
    and description like 'Archived test report %'
);

update public.work_orders w
set archived_at = null
where w.id in (
  select entity_id from public.audit_logs
  where actor_id = 'sql-editor' and entity_type = 'work_orders'
    and description like 'Archived test work order %'
);

commit;
```

## If you decide to delete instead

Not recommended: deleting a report also has to remove its photos, status
history, notifications and work order rows, and the audit trail would
then point at nothing. If the group decides on it anyway, do it on a copy
of the database first (Supabase, **Database → Backups**).
