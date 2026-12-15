-- GSU declines a technician's request for a tool, with a reason
-- (2026-12-16, ADR §74): the request ends, whoever started it, the tool
-- is back on the shelf, and the technician reads why.

begin;
select tests.create_fixtures();
select plan(15);

insert into public.tools (id, tool_code, name, status, condition, qr_code) values
  ('tl-8', 'TL-0008', 'Jack Hammer', 'available', 'good', 'TOOL-TL-0008'),
  ('tl-9', 'TL-0009', 'Hand Saw', 'available', 'fair', 'TOOL-TL-0009');

create temp table ids (name text primary key, id text);

-- ---------------------------------------------------------------- one they asked for

select is(
  tests.attempt('u-tech', $$select public.borrow_tool_by_scan('tl-8', 'TOOL-TL-0008')$$),
  'ok',
  'a technician asks for a tool by scanning it'
);
insert into ids values ('own', (select id from public.tool_requests where tool_id = 'tl-8'));
select is(
  tests.attempt('u-admin', format($$select public.reject_tool_handover(%L, %L)$$,
    (select id from ids where name = 'own'), repeat('x', 301))),
  'PT422',
  'a reason is at most 300 characters'
);
select is(
  (select status from public.tool_requests where id = (select id from ids where name = 'own')),
  'scanned',
  '…and nothing changed'
);
select is(
  tests.attempt('u-admin', format($$select public.reject_tool_handover(%L, %L)$$,
    (select id from ids where name = 'own'), '  Needed for another job  ')),
  'ok',
  'GSU declines it, saying why'
);
select is(
  (select array[r.status, r.closed_by, r.close_reason, t.status,
                (select count(*)::text from public.tool_loans l where l.tool_id = 'tl-8')]
     from public.tool_requests r join public.tools t on t.id = r.tool_id
     where r.id = (select id from ids where name = 'own')),
  array['cancelled', 'u-admin', 'Needed for another job', 'available', '0'],
  '…the request ends with the reason, the tool is on the shelf, and nothing was lent'
);
select ok(
  (select n.title = 'Declined: Jack Hammer'
          and n.body = 'GSU declined your request for Jack Hammer (TL-0008): Needed for another job. '
            || 'It is not checked out to you.'
     from public.notifications n where n.recipient_id = 'u-tech' and n.type = 'toolRequestCancelled'),
  '…the technician reads the reason'
);
select ok(
  (select exists (select 1 from public.audit_logs a
     where a.entity_id = (select id from ids where name = 'own')
       and a.description = 'Declined the checkout of Jack Hammer (TL-0008): Needed for another job')),
  '…and the Audit Log keeps it'
);
select is(
  tests.error_of('u-admin', format($$select public.reject_tool_handover(%L, 'Again')$$,
    (select id from ids where name = 'own'))),
  'Nothing about Jack Hammer is waiting for you to confirm.',
  'it is declined once'
);
select is(
  tests.attempt('u-tech2', $$select public.borrow_tool_by_scan('tl-8', 'TOOL-TL-0008')$$),
  'ok',
  'another technician can ask for it at once'
);

-- ---------------------------------------------------------------- one GSU started

insert into ids values ('gsu', tests.query_as('u-admin', $$select public.request_tool_checkout(
  'tl-9', 'u-tech', now(), now() + interval '1 day', 'Shelf repair')$$));
select is(
  tests.attempt('u-tech', format($$select public.confirm_tool_checkout(%L, 'TOOL-TL-0009')$$,
    (select id from ids where name = 'gsu'))),
  'ok',
  'a technician scans a tool GSU asked them to collect'
);
select is(
  tests.error_of('u-tech', format($$select public.confirm_tool_checkout(%L, 'TOOL-TL-0009')$$,
    (select id from ids where name = 'gsu'))),
  'You have already scanned Hand Saw. Wait for GSU to confirm before you take it.',
  '…and is told to wait for GSU'
);
select is(
  tests.attempt('u-admin', format($$select public.reject_tool_handover(%L, 'Tool has a problem: loose handle.')$$,
    (select id from ids where name = 'gsu'))),
  'ok',
  'GSU declines that one too'
);
select is(
  (select array[r.status, r.close_reason, t.status]
     from public.tool_requests r join public.tools t on t.id = r.tool_id
     where r.id = (select id from ids where name = 'gsu')),
  array['cancelled', 'Tool has a problem: loose handle.', 'available'],
  '…it ends as well: the tool is not left reserved'
);
select ok(
  (select exists (select 1 from public.notifications n where n.recipient_id = 'u-tech'
     and n.body = 'GSU declined your request for Hand Saw (TL-0009): Tool has a problem: loose handle. '
       || 'It is not checked out to you.')),
  '…a reason that ends in a full stop is not given a second one'
);

-- ---------------------------------------------------------------- who may

select is(
  tests.attempt(null, format($$select public.reject_tool_handover(%L, 'x')$$, (select id from ids where name = 'gsu'))),
  '42501',
  'nobody signed out declines anything'
);

select * from finish();
rollback;
