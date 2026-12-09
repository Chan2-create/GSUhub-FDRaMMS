-- The review in three steps, each of which can be undone (2026-12-10,
-- Chris's request): Start review → Confirm and approve → Assign or
-- schedule. An administrator who changes their mind steps back:
--
--   Under Review → Pending     the review was started by mistake. The
--                              requestor is not told again: they were
--                              told it was received, and that still holds.
--   Approved → Under Review    the approval is undone, to change the type
--                              or priority before anyone is assigned. The
--                              requestor, told it was approved, is told it
--                              is being reviewed again.
--
-- Neither is allowed once a work order exists: the report is Assigned by
-- then, and Assigned never moves back. A step back clears who decided and
-- when, since that decision no longer stands; the classification and
-- ratings saved stay, to be confirmed again.

create or replace function app.report_can_move(from_status text, to_status text)
returns boolean language sql immutable set search_path = ''
as $$
  select (from_status, to_status) in (
    ('submitted', 'underReview'), ('submitted', 'merged'),
    ('underReview', 'approved'), ('underReview', 'merged'),
    ('underReview', 'rejected'), ('underReview', 'archived'),
    -- Steps back (2026-12-10).
    ('underReview', 'submitted'), ('approved', 'underReview'),
    ('approved', 'assigned'),
    ('assigned', 'inProgress'),
    ('inProgress', 'forReview'),
    ('inProgress', 'onHold'), ('onHold', 'inProgress'),
    ('forReview', 'completed'), ('forReview', 'inProgress'),
    ('completed', 'closed'),
    ('completed', 'inProgress')
  );
$$;

create or replace function app.transition_report(_report_id text, _to text, _reason text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  stored public.damage_reports;
  reason text := btrim(coalesce(_reason, ''));
  is_decision boolean := _to in ('approved', 'rejected');
  is_step_back boolean;
begin
  perform app.require_admin();
  if _to not in ('submitted', 'underReview', 'approved', 'rejected') then
    perform app.refuse('PT422', 'A report moves to ' || app.report_status_label(_to)
      || ' with its work order, not on its own.');
  end if;
  if _to = 'rejected' and reason = '' then
    perform app.refuse('PT422', 'Give a reason for rejecting this report.');
  end if;

  select * into stored from public.damage_reports r where r.id = _report_id for update;
  if not found then
    perform app.refuse('PT404', 'No damage report ' || _report_id);
  end if;
  if stored.status = _to then
    return;
  end if;
  if not app.report_can_move(stored.status, _to) then
    perform app.refuse('PT409', 'A report cannot move from ' || app.report_status_label(stored.status)
      || ' to ' || app.report_status_label(_to) || '.');
  end if;
  is_step_back := (stored.status, _to) in (('underReview', 'submitted'), ('approved', 'underReview'));
  if is_step_back and stored.work_order_id is not null then
    perform app.refuse('PT409', 'This report has a work order, so its review cannot be undone.');
  end if;

  update public.damage_reports r
  set status = _to,
      updated_at = now(),
      reviewed_by = case when is_decision then (select app.uid())
        when is_step_back then null else r.reviewed_by end,
      reviewed_at = case when is_decision then now()
        when is_step_back then null else r.reviewed_at end,
      rejection_reason = case when _to = 'rejected' then reason else r.rejection_reason end
  where r.id = _report_id;

  perform app.record_report_move(_report_id, _to, stored.status,
    case when _to = 'rejected' then reason end);
  perform app.audit('statusChanged', 'damage_reports', _report_id,
    case
      when _to = 'rejected' then 'Rejected: ' || reason
      when stored.status = 'approved' and _to = 'underReview'
        then 'Approval undone: back to UNDER REVIEW'
      when stored.status = 'underReview' and _to = 'submitted'
        then 'Review undone: back to PENDING'
      else 'Status changed from ' || app.report_status_label(stored.status)
        || ' to ' || app.report_status_label(_to) end,
    jsonb_build_object('from', stored.status, 'to', _to)
      || case when _to = 'rejected' then jsonb_build_object('reason', reason) else '{}' end);
end;
$$;

-- As in 20261205120000_workflow_additions, with the two steps back: back
-- to Pending says nothing new; an approval undone is told.
create or replace function app.report_notice(
  _to text,
  _report_title text,
  _from text default null,
  _personnel_name text default null,
  _reason text default null,
  _merged_into text default null,
  out type text,
  out title text,
  out body text
)
language plpgsql immutable set search_path = ''
as $$
declare
  report text := '"' || _report_title || '"';
  reason text := btrim(coalesce(_reason, ''));
begin
  if char_length(reason) > 280 then
    reason := rtrim(left(reason, 280), ' ' || chr(9) || chr(10) || chr(13)) || '…';
  end if;
  case _to
    when 'submitted' then
      -- Filed, not stepped back to: the requestor was told it was received.
      if _from is null then
        type := 'reportAcknowledged';
        title := 'Report received';
        body := 'The General Services Unit received your report ' || report
          || '. You will be notified as it moves along.';
      else
        type := null;
      end if;
    when 'underReview' then
      if _from = 'approved' then
        type := 'statusUpdate';
        title := 'Report being reviewed again';
        body := 'Your report ' || report
          || ' is being reviewed again before anyone is assigned. You will be told once it is approved.';
      else
        type := null;
      end if;
    when 'approved' then
      type := 'statusUpdate';
      title := 'Report approved';
      body := 'Your report ' || report
        || ' was approved and will be assigned to utility personnel.';
    when 'assigned' then
      type := 'workOrderAssigned';
      title := 'Personnel assigned';
      body := case
        when _personnel_name is null
          then 'Utility personnel were assigned to your report ' || report || '.'
        else _personnel_name || ' was assigned to your report ' || report || '.'
      end;
    when 'inProgress' then
      type := 'statusUpdate';
      if _from = 'forReview' or _from = 'onHold' then
        title := 'Work resumed';
        body := 'Work on your report ' || report || ' has resumed.';
      elsif _from = 'completed' then
        title := 'Repair reopened';
        body := 'GSU reopened the work on your report ' || report
          || ' to fix what is still wrong.';
      else
        title := 'Work started';
        body := 'Work has started on your report ' || report || '.';
      end if;
    when 'onHold' then
      type := 'statusUpdate';
      title := 'Work on hold';
      body := case
        when reason = '' then 'Work on your report ' || report || ' is on hold.'
        else 'Work on your report ' || report || ' is on hold: ' || reason
      end;
    when 'completed' then
      type := 'maintenanceCompleted';
      title := 'Work completed';
      body := 'The work on your report ' || report
        || ' is complete. Open it to confirm it is fixed, then rate the service.';
    when 'rejected' then
      type := 'statusUpdate';
      title := 'Report not accepted';
      body := case
        when reason = '' then 'Your report ' || report || ' was not accepted.'
        else 'Your report ' || report || ' was not accepted: ' || reason
      end;
    when 'merged' then
      type := 'statusUpdate';
      title := 'Report merged';
      body := case
        when _merged_into is null
          then 'Your report ' || report || ' was merged with an earlier report of the same damage.'
        else 'Your report ' || report || ' was merged with report '
          || app.display_id(_merged_into, 'DR') || ', which reported the same damage.'
      end;
    else
      type := null;
  end case;
end;
$$;
