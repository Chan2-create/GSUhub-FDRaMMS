-- Each administrator's own preferences and saved filters (2026-12-02).

begin;
select tests.create_fixtures();
insert into public.users (id, full_name, email, role, account_status)
values ('u-admin2', 'Lorna Diaz', 'admin2@test.ph', 'admin', 'active');
select plan(18);

-- ---------------------------------------------------------------- preferences

select is(
  tests.attempt('u-admin', $$select public.set_admin_preference('reportColumns', '{"hidden": ["Reporter"]}')$$),
  'ok',
  'an administrator saves which columns they hide'
);
select is(
  tests.attempt('u-admin', $$select public.set_admin_preference('tourSeenAt', '"2026-12-02T08:00:00Z"')$$),
  'ok',
  '…and that they have seen the tour, beside it'
);
select is(
  tests.query_as('u-admin', $$select data->'reportColumns'->>'hidden' || ' ' || (data ? 'tourSeenAt')::text from public.admin_preferences$$),
  '["Reporter"] true',
  'both are kept, in one document'
);
select is(
  tests.attempt('u-admin', $$select public.set_admin_preference('reportColumns', null)$$),
  'ok',
  'a preference can be cleared'
);
select is(
  tests.query_as('u-admin', $$select (data ? 'reportColumns')::text || ' ' || (data ? 'tourSeenAt')::text from public.admin_preferences$$),
  'false true',
  '…leaving the others'
);
select is(
  tests.query_as('u-admin2', $$select count(*)::text from public.admin_preferences$$),
  '0',
  'another administrator does not see them'
);
select is(
  tests.attempt('u-req', $$select public.set_admin_preference('reportColumns', '{}')$$),
  'PT403',
  'a faculty member has no console preferences to save'
);
select is(
  tests.error_of('u-admin', $$select public.set_admin_preference('theme', '"dark"')$$),
  'There is no preference called theme.',
  'only the known preferences are kept'
);

-- ---------------------------------------------------------------- saved filters

select is(
  tests.attempt('u-admin', $$select public.save_report_filter(' Critical  electrical ', '{"category": "electrical", "priority": "critical"}')$$),
  'ok',
  'an administrator saves the filters under a name'
);
select is(
  tests.query_as('u-admin', $$select name || ' ' || (query->>'category') from public.saved_report_filters$$),
  'Critical electrical electrical',
  '…its spaces tidied'
);
select is(
  tests.attempt('u-admin', $$select public.save_report_filter('Critical electrical', '{"category": "electrical", "building": "b-1"}')$$),
  'ok',
  'saving under the same name replaces it'
);
select is(
  tests.query_as('u-admin', $$select count(*)::text || ' ' || max(query->>'building') from public.saved_report_filters$$),
  '1 b-1',
  '…rather than adding a second'
);
select is(
  tests.query_as('u-admin2', $$select count(*)::text from public.saved_report_filters$$),
  '0',
  'another administrator does not see it'
);
select is(
  tests.error_of('u-admin', $$select public.save_report_filter('Odd', '{"category": 5}')$$),
  'The filters could not be read.',
  'filters are the page''s text parameters, nothing else'
);
select is(
  tests.attempt('u-admin2', $$select public.remove_report_filter((select id from public.saved_report_filters limit 1))$$),
  'ok',
  'another administrator asking to remove it is not an error…'
);
select is(
  (select count(*)::text from public.saved_report_filters),
  '1',
  '…and removes nothing'
);
select is(
  tests.attempt('u-admin', $$select public.remove_report_filter((select id from public.saved_report_filters limit 1))$$),
  'ok',
  'its owner removes it'
);
select is(
  (select count(*)::text from public.saved_report_filters),
  '0',
  '…and it is gone'
);

select * from finish();
rollback;
