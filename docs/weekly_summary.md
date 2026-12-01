# Weekly summary email: setup

Administrators can ask for a weekly summary email in **Settings → Weekly
summary**: the week's new reports, completed and overdue work orders,
stuck reports, low-stock materials and the buildings with the most open
reports, with a link to the dashboard. Each chooses for themselves, and
the day.

**Everything is built except the sending.** GSU has not chosen an email
service yet, so the Edge Function works out who would get what and stops
there. The Settings tab says so. This page lists what is left.

| Part | Where | State |
|---|---|---|
| The setting, per administrator | `admin_preferences.weeklySummary` (`{enabled, day}`), Settings → Weekly summary | Done |
| The week's figures | `app.weekly_summary` in [`20261202120000_weekly_summary.sql`](../supabase/migrations/20261202120000_weekly_summary.sql), tested in `supabase/tests/weekly_summary.test.sql` | Done |
| Who gets it today | `app.weekly_summary_recipients(day)` (service role only) | Done |
| Building and addressing the email | [`supabase/functions/weekly-summary/handler.ts`](../supabase/functions/weekly-summary/handler.ts) | Done, tested |
| **Sending it** | `senderFromEnv` in the same file returns `null` | **Waiting for the email service** |
| The daily schedule | pg_cron job, step 4 below | Not set up |

---

## Questions to answer first

1. **Which email service?** Resend, SendGrid, or a Gmail account over SMTP.
   Resend and SendGrid have free plans enough for a few administrators
   once a week, and need GSU's domain (or a verified sender address).
   Gmail SMTP needs an app password on a dedicated account, and Google
   limits how much it sends.
2. **Which address does it come from?** For example
   `gsuhub@dorsu.edu.ph`. The service has to be allowed to send as it.
3. **Who keeps the API key?** It goes in as a Supabase secret (step 2),
   never in the code or the repository. Whoever sets it needs access to
   the Supabase project.

---

## Steps once answered

All commands run in PowerShell from the repo root.

**1. Write the sender.** In `supabase/functions/weekly-summary/handler.ts`,
make `senderFromEnv` return an `EmailSender` for the chosen service when
`EMAIL_PROVIDER` names it. An `EmailSender` takes `{to, name, subject,
text, html}` and sends it, or throws. For Resend, for example, it is one
`fetch` to `https://api.resend.com/emails` with
`Authorization: Bearer <EMAIL_API_KEY>` and a JSON body of `from`, `to`,
`subject`, `html` and `text`. Add a test beside the others in
`supabase/functions/tests/weekly-summary.test.ts`.

**2. Set the secrets** (none of these go in the repository):

```powershell
npx supabase secrets set WEEKLY_SUMMARY_SECRET=<a long random string>
npx supabase secrets set DASHBOARD_URL=https://<the console's address>/admin/dashboard
npx supabase secrets set EMAIL_PROVIDER=resend EMAIL_API_KEY=<the key> EMAIL_FROM=gsuhub@dorsu.edu.ph
```

**3. Deploy the database part and the function:**

```powershell
npx supabase db push
npx supabase functions deploy weekly-summary
```

Try it without sending (`dryRun`), then for a given day:

```powershell
$headers = @{ Authorization = "Bearer <anon key>"; "x-weekly-summary-secret" = "<WEEKLY_SUMMARY_SECRET>" }
Invoke-RestMethod -Method Post -Uri "https://<project-ref>.supabase.co/functions/v1/weekly-summary" -Headers $headers -Body '{"dryRun": true}' -ContentType "application/json"
Invoke-RestMethod -Method Post -Uri "https://<project-ref>.supabase.co/functions/v1/weekly-summary" -Headers $headers -Body '{"day": "monday"}' -ContentType "application/json"
```

**4. Schedule it** every morning at 7:00 in the Philippines (23:00 UTC
the day before). In the Supabase dashboard → SQL Editor, store the two
values the job needs in Vault, then the job:

```sql
select vault.create_secret('https://<project-ref>.supabase.co', 'project_url');
select vault.create_secret('<anon key>', 'anon_key');
select vault.create_secret('<WEEKLY_SUMMARY_SECRET>', 'weekly_summary_secret');

create extension if not exists pg_net;
select cron.schedule(
  'gsuhub-weekly-summary',
  '0 23 * * *',
  $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url')
           || '/functions/v1/weekly-summary',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'anon_key'),
      'x-weekly-summary-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'weekly_summary_secret')
    ),
    body := '{}'::jsonb
  );
  $$
);
```

The function sends each administrator their summary on the weekday they
chose, so one daily job covers every choice. To stop it:
`select cron.unschedule('gsuhub-weekly-summary');`

**5. Update the Settings tab.** Remove the "Emails are not being sent yet"
notice in `weekly_summary_settings_section.dart` once the first email
has arrived.
