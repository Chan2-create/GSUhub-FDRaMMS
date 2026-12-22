-- The technician is told when GSU confirms a tool hand-over (2026-12-22).
--
-- A decline already sent them a notice (20261216110000); a confirmation
-- sent none, so a technician waiting at the counter only learned it from
-- their Materials & Tools tab changing. Held until after the dry run
-- (Chris, 2026-12-14), done now.
--
-- The notice reuses the types the phones already know, so no new APK is
-- needed: toolCheckoutConfirmed for a tool handed over, toolReturned for
-- one handed back. Both open Materials & Tools on the phone, as every
-- tool notice does. Until now those two types only went to
-- administrators.
--
-- The function is the one 20261216100000 defined (checked against the
-- database before this was written), with a notice added at the end of
-- each branch.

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
    perform app.notify_tool(request.personnel_id, 'toolCheckoutConfirmed',
      'Confirmed: ' || tool.name || ' is checked out to you',
      'GSU confirmed handing you ' || tool.name || ' (' || tool.tool_code || ').'
        || coalesce(' Return it by ' || app.local_time(request.due_at) || '.', ''),
      request.id);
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
    perform app.notify_tool(request.personnel_id, 'toolReturned',
      'Confirmed: ' || loan.tool_name || ' is back with GSU',
      'GSU confirmed you returned ' || loan.tool_name || ' (' || request.tool_code || ') in '
        || lower(app.condition_label(agreed)) || ' condition. It is off your list.',
      request.id);
  end if;
end;
$$;
