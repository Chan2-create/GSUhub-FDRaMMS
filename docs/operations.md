# Operations: backups and error monitoring

Short instructions for keeping the live system safe once it is in use.
Nothing here is set up yet; each step is for whoever runs the system to
decide on and do. Commands run in PowerShell from the repo root.

---

## 1. Database backups (Supabase)

**What the plan gives you.** Open the Supabase dashboard → the project →
**Database → Backups**. Paid plans take a backup every day on their own
(the Pro plan keeps 7 days) and restore from that page in a few clicks.
The Free plan gives you no backup you can download or restore, so take
your own (step 1b).

**1a. On a paid plan:** check once that Backups lists a backup from the
last 24 hours. Before a risky change (a big migration, a data clean-up),
take a manual copy as in 1b anyway: a restore puts the *whole* database
back, losing everything since.

**1b. Your own daily copy (any plan).** The Supabase CLI writes the
database to SQL files. You need the database password (dashboard →
Project Settings → Database).

```powershell
npx supabase link --project-ref <project-ref>        # once
$day = Get-Date -Format yyyy-MM-dd
New-Item -ItemType Directory -Force "D:\gsuhub-backups\$day" | Out-Null
npx supabase db dump --linked -f "D:\gsuhub-backups\$day\schema.sql"
npx supabase db dump --linked --data-only -f "D:\gsuhub-backups\$day\data.sql"
npx supabase db dump --linked --role-only -f "D:\gsuhub-backups\$day\roles.sql"
```

To run it every day, save those lines as a `.ps1` script and add it to
Windows **Task Scheduler** (Daily, "Run whether user is logged on or
not"). Keep the folder off the project drive too: a USB drive or a cloud
folder. Delete copies older than about 30 days.

**Restoring a copy** (into a new, empty project, never over the live one
by accident):

```powershell
psql "<connection string of the target project>" -f roles.sql
psql "<connection string of the target project>" -f schema.sql
psql "<connection string of the target project>" -f data.sql
```

**Not in the database backup:** report and completion **photos** live in
Supabase Storage, and **accounts** live in Firebase Authentication. To
keep the photos, download the private `photos` bucket from the
dashboard (Storage) now and then. Firebase accounts can be exported with
`firebase auth:export accounts.json --project gsuhub-dorsu`.

---

## 2. Error monitoring for the web console

Today, an error in the console shows the person a friendly message and
writes the detail to the browser's developer console, where nobody sees
it. Two free, simple additions:

**2a. Know when the site is down.** Create a free monitor on
[UptimeRobot](https://uptimerobot.com) (HTTP(s), every 5 minutes) for the
console's Vercel address, with an e-mail alert. No code change.

**2b. Know when it breaks for someone.** [Sentry](https://sentry.io)'s
free plan collects errors from Flutter web:

1. Create a Sentry project of type **Flutter**; copy its **DSN**.
2. `flutter pub add sentry_flutter`
3. In `lib/main.dart`, start the app inside Sentry, reading the DSN
   from the build so it never sits in the code:

   ```dart
   const dsn = String.fromEnvironment('SENTRY_DSN');
   await SentryFlutter.init(
     (options) {
       options.dsn = dsn;            // empty: Sentry stays off
       options.sendDefaultPii = false; // no names or e-mails
       options.tracesSampleRate = 0;   // errors only
     },
     appRunner: () => runApp(/* the existing app */),
   );
   ```

4. Add `SENTRY_DSN` as a GitHub repository secret. In the deploy
   workflow's build step, add `SENTRY_DSN: ${{ secrets.SENTRY_DSN }}` to
   its `env:` and `"--dart-define=SENTRY_DSN=$env:SENTRY_DSN"` to the
   `flutter build web` line, next to the Supabase ones.
5. In Sentry, turn on an e-mail alert for new issues.

Debug builds and tests have no DSN, so they send nothing.

**Also worth a look now and then:** Supabase dashboard → **Logs** (failed
requests and database errors) and **Advisors** (security and performance
warnings).

---

## 3. Smaller photo downloads (optional, paid)

The console now *decodes* each photo at the size it is drawn
(`PhotoThumbnail`), which keeps memory low, but the browser still
downloads the original file. Supabase can serve resized copies
(**Storage → Image transformations**), which is a paid-plan feature. If
the project moves to a paid plan, the signed photo links can ask for a
resized copy: `createSignedUrl(path, expiry, transform:
TransformOptions(width: 320))` in `supabase_storage_service.dart`, for
thumbnails only.
