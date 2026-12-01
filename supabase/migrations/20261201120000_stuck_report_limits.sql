-- How long a report may wait in one status before the console calls it
-- stuck (2026-12-01): a setting the administrator changes in Settings.
--
--   stuck_reports   pendingDays, underReviewDays, assignedDays: whole
--                   working days, 1 to 60 each
--
-- The console counts working days, skipping Saturdays, Sundays and the
-- holidays in Settings. A report is stuck when it has been Pending, or
-- Under Review with no change, or Assigned with the work not started, for
-- more than its limit; work In Progress is stuck once its schedule date
-- has passed. Nothing here changes a report: it is a warning only.

alter table public.app_config drop constraint if exists app_config_id_check;
alter table public.app_config add constraint app_config_id_check
  check (id in ('classification_rules', 'prioritization', 'duplicate_detection', 'stuck_reports'));

-- The earlier checks, for the earlier ids, kept as they are.
alter function app.check_config(text, jsonb) rename to check_config_before_stuck;

create or replace function app.check_config(_id text, _data jsonb)
returns void
language plpgsql
stable
set search_path = ''
as $$
declare
  key text;
  days double precision;
begin
  if _id = 'stuck_reports' then
    foreach key in array array['pendingDays', 'underReviewDays', 'assignedDays'] loop
      days := app.number_in(_data, array[key]);
      if days is null or days < 1 or days > 60 or days <> floor(days) then
        perform app.refuse('PT422', 'Each limit is a whole number of working days from 1 to 60.');
      end if;
    end loop;
    return;
  end if;
  perform app.check_config_before_stuck(_id, _data);
end;
$$;

insert into public.app_config (id, data, updated_at)
values ('stuck_reports', '{"pendingDays": 2, "underReviewDays": 2, "assignedDays": 3}'::jsonb, now())
on conflict (id) do nothing;

-- Only the function made here: a blanket grant would also reopen functions
-- earlier migrations keep from signed-in people (the scheduler's sweep).
revoke execute on function app.check_config(text, jsonb) from public, anon;
grant execute on function app.check_config(text, jsonb) to authenticated, service_role;
