-- The custodian confirms every tool hand-over (2026-12-13, the GSU
-- Administrator's feedback of 2026-12-10, Part 5): the technician scans
-- the tool, and it moves only once GSU confirms. Declining is tested in
-- decline_tool_requests.test.sql; here, without a reason, as a console
-- not yet updated sends it.

begin;
select tests.create_fixtures();
select plan(25);

insert into public.tools (id, tool_code, name, status, condition, qr_code) values
  ('tl-8', 'TL-0008', 'Claw Hammer', 'available', 'good', 'TOOL-TL-0008'),
  ('tl-9', 'TL-0009', 'Hand Saw', 'available', 'fair', 'TOOL-TL-0009');

create temp table ids (name text primary key, id text);

-- ---------------------------------------------------------------- a tool taken off the shelf

select is(
  tests.attempt('u-tech', $$select public.borrow_tool_by_scan('tl-8', 'TOOL-TL-0008')$$),
  'ok',
  'a technician scans a tool on the shelf to borrow it'
);
insert into ids values ('borrow', (select id from public.tool_requests where tool_id = 'tl-8'));
select is(
  (select array[t.status, r.kind, r.status, r.requested_by, r.purpose,
                (select count(*)::text from public.tool_loans l where l.tool_id = 'tl-8')]
     from public.tool_requests r join public.tools t on t.id = r.tool_id
     where r.id = (select id from ids where name = 'borrow')),
  array['reserved', 'checkOut', 'scanned', 'u-tech', 'Borrowed by scanning it', '0'],
  '…it is reserved for them as a checkout they asked for, waiting for GSU'
);
select ok(
  (select n.title = 'Marcus Wright wants to borrow Claw Hammer'
          and position('Marcus Wright scanned Claw Hammer (TL-0008)' in n.body) = 1
          and position('to borrow it' in n.body) > 0
     from public.notifications n
     where n.recipient_id = 'u-admin' and n.type = 'toolCheckoutConfirmed'),
  'the administrators are asked to confirm it'
);
select is(
  tests.error_of('u-tech2', $$select public.borrow_tool_by_scan('tl-8', 'TOOL-TL-0008')$$),
  'Claw Hammer is reserved for Marcus Wright.',
  'while it waits, nobody else takes it'
);
select is(
  tests.attempt('u-tech', format($$select public.confirm_tool_handover(%L)$$, (select id from ids where name = 'borrow')))
    || ' / ' || tests.attempt('u-tech', format($$select public.reject_tool_handover(%L)$$, (select id from ids where name = 'borrow'))),
  'PT403 / PT403',
  'a technician cannot confirm a hand-over, nor decline one'
);
select is(
  tests.error_of('u-admin', format($$select public.cancel_tool_request(%L)$$, (select id from ids where name = 'borrow'))),
  'Claw Hammer has been scanned. Confirm it or decline it instead.',
  'a scanned request is not simply cancelled'
);
select is(
  tests.error_of('u-admin', $$select public.delete_tool('tl-8')$$),
  'Claw Hammer has a request waiting; cancel it first.',
  'nor is its tool deleted'
);

-- ---------------------------------------------------------------- declined

select is(
  tests.attempt('u-admin', format($$select public.reject_tool_handover(%L)$$, (select id from ids where name = 'borrow'))),
  'ok',
  'GSU declines it'
);
select is(
  (select array[r.status, r.closed_by, t.status]
     from public.tool_requests r join public.tools t on t.id = r.tool_id
     where r.id = (select id from ids where name = 'borrow')),
  array['cancelled', 'u-admin', 'available'],
  '…the technician''s own checkout is cancelled and the tool goes back on the shelf'
);
select ok(
  (select n.title = 'Declined: Claw Hammer'
          and n.body = 'GSU declined your request for Claw Hammer (TL-0008). It is not checked out to you.'
     from public.notifications n where n.recipient_id = 'u-tech' and n.type = 'toolRequestCancelled'),
  '…and the technician is told'
);

-- ---------------------------------------------------------------- confirmed

select is(
  tests.attempt('u-tech', $$select public.borrow_tool_by_scan('tl-8', 'TOOL-TL-0008', 'w-1')$$),
  'ok',
  'scanned again, for a work order'
);
insert into ids values ('borrow2', (select id from public.tool_requests where tool_id = 'tl-8' and status = 'scanned'));
select is(
  tests.attempt('u-admin', format($$select public.confirm_tool_handover(%L)$$, (select id from ids where name = 'borrow2'))),
  'ok',
  'GSU confirms it handed the tool over'
);
select is(
  (select array[t.status, t.current_holder_id, (t.current_loan_id = l.id)::text, l.work_order_id,
                r.status, r.confirmed_by, (r.loan_id = l.id)::text]
     from public.tool_requests r join public.tools t on t.id = r.tool_id join public.tool_loans l on l.tool_id = t.id
     where r.id = (select id from ids where name = 'borrow2')),
  array['borrowed', 'u-tech', 'true', 'w-1', 'confirmed', 'u-admin', 'true'],
  '…the tool is lent to them for the work order, and the request names the loan'
);
select is(
  tests.error_of('u-admin', format($$select public.confirm_tool_handover(%L)$$, (select id from ids where name = 'borrow2'))),
  'This request is already confirmed.',
  'a hand-over is confirmed once'
);

-- ---------------------------------------------------------------- a return GSU did not ask for

select is(
  tests.attempt('u-tech', $$select public.confirm_tool_return('lo-1', 'TOOL-TL-0001', 'fair', 'Probe tip worn')$$),
  'ok',
  'a technician scans a tool back without GSU asking'
);
insert into ids values ('back', (select id from public.tool_requests where loan_id = 'lo-1'));
select is(
  (select array[r.kind, r.status, r.requested_by, coalesce(r.due_at::text, '-'), r.return_condition,
                r.return_notes, t.status, coalesce(l.returned_at::text, '-')]
     from public.tool_requests r join public.tools t on t.id = r.tool_id join public.tool_loans l on l.id = r.loan_id
     where r.id = (select id from ids where name = 'back')),
  array['checkIn', 'scanned', 'u-tech', '-', 'fair', 'Probe tip worn', 'borrowed', '-'],
  '…it makes a return of its own, scanned, and the loan stays open'
);
select is(
  tests.error_of('u-tech', $$select public.confirm_tool_return('lo-1', 'TOOL-TL-0001', 'good')$$)
    || ' / ' || tests.error_of('u-admin', $$select public.request_tool_return('lo-1', now() + interval '1 day')$$),
  'You have already handed Multimeter back. GSU confirms the return once they have it. / '
    || 'Multimeter has been scanned back. Confirm the return instead.',
  'it is not scanned back twice, nor asked back while it waits'
);
select is(
  tests.attempt('u-admin', format($$select public.confirm_tool_handover(%L, 'poor')$$, (select id from ids where name = 'back'))),
  'ok',
  'GSU confirms the return, correcting the condition it came back in'
);
select is(
  (select array[t.status, t.condition, coalesce(t.current_holder_id, '-'), l.condition_on_return, l.notes,
                r.status, r.return_condition]
     from public.tool_requests r join public.tools t on t.id = r.tool_id join public.tool_loans l on l.id = r.loan_id
     where r.id = (select id from ids where name = 'back')),
  array['available', 'poor', '-', 'poor', 'Probe tip worn', 'confirmed', 'poor'],
  '…the loan closes in the condition GSU saw, and a poor tool, still usable, goes back on the shelf'
);

-- ---------------------------------------------------------------- a return GSU asked for, not received yet

insert into ids values ('ask', tests.query_as('u-admin', $$select public.request_tool_return(
  'lo-2', now() + interval '1 day')$$));
select is(
  tests.error_of('u-admin', format($$select public.confirm_tool_handover(%L)$$, (select id from ids where name = 'ask'))),
  'Pipe Wrench has not been scanned yet. The technician scans it when they hand it back.',
  'nothing is confirmed before the technician scans it'
);
select is(
  tests.attempt('u-tech2', $$select public.confirm_tool_return('lo-2', 'TOOL-TL-0002', 'good')$$),
  'ok',
  'the technician scans it back against GSU''s request'
);
select is(
  (select status from public.tool_requests where id = (select id from ids where name = 'ask')),
  'scanned',
  '…which then waits for GSU'
);
select is(
  tests.attempt('u-admin', format($$select public.reject_tool_handover(%L)$$, (select id from ids where name = 'ask'))),
  'ok',
  'GSU says it did not get the tool'
);
select is(
  (select array[r.status, coalesce(r.scanned_at::text, '-'), coalesce(r.return_condition, '-'), t.status,
                coalesce(l.returned_at::text, '-')]
     from public.tool_requests r join public.tools t on t.id = r.tool_id join public.tool_loans l on l.id = r.loan_id
     where r.id = (select id from ids where name = 'ask')),
  array['pending', '-', '-', 'borrowed', '-'],
  '…GSU''s request waits for the tool again, and the tool is still out with them'
);
select ok(
  (select n.title = 'Not received yet: Pipe Wrench'
          and position('still on loan to you' in n.body) > 0
     from public.notifications n where n.recipient_id = 'u-tech2' and n.type = 'toolRequestCancelled'),
  '…and the technician is told to hand it over and scan it again'
);

select * from finish();
rollback;
