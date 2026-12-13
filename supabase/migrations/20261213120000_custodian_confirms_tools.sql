-- The custodian confirms every tool hand-over (2026-12-13, the GSU
-- Administrator's feedback of 2026-12-10, Part 5).
--
-- In the demo a technician returned a tool on the phone by themselves and
-- it counted as returned at once, with no one at GSU there. The
-- administrator asked that a return count only once the tool custodian
-- confirms it, and a checkout the same way: "otherwise a tool can be
-- marked returned while the person still has it".
--
-- The technician still scans the tool (20261116015224_tool_requests: no
-- administrator's action alone moves a tool), and now GSU confirms after
-- the scan. Both are needed:
--
--   technician scans  ->  scanned (waiting for GSU)  ->  GSU confirms
--
-- A request's statuses become
--
--   pending    asked; waiting for the technician to scan the tool
--   scanned    the technician scanned it; waiting for GSU to confirm
--   confirmed  GSU confirmed the hand-over; the tool moved
--   cancelled  withdrawn, or a scan GSU did not confirm (see below)
--   expired    a checkout not collected in time
--
-- Every hand-over is now a request, kept as the tool's history: a tool
-- taken off the shelf by scanning it, or handed back without GSU asking,
-- makes its own request, already scanned, with the technician as the one
-- who asked.
--
-- Until GSU confirms, nothing about the loan changes: a tool scanned to
-- collect stays Reserved and lends nothing; a tool scanned back stays
-- Borrowed, its loan open. GSU's Confirm does what the scan used to.
--
-- Not handed over: GSU undoes a scan it cannot confirm. A request GSU
-- made goes back to waiting for the scan; one the technician made is
-- cancelled, and a tool they meant to take goes back on the shelf.

-- ------------------------------------------------------------ the table

alter table public.tool_requests drop constraint tool_requests_status_check;
alter table public.tool_requests add constraint tool_requests_status_check
  check (status in ('pending', 'scanned', 'confirmed', 'cancelled', 'expired'));

alter table public.tool_requests
  -- When the technician scanned the tool.
  add column scanned_at timestamptz,
  -- Check-In: the condition the technician said it came back in, and
  -- their note. GSU may correct the condition when it confirms.
  add column return_condition text,
  add column return_notes text check (char_length(return_notes) <= 500),
  -- The administrator who confirmed the hand-over.
  add column confirmed_by text references public.users (id);

alter table public.tool_requests add constraint tool_requests_scanned_at_check
  check (status <> 'scanned' or scanned_at is not null);
alter table public.tool_requests add constraint tool_requests_return_condition_check
  check (return_condition is null or app.is_condition(return_condition));

-- A return the technician makes without being asked has no time it was
-- due. Only GSU's own requests for a tool back carry one. The constraint
-- was created unnamed, so it is found by what it says.
do $do$
declare
  name text;
begin
  for name in
    select c.conname from pg_constraint c
    where c.conrelid = 'public.tool_requests'::regclass and c.contype = 'c'
      and pg_get_constraintdef(c.oid) like '%checkIn%'
      and pg_get_constraintdef(c.oid) like '%due_at IS NOT NULL%'
  loop
    execute format('alter table public.tool_requests drop constraint %I', name);
  end loop;
end
$do$;
alter table public.tool_requests add constraint tool_requests_check_in_check
  check (kind <> 'checkIn' or (loan_id is not null
    and (due_at is not null or requested_by = personnel_id)));

-- Still one open request per tool: asked, or scanned and waiting for GSU.
drop index public.tool_requests_one_pending_per_tool;
create unique index tool_requests_one_open_per_tool
  on public.tool_requests (tool_id) where status in ('pending', 'scanned');
create index tool_requests_scanned_idx on public.tool_requests (kind, scanned_at)
  where status = 'scanned';
create index tool_requests_confirmed_by_idx on public.tool_requests (confirmed_by);

-- ------------------------------------------------------------ Check Out

-- The technician GSU asked to collect a tool scans it. It stays reserved
-- for them until GSU confirms it handed the tool over. Returns no loan:
-- there is none yet.
create or replace function app.confirm_tool_checkout(_request_id text, _scanned_code text)
returns public.tool_loans
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller text := (select app.uid());
  request public.tool_requests;
  tool public.tools;
  person public.users;
begin
  perform app.require_session();
  select * into request from public.tool_requests r where r.id = _request_id for update;
  if not found or request.kind <> 'checkOut' then
    perform app.refuse('PT404', 'This checkout request is no longer there.');
  end if;
  if not (select app.is_personnel()) or request.personnel_id <> caller then
    perform app.refuse('PT403', 'This checkout is for another technician; only they can confirm it.');
  end if;
  if request.status = 'scanned' then
    perform app.refuse('PT409', 'You have already scanned ' || request.tool_name
      || '. GSU confirms once they have handed it to you.');
  end if;
  if request.status = 'confirmed' then
    perform app.refuse('PT409', 'You have already confirmed receiving ' || request.tool_name || '.');
  end if;
  if request.status = 'cancelled' then
    perform app.refuse('PT409', 'GSU cancelled this checkout of ' || request.tool_name || '.');
  end if;
  if request.status = 'expired' or request.expires_at <= now() then
    perform app.refuse('PT409', 'This checkout of ' || request.tool_name
      || ' has lapsed. Ask GSU to send it again.');
  end if;

  perform app.require_scanned_tool(request.tool_id, _scanned_code);

  select * into tool from public.tools t where t.id = request.tool_id for update;
  if tool.status <> 'reserved' then
    perform app.refuse('PT409', tool.name || ' is ' || lower(app.tool_status_label(tool.status))
      || ', not waiting for you. Ask GSU.');
  end if;
  select * into person from public.users u where u.id = caller;

  update public.tool_requests r
  set status = 'scanned', scanned_at = now()
  where r.id = request.id;

  perform app.audit('statusChanged', 'tool_requests', request.id,
    'Scanned ' || tool.name || ' (' || tool.tool_code || ') to collect it; waiting for GSU to confirm',
    jsonb_build_object('status', jsonb_build_object('from', 'pending', 'to', 'scanned')));

  perform app.notify_admins('toolCheckoutConfirmed',
    left('Confirm the checkout of ' || tool.name, 120),
    left(person.full_name || ' scanned ' || tool.name || ' (' || tool.tool_code || ') on '
      || app.local_time(now()) || ' to collect it. Confirm the checkout once you have '
      || 'handed it over; until then it stays reserved.', 1000),
    'tool_requests', request.id);

  return null;
end;
$$;

-- A technician takes a tool off the shelf for themselves by scanning it.
-- It is reserved for them, as a checkout they asked for and scanned, until
-- GSU confirms it handed the tool over. Returns no loan: there is none yet.
create or replace function app.borrow_tool_by_scan(
  _tool_id text,
  _scanned_code text,
  _work_order_id text default null
)
returns public.tool_loans
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller text := (select app.uid());
  request_id text := app.new_id();
  tool public.tools;
  person public.users;
  reserved_for text;
  for_work text := coalesce(' for ' || app.display_id(_work_order_id, 'WO'), '');
begin
  perform app.require_session();
  if not (select app.is_personnel()) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;

  select * into tool from public.tools t where t.id = _tool_id for update;
  if not found then
    perform app.refuse('PT404', 'No tool ' || coalesce(_tool_id, ''));
  end if;
  if tool.deleted_at is not null then
    perform app.refuse('PT404', tool.name || ' has been deleted.');
  end if;
  perform app.require_scanned_tool(tool.id, _scanned_code);
  if tool.status = 'reserved' then
    select r.personnel_id into reserved_for from public.tool_requests r
    where r.tool_id = tool.id and r.status in ('pending', 'scanned');
    if reserved_for = caller then
      perform app.refuse('PT409', 'GSU has checked ' || tool.name || ' out to you. Confirm that '
        || 'request instead.');
    end if;
    perform app.refuse('PT409', tool.name || ' is reserved for '
      || coalesce((select u.full_name from public.users u where u.id = reserved_for), 'another technician')
      || '.');
  end if;
  if tool.status <> 'available' then
    perform app.refuse('PT409', tool.name || ' cannot be borrowed: it is '
      || lower(app.tool_status_label(tool.status)) || '.');
  end if;
  select * into person from public.users u where u.id = caller;

  insert into public.tool_requests (id, kind, tool_id, tool_name, tool_code, qr_code,
    personnel_id, requested_by, checkout_at, expires_at, purpose, work_order_id,
    status, scanned_at)
  values (request_id, 'checkOut', tool.id, tool.name, tool.tool_code, tool.qr_code,
    caller, caller, now(), now() + interval '24 hours',
    coalesce('For ' || app.display_id(_work_order_id, 'WO'), 'Borrowed by scanning it'),
    _work_order_id, 'scanned', now());
  update public.tools t set status = 'reserved', updated_at = now() where t.id = tool.id;

  perform app.audit('created', 'tool_requests', request_id,
    'Scanned ' || tool.name || for_work || ' to borrow it; waiting for GSU to confirm',
    jsonb_build_object('toolId', tool.id, 'kind', 'checkOut', 'personnelId', caller)
      || case when _work_order_id is not null then jsonb_build_object('workOrderId', _work_order_id) else '{}' end);

  perform app.notify_admins('toolCheckoutConfirmed',
    left('Confirm the checkout of ' || tool.name, 120),
    left(person.full_name || ' scanned ' || tool.name || ' (' || tool.tool_code || ') on '
      || app.local_time(now()) || ' to borrow it' || for_work || '. Confirm the checkout once you '
      || 'have handed it over; until then it stays reserved.', 1000),
    'tool_requests', request_id);

  return null;
end;
$$;

-- ------------------------------------------------------------ Check In

-- The technician holding a tool scans it to hand it back, saying what
-- condition it is in. The loan stays open until GSU confirms it has the
-- tool. GSU's request for it back, if there is one, waits on GSU too;
-- without one, the return is a request of its own.
create or replace function app.confirm_tool_return(
  _loan_id text,
  _scanned_code text,
  _condition text,
  _notes text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  caller text := (select app.uid());
  loan public.tool_loans;
  tool public.tools;
  person public.users;
  request public.tool_requests;
  request_id text;
  note text := app.blank_to_null(_notes);
  late text := '';
begin
  perform app.require_session();
  select * into loan from public.tool_loans l where l.id = _loan_id for update;
  if not found then
    perform app.refuse('PT404', 'No tool loan ' || coalesce(_loan_id, ''));
  end if;
  if not (select app.is_personnel()) or loan.borrowed_by <> caller then
    perform app.refuse('PT403', 'This tool is on loan to another technician; only they can return it.');
  end if;
  if loan.returned_at is not null then
    perform app.refuse('PT409', loan.tool_name || ' has already been returned.');
  end if;
  if not app.is_condition(_condition) then
    perform app.refuse('PT422', 'Say what condition the tool is in.');
  end if;
  if char_length(note) > 500 then
    perform app.refuse('PT422', 'Keep the note to 500 characters.');
  end if;

  perform app.require_scanned_tool(loan.tool_id, _scanned_code);

  select * into tool from public.tools t where t.id = loan.tool_id for update;
  select * into person from public.users u where u.id = caller;
  select * into request from public.tool_requests r
  where r.loan_id = loan.id and r.kind = 'checkIn' and r.status in ('pending', 'scanned')
  for update;
  if request.status = 'scanned' then
    perform app.refuse('PT409', 'You have already handed ' || loan.tool_name
      || ' back. GSU confirms the return once they have it.');
  end if;

  if request.id is not null then
    request_id := request.id;
    update public.tool_requests r
    set status = 'scanned', scanned_at = now(), return_condition = _condition, return_notes = note
    where r.id = request.id;
    if request.due_at < now() then
      late := ', after it was due on ' || app.local_time(request.due_at);
    end if;
  else
    request_id := app.new_id();
    insert into public.tool_requests (id, kind, tool_id, tool_name, tool_code, qr_code,
      personnel_id, requested_by, work_order_id, loan_id, status, scanned_at,
      return_condition, return_notes)
    values (request_id, 'checkIn', tool.id, tool.name, tool.tool_code, tool.qr_code,
      caller, caller, loan.work_order_id, loan.id, 'scanned', now(), _condition, note);
  end if;

  perform app.audit(case when request.id is null then 'created' else 'statusChanged' end,
    'tool_requests', request_id,
    'Scanned ' || loan.tool_name || ' to return it in ' || lower(app.condition_label(_condition))
      || ' condition; waiting for GSU to confirm',
    jsonb_build_object('toolId', loan.tool_id, 'loanId', loan.id, 'conditionOnReturn', _condition)
      || case when request.id is not null
           then jsonb_build_object('status', jsonb_build_object('from', 'pending', 'to', 'scanned'))
           else '{}' end);

  perform app.notify_admins('toolReturned',
    left('Confirm the return of ' || tool.name, 120),
    left(person.full_name || ' scanned ' || tool.name || ' (' || tool.tool_code || ') on '
      || app.local_time(now()) || late || ' to return it, in '
      || lower(app.condition_label(_condition)) || ' condition'
      || coalesce('. Note: ' || note, '')
      || '. Confirm the return once you have it; until then it is still out with them.', 1000),
    'tool_requests', request_id);
end;
$$;

-- ------------------------------------------------------------ GSU confirms

-- The custodian confirms a hand-over the technician scanned: a checkout
-- lends the tool (the loan opens), a return closes the loan (a tool in
-- poor condition goes to repair). [_condition] corrects the condition the
-- technician gave for a return; null keeps theirs.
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
    set status = case when agreed = 'poor' then 'inRepair' else 'available' end,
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

-- Not handed over: the custodian undoes a scan it cannot confirm. A
-- request GSU made waits for the scan again; one the technician made is
-- cancelled, and a tool they meant to take goes back on the shelf. The
-- technician is told either way.
create or replace function app.reject_tool_handover(_request_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  request public.tool_requests;
  ours boolean;
  what text;
begin
  perform app.require_admin();
  select * into request from public.tool_requests r where r.id = _request_id for update;
  if not found then
    perform app.refuse('PT404', 'This request is no longer there.');
  end if;
  if request.status <> 'scanned' then
    perform app.refuse('PT409', 'Nothing about ' || request.tool_name || ' is waiting for you to confirm.');
  end if;
  ours := request.requested_by <> request.personnel_id;
  what := case request.kind when 'checkOut' then 'checkout' else 'return' end;

  if ours then
    update public.tool_requests r
    set status = 'pending', scanned_at = null, return_condition = null, return_notes = null
    where r.id = request.id;
  else
    update public.tool_requests r
    set status = 'cancelled', closed_at = now(), closed_by = (select app.uid())
    where r.id = request.id;
    if request.kind = 'checkOut' then
      update public.tools t set status = 'available', updated_at = now()
      where t.id = request.tool_id and t.status = 'reserved';
    end if;
  end if;

  perform app.audit('statusChanged', 'tool_requests', request.id,
    'Did not confirm the ' || what || ' of ' || request.tool_name || ' (' || request.tool_code
      || '): not handed over',
    jsonb_build_object('status', jsonb_build_object('from', 'scanned',
      'to', case when ours then 'pending' else 'cancelled' end)));

  perform app.notify_tool(request.personnel_id, 'toolRequestCancelled',
    'Not confirmed: ' || what || ' of ' || request.tool_name,
    case request.kind
      when 'checkOut' then 'GSU did not confirm handing you ' || request.tool_name || ' ('
        || request.tool_code || '), so it is not checked out to you.'
        || case when ours then ' Scan it again when you collect it.' else '' end
      else 'GSU did not confirm receiving ' || request.tool_name || ' (' || request.tool_code
        || ') back, so it is still on loan to you. Hand it to the custodian and scan it again.'
    end,
    request.id);
end;
$$;

-- ------------------------------------------------------------ guards

-- Cancel is for a request still waiting for the technician. One they have
-- scanned is confirmed, or undone with Not handed over.
create or replace function app.cancel_tool_request(_request_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  request public.tool_requests;
  what text;
begin
  perform app.require_admin();
  select * into request from public.tool_requests r where r.id = _request_id for update;
  if not found then
    perform app.refuse('PT404', 'This request is no longer there.');
  end if;
  if request.status = 'scanned' then
    perform app.refuse('PT409', request.tool_name || ' has been scanned. Confirm the hand-over, '
      || 'or say it was not handed over.');
  end if;
  if request.status <> 'pending' then
    perform app.refuse('PT409', 'This request is already ' || case request.status
      when 'confirmed' then 'confirmed' when 'cancelled' then 'cancelled' else 'lapsed' end || '.');
  end if;

  update public.tool_requests r
  set status = 'cancelled', closed_at = now(), closed_by = (select app.uid())
  where r.id = request.id;
  if request.kind = 'checkOut' then
    update public.tools t set status = 'available', updated_at = now()
    where t.id = request.tool_id and t.status = 'reserved';
  end if;

  what := case request.kind when 'checkOut' then 'checkout' else 'return' end;
  perform app.audit('statusChanged', 'tool_requests', request.id,
    'Cancelled the ' || what || ' of ' || request.tool_name || ' (' || request.tool_code || ')',
    jsonb_build_object('status', jsonb_build_object('from', 'pending', 'to', 'cancelled')));

  perform app.notify_tool(request.personnel_id, 'toolRequestCancelled',
    'Cancelled: ' || what || ' of ' || request.tool_name,
    'GSU cancelled the request to ' || case request.kind when 'checkOut' then 'collect '
      else 'return ' end || request.tool_name || ' (' || request.tool_code || '). '
      || case request.kind when 'checkOut' then 'You do not need to collect it.'
         else 'Keep it until GSU asks again.' end,
    request.id);
  perform app.notify_admins('toolRequestCancelled',
    left('Cancelled: ' || what || ' of ' || request.tool_name, 120),
    left((select u.full_name from public.users u where u.id = (select app.uid()))
      || ' cancelled the ' || what || ' of ' || request.tool_name || ' (' || request.tool_code || ').', 1000),
    'tool_requests', request.id);
end;
$$;

-- One return request at a time, and none for a tool already scanned back.
create or replace function app.request_tool_return(_loan_id text, _due_at timestamptz, _message text default null)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  request_id text := app.new_id();
  loan public.tool_loans;
  tool public.tools;
  person public.users;
  message text := app.blank_to_null(_message);
begin
  perform app.require_admin();

  select * into loan from public.tool_loans l where l.id = _loan_id for update;
  if not found then
    perform app.refuse('PT404', 'No tool loan ' || coalesce(_loan_id, ''));
  end if;
  if loan.returned_at is not null then
    perform app.refuse('PT409', loan.tool_name || ' has already been returned.');
  end if;
  if _due_at is null or _due_at <= now() then
    perform app.refuse('PT422', 'Pick a return date and time that has not passed.');
  end if;
  if exists (select 1 from public.tool_requests r where r.tool_id = loan.tool_id and r.status = 'scanned') then
    perform app.refuse('PT409', loan.tool_name || ' has been scanned back. Confirm the return instead.');
  end if;
  if exists (select 1 from public.tool_requests r where r.tool_id = loan.tool_id and r.status = 'pending') then
    perform app.refuse('PT409', 'A return of ' || loan.tool_name || ' is already requested.');
  end if;

  select * into tool from public.tools t where t.id = loan.tool_id;
  select * into person from public.users u where u.id = loan.borrowed_by;

  insert into public.tool_requests (id, kind, tool_id, tool_name, tool_code, qr_code,
    personnel_id, requested_by, due_at, message, work_order_id, loan_id)
  values (request_id, 'checkIn', tool.id, tool.name, tool.tool_code, tool.qr_code,
    loan.borrowed_by, (select app.uid()), _due_at, message, loan.work_order_id, loan.id);

  perform app.audit('created', 'tool_requests', request_id,
    'Asked ' || person.full_name || ' to return ' || tool.name || ' (' || tool.tool_code || ') by '
      || app.local_time(_due_at),
    jsonb_build_object('toolId', tool.id, 'kind', 'checkIn', 'loanId', loan.id, 'dueAt', _due_at));

  perform app.notify_tool(person.id, 'toolReturnRequested',
    'Return ' || tool.name || ' (' || tool.tool_code || ')',
    'GSU asks you to return ' || tool.name || ' (' || tool.tool_code || ') by '
      || app.local_time(_due_at) || '.'
      || coalesce(' ' || message, '')
      || ' When you hand it back, scan its QR code in GSUhub; GSU then confirms the return.',
    request_id);

  return request_id;
end;
$$;

-- A tool, unless it is out on loan or has a request open.
create or replace function app.delete_tool(_id text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  tool public.tools;
  holder text;
begin
  perform app.require_admin();
  select * into tool from public.tools t where t.id = _id for update;
  if not found then
    perform app.refuse('PT404', 'This tool is no longer in the inventory.');
  end if;
  if tool.deleted_at is not null then
    return;
  end if;
  if tool.status = 'borrowed'
     or exists (select 1 from public.tool_loans l where l.tool_id = _id and l.returned_at is null) then
    select u.full_name into holder from public.users u where u.id = tool.current_holder_id;
    perform app.refuse('PT409', tool.name || ' is on loan to ' || coalesce(holder, 'a technician')
      || '. Check it in first.');
  end if;
  if tool.status = 'reserved'
     or exists (select 1 from public.tool_requests r where r.tool_id = _id
                and r.status in ('pending', 'scanned')) then
    perform app.refuse('PT409', tool.name || ' has a request waiting; cancel it first.');
  end if;

  update public.tools t set deleted_at = now(), updated_at = now() where t.id = _id;
  perform app.audit('deleted', 'tools', _id,
    'Deleted ' || tool.name || ' (' || tool.tool_code || ') from the tools');
end;
$$;

-- ------------------------------------------------------------ the API

create or replace function public.confirm_tool_handover(request_id text, condition text default null)
returns void language sql security invoker set search_path = ''
as $$ select app.confirm_tool_handover(request_id, condition); $$;

create or replace function public.reject_tool_handover(request_id text)
returns void language sql security invoker set search_path = ''
as $$ select app.reject_tool_handover(request_id); $$;

revoke execute on function
  app.confirm_tool_handover(text, text),
  app.reject_tool_handover(text),
  public.confirm_tool_handover(text, text),
  public.reject_tool_handover(text)
from public, anon;
grant execute on function
  app.confirm_tool_handover(text, text),
  app.reject_tool_handover(text),
  public.confirm_tool_handover(text, text),
  public.reject_tool_handover(text)
to authenticated, service_role;
