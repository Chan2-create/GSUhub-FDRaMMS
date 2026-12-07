-- Six steps from GSU's paper forms that the workflow did not have yet
-- (redesign Phase 5, 2026-12-05). docs/manuscript_updates.md words each
-- for Chapter 3.
--
--   1. On hold      In Progress ↔ On hold, with a reason. The technician
--                   or an administrator puts it on hold and resumes it;
--                   GSU is told, and the requestor sees "On hold" and why.
--   2. Diagnosis    What the technician found, recorded on the work order;
--                   needed before it goes on hold or is submitted.
--   3. Unused       Materials GSU hands over are issued (stock out); what
--                   is left is returned (stock back). Used + returned can
--                   never exceed what was issued.
--   4. Conformed by The requestor confirms the repair (fixed, or not fixed
--                   with a reason and a photo) before rating it. Not fixed
--                   tells GSU, who can reopen the work for rework. With no
--                   answer, it confirms itself after a set number of
--                   working days (Settings; 3 by default).
--   5. Labels       The workmanship rating's words: the app's (no change
--                   here).
--   6. Date needed  The requestor may say by when the repair is needed.
--
-- Every change goes through a function that checks who is asking, writes
-- the report's timeline, the audit log, and the notices.

-- ======================================================== columns

alter table public.work_orders
  add column diagnosis text check (char_length(diagnosis) <= 1000),
  add column diagnosed_at timestamptz,
  add column diagnosed_by text references public.users (id),
  add column hold_reason text check (char_length(hold_reason) <= 500),
  add column held_at timestamptz;

alter table public.work_orders drop constraint work_orders_status_check;
alter table public.work_orders add constraint work_orders_status_check
  check (status in ('pending', 'inProgress', 'onHold', 'forReview', 'completed'));

alter table public.damage_reports drop constraint damage_reports_status_check;
alter table public.damage_reports add constraint damage_reports_status_check check (status in (
  'submitted', 'underReview', 'approved', 'assigned', 'inProgress', 'onHold',
  'forReview', 'completed', 'closed', 'merged', 'rejected', 'archived'
));

alter table public.damage_reports
  add column date_needed date,
  add column requestor_confirmation text
    check (requestor_confirmation in ('fixed', 'notFixed')),
  add column confirmation_note text check (char_length(confirmation_note) <= 500),
  -- A signed storage link, token and all: longer than a path.
  add column confirmation_photo_url text check (char_length(confirmation_photo_url) <= 2000),
  add column confirmed_at timestamptz,
  add column confirmed_automatically boolean not null default false,
  add check (requestor_confirmation is null or confirmed_at is not null),
  add check (requestor_confirmation <> 'notFixed' or confirmation_note is not null);

-- Reports completed before requestors were asked count as confirmed, so
-- the first sweep does not notify every past requestor at once. Quietly:
-- no notification, and the timeline row says why.
with done as (
  update public.damage_reports r
  set requestor_confirmation = 'fixed', confirmed_at = now(), confirmed_automatically = true
  where r.status = 'completed'
  returning r.id
)
insert into public.report_status_history (report_id, status, changed_by, note)
select done.id, 'confirmed', 'system',
  'Completed before GSUhub asked requestors to confirm repairs.'
from done;

alter table public.notifications drop constraint notifications_type_check;
alter table public.notifications add constraint notifications_type_check check (type in (
  'reportAcknowledged', 'workOrderAssigned', 'taskAssigned', 'statusUpdate',
  'maintenanceCompleted', 'lowStockAlert', 'reportSubmitted', 'workStarted',
  'reviewRequested', 'materialsRequested', 'accountRequested',
  'toolCheckoutRequested', 'toolReturnRequested', 'toolReturnDue',
  'toolCheckoutConfirmed', 'toolReturned', 'toolCheckoutPending', 'toolOverdue',
  'toolRequestCancelled',
  'workOnHold', 'workResumed', 'repairConfirmed', 'reworkRequested', 'materialsReturned'
));

alter table public.app_config drop constraint if exists app_config_id_check;
alter table public.app_config add constraint app_config_id_check
  check (id in ('classification_rules', 'prioritization', 'duplicate_detection',
                'stuck_reports', 'support_contact', 'requestor_confirmation'));

-- ======================================================== the status rules

create or replace function app.work_order_can_move(from_status text, to_status text)
returns boolean language sql immutable set search_path = ''
as $$
  select (from_status, to_status) in (
    ('pending', 'inProgress'),
    ('inProgress', 'forReview'),
    ('inProgress', 'onHold'), ('onHold', 'inProgress'),
    ('forReview', 'completed'), ('forReview', 'inProgress'),
    -- Rework, when the requestor says it is not fixed (app.reopen_for_rework).
    ('completed', 'inProgress')
  );
$$;

create or replace function app.report_can_move(from_status text, to_status text)
returns boolean language sql immutable set search_path = ''
as $$
  select (from_status, to_status) in (
    ('submitted', 'underReview'), ('submitted', 'merged'),
    ('underReview', 'approved'), ('underReview', 'merged'),
    ('underReview', 'rejected'), ('underReview', 'archived'),
    ('approved', 'assigned'),
    ('assigned', 'inProgress'),
    ('inProgress', 'forReview'),
    ('inProgress', 'onHold'), ('onHold', 'inProgress'),
    ('forReview', 'completed'), ('forReview', 'inProgress'),
    ('completed', 'closed'),
    ('completed', 'inProgress')
  );
$$;

create or replace function app.report_status_for(work_order_status text)
returns text language sql immutable set search_path = ''
as $$
  select case work_order_status
    when 'pending' then 'assigned'
    when 'inProgress' then 'inProgress'
    when 'onHold' then 'onHold'
    when 'forReview' then 'forReview'
    when 'completed' then 'completed'
  end;
$$;

create or replace function app.work_order_status_title(status text)
returns text language sql immutable set search_path = ''
as $$
  select case status
    when 'pending' then 'Pending'
    when 'inProgress' then 'In Progress'
    when 'onHold' then 'On Hold'
    when 'forReview' then 'For Review'
    when 'completed' then 'Completed'
    else status
  end;
$$;

create or replace function app.report_status_label(status text)
returns text language sql immutable set search_path = ''
as $$
  select case status
    when 'submitted' then 'PENDING'
    when 'underReview' then 'UNDER REVIEW'
    when 'approved' then 'APPROVED'
    when 'assigned' then 'ASSIGNED'
    when 'inProgress' then 'IN PROGRESS'
    when 'onHold' then 'ON HOLD'
    when 'forReview' then 'FOR REVIEW'
    when 'completed' then 'COMPLETED'
    when 'closed' then 'CLOSED'
    when 'merged' then 'MERGED'
    when 'rejected' then 'REJECTED'
    when 'archived' then 'ARCHIVED'
    else status
  end;
$$;

-- The requestor's timeline, with the steps this migration adds. Timeline
-- rows that are not report statuses: diagnosed, confirmed, notFixed.
create or replace function app.report_timeline_label(status text)
returns text language sql immutable set search_path = ''
as $$
  select case status
    when 'submitted' then 'Report received'
    when 'underReview' then 'Under review'
    when 'approved' then 'Approved'
    when 'assigned' then 'Personnel assigned'
    when 'inProgress' then 'Work started'
    when 'diagnosed' then 'Diagnosis recorded'
    when 'onHold' then 'On hold'
    when 'forReview' then 'Work submitted for review'
    when 'completed' then 'Approved and signed off'
    when 'confirmed' then 'Confirmed by requestor'
    when 'notFixed' then 'Requestor says not fixed'
    when 'closed' then 'Rated'
    when 'merged' then 'Merged with an existing report'
    when 'rejected' then 'Not accepted'
    when 'archived' then 'Archived'
    else status
  end;
$$;

-- The requestor's notices, with On hold, Resumed and Rework.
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
      type := 'reportAcknowledged';
      title := 'Report received';
      body := 'The General Services Unit received your report ' || report
        || '. You will be notified as it moves along.';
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

-- On hold, its resumption and rework each have their own function, which
-- takes the reason: not the plain status change.
create or replace function app.set_work_order_status(_work_order_id text, _to text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  stored public.work_orders;
  exists_ boolean;
begin
  select * into stored from public.work_orders w where w.id = _work_order_id;
  exists_ := found;

  if not (select app.is_admin()) then
    if not (select app.is_personnel())
       or not exists_
       or not ((select app.uid()) = any (stored.assigned_personnel_ids))
       or not (stored.status in ('pending', 'inProgress') and _to = 'inProgress') then
      perform app.refuse('PT403', 'You do not have permission to perform this action.');
    end if;
  end if;

  if exists_ and stored.status <> _to then
    if _to = 'forReview' then
      perform app.refuse('PT409', 'Work goes to For Review when its technician submits the '
        || 'accomplishment report.');
    elsif _to = 'completed' then
      perform app.refuse('PT409', 'Sign off the accomplishment report to complete this work order.');
    elsif _to = 'onHold' then
      perform app.refuse('PT409', 'Put the work on hold with a reason.');
    elsif stored.status = 'onHold' and _to = 'inProgress' then
      perform app.refuse('PT409', 'Resume the work from the work order.');
    elsif stored.status = 'forReview' and _to = 'inProgress' then
      perform app.refuse('PT409', 'Send the work back from its accomplishment report, with a note '
        || 'for the technician.');
    elsif stored.status = 'completed' and _to = 'inProgress' then
      perform app.refuse('PT409', 'Reopen the work for rework from its report, once the requestor '
        || 'says it is not fixed.');
    end if;
  end if;

  perform app.move_work_order(_work_order_id, _to);
end;
$$;

-- The technician assigned, or an administrator, may act on the work.
create or replace function app.may_act_on(work_order public.work_orders)
returns boolean language sql stable security definer set search_path = ''
as $$
  select (select app.is_admin())
      or ((select app.is_personnel()) and (select app.uid()) = any (work_order.assigned_personnel_ids));
$$;

-- ======================================================== 2. diagnosis

create or replace function app.record_diagnosis(_work_order_id text, _diagnosis text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
  clean text := btrim(coalesce(_diagnosis, ''));
  linked text;
begin
  perform app.require_active();
  select * into work_order from public.work_orders w where w.id = _work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order ' || _work_order_id);
  end if;
  if not app.may_act_on(work_order) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;
  if work_order.status not in ('inProgress', 'onHold') then
    perform app.refuse('PT409', case
      when work_order.status = 'pending' then 'Start the work before recording what you found.'
      else 'This work order is ' || app.work_order_status_title(work_order.status)
        || '; its diagnosis can no longer change.'
    end);
  end if;
  if clean = '' then
    perform app.refuse('PT422', 'Say what you found: the cause of the damage.');
  end if;
  if char_length(clean) > 1000 then
    perform app.refuse('PT422', 'Keep the diagnosis to 1000 characters.');
  end if;
  if clean is not distinct from work_order.diagnosis then
    return;
  end if;

  update public.work_orders w
  set diagnosis = clean, diagnosed_at = now(), diagnosed_by = (select app.uid()), updated_at = now()
  where w.id = _work_order_id;

  -- On each report's timeline; the requestor is not notified of it.
  foreach linked in array work_order.report_ids loop
    insert into public.report_status_history (report_id, status, changed_by, note)
    values (linked, 'diagnosed', (select app.uid()), clean);
  end loop;

  perform app.audit('updated', 'work_orders', _work_order_id,
    case when work_order.diagnosis is null then 'Diagnosis recorded' else 'Diagnosis changed' end
      || ' on ' || app.display_id(_work_order_id, 'WO'),
    jsonb_build_object('diagnosis', jsonb_build_object('from', work_order.diagnosis, 'to', clean)));
end;
$$;

-- ======================================================== 1. on hold

create or replace function app.resume_work_order(_work_order_id text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
begin
  perform app.require_active();
  select * into work_order from public.work_orders w where w.id = _work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order ' || _work_order_id);
  end if;
  if not app.may_act_on(work_order) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;
  if work_order.status <> 'onHold' then
    perform app.refuse('PT409', 'This work order is not on hold.');
  end if;

  update public.work_orders w set hold_reason = null, held_at = null where w.id = _work_order_id;
  perform app.move_work_order(_work_order_id, 'inProgress');

  perform app.notify_admins('workResumed',
    left('Resumed: ' || work_order.title, 120),
    left(coalesce((select app.caller_name()), 'Someone') || ' resumed '
      || app.display_id(_work_order_id, 'WO') || ' (' || work_order.title || ').', 1000),
    'work_orders', _work_order_id);
  perform app.audit('statusChanged', 'work_orders', _work_order_id, 'Resumed',
    jsonb_build_object('from', 'onHold', 'to', 'inProgress'));
end;
$$;

-- The move writes each report's history and notice; for On hold the
-- reason belongs in both, so the move passes the hold reason along.
create or replace function app.move_work_order(_work_order_id text, _to text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
  target text := app.report_status_for(_to);
  linked record;
begin
  select * into work_order from public.work_orders w where w.id = _work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order ' || _work_order_id);
  end if;
  if work_order.status = _to then
    return;
  end if;
  if not app.work_order_can_move(work_order.status, _to) then
    perform app.refuse('PT409', 'A work order cannot move from '
      || app.work_order_status_title(work_order.status) || ' to '
      || app.work_order_status_title(_to) || '.');
  end if;

  for linked in
    select r.id, r.status from public.damage_reports r
    where r.id = any (work_order.report_ids)
    order by r.id
    for update
  loop
    if linked.status <> target and not app.report_can_move(linked.status, target) then
      perform app.refuse('PT409', 'Report ' || linked.id || ' is '
        || app.report_status_label(linked.status) || ' and cannot move to '
        || app.report_status_label(target) || ' with this work order.');
    end if;
  end loop;

  update public.work_orders w
  set status = _to,
      updated_at = now(),
      started_at = case when _to = 'inProgress' and w.started_at is null then now() else w.started_at end,
      completed_at = case when _to = 'completed' then now() else w.completed_at end
  where w.id = _work_order_id;

  for linked in
    select r.id, r.status from public.damage_reports r
    where r.id = any (work_order.report_ids) and r.status <> target
    order by r.id
  loop
    update public.damage_reports set status = target, updated_at = now() where id = linked.id;
    perform app.record_report_move(linked.id, target, linked.status,
      case when _to = 'onHold' then work_order.hold_reason end);
  end loop;

  -- Completed stops counting against whoever did it; rework counts again.
  if _to = 'completed' then
    update public.users u
    set active_task_count = greatest(u.active_task_count - 1, 0), updated_at = now()
    where u.id = any (work_order.assigned_personnel_ids);
  elsif work_order.status = 'completed' then
    update public.users u
    set active_task_count = u.active_task_count + 1, updated_at = now()
    where u.id = any (work_order.assigned_personnel_ids);
  end if;

  perform app.audit('statusChanged', 'work_orders', _work_order_id,
    'Status changed from ' || app.work_order_status_title(work_order.status)
      || ' to ' || app.work_order_status_title(_to),
    jsonb_build_object('from', work_order.status, 'to', _to));
end;
$$;

-- Sets the reason, then moves the work: the move carries the reason to
-- each report's timeline and to its requestor.
create or replace function app.hold_work_order(_work_order_id text, _reason text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
  reason text := btrim(coalesce(_reason, ''));
begin
  perform app.require_active();
  select * into work_order from public.work_orders w where w.id = _work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order ' || _work_order_id);
  end if;
  if not app.may_act_on(work_order) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;
  if work_order.status <> 'inProgress' then
    perform app.refuse('PT409', 'Only work in progress can go on hold. This work order is '
      || app.work_order_status_title(work_order.status) || '.');
  end if;
  if reason = '' then
    perform app.refuse('PT422', 'Say why the work is on hold: what it is waiting for.');
  end if;
  if char_length(reason) > 500 then
    perform app.refuse('PT422', 'Keep the reason to 500 characters.');
  end if;
  if work_order.diagnosis is null then
    perform app.refuse('PT409', 'Record the diagnosis first: what you found.');
  end if;

  update public.work_orders w set hold_reason = reason, held_at = now() where w.id = _work_order_id;
  perform app.move_work_order(_work_order_id, 'onHold');

  perform app.notify_admins('workOnHold',
    left('On hold: ' || work_order.title, 120),
    left(coalesce((select app.caller_name()), 'Someone') || ' put '
      || app.display_id(_work_order_id, 'WO') || ' (' || work_order.title || ') on hold: ' || reason, 1000),
    'work_orders', _work_order_id);
  perform app.audit('statusChanged', 'work_orders', _work_order_id,
    'Put on hold: ' || reason,
    jsonb_build_object('from', 'inProgress', 'to', 'onHold', 'reason', reason));
end;
$$;

-- ======================================================== 3. unused materials

-- What has been issued, used and returned on a work order, per material.
-- Used is what the accomplishment reports filed plus what is recorded now.
create or replace function app.material_balance(_work_order_id text, _item_id text,
  out issued double precision, out used double precision, out returned double precision)
language sql stable security definer set search_path = ''
as $$
  select
    coalesce((select sum(t.quantity) from public.inventory_transactions t
      where t.work_order_id = _work_order_id and t.inventory_item_id = _item_id
        and t.type = 'issuance'), 0),
    coalesce((select sum((m ->> 'quantityUsed')::double precision)
      from public.accomplishment_reports a, jsonb_array_elements(a.materials_used) m
      where a.work_order_id = _work_order_id and m ->> 'inventoryItemId' = _item_id), 0)
    + coalesce((select sum(u.quantity_used) from public.work_order_materials_used u
      where u.work_order_id = _work_order_id and u.inventory_item_id = _item_id), 0),
    coalesce((select sum(t.quantity) from public.inventory_transactions t
      where t.work_order_id = _work_order_id and t.inventory_item_id = _item_id
        and t.type = 'returned'), 0);
$$;

-- GSU hands pre-assigned material over: issued, so stock comes off now.
create or replace function app.issue_material(_work_order_id text, _item_id text, _quantity double precision)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
  allocated public.work_order_materials_allocated;
  balance record;
begin
  perform app.require_admin();
  if _quantity is null or _quantity <= 0 then
    perform app.refuse('PT422', 'Enter how much to issue.');
  end if;
  select * into work_order from public.work_orders w where w.id = _work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order ' || _work_order_id);
  end if;
  if work_order.status not in ('pending', 'inProgress', 'onHold') then
    perform app.refuse('PT409', app.display_id(_work_order_id, 'WO') || ' is '
      || app.work_order_status_title(work_order.status) || '; materials can no longer be issued for it.');
  end if;
  select * into allocated from public.work_order_materials_allocated a
  where a.work_order_id = _work_order_id and a.inventory_item_id = _item_id;
  if not found then
    perform app.refuse('PT409', 'Pre-assign the material to the work order before issuing it.');
  end if;
  select * into balance from app.material_balance(_work_order_id, _item_id);
  if balance.issued + _quantity > allocated.quantity then
    perform app.refuse('PT409', 'Only ' || app.format_quantity(allocated.quantity - balance.issued,
      allocated.unit_of_measurement) || ' of ' || allocated.item_name
      || ' is pre-assigned and not yet issued.');
  end if;

  -- The ledger refuses it if the stock is not there.
  insert into public.inventory_transactions (inventory_item_id, item_name, type, quantity,
    work_order_id, notes, performed_by, performed_by_name)
  values (_item_id, allocated.item_name, 'issuance', _quantity, _work_order_id,
    'Issued for ' || app.display_id(_work_order_id, 'WO'), (select app.uid()), (select app.caller_name()));

  perform app.audit('updated', 'work_orders', _work_order_id,
    'Issued ' || app.format_quantity(_quantity, allocated.unit_of_measurement) || ' of '
      || allocated.item_name || ' for ' || app.display_id(_work_order_id, 'WO'),
    jsonb_build_object('inventoryItemId', _item_id, 'issued', _quantity));
end;
$$;

-- What is left of issued material goes back to the store.
create or replace function app.return_unused_material(_work_order_id text, _item_id text,
  _quantity double precision, _note text default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
  item public.inventory_items;
  balance record;
  clean_note text := app.blank_to_null(_note);
  left_over double precision;
begin
  perform app.require_active();
  if _quantity is null or _quantity <= 0 then
    perform app.refuse('PT422', 'Enter how much you are returning.');
  end if;
  if char_length(clean_note) > 300 then
    perform app.refuse('PT422', 'Keep the note to 300 characters.');
  end if;
  select * into work_order from public.work_orders w where w.id = _work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order ' || _work_order_id);
  end if;
  if not app.may_act_on(work_order) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;
  if work_order.status = 'pending' then
    perform app.refuse('PT409', 'Start the work before returning materials from it.');
  end if;
  select * into item from public.inventory_items i where i.id = _item_id;
  if not found then
    perform app.refuse('PT404', 'This material is no longer in the inventory.');
  end if;

  select * into balance from app.material_balance(_work_order_id, _item_id);
  left_over := balance.issued - balance.used - balance.returned;
  if _quantity > left_over then
    perform app.refuse('PT409', case
      when balance.issued = 0 then 'No ' || item.name || ' was issued for this work order.'
      else 'Only ' || app.format_quantity(greatest(left_over, 0), item.unit_of_measurement) || ' of '
        || item.name || ' is unused: ' || app.format_amount(balance.issued) || ' issued, '
        || app.format_amount(balance.used) || ' used, ' || app.format_amount(balance.returned)
        || ' returned.'
    end);
  end if;

  insert into public.inventory_transactions (inventory_item_id, item_name, type, quantity,
    work_order_id, notes, performed_by, performed_by_name)
  values (_item_id, item.name, 'returned', _quantity, _work_order_id,
    coalesce(clean_note, 'Unused, returned from ' || app.display_id(_work_order_id, 'WO')),
    (select app.uid()), (select app.caller_name()));

  perform app.notify_admins('materialsReturned',
    left('Returned: ' || item.name, 120),
    left(coalesce((select app.caller_name()), 'A technician') || ' returned '
      || app.format_quantity(_quantity, item.unit_of_measurement) || ' of ' || item.name
      || ' unused from ' || app.display_id(_work_order_id, 'WO') || '.', 1000),
    'work_orders', _work_order_id);
  perform app.audit('updated', 'work_orders', _work_order_id,
    'Returned ' || app.format_quantity(_quantity, item.unit_of_measurement) || ' of ' || item.name
      || ' unused from ' || app.display_id(_work_order_id, 'WO'),
    jsonb_build_object('inventoryItemId', _item_id, 'returned', _quantity)
      || case when clean_note is not null then jsonb_build_object('note', clean_note) else '{}' end);
end;
$$;

-- The reconciliation a work order's materials card shows: every material
-- issued, used or pre-assigned on it.
create or replace function app.material_reconciliation(_work_order_id text)
returns table (inventory_item_id text, item_name text, unit_of_measurement text,
  allocated double precision, issued double precision, used double precision,
  returned double precision)
language plpgsql stable security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
begin
  select * into work_order from public.work_orders w where w.id = _work_order_id;
  if not found or not app.may_act_on(work_order) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;
  return query
  with items as (
    select a.inventory_item_id as id from public.work_order_materials_allocated a
      where a.work_order_id = _work_order_id
    union
    select t.inventory_item_id from public.inventory_transactions t
      where t.work_order_id = _work_order_id and t.type in ('issuance', 'returned')
  )
  select i.id, inv.name, inv.unit_of_measurement,
    coalesce((select a.quantity from public.work_order_materials_allocated a
      where a.work_order_id = _work_order_id and a.inventory_item_id = i.id), 0),
    b.issued, b.used, b.returned
  from items i
  join public.inventory_items inv on inv.id = i.id
  cross join lateral app.material_balance(_work_order_id, i.id) b
  order by inv.name;
end;
$$;

-- Filing the work: the diagnosis is needed, and stock comes off only for
-- what was used beyond what was issued (issued material left the store
-- already).
create or replace function app.submit_accomplishment(_id text, _work_order_id text,
  _completion_notes text, _photo_urls text[], _materials jsonb default '[]'::jsonb)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  caller text := (select app.uid());
  caller_name text := (select u.full_name from public.users u where u.id = (select app.uid()));
  clean_notes text := btrim(coalesce(_completion_notes, ''));
  photos text[] := coalesce(_photo_urls, '{}');
  materials jsonb := coalesce(_materials, '[]');
  existing_author text;
  work_order public.work_orders;
  line jsonb;
  item public.inventory_items;
  used double precision;
  balance record;
  from_store double precision;
begin
  if not (select app.is_personnel()) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;

  select a.submitted_by into existing_author from public.accomplishment_reports a where a.id = _id;
  if found then
    if existing_author = caller then
      return;
    end if;
    perform app.refuse('PT409', 'This report could not be filed. Please try again.');
  end if;

  if clean_notes = '' then
    perform app.refuse('PT422', 'Describe the work that was done.');
  end if;
  if char_length(clean_notes) > 2000 then
    perform app.refuse('PT422', 'Keep the notes to 2000 characters.');
  end if;
  if cardinality(photos) < 1 then
    perform app.refuse('PT422', 'Add at least one photo of the finished work.');
  end if;
  if cardinality(photos) > 5 then
    perform app.refuse('PT422', 'Attach at most 5 photos.');
  end if;
  if jsonb_typeof(materials) <> 'array' then
    perform app.refuse('PT422', 'The materials used could not be read.');
  end if;

  select * into work_order from public.work_orders w where w.id = _work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order ' || _work_order_id);
  end if;
  if not (caller = any (work_order.assigned_personnel_ids)) then
    perform app.refuse('PT409', 'This work order is not assigned to you.');
  end if;
  if work_order.status <> 'inProgress' then
    perform app.refuse('PT409', case
      when work_order.status = 'pending' then 'Start the work before marking it complete.'
      when work_order.status = 'onHold' then 'Resume the work before marking it complete.'
      else 'This work order is ' || app.work_order_status_title(work_order.status)
        || ', so it cannot be submitted again.'
    end);
  end if;
  if work_order.diagnosis is null then
    perform app.refuse('PT409', 'Record the diagnosis first: what you found.');
  end if;

  -- Every material checked before anything is written, in the app's words.
  for line in select value from jsonb_array_elements(materials) loop
    used := (line ->> 'quantityUsed')::double precision;
    if used is null or used <= 0 then
      perform app.refuse('PT422', 'Enter how much ' || coalesce(line ->> 'itemName', 'material') || ' was used.');
    end if;
    select * into item from public.inventory_items i where i.id = line ->> 'inventoryItemId' for update;
    if not found then
      perform app.refuse('PT404', coalesce(line ->> 'itemName', 'A material')
        || ' is no longer in the inventory. Remove it from the materials used.');
    end if;
    select * into balance from app.material_balance(_work_order_id, item.id);
    -- What the issued material does not cover comes from the store now:
    -- earlier filings' use plus this line, against what is still issued.
    -- (balance.used counts what is recorded; this line stands in for it.)
    from_store := least(used, greatest(
      balance.used
        - coalesce((select u.quantity_used from public.work_order_materials_used u
            where u.work_order_id = _work_order_id and u.inventory_item_id = item.id), 0)
        + used
        - (balance.issued - balance.returned), 0));
    if item.quantity_available - from_store < 0 then
      perform app.refuse('PT409', 'Not enough ' || coalesce(line ->> 'itemName', item.name) || ' in stock: '
        || app.format_amount(item.quantity_available) || ' ' || coalesce(line ->> 'unitOfMeasurement', item.unit_of_measurement)
        || ' left, ' || app.format_amount(from_store)
        || case when balance.issued = 0 then ' recorded as used.' else ' more needed than was issued.' end);
    end if;
  end loop;

  perform app.move_work_order(_work_order_id, 'forReview');

  insert into public.accomplishment_reports (id, work_order_id, submitted_by, completion_notes,
    photo_urls, materials_used, inventory_deducted)
  values (_id, _work_order_id, caller, clean_notes, photos, materials, jsonb_array_length(materials) > 0);

  for line in select value from jsonb_array_elements(materials) loop
    used := (line ->> 'quantityUsed')::double precision;
    -- Filed now: the report carries it, so the recorded line goes before
    -- the balance is read, and is not counted twice.
    delete from public.work_order_materials_used m
    where m.work_order_id = _work_order_id and m.inventory_item_id = line ->> 'inventoryItemId';
    select * into balance from app.material_balance(_work_order_id, line ->> 'inventoryItemId');
    from_store := least(used, greatest(balance.used - (balance.issued - balance.returned), 0));
    if from_store > 0 then
      insert into public.inventory_transactions (inventory_item_id, item_name, type, quantity,
        work_order_id, accomplishment_report_id, notes, performed_by, performed_by_name)
      values (line ->> 'inventoryItemId', line ->> 'itemName', 'consumption', from_store,
        _work_order_id, _id, 'Deducted on accomplishment report submission', caller, caller_name);
    end if;
  end loop;

  perform app.audit('created', 'accomplishment_reports', _id,
    'Accomplishment report filed for ' || app.display_id(_work_order_id, 'WO'),
    jsonb_build_object(
      'workOrderId', _work_order_id,
      'photos', cardinality(photos),
      'materials', coalesce((
        select jsonb_agg(jsonb_build_object('item', m ->> 'inventoryItemId',
          'quantity', (m ->> 'quantityUsed')::double precision))
        from jsonb_array_elements(materials) m
      ), '[]')
    ));
end;
$$;

-- Recording use while on hold is allowed: the work is paused, not done.
create or replace function app.record_material_use(_work_order_id text, _inventory_item_id text,
  _quantity double precision)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
  item public.inventory_items;
  balance record;
begin
  if not (select app.is_personnel()) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;
  if _quantity is null or _quantity <= 0 then
    perform app.refuse('PT422', 'Enter how much was used.');
  end if;
  select * into work_order from public.work_orders w where w.id = _work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order ' || _work_order_id);
  end if;
  if not app.is_assigned(work_order) then
    perform app.refuse('PT409', 'This work order is not assigned to you.');
  end if;
  if work_order.status not in ('pending', 'inProgress', 'onHold') then
    perform app.refuse('PT409', 'This work order is ' || app.work_order_status_title(work_order.status)
      || '; materials can no longer be recorded on it.');
  end if;
  select * into item from public.inventory_items i where i.id = _inventory_item_id;
  if not found then
    perform app.refuse('PT404', 'This item is no longer in the inventory.');
  end if;
  -- Issued material is the technician's already; only the rest must be
  -- in stock.
  select * into balance from app.material_balance(_work_order_id, _inventory_item_id);
  if _quantity > item.quantity_available
       + greatest(balance.issued - balance.returned
         - (balance.used - coalesce((select u.quantity_used from public.work_order_materials_used u
              where u.work_order_id = _work_order_id and u.inventory_item_id = _inventory_item_id), 0)), 0) then
    perform app.refuse('PT409', 'Only ' || app.format_amount(item.quantity_available) || ' '
      || item.unit_of_measurement || ' of ' || item.name || ' in stock.');
  end if;

  insert into public.work_order_materials_used (work_order_id, inventory_item_id, item_name,
    quantity_used, unit_of_measurement, recorded_by)
  values (_work_order_id, _inventory_item_id, item.name, _quantity, item.unit_of_measurement,
    (select app.uid()))
  on conflict (work_order_id, inventory_item_id) do update
    set item_name = excluded.item_name,
        quantity_used = excluded.quantity_used,
        unit_of_measurement = excluded.unit_of_measurement,
        recorded_by = excluded.recorded_by,
        recorded_at = now();
end;
$$;

-- ======================================================== 4. conformed by

create or replace function app.confirm_repair(_report_id text, _fixed boolean,
  _reason text default null, _photo_url text default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  caller text := (select app.uid());
  report public.damage_reports;
  reason text := app.blank_to_null(_reason);
  photo text := app.blank_to_null(_photo_url);
  answer text := case when _fixed then 'fixed' else 'notFixed' end;
begin
  if not (select app.is_requestor()) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;
  select * into report from public.damage_reports r where r.id = _report_id for update;
  if not found then
    perform app.refuse('PT404', 'No damage report ' || _report_id);
  end if;
  if report.reporter_id <> caller then
    perform app.refuse('PT409', 'Only the person who filed this report can confirm the repair.');
  end if;
  if report.status <> 'completed' then
    perform app.refuse('PT409', 'Only completed work can be confirmed. This report is '
      || lower(app.report_timeline_label(report.status)) || '.');
  end if;
  if report.requestor_confirmation is not null then
    if report.requestor_confirmation = answer then
      return;
    end if;
    perform app.refuse('PT409', 'You have answered already.');
  end if;
  if not _fixed and reason is null then
    perform app.refuse('PT422', 'Say what is still wrong, so GSU can fix it.');
  end if;
  if char_length(reason) > 500 then
    perform app.refuse('PT422', 'Keep it to 500 characters.');
  end if;
  -- The photo is the requestor's own, filed under this report: the app
  -- stores the upload's signed URL, which carries that path.
  if photo is not null
     and position('damage_reports/' || caller || '/' || _report_id || '/' in photo) = 0 then
    perform app.refuse('PT422', 'The photo could not be attached. Try again.');
  end if;

  update public.damage_reports r
  set requestor_confirmation = answer,
      confirmation_note = reason,
      confirmation_photo_url = photo,
      confirmed_at = now(),
      confirmed_automatically = false,
      updated_at = now()
  where r.id = _report_id;

  insert into public.report_status_history (report_id, status, changed_by, note)
  values (_report_id, case when _fixed then 'confirmed' else 'notFixed' end, caller, reason);

  if _fixed then
    perform app.notify_admins('repairConfirmed',
      left('Confirmed fixed: ' || report.title, 120),
      left(report.reporter_name || ' confirmed that ' || app.display_id(_report_id, 'DR')
        || ' (' || report.title || ') is fixed.', 1000),
      'damage_reports', _report_id);
  else
    perform app.notify_admins('reworkRequested',
      left('Not fixed: ' || report.title, 120),
      left(report.reporter_name || ' says ' || app.display_id(_report_id, 'DR')
        || ' (' || report.title || ') is not fixed: ' || reason, 1000),
      'damage_reports', _report_id);
  end if;
  perform app.audit('updated', 'damage_reports', _report_id,
    case when _fixed then 'Requestor confirmed the repair'
      else 'Requestor says the repair did not fix it: ' || reason end,
    jsonb_build_object('confirmation', answer)
      || case when photo is not null then jsonb_build_object('photo', photo) else '{}' end);
end;
$$;

-- Not fixed: GSU reopens the work, with a note for the technician.
create or replace function app.reopen_for_rework(_report_id text, _note text default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  report public.damage_reports;
  work_order public.work_orders;
  note text := app.blank_to_null(_note);
  technician text;
begin
  perform app.require_admin();
  if char_length(note) > 1000 then
    perform app.refuse('PT422', 'Keep the note to 1000 characters.');
  end if;
  select * into report from public.damage_reports r where r.id = _report_id for update;
  if not found then
    perform app.refuse('PT404', 'No damage report ' || _report_id);
  end if;
  if report.status <> 'completed' or report.requestor_confirmation is distinct from 'notFixed' then
    perform app.refuse('PT409', 'Only completed work the requestor says is not fixed can be reopened.');
  end if;
  select * into work_order from public.work_orders w where w.id = report.work_order_id for update;
  if not found then
    perform app.refuse('PT404', 'No work order for this report.');
  end if;

  -- The answer is on the timeline; the next completion asks again.
  update public.damage_reports r
  set requestor_confirmation = null, confirmation_note = null, confirmation_photo_url = null,
      confirmed_at = null, confirmed_automatically = false
  where r.id = any (work_order.report_ids);
  -- Not signed off any more: the next sign-off stamps it again.
  update public.work_orders w
  set admin_notes = coalesce(note, 'The requestor says it is not fixed: ' || report.confirmation_note),
      completed_at = null
  where w.id = work_order.id;

  perform app.move_work_order(work_order.id, 'inProgress');

  foreach technician in array work_order.assigned_personnel_ids loop
    perform app.notify(technician, 'statusUpdate', 'Rework needed',
      left('GSU reopened "' || work_order.title || '": the requestor says it is not fixed. '
        || coalesce(note, report.confirmation_note), 1000),
      'work_orders', work_order.id);
  end loop;
  perform app.audit('statusChanged', 'work_orders', work_order.id,
    'Reopened for rework: the requestor says it is not fixed',
    jsonb_build_object('from', 'completed', 'to', 'inProgress', 'reportId', _report_id)
      || case when note is not null then jsonb_build_object('note', note) else '{}' end);
end;
$$;

-- Rating waits for the requestor's answer (or the automatic one).
create or replace function app.rate_service(_report_id text, _response_time integer,
  _service_quality integer, _overall_satisfaction integer, _comments text default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  caller text := (select app.uid());
  report public.damage_reports;
  rated_by text;
begin
  if not (select app.is_requestor()) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;

  select * into report from public.damage_reports r where r.id = _report_id for update;
  if not found then
    perform app.refuse('PT404', 'No damage report ' || _report_id);
  end if;
  if report.reporter_id <> caller then
    perform app.refuse('PT409', 'Only the person who filed this report can rate the service.');
  end if;

  select f.submitted_by into rated_by from public.feedback f where f.id = _report_id;
  if found then
    if rated_by = caller and report.status = 'closed' then
      return;
    end if;
    perform app.refuse('PT409', 'This service has already been rated.');
  end if;

  if report.status <> 'completed' or report.work_order_id is null then
    perform app.refuse('PT409', 'Only completed work can be rated. This report is '
      || lower(app.report_timeline_label(report.status)) || '.');
  end if;
  if least(_response_time, _service_quality, _overall_satisfaction) < 1
     or greatest(_response_time, _service_quality, _overall_satisfaction) > 5 then
    perform app.refuse('PT422', 'Each rating must be from 1 to 5.');
  end if;
  if report.requestor_confirmation is null then
    perform app.refuse('PT409', 'Confirm whether the repair fixed it before rating the service.');
  end if;
  if report.requestor_confirmation = 'notFixed' then
    perform app.refuse('PT409', 'GSU has been told it is not fixed. Rate the service once the '
      || 'rework is done.');
  end if;

  insert into public.feedback (id, work_order_id, report_id, submitted_by, response_time_rating,
    service_quality_rating, overall_satisfaction_rating, comments)
  values (_report_id, report.work_order_id, _report_id, caller, _response_time,
    _service_quality, _overall_satisfaction, app.blank_to_null(_comments));

  update public.damage_reports r set status = 'closed', updated_at = now() where r.id = _report_id;

  perform app.record_report_move(_report_id, 'closed', 'completed');
  perform app.audit('statusChanged', 'damage_reports', _report_id,
    'Rated the service and closed the report',
    jsonb_build_object('from', 'completed', 'to', 'closed', 'feedbackId', _report_id));
end;
$$;

-- The auto-confirm setting: a whole number of working days, 1 to 30.
alter function app.check_config(text, jsonb) rename to check_config_before_confirmation;

create or replace function app.check_config(_id text, _data jsonb)
returns void language plpgsql stable set search_path = ''
as $$
declare
  days double precision;
begin
  if _id = 'requestor_confirmation' then
    days := app.number_in(_data, array['autoConfirmWorkingDays']);
    if days is null or days < 1 or days > 30 or days <> floor(days) then
      perform app.refuse('PT422', 'Confirm automatically after a whole number of working days from '
        || '1 to 30.');
    end if;
    return;
  end if;
  perform app.check_config_before_confirmation(_id, _data);
end;
$$;

insert into public.app_config (id, data, updated_at)
values ('requestor_confirmation', '{"autoConfirmWorkingDays": 3}'::jsonb, now())
on conflict (id) do nothing;

-- No answer after the set working days: confirmed, and the timeline says
-- it was automatic. Run by the scheduler (below) and by the tests.
create or replace function app.sweep_confirmations()
returns void language plpgsql security definer set search_path = ''
as $$
declare
  days integer := coalesce((
    select app.number_in(c.data, array['autoConfirmWorkingDays'])
    from public.app_config c where c.id = 'requestor_confirmation'
  ), 3)::integer;
  report record;
  note text;
begin
  note := 'Confirmed automatically: no answer within ' || days
    || case when days = 1 then ' working day' else ' working days' end || ' of completion.';
  for report in
    select r.id, r.title, r.reporter_id, w.completed_at
    from public.damage_reports r
    join public.work_orders w on w.id = r.work_order_id
    where r.status = 'completed' and r.requestor_confirmation is null
      and w.completed_at is not null
      and app.working_days_between(app.local_day(w.completed_at), app.local_day(now())) >= days
    for update of r skip locked
  loop
    update public.damage_reports r
    set requestor_confirmation = 'fixed', confirmed_at = now(), confirmed_automatically = true,
        updated_at = now()
    where r.id = report.id;
    insert into public.report_status_history (report_id, status, changed_by, note)
    values (report.id, 'confirmed', 'system', note);
    insert into public.audit_logs (actor_id, actor_name, action, entity_type, entity_id, description, changes)
    values ('system', 'GSUhub', 'updated', 'damage_reports', report.id, note,
      jsonb_build_object('confirmation', 'fixed', 'automatic', true));
    perform app.notify(report.reporter_id, 'statusUpdate', 'Repair confirmed',
      'Your report "' || report.title || '" was confirmed as fixed. You can still rate the service.',
      'damage_reports', report.id);
  end loop;
end;
$$;

-- ======================================================== 6. date needed

drop function public.submit_report(text, text, text, text, text, text, text, text, text, text,
  double precision, double precision, text[]);
drop function app.submit_report(text, text, text, text, text, text, text, text, text, text,
  double precision, double precision, text[]);

create function app.submit_report(_id text, _title text, _description text,
  _requestor_priority text, _requestor_category text default null, _category text default null,
  _facility_id text default null, _facility_name text default null,
  _location_description text default null, _asset_id text default null,
  _latitude double precision default null, _longitude double precision default null,
  _photo_urls text[] default '{}', _date_needed date default null)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  caller text := (select app.uid());
  existing_reporter text;
  clean_title text := btrim(coalesce(_title, ''));
  clean_description text := btrim(coalesce(_description, ''));
begin
  if not (select app.is_requestor()) then
    perform app.refuse('PT403', 'You do not have permission to perform this action.');
  end if;

  select r.reporter_id into existing_reporter from public.damage_reports r where r.id = _id;
  if found then
    if existing_reporter = caller then
      return;
    end if;
    perform app.refuse('PT409', 'This report could not be filed. Please try again.');
  end if;

  if clean_title = '' or clean_description = '' then
    perform app.refuse('PT422', 'Give the report a title and a description.');
  end if;
  if _date_needed is not null then
    if _date_needed < app.local_day(now()) then
      perform app.refuse('PT422', 'The date needed cannot be in the past.');
    end if;
    if not app.is_working_day(_date_needed) then
      perform app.refuse('PT422', 'Choose a working day for the date needed: '
        || app.day_label(_date_needed) || ' is not one.');
    end if;
  end if;

  insert into public.damage_reports (
    id, reporter_id, reporter_name, title, description, requestor_priority,
    requestor_category, category, classified_automatically, status,
    facility_id, facility_name, location_description, asset_id,
    latitude, longitude, photo_urls, date_needed
  )
  select
    _id, caller, u.full_name, clean_title, clean_description, _requestor_priority,
    _requestor_category, _category, _category is not null, 'submitted',
    _facility_id, _facility_name, _location_description, _asset_id,
    _latitude, _longitude, coalesce(_photo_urls, '{}'), _date_needed
  from public.users u
  where u.id = caller;

  perform app.record_report_move(_id, 'submitted');
  perform app.audit('created', 'damage_reports', _id, 'Submitted "' || clean_title || '"',
    jsonb_build_object(
      'facilityId', _facility_id,
      'photos', cardinality(coalesce(_photo_urls, '{}')),
      'geoTagged', _latitude is not null,
      'dateNeeded', _date_needed
    ));
end;
$$;

-- ======================================================== the public calls

create or replace function public.submit_report(id text, title text, description text,
  requestor_priority text, requestor_category text default null, category text default null,
  facility_id text default null, facility_name text default null,
  location_description text default null, asset_id text default null,
  latitude double precision default null, longitude double precision default null,
  photo_urls text[] default '{}', date_needed date default null)
returns void language sql security invoker set search_path = ''
as $$
  select app.submit_report(id, title, description, requestor_priority, requestor_category,
    category, facility_id, facility_name, location_description, asset_id, latitude,
    longitude, photo_urls, date_needed);
$$;

create or replace function public.record_diagnosis(work_order_id text, diagnosis text)
returns void language sql security invoker set search_path = ''
as $$ select app.record_diagnosis(work_order_id, diagnosis); $$;

create or replace function public.hold_work_order(work_order_id text, reason text)
returns void language sql security invoker set search_path = ''
as $$ select app.hold_work_order(work_order_id, reason); $$;

create or replace function public.resume_work_order(work_order_id text)
returns void language sql security invoker set search_path = ''
as $$ select app.resume_work_order(work_order_id); $$;

create or replace function public.issue_material(work_order_id text, inventory_item_id text,
  quantity double precision)
returns void language sql security invoker set search_path = ''
as $$ select app.issue_material(work_order_id, inventory_item_id, quantity); $$;

create or replace function public.return_unused_material(work_order_id text,
  inventory_item_id text, quantity double precision, note text default null)
returns void language sql security invoker set search_path = ''
as $$ select app.return_unused_material(work_order_id, inventory_item_id, quantity, note); $$;

create or replace function public.material_reconciliation(work_order_id text)
returns table (inventory_item_id text, item_name text, unit_of_measurement text,
  allocated double precision, issued double precision, used double precision,
  returned double precision)
language sql security invoker set search_path = ''
as $$ select * from app.material_reconciliation(work_order_id); $$;

create or replace function public.confirm_repair(report_id text, fixed boolean,
  reason text default null, photo_url text default null)
returns void language sql security invoker set search_path = ''
as $$ select app.confirm_repair(report_id, fixed, reason, photo_url); $$;

create or replace function public.reopen_for_rework(report_id text, note text default null)
returns void language sql security invoker set search_path = ''
as $$ select app.reopen_for_rework(report_id, note); $$;

revoke execute on function
  public.submit_report(text, text, text, text, text, text, text, text, text, text,
    double precision, double precision, text[], date),
  public.record_diagnosis(text, text),
  public.hold_work_order(text, text),
  public.resume_work_order(text),
  public.issue_material(text, text, double precision),
  public.return_unused_material(text, text, double precision, text),
  public.material_reconciliation(text),
  public.confirm_repair(text, boolean, text, text),
  public.reopen_for_rework(text, text)
from public, anon;
grant execute on function
  public.submit_report(text, text, text, text, text, text, text, text, text, text,
    double precision, double precision, text[], date),
  public.record_diagnosis(text, text),
  public.hold_work_order(text, text),
  public.resume_work_order(text),
  public.issue_material(text, text, double precision),
  public.return_unused_material(text, text, double precision, text),
  public.material_reconciliation(text),
  public.confirm_repair(text, boolean, text, text),
  public.reopen_for_rework(text, text)
to authenticated, service_role;

-- The implementations, to signed-in callers only (each checks who is
-- asking); the sweep is the scheduler's.
revoke execute on all functions in schema app from public, anon;
grant execute on function
  app.work_order_can_move(text, text),
  app.report_can_move(text, text),
  app.report_status_for(text),
  app.work_order_status_title(text),
  app.report_status_label(text),
  app.report_timeline_label(text),
  app.report_notice(text, text, text, text, text, text),
  app.set_work_order_status(text, text),
  app.move_work_order(text, text),
  app.may_act_on(public.work_orders),
  app.record_diagnosis(text, text),
  app.hold_work_order(text, text),
  app.resume_work_order(text),
  app.material_balance(text, text),
  app.issue_material(text, text, double precision),
  app.return_unused_material(text, text, double precision, text),
  app.material_reconciliation(text),
  app.submit_accomplishment(text, text, text, text[], jsonb),
  app.record_material_use(text, text, double precision),
  app.confirm_repair(text, boolean, text, text),
  app.reopen_for_rework(text, text),
  app.rate_service(text, integer, integer, integer, text),
  app.check_config(text, jsonb),
  app.check_config_before_confirmation(text, jsonb),
  app.submit_report(text, text, text, text, text, text, text, text, text, text,
    double precision, double precision, text[], date)
to authenticated, service_role;
grant execute on function app.sweep_confirmations() to service_role;

-- Hourly, where the database has pg_cron (the hosted project and the
-- local stack). The test database has not; the tests run the sweep.
-- pg_cron is normally there already (20261116015224_tool_requests
-- installed it), so the job is only scheduled: creating the extension
-- again sets off Supabase's own pg_cron grants, which fail with
-- "dependent privileges exist" (2026-12-07).
do $do$
begin
  if not exists (select 1 from pg_extension where extname = 'pg_cron') then
    if not exists (select 1 from pg_available_extensions where name = 'pg_cron') then
      return;
    end if;
    create extension pg_cron with schema pg_catalog;
    grant usage on schema cron to postgres;
    grant all privileges on all tables in schema cron to postgres;
  end if;
  perform cron.schedule('gsuhub-confirmations', '15 * * * *', 'select app.sweep_confirmations()');
end
$do$;
