-- The review's steps back (20261210120000_review_step_back): Under Review
-- back to Pending, and an approval undone back to Under Review, never once
-- a work order exists. r-3 is Pending, filed by u-req (fixture); r-2 is
-- Assigned, with w-2.

begin;
select tests.create_fixtures();
select plan(14);

-- ------------------------------------------------- back to Pending

select is(
  tests.attempt('u-admin', $$select public.transition_report('r-3', 'underReview')$$)
    || tests.attempt('u-admin', $$select public.transition_report('r-3', 'submitted')$$),
  'okok',
  'an administrator starts a review, then moves the report back to Pending'
);
select is(
  (select status from public.damage_reports where id = 'r-3'),
  'submitted',
  '…and it is Pending again'
);
select is(
  (select count(*)::int from public.notifications where related_entity_id = 'r-3'),
  0,
  '…without telling the requestor it was received a second time'
);
-- One transaction, one now(): rows are found by what they say, not when.
select is(
  (select count(*)::int from public.audit_logs
   where entity_id = 'r-3' and action = 'statusChanged'
     and description = 'Review undone: back to PENDING'),
  1,
  '…and the step back is audited as such'
);

-- ------------------------------------------------- an approval undone

select is(
  tests.attempt('u-admin', $$select public.transition_report('r-3', 'underReview')$$)
    || tests.attempt('u-admin', $$select public.transition_report('r-3', 'approved')$$)
    || tests.attempt('u-admin', $$select public.transition_report('r-3', 'underReview')$$),
  'okokok',
  'an approval is undone, back to Under Review'
);
select is(
  (select array[status, coalesce(reviewed_by, 'none'), coalesce(reviewed_at::text, 'none')]
   from public.damage_reports where id = 'r-3'),
  array['underReview', 'none', 'none'],
  '…clearing who decided and when'
);
select is(
  (select count(*)::int from public.notifications n
   where n.related_entity_id = 'r-3' and n.recipient_id = 'u-req'
     and n.title = 'Report being reviewed again'),
  1,
  '…and the requestor, told it was approved, is told it is reviewed again'
);
select is(
  (select count(*)::int from public.audit_logs
   where entity_id = 'r-3' and action = 'statusChanged'
     and description = 'Approval undone: back to UNDER REVIEW'),
  1,
  '…and it is audited as such'
);
select is(
  tests.attempt('u-admin', $$select public.transition_report('r-3', 'approved')$$),
  'ok',
  'it can be approved again'
);

-- ------------------------------------------------- what is not allowed

select is(
  tests.error_of('u-admin', $$select public.transition_report('r-3', 'submitted')$$),
  'A report cannot move from APPROVED to PENDING.',
  'one step back at a time: Approved does not go straight to Pending'
);
select is(
  tests.error_of('u-admin', $$select public.transition_report('r-2', 'underReview')$$),
  'A report cannot move from ASSIGNED to UNDER REVIEW.',
  'an assigned report never moves back'
);
select is(
  tests.attempt('u-req', $$select public.transition_report('r-3', 'underReview')$$),
  'PT403',
  'a requestor cannot step a review back'
);

update public.damage_reports set work_order_id = 'w-2' where id = 'r-3';
select is(
  tests.error_of('u-admin', $$select public.transition_report('r-3', 'underReview')$$),
  'This report has a work order, so its review cannot be undone.',
  'nor can a report with a work order, whatever its status says'
);
select is(
  (select status from public.damage_reports where id = 'r-3'),
  'approved',
  '…which stays as it was'
);

select * from finish();
rollback;
