// Tests for supabase/functions/weekly-summary/handler.ts.
//
//   deno test --config supabase/functions/weekly-summary/deno.json \
//     supabase/functions/tests/weekly-summary.test.ts
//
// Offline: the database is replaced by canned answers.

import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1.0.13";
import {
  createHandler,
  type EmailMessage,
  type Recipient,
  renderSummary,
  type Summary,
  type SummaryConfig,
  weekdayIn,
} from "../weekly-summary/handler.ts";

const summary: Summary = {
  from: "2026-11-27T00:00:00Z",
  until: "2026-12-04T00:00:00Z",
  newReports: 12,
  completed: 1,
  overdue: 2,
  stuck: 3,
  lowStock: [{ name: "LED Bulbs", quantity: 2, unit: "units", threshold: 5 }],
  topBuildings: [{ building: "Science <Building>", open: 4 }],
};

const recipients: Recipient[] = [
  { user_id: "u-1", full_name: "Ramon Dela Cruz", email: "ramon@dorsu.example" },
];

function config(overrides: Partial<SummaryConfig> = {}): SummaryConfig {
  return {
    secret: "s3cret",
    dashboardUrl: "https://gsuhub.example/admin/dashboard",
    timeZone: "Asia/Manila",
    sender: null,
    // A Friday in Manila.
    now: () => new Date("2026-12-04T01:00:00Z"),
    rpc: <T>(fn: string, params: Record<string, unknown>) => {
      if (fn === "weekly_summary_recipients") {
        return Promise.resolve(
          (params.day === "friday" ? recipients : []) as T,
        );
      }
      return Promise.resolve(summary as T);
    },
    ...overrides,
  };
}

function post(body: unknown, secret = "s3cret"): Request {
  return new Request("http://localhost/weekly-summary", {
    method: "POST",
    headers: { "x-weekly-summary-secret": secret },
    body: JSON.stringify(body),
  });
}

Deno.test("the weekday is the Philippines'", () => {
  // 23:30 UTC on Thursday is 07:30 on Friday in Manila.
  assertEquals(
    weekdayIn(new Date("2026-12-03T23:30:00Z"), "Asia/Manila"),
    "friday",
  );
});

Deno.test("the email has the figures, the link, and escapes HTML", () => {
  const email = renderSummary(summary, "Ramon", "https://x.example/d");
  assertStringIncludes(email.subject, "GSUhub weekly summary");
  assertStringIncludes(email.text, "New reports: 12 reports");
  assertStringIncludes(email.text, "Completed work: 1 work order");
  assertStringIncludes(email.text, "LED Bulbs: 2 units left (alert at 5)");
  assertStringIncludes(email.text, "https://x.example/d");
  assertStringIncludes(email.html, "Science &lt;Building&gt;");
  assert(!email.html.includes("<Building>"));
});

Deno.test("refuses a call without the secret", async () => {
  const response = await createHandler(config())(post({}, "wrong"));
  assertEquals(response.status, 401);
});

Deno.test("with no email service, reports who would be sent what", async () => {
  const response = await createHandler(config())(post({}));
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.day, "friday");
  assertEquals(body.recipients, 1);
  assertEquals(body.sent, 0);
  assertEquals(body.to, ["ramon@dorsu.example"]);
  assertStringIncludes(body.notSent, "No email service");
});

Deno.test("sends one email each once a sender is set", async () => {
  const sent: EmailMessage[] = [];
  const response = await createHandler(
    config({ sender: (m) => Promise.resolve(void sent.push(m)) }),
  )(post({}));
  assertEquals((await response.json()).sent, 1);
  assertEquals(sent[0].to, "ramon@dorsu.example");
});

Deno.test("another day, nobody to send to", async () => {
  const body = await (await createHandler(config())(post({ day: "monday" })))
    .json();
  assertEquals(body.recipients, 0);
});
