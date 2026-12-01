-- The support contact in Settings (2026-12-02).

begin;
select tests.create_fixtures();
select plan(7);

select is(
  (select data from public.app_config where id = 'support_contact'),
  '{"office": "", "phone": "", "email": ""}'::jsonb,
  'the migration stores it empty: nothing is made up'
);
select is(
  tests.attempt('u-admin', $$select public.update_config('support_contact',
    '{"office": "GSU Office, Admin Building", "phone": "", "email": "gsu@example.edu"}')$$),
  'ok',
  'an administrator fills it in'
);
select is(
  tests.query_as('u-req', $$select data ->> 'email' from public.app_config where id = 'support_contact'$$),
  'gsu@example.edu',
  'a faculty member reads it, for the Help page'
);
select is(
  tests.attempt('u-req', $$select public.update_config('support_contact', '{"office": "x"}')$$),
  'PT403',
  'a faculty member cannot change it'
);
select is(
  tests.error_of('u-admin', $$select public.update_config('support_contact',
    '{"office": "", "phone": "", "email": "not an address"}')$$),
  'The email address needs an @.',
  'an email without an @ is refused'
);
select is(
  tests.error_of('u-admin', $$select public.update_config('support_contact',
    jsonb_build_object('office', repeat('x', 121)))$$),
  'Each contact detail is text of at most 120 characters.',
  'a detail over 120 characters is refused'
);
select is(
  tests.error_of('u-admin', $$select public.update_config('stuck_reports',
    '{"pendingDays": 0, "underReviewDays": 2, "assignedDays": 3}')$$),
  'Each limit is a whole number of working days from 1 to 60.',
  'the earlier checks still run'
);

select * from finish();
rollback;
