-- No work for someone on leave (2026-12-19). Task Assignment and the
-- report's own page have not offered anyone on leave since 2026-12-16,
-- but the database still took the assignment: from an older console, a
-- page left open while the person went on leave, or a direct call. Now
-- it refuses it too, whichever way the work is given: a new work order
-- (assign_work_order) or a reassignment (reassign_work_order).
--
-- One trigger on work_orders rather than a check in each function, so
-- no way of giving work is missed. It looks only at the people a change
-- adds: someone who goes on leave while holding work keeps it, the work
-- can still move on, and it can be handed to someone else.
-- docs/architecture_decisions.md §77.

create or replace function app.refuse_work_for_someone_on_leave()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  away text;
begin
  select u.full_name into away
  from public.users u
  where u.id = any(new.assigned_personnel_ids)
    and u.availability = 'onLeave'
    and (tg_op = 'INSERT' or not (u.id = any(coalesce(old.assigned_personnel_ids, '{}'))))
  order by u.full_name
  limit 1;

  if away is not null then
    perform app.refuse('PT409', away || ' is on leave and cannot take work. '
      || 'Choose someone who is not on leave.');
  end if;
  return new;
end;
$$;

revoke execute on function app.refuse_work_for_someone_on_leave() from public, anon;

create trigger work_orders_no_work_on_leave
  before insert or update of assigned_personnel_ids on public.work_orders
  for each row execute function app.refuse_work_for_someone_on_leave();
