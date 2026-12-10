-- GSU puts work on hold, or resumes it, from the console (2026-12-10,
-- Chris's request): dropping a card on On hold asks why.
--
--   1. GSU may hold work before the technician has recorded a diagnosis:
--      the work can be waiting for access, or for parts, before anyone
--      has looked. A technician still records what they found first.
--   2. When someone other than the technician on the work holds or
--      resumes it, each assigned technician is told, so no one carries on
--      with work GSU has paused, or waits on work GSU has restarted.
--
-- Nothing else changes: only work in progress goes on hold, a hold takes
-- a reason of at most 500 characters, GSU and the requestor are told as
-- before.

-- Sets the reason, then moves the work: the move carries the reason to
-- each report's timeline and to its requestor.
create or replace function app.hold_work_order(_work_order_id text, _reason text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
  reason text := btrim(coalesce(_reason, ''));
  caller text;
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
  -- GSU may hold it before anyone has looked (2026-12-10).
  if work_order.diagnosis is null and not (select app.is_admin()) then
    perform app.refuse('PT409', 'Record the diagnosis first: what you found.');
  end if;

  update public.work_orders w set hold_reason = reason, held_at = now() where w.id = _work_order_id;
  perform app.move_work_order(_work_order_id, 'onHold');

  caller := coalesce((select app.caller_name()), 'Someone');
  perform app.notify_admins('workOnHold',
    left('On hold: ' || work_order.title, 120),
    left(caller || ' put ' || app.display_id(_work_order_id, 'WO')
      || ' (' || work_order.title || ') on hold: ' || reason, 1000),
    'work_orders', _work_order_id);
  -- The technicians on it, unless one of them put it on hold.
  perform app.notify(technician, 'workOnHold',
      left('On hold: ' || work_order.title, 120),
      left(caller || ' put ' || app.display_id(_work_order_id, 'WO')
        || ' (' || work_order.title || ') on hold. Stop the work until it is '
        || 'resumed. Reason: ' || reason, 1000),
      'work_orders', _work_order_id)
    from unnest(work_order.assigned_personnel_ids) as technician
    where technician is distinct from (select app.uid());
  perform app.audit('statusChanged', 'work_orders', _work_order_id,
    'Put on hold: ' || reason,
    jsonb_build_object('from', 'inProgress', 'to', 'onHold', 'reason', reason));
end;
$$;

create or replace function app.resume_work_order(_work_order_id text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  work_order public.work_orders;
  caller text;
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

  caller := coalesce((select app.caller_name()), 'Someone');
  perform app.notify_admins('workResumed',
    left('Resumed: ' || work_order.title, 120),
    left(caller || ' resumed ' || app.display_id(_work_order_id, 'WO')
      || ' (' || work_order.title || ').', 1000),
    'work_orders', _work_order_id);
  -- The technicians on it, unless one of them resumed it.
  perform app.notify(technician, 'workResumed',
      left('Resumed: ' || work_order.title, 120),
      left(caller || ' resumed ' || app.display_id(_work_order_id, 'WO')
        || ' (' || work_order.title || '). You can carry on with the work.', 1000),
      'work_orders', _work_order_id)
    from unnest(work_order.assigned_personnel_ids) as technician
    where technician is distinct from (select app.uid());
  perform app.audit('statusChanged', 'work_orders', _work_order_id, 'Resumed',
    jsonb_build_object('from', 'onHold', 'to', 'inProgress'));
end;
$$;
