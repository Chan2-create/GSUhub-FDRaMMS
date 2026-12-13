-- Work Order Form numbers (2026-12-13, the GSU Administrator's feedback,
-- Part 6): every work order is numbered for the ISO documents, by a
-- pattern, not at random: WOF-<building code>-<year>-<number>, as in
-- WOF-A-2026-1001.
--
--   1. Each building has a code the administrator sets on the Facilities
--      page: A for the Administration Building, AB, FACET. Letters and
--      digits, at most 10, one building to a code.
--   2. A work order takes the code of its room's building when it is
--      raised. A room with no building, or a building with no code yet,
--      gives GEN, which no building may take.
--   3. One count a year across every building, from 1001 as in the
--      Administrator's example: WOF-A-2026-1001, then WOF-FACET-2026-1002.
--      The number alone orders the year's work orders.
--   4. A number never changes, as before (app.keep_ref_no): a work order
--      keeps its code when the building's code changes later.
--   5. Work orders numbered before this keep their WO-2026-0017 numbers.
--      Damage reports keep DR-2026-0042.
--
-- The console names the code as an argument of create_building and
-- update_building. An older console that does not still works: a building
-- it adds has no code, and an edit it saves keeps the code.

-- ================================================================ 1. codes

alter table public.buildings
  add column code text check (code ~ '^[A-Z0-9]{1,10}$');
comment on column public.buildings.code is
  'Set by the administrator: starts its work orders'' numbers, WOF-<code>-2026-1001.';

-- One building to a code among those still registered.
create unique index buildings_code_key on public.buildings (code)
  where deleted_at is null;

-- [_code] trimmed and in capitals, or null when blank. Refused when it is
-- not letters and digits, when it is GEN, or when another building has it.
create or replace function app.building_code_checked(_code text, _except_id text default null)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  clean_code text := upper(btrim(coalesce(_code, '')));
  holder text;
begin
  if clean_code = '' then
    return null;
  end if;
  if clean_code !~ '^[A-Z0-9]{1,10}$' then
    perform app.refuse('PT422',
      'Use letters and digits for the code, at most 10, with no spaces: A, AB, FACET.');
  end if;
  if clean_code = 'GEN' then
    perform app.refuse('PT422',
      'GEN is kept for work in a room with no building. Choose another code.');
  end if;
  select b.name into holder from public.buildings b
  where b.deleted_at is null and b.code = clean_code and b.id is distinct from _except_id;
  if found then
    perform app.refuse('PT409', 'The code ' || clean_code || ' is already ' || holder || '''s.');
  end if;
  return clean_code;
end;
$$;

drop function public.create_building(text, text, double precision, double precision);
drop function app.create_building(text, text, double precision, double precision);

create or replace function app.create_building(
  _name text,
  _description text default null,
  _latitude double precision default null,
  _longitude double precision default null,
  _code text default null
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  clean_name text;
  clean_description text := app.blank_to_null(_description);
  clean_code text;
  new_id text;
begin
  perform app.require_admin();
  clean_name := app.building_name_checked(_name);
  if char_length(clean_description) > 200 then
    perform app.refuse('PT422', 'Keep the description to 200 characters or fewer.');
  end if;
  perform app.check_pin(_latitude, _longitude);
  clean_code := app.building_code_checked(_code);

  insert into public.buildings (name, description, latitude, longitude, code)
  values (clean_name, clean_description, _latitude, _longitude, clean_code)
  returning id into new_id;
  perform app.audit('created', 'buildings', new_id, 'Added ' || clean_name);
  return new_id;
end;
$$;

drop function public.update_building(text, text, text, double precision, double precision);
drop function app.update_building(text, text, text, double precision, double precision);

-- As 20261126101500, with the code: a blank or missing one keeps the code
-- the building has.
create or replace function app.update_building(
  _id text,
  _name text,
  _description text default null,
  _latitude double precision default null,
  _longitude double precision default null,
  _code text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  stored public.buildings;
  clean_name text;
  clean_description text := app.blank_to_null(_description);
  clean_code text;
  changes jsonb;
begin
  perform app.require_admin();
  select * into stored from public.buildings b where b.id = _id for update;
  if not found or stored.deleted_at is not null then
    perform app.refuse('PT404', 'This building is no longer registered.');
  end if;
  clean_name := app.building_name_checked(_name, _id);
  if char_length(clean_description) > 200 then
    perform app.refuse('PT422', 'Keep the description to 200 characters or fewer.');
  end if;
  perform app.check_pin(_latitude, _longitude);
  clean_code := coalesce(app.building_code_checked(_code, _id), stored.code);

  changes := app.field_changes(
    jsonb_build_object('name', stored.name, 'description', stored.description,
      'latitude', stored.latitude, 'longitude', stored.longitude, 'code', stored.code),
    jsonb_build_object('name', clean_name, 'description', clean_description,
      'latitude', _latitude, 'longitude', _longitude, 'code', clean_code));
  if changes = '{}' then
    return;
  end if;

  update public.buildings b
  set name = clean_name, description = clean_description, latitude = _latitude,
      longitude = _longitude, code = clean_code, updated_at = now()
  where b.id = _id;

  if clean_name <> stored.name then
    update public.facilities f
    set building_name = clean_name,
        name = case when f.name = stored.name then clean_name else f.name end,
        updated_at = now()
    where f.building_id = _id and f.deleted_at is null;
  end if;

  perform app.audit('updated', 'buildings', _id, 'Updated ' || clean_name, changes);
end;
$$;

create or replace function public.create_building(
  name text, description text default null,
  latitude double precision default null, longitude double precision default null,
  code text default null
)
returns text language sql security invoker set search_path = ''
as $$ select app.create_building(name, description, latitude, longitude, code); $$;

create or replace function public.update_building(
  id text, name text, description text default null,
  latitude double precision default null, longitude double precision default null,
  code text default null
)
returns void language sql security invoker set search_path = ''
as $$ select app.update_building(id, name, description, latitude, longitude, code); $$;

-- ================================================================ 2. numbers

alter table app.ref_counters drop constraint ref_counters_kind_check;
alter table app.ref_counters add constraint ref_counters_kind_check
  check (kind in ('DR', 'WO', 'WOF'));
comment on table app.ref_counters is
  'The last reference number given, per kind (DR, WO before 2026-12-13, WOF) and year.';

-- The code a work order in room [_facility_id] is numbered under.
create or replace function app.work_order_site_code(_facility_id text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select b.code from public.facilities f
     join public.buildings b on b.id = f.building_id
     where f.id = _facility_id),
    'GEN');
$$;

-- 'WOF-A-2026-1001'. The counter row is locked until the transaction
-- ends, so work orders raised at once queue for it, as app.next_ref_no.
create or replace function app.next_work_order_ref_no(_facility_id text, _at timestamptz)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  y integer := app.ref_year(_at);
  n integer;
begin
  insert into app.ref_counters as c (kind, year, last) values ('WOF', y, 1)
  on conflict (kind, year) do update set last = c.last + 1
  returning c.last into n;
  return 'WOF-' || app.work_order_site_code(_facility_id) || '-' || y || '-' || (1000 + n);
end;
$$;

-- The trigger of 20261211120000, numbering by the new pattern.
create or replace function app.assign_work_order_ref_no()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.ref_no := app.next_work_order_ref_no(new.facility_id, new.created_at);
  return new;
end;
$$;

-- ================================================================ grants

revoke execute on function
  public.create_building(text, text, double precision, double precision, text),
  public.update_building(text, text, text, double precision, double precision, text)
from public, anon;
grant execute on function
  public.create_building(text, text, double precision, double precision, text),
  public.update_building(text, text, text, double precision, double precision, text)
to authenticated, service_role;

-- The numbering runs inside the inserts, as the owner: nobody calls it.
revoke execute on all functions in schema app from public, anon;
grant execute on function
  app.building_code_checked(text, text),
  app.create_building(text, text, double precision, double precision, text),
  app.update_building(text, text, text, double precision, double precision, text)
to authenticated, service_role;
