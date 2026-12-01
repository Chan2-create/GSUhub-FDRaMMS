-- Who to ask for help with GSUhub (2026-12-02): a setting the administrator
-- fills in from Settings, shown in the console's footer, on its Help page,
-- and on the faculty app's Help page. Nothing is made up: until GSU gives
-- the details, every field is empty and the screens say so.
--
--   support_contact   office, phone, email: text, each optional, at most
--                     120 characters; an email, when given, has an @
--
-- Every signed-in, active person may read it (the existing app_config
-- policy); only an administrator may change it (app.update_config).

alter table public.app_config drop constraint if exists app_config_id_check;
alter table public.app_config add constraint app_config_id_check
  check (id in ('classification_rules', 'prioritization', 'duplicate_detection',
                'stuck_reports', 'support_contact'));

-- The checks so far, for the ids before this one, kept as they are.
alter function app.check_config(text, jsonb) rename to check_config_before_support;

create or replace function app.check_config(_id text, _data jsonb)
returns void
language plpgsql
stable
set search_path = ''
as $$
declare
  key text;
  value jsonb;
begin
  if _id = 'support_contact' then
    foreach key in array array['office', 'phone', 'email'] loop
      value := _data -> key;
      if value is null or jsonb_typeof(value) = 'null' then
        continue;
      end if;
      if jsonb_typeof(value) <> 'string' or length(value #>> '{}') > 120 then
        perform app.refuse('PT422', 'Each contact detail is text of at most 120 characters.');
      end if;
    end loop;
    if coalesce(_data ->> 'email', '') <> '' and position('@' in _data ->> 'email') = 0 then
      perform app.refuse('PT422', 'The email address needs an @.');
    end if;
    return;
  end if;
  perform app.check_config_before_support(_id, _data);
end;
$$;

insert into public.app_config (id, data, updated_at)
values ('support_contact', '{"office": "", "phone": "", "email": ""}'::jsonb, now())
on conflict (id) do nothing;

-- Only the function made here (see 20261201120000).
revoke execute on function app.check_config(text, jsonb) from public, anon;
grant execute on function app.check_config(text, jsonb) to authenticated, service_role;
