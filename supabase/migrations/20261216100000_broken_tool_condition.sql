-- Broken, a fifth condition (the GSU Administrator, recording of
-- 2026-12-14): a tool comes back Excellent, Good, Fair, Poor or Broken.
-- Poor still works, so it goes back on the shelf; Broken cannot be used,
-- so it goes to repair by itself. Until now Poor went to repair.
--
-- A broken tool is never on the shelf: adding one, or marking one on the
-- shelf broken, puts it in repair too, and one brought back from repair
-- is no longer broken. docs/architecture_decisions.md §73.
--
-- An app older than this one cannot read 'broken': the phones are updated
-- before anyone uses it.

create or replace function app.is_condition(value text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select value in ('excellent', 'good', 'fair', 'poor', 'broken');
$$;

create or replace function app.condition_label(condition text)
returns text
language sql
immutable
set search_path = ''
as $$
  select case condition
    when 'excellent' then 'Excellent'
    when 'good' then 'Good'
    when 'fair' then 'Fair'
    when 'poor' then 'Poor'
    when 'broken' then 'Broken'
    else condition
  end;
$$;

-- As in 20261017070003_tool_functions, with a broken tool added in repair.
create or replace function app.create_tool(
  _tool_code text,
  _name text,
  _condition text,
  _qr_code text,
  _category text default null,
  _storage_location text default null
)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  new_tool_id text := app.new_id();
begin
  perform app.require_admin();
  perform app.require_free_tool_codes(btrim(_tool_code), btrim(_qr_code));
  insert into public.tools (id, tool_code, name, status, condition, category, storage_location, qr_code)
  values (new_tool_id, btrim(_tool_code), btrim(_name),
    case when _condition = 'broken' then 'inRepair' else 'available' end, _condition,
    app.blank_to_null(_category), app.blank_to_null(_storage_location), btrim(_qr_code));
  perform app.audit('created', 'tools', new_tool_id,
    'Added ' || btrim(_name) || ' (' || btrim(_tool_code) || ') to the tools'
      || case when _condition = 'broken' then ', in repair' else '' end);
  return new_tool_id;
end;
$$;

-- As in 20261017070003_tool_functions: one on the shelf marked broken goes
-- to repair; one reserved for a technician cannot be marked broken until
-- that checkout is cancelled.
create or replace function app.update_tool(
  _id text,
  _tool_code text,
  _name text,
  _condition text,
  _qr_code text,
  _category text default null,
  _storage_location text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  stored public.tools;
  fields jsonb;
  changes jsonb;
  to_repair boolean;
begin
  perform app.require_admin();
  perform app.require_free_tool_codes(btrim(_tool_code), btrim(_qr_code), _id);
  select * into stored from public.tools t where t.id = _id for update;
  if not found then
    perform app.refuse('PT404', 'No tool ' || _id);
  end if;
  if _condition = 'broken' and stored.status = 'reserved' then
    perform app.refuse('PT409', stored.name || ' is waiting to be collected; cancel that checkout first.');
  end if;

  fields := app.tool_fields(btrim(_tool_code), btrim(_name),
    case when stored.status = 'borrowed' then stored.condition else _condition end,
    btrim(_qr_code), app.blank_to_null(_category), app.blank_to_null(_storage_location));
  changes := app.field_changes(
    app.tool_fields(stored.tool_code, stored.name, stored.condition, stored.qr_code,
      stored.category, stored.storage_location),
    fields);
  if changes = '{}' then
    return;
  end if;
  to_repair := stored.status = 'available' and fields ->> 'condition' = 'broken';
  if to_repair then
    changes := changes || jsonb_build_object('status',
      jsonb_build_object('from', stored.status, 'to', 'inRepair'));
  end if;

  update public.tools t
  set tool_code = fields ->> 'toolCode',
      name = fields ->> 'name',
      condition = fields ->> 'condition',
      status = case when to_repair then 'inRepair' else t.status end,
      qr_code = fields ->> 'qrCode',
      category = fields ->> 'category',
      storage_location = fields ->> 'storageLocation',
      updated_at = now()
  where t.id = _id;

  perform app.audit('updated', 'tools', _id,
    'Updated ' || (fields ->> 'name') || ' (' || (fields ->> 'toolCode') || ')'
      || case when to_repair then ': broken, sent to repair' else '' end, changes);
end;
$$;

-- As in 20261116015224_tool_requests: a broken tool back from repair has
-- been repaired, so it is in good condition until GSU says otherwise.
create or replace function app.set_tool_status(_id text, _status text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  stored public.tools;
  repaired boolean;
begin
  perform app.require_admin();
  select * into stored from public.tools t where t.id = _id for update;
  if not found then
    perform app.refuse('PT404', 'No tool ' || _id);
  end if;
  if stored.status = _status then
    return;
  end if;
  if _status in ('borrowed', 'reserved') then
    perform app.refuse('PT409', 'Check a tool out to lend it.');
  end if;
  if stored.status = 'borrowed' then
    perform app.refuse('PT409', stored.name || ' is out with a technician; check it in first.');
  end if;
  if stored.status = 'reserved' then
    perform app.refuse('PT409', stored.name || ' is waiting to be collected; cancel that checkout first.');
  end if;
  if stored.status = 'retired' then
    perform app.refuse('PT409', stored.name || ' is retired.');
  end if;

  repaired := _status = 'available' and stored.condition = 'broken';
  update public.tools t
  set status = _status,
      condition = case when repaired then 'good' else t.condition end,
      updated_at = now()
  where t.id = _id;
  perform app.audit('statusChanged', 'tools', _id,
    case _status
      when 'inRepair' then 'Sent ' || stored.name || ' to repair'
      when 'retired' then 'Retired ' || stored.name
      else 'Brought ' || stored.name || ' back from repair'
    end,
    jsonb_build_object('status', jsonb_build_object('from', stored.status, 'to', _status))
      || case when repaired
           then jsonb_build_object('condition', jsonb_build_object('from', 'broken', 'to', 'good'))
           else '{}' end);
end;
$$;

-- As in 20261213120000_custodian_confirms_tools: a broken tool goes to
-- repair as GSU confirms its return, a poor one back on the shelf.
create or replace function app.confirm_tool_handover(_request_id text, _condition text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  custodian text := (select app.uid());
  request public.tool_requests;
  tool public.tools;
  person public.users;
  loan public.tool_loans;
  agreed text;
begin
  perform app.require_admin();
  select * into request from public.tool_requests r where r.id = _request_id for update;
  if not found then
    perform app.refuse('PT404', 'This request is no longer there.');
  end if;
  if request.status = 'pending' then
    perform app.refuse('PT409', request.tool_name || ' has not been scanned yet. The technician scans it '
      || case request.kind when 'checkOut' then 'when they collect it.' else 'when they hand it back.' end);
  end if;
  if request.status <> 'scanned' then
    perform app.refuse('PT409', 'This request is already ' || case request.status
      when 'confirmed' then 'confirmed' when 'cancelled' then 'cancelled' else 'lapsed' end || '.');
  end if;

  select * into tool from public.tools t where t.id = request.tool_id for update;
  select * into person from public.users u where u.id = request.personnel_id;

  if request.kind = 'checkOut' then
    if tool.status <> 'reserved' then
      perform app.refuse('PT409', tool.name || ' is ' || lower(app.tool_status_label(tool.status))
        || ', not waiting to be handed over.');
    end if;
    insert into public.tool_loans (tool_id, tool_name, borrowed_by, work_order_id,
      expected_return_at, condition_on_borrow)
    values (tool.id, tool.name, request.personnel_id, request.work_order_id, request.due_at, tool.condition)
    returning * into loan;
    update public.tools t
    set status = 'borrowed', current_holder_id = request.personnel_id, current_loan_id = loan.id,
        updated_at = now()
    where t.id = tool.id;
    update public.tool_requests r
    set status = 'confirmed', confirmed_at = now(), confirmed_by = custodian, loan_id = loan.id
    where r.id = request.id;
    perform app.audit('created', 'tool_loans', loan.id,
      'Handed ' || tool.name || ' (' || tool.tool_code || ') to ' || person.full_name
        || ', scanned by them and confirmed by GSU',
      jsonb_build_object('toolId', tool.id, 'requestId', request.id, 'condition', tool.condition)
        || case when request.work_order_id is not null
             then jsonb_build_object('workOrderId', request.work_order_id) else '{}' end);
  else
    agreed := coalesce(app.blank_to_null(_condition), request.return_condition);
    if not coalesce(app.is_condition(agreed), false) then
      perform app.refuse('PT422', 'Say what condition the tool is in.');
    end if;
    select * into loan from public.tool_loans l where l.id = request.loan_id for update;
    if loan.returned_at is not null then
      perform app.refuse('PT409', loan.tool_name || ' has already been returned.');
    end if;
    update public.tool_loans l
    set returned_at = now(), condition_on_return = agreed,
        notes = coalesce(request.return_notes, l.notes)
    where l.id = loan.id;
    update public.tools t
    set status = case when agreed = 'broken' then 'inRepair' else 'available' end,
        condition = agreed,
        current_holder_id = null,
        current_loan_id = null,
        updated_at = now()
    where t.id = tool.id;
    update public.tool_requests r
    set status = 'confirmed', confirmed_at = now(), confirmed_by = custodian,
        return_condition = agreed
    where r.id = request.id;
    perform app.audit('updated', 'tool_loans', loan.id,
      'Returned ' || loan.tool_name || ' in ' || lower(app.condition_label(agreed))
        || ' condition, scanned by ' || person.full_name || ' and confirmed by GSU',
      jsonb_build_object('toolId', loan.tool_id, 'requestId', request.id,
        'conditionOnBorrow', loan.condition_on_borrow, 'conditionOnReturn', agreed));
  end if;
end;
$$;

