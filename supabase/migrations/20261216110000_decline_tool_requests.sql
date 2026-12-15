-- A technician's request for a tool is confirmed or declined, with a
-- reason (2026-12-16, ADR §74).
--
-- Until now GSU undid a scan with "Not handed over", which read as if the
-- tool were already changing hands when the technician had only asked for
-- it. GSU now declines the request and says why, and the technician reads
-- the reason.
--
--   a checkout   declined: the request ends and the tool is back on the
--                shelf, whoever asked for it. Before, one GSU had started
--                itself went back to waiting for the scan.
--   a return     not received yet: as before. The tool stays on loan; the
--                technician hands it in and scans it again.
--
-- The reason is optional here, so a console not yet updated, which sends
-- none, keeps working. The updated one always asks for it.

-- ------------------------------------------------------------ the table

alter table public.tool_requests
  -- Why GSU declined it, as the technician reads it.
  add column close_reason text check (char_length(close_reason) <= 300);

-- ------------------------------------------------------------ declining

-- One function, not two: with both, a call that names no reason would
-- match either.
drop function public.reject_tool_handover(text);
drop function app.reject_tool_handover(text);

create or replace function app.reject_tool_handover(_request_id text, _reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  request public.tool_requests;
  checkout boolean;
  -- A return GSU asked for goes back to waiting for the scan.
  again boolean;
  reason text := app.blank_to_null(_reason);
  named text;
begin
  perform app.require_admin();
  select * into request from public.tool_requests r where r.id = _request_id for update;
  if not found then
    perform app.refuse('PT404', 'This request is no longer there.');
  end if;
  if request.status <> 'scanned' then
    perform app.refuse('PT409', 'Nothing about ' || request.tool_name || ' is waiting for you to confirm.');
  end if;
  if char_length(reason) > 300 then
    perform app.refuse('PT422', 'Keep the reason to 300 characters.');
  end if;
  checkout := request.kind = 'checkOut';
  again := not checkout and request.requested_by <> request.personnel_id;
  named := request.tool_name || ' (' || request.tool_code || ')';

  if again then
    update public.tool_requests r
    set status = 'pending', scanned_at = null, return_condition = null, return_notes = null
    where r.id = request.id;
  else
    update public.tool_requests r
    set status = 'cancelled', closed_at = now(), closed_by = (select app.uid()),
        close_reason = reason
    where r.id = request.id;
  end if;
  if checkout then
    update public.tools t set status = 'available', updated_at = now()
    where t.id = request.tool_id and t.status = 'reserved';
  end if;

  perform app.audit('statusChanged', 'tool_requests', request.id,
    left(case when checkout then 'Declined the checkout of ' || named
              else 'Has not received ' || named || ' back yet' end
      || coalesce(': ' || reason, ''), 500),
    jsonb_build_object('status', jsonb_build_object('from', 'scanned',
      'to', case when again then 'pending' else 'cancelled' end))
      || case when reason is not null then jsonb_build_object('reason', reason) else '{}' end);

  perform app.notify_tool(request.personnel_id, 'toolRequestCancelled',
    left(case when checkout then 'Declined: ' || request.tool_name
              else 'Not received yet: ' || request.tool_name end, 120),
    case when checkout
      then 'GSU declined your request for ' || named || coalesce(': ' || reason, '')
        || case when reason ~ '[.!?]$' then '' else '.' end || ' It is not checked out to you.'
      else 'GSU has not received ' || named || ' back yet, so it is still on loan to you. '
        || 'Hand it to GSU and scan it again.' || coalesce(' Note: ' || reason, '')
    end,
    request.id);
end;
$$;

create or replace function public.reject_tool_handover(request_id text, reason text default null)
returns void language sql security invoker set search_path = ''
as $$ select app.reject_tool_handover(request_id, reason); $$;

revoke execute on function
  app.reject_tool_handover(text, text),
  public.reject_tool_handover(text, text)
from public, anon;
grant execute on function
  app.reject_tool_handover(text, text),
  public.reject_tool_handover(text, text)
to authenticated, service_role;

-- ------------------------------------------------------------ the words

-- The three below are as 20261213120000 left them but for what they say:
-- a technician asks for a tool, and GSU confirms or declines it.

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
      || '. Wait for GSU to confirm before you take it.');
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
      || app.local_time(now()) || ' to collect it. Confirm the checkout, or '
      || 'decline it, on the Tools tab. Until then it stays reserved.', 1000),
    'tool_requests', request.id);

  return null;
end;
$$;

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
    left(person.full_name || ' wants to borrow ' || tool.name, 120),
    left(person.full_name || ' scanned ' || tool.name || ' (' || tool.tool_code || ') on '
      || app.local_time(now()) || ' to borrow it' || for_work || '. Confirm the checkout, or '
      || 'decline it, on the Tools tab. Until then it stays reserved.', 1000),
    'tool_requests', request_id);

  return null;
end;
$$;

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
    perform app.refuse('PT409', request.tool_name || ' has been scanned. Confirm it or '
      || 'decline it instead.');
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
