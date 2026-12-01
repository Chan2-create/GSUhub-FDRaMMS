// weekly-summary: the administrators' weekly summary email. See handler.ts.
//
//   POST /functions/v1/weekly-summary
//   Authorization: Bearer <the project's anon key>
//   x-weekly-summary-secret: <WEEKLY_SUMMARY_SECRET>
//   {}                    today's recipients
//   {"day": "friday"}     a given weekday's, to test a schedule
//   {"dryRun": true}      nothing sent
//
// Called once a day by a pg_cron job: docs/weekly_summary.md.

import "@supabase/functions-js/edge-runtime.d.ts";
import { configFromEnv, createHandler } from "./handler.ts";

Deno.serve(createHandler(configFromEnv((name) => Deno.env.get(name))));
