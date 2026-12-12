-- Reference numbers (2026-12-11, the GSU Administrator's choice): every
-- damage report and work order gets a number that says its year and its
-- place in that year, DR-2026-0042 and WO-2026-0017, shown wherever the
-- console, the apps and the notifications name one. Before, they showed
-- the first six characters of the row's random id, #DR-1NZCYE.
--
--   1. Numbered on insert, from a counter per kind and year, so two
--      reports filed at once never share a number. The year is the
--      Philippines' (Asia/Manila): a report filed just after midnight on
--      New Year's Day starts the new year's count.
--   2. Reports count from when they were submitted, work orders from when
--      they were raised.
--   3. The rows already there are numbered in that order, year by year,
--      and the counters carry on from them.
--   4. A number never changes once given.
--   5. app.display_id names a row by its number. A seeded id that already
--      reads well (rep-0001, w-1) is still shown as it is, as before.

create table app.ref_counters (
  kind text not null check (kind in ('DR', 'WO')),
  year integer not null,
  last integer not null check (last >= 0),
  primary key (kind, year)
);
comment on table app.ref_counters is
  'The last reference number given, per kind (DR, WO) and year.';
revoke all on app.ref_counters from public;

-- 'DR-2026-0042': four digits at least, more past 9999.
create or replace function app.format_ref_no(_kind text, _year integer, _n integer)
returns text
language sql
immutable
set search_path = ''
as $$
  select _kind || '-' || _year || '-' || lpad(_n::text, greatest(4, length(_n::text)), '0');
$$;

-- The year a moment falls in, in the Philippines.
create or replace function app.ref_year(_at timestamptz)
returns integer
language sql
stable
set search_path = ''
as $$
  select extract(year from (coalesce(_at, now()) at time zone 'Asia/Manila'))::integer;
$$;

-- The next number of [_kind] for the year of [_at]. The counter row is
-- locked until the transaction ends, so concurrent inserts queue for it.
create or replace function app.next_ref_no(_kind text, _at timestamptz)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  y integer := app.ref_year(_at);
  n integer;
begin
  insert into app.ref_counters as c (kind, year, last) values (_kind, y, 1)
  on conflict (kind, year) do update set last = c.last + 1
  returning c.last into n;
  return app.format_ref_no(_kind, y, n);
end;
$$;

alter table public.damage_reports add column ref_no text;
alter table public.work_orders add column ref_no text;

-- The rows already there, in order, year by year.
with numbered as (
  select id, app.ref_year(submitted_at) as y,
    row_number() over (partition by app.ref_year(submitted_at) order by submitted_at, id) as n
  from public.damage_reports
)
update public.damage_reports d
set ref_no = app.format_ref_no('DR', numbered.y, numbered.n::integer)
from numbered
where d.id = numbered.id;

with numbered as (
  select id, app.ref_year(created_at) as y,
    row_number() over (partition by app.ref_year(created_at) order by created_at, id) as n
  from public.work_orders
)
update public.work_orders w
set ref_no = app.format_ref_no('WO', numbered.y, numbered.n::integer)
from numbered
where w.id = numbered.id;

insert into app.ref_counters (kind, year, last)
select 'DR', app.ref_year(submitted_at), count(*) from public.damage_reports group by 2
union all
select 'WO', app.ref_year(created_at), count(*) from public.work_orders group by 2;

alter table public.damage_reports
  alter column ref_no set not null,
  add constraint damage_reports_ref_no_key unique (ref_no);
alter table public.work_orders
  alter column ref_no set not null,
  add constraint work_orders_ref_no_key unique (ref_no);

-- Every new row is numbered here, whatever the insert says.
create or replace function app.assign_report_ref_no()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.ref_no := app.next_ref_no('DR', new.submitted_at);
  return new;
end;
$$;

create or replace function app.assign_work_order_ref_no()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.ref_no := app.next_ref_no('WO', new.created_at);
  return new;
end;
$$;

-- Named to run after damage_reports_deleted_guard (triggers of a kind run
-- by name): a refused insert takes no number.
create trigger damage_reports_ref_no before insert on public.damage_reports
  for each row execute function app.assign_report_ref_no();
create trigger work_orders_ref_no before insert on public.work_orders
  for each row execute function app.assign_work_order_ref_no();

-- A number never changes.
create or replace function app.keep_ref_no()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.ref_no := old.ref_no;
  return new;
end;
$$;

create trigger damage_reports_keep_ref_no before update of ref_no on public.damage_reports
  for each row execute function app.keep_ref_no();
create trigger work_orders_keep_ref_no before update of ref_no on public.work_orders
  for each row execute function app.keep_ref_no();

-- DisplayId: '#DR-2026-0042' for a report or work order, by its number;
-- '#SEED-REPORT-0001' for a seeded id that already reads well; otherwise,
-- as before, the prefix and the first six characters of the id.
-- Stable now, not immutable: it reads the row.
create or replace function app.display_id(id text, prefix text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when position('-' in display_id.id) > 0 then '#' || upper(display_id.id)
    else '#' || coalesce(
      case display_id.prefix
        when 'DR' then (select r.ref_no from public.damage_reports r where r.id = display_id.id)
        when 'WO' then (select w.ref_no from public.work_orders w where w.id = display_id.id)
      end,
      display_id.prefix || '-' || upper(left(display_id.id, 6))
    )
  end;
$$;

-- Not for anyone signed out: the numbering runs inside the inserts, as the
-- owner, and display_id inside the functions that write notices.
revoke execute on all functions in schema app from public, anon;
