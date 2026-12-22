-- GSU confirming a tool hand-over tells the technician (2026-12-22,
-- 20261222100000). A decline already did; a confirmation said nothing.

begin;
select tests.create_fixtures();
select plan(8);

insert into public.tools (id, tool_code, name, status, condition, qr_code) values
  ('tl-8', 'TL-0008', 'Claw Hammer', 'available', 'good', 'TOOL-TL-0008');

create temp table ids (name text primary key, id text);

-- ---------------------------------------------------------------- handed over

select is(
  tests.attempt('u-tech', $$select public.borrow_tool_by_scan('tl-8', 'TOOL-TL-0008')$$),
  'ok',
  'a technician scans a tool on the shelf to borrow it'
);
insert into ids values ('borrow', (select id from public.tool_requests where tool_id = 'tl-8'));
select is(
  (select count(*)::int from public.notifications n
     where n.recipient_id = 'u-tech' and n.type = 'toolCheckoutConfirmed'),
  0,
  '…scanning it tells them nothing yet: GSU has not confirmed'
);
select is(
  tests.attempt('u-admin', format($$select public.confirm_tool_handover(%L)$$, (select id from ids where name = 'borrow'))),
  'ok',
  'GSU confirms it handed the tool over'
);
select is(
  (select array[n.title, n.body, n.related_entity_type, n.related_entity_id]
     from public.notifications n
     where n.recipient_id = 'u-tech' and n.type = 'toolCheckoutConfirmed'),
  array['Confirmed: Claw Hammer is checked out to you',
        'GSU confirmed handing you Claw Hammer (TL-0008).',
        'tool_requests', (select id from ids where name = 'borrow')],
  '…the technician is told, and the notice opens their tools'
);

-- ---------------------------------------------------------------- handed back

select is(
  tests.attempt('u-tech', $$select public.confirm_tool_return('lo-1', 'TOOL-TL-0001', 'fair')$$),
  'ok',
  'a technician scans a tool back'
);
insert into ids values ('back', (select id from public.tool_requests where loan_id = 'lo-1'));
select is(
  tests.attempt('u-admin', format($$select public.confirm_tool_handover(%L)$$, (select id from ids where name = 'back'))),
  'ok',
  'GSU confirms it has it'
);
select is(
  (select array[n.title, n.body, n.related_entity_type, n.related_entity_id]
     from public.notifications n
     where n.recipient_id = 'u-tech' and n.type = 'toolReturned'),
  array['Confirmed: Multimeter is back with GSU',
        'GSU confirmed you returned Multimeter (TL-0001) in fair condition. It is off your list.',
        'tool_requests', (select id from ids where name = 'back')],
  '…the technician is told it is off their list'
);
select is(
  (select count(*)::int from public.notifications n
     where n.recipient_id = 'u-tech2' and n.type in ('toolCheckoutConfirmed', 'toolReturned')),
  0,
  'nobody else is told'
);

select * from finish();
rollback;
