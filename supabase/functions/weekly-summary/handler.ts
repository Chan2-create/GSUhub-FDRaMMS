// The weekly summary email for administrators (2026-12-02).
//
// Called once a day by a scheduled job (docs/weekly_summary.md). Each
// call: today's weekday in the Philippines; the administrators who asked
// for the summary on that day (public.weekly_summary_recipients); the
// week's figures (public.weekly_summary); one email each, with a link to
// the dashboard.
//
// SENDING IS NOT SWITCHED ON. GSU has not yet chosen an email service, so
// `sender` is null and the function reports who would have been sent what,
// sending nothing. When the service is chosen, write its EmailSender in
// senders.ts and return it from senderFromEnv; nothing else changes. The
// service's API key is a Supabase secret, never in this repository.
//
// Secrets (`supabase secrets set`, or supabase/functions/.env locally):
//
//   WEEKLY_SUMMARY_SECRET   what the scheduled job sends in the
//                           x-weekly-summary-secret header; anything else
//                           is refused
//   DASHBOARD_URL           the console's address, for the email's link
//   SUPABASE_URL            set by Supabase for every function
//   SUPABASE_SERVICE_ROLE_KEY
//                           set by Supabase for every function: the two
//                           database functions are for the service role
//   EMAIL_PROVIDER, EMAIL_API_KEY, EMAIL_FROM
//                           reserved for the email service, once chosen

export interface LowStockItem {
  name: string;
  quantity: number;
  unit: string;
  threshold: number;
}

export interface BuildingCount {
  building: string;
  open: number;
}

/// What public.weekly_summary returns.
export interface Summary {
  from: string;
  until: string;
  newReports: number;
  completed: number;
  overdue: number;
  stuck: number;
  lowStock: LowStockItem[];
  topBuildings: BuildingCount[];
}

export interface Recipient {
  user_id: string;
  full_name: string;
  email: string;
}

export interface EmailMessage {
  to: string;
  name: string;
  subject: string;
  text: string;
  html: string;
}

/// Sends one email, or throws.
export type EmailSender = (message: EmailMessage) => Promise<void>;

/// Calls a database function as the service role.
export type Rpc = <T>(fn: string, params: Record<string, unknown>) => Promise<T>;

export interface SummaryConfig {
  secret: string;
  dashboardUrl: string;
  timeZone: string;
  /// Null until an email service is chosen: nothing is sent.
  sender: EmailSender | null;
  rpc: Rpc;
  now: () => Date;
}

export const weekdays = [
  "sunday",
  "monday",
  "tuesday",
  "wednesday",
  "thursday",
  "friday",
  "saturday",
] as const;

/// The weekday it is at [date] in [timeZone]: "monday" … "sunday".
export function weekdayIn(date: Date, timeZone: string): string {
  return new Intl.DateTimeFormat("en-US", { weekday: "long", timeZone })
    .format(date)
    .toLowerCase();
}

function dayLabel(iso: string, timeZone: string): string {
  return new Intl.DateTimeFormat("en-US", {
    month: "short",
    day: "numeric",
    year: "numeric",
    timeZone,
  }).format(new Date(iso));
}

function escapeHtml(text: string): string {
  return text
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;")
    .replaceAll("'", "&#39;");
}

function plural(n: number, one: string, many = `${one}s`): string {
  return `${n} ${n === 1 ? one : many}`;
}

/// The email for [name], in plain text and HTML.
export function renderSummary(
  summary: Summary,
  name: string,
  dashboardUrl: string,
  timeZone = "Asia/Manila",
): { subject: string; text: string; html: string } {
  const period = `${dayLabel(summary.from, timeZone)} to ${
    dayLabel(summary.until, timeZone)
  }`;
  const subject = `GSUhub weekly summary, ${period}`;
  const figures: [string, string][] = [
    ["New reports", plural(summary.newReports, "report")],
    ["Completed work", plural(summary.completed, "work order")],
    ["Overdue work orders", plural(summary.overdue, "work order")],
    ["Stuck reports", plural(summary.stuck, "report")],
  ];
  const lowStock = summary.lowStock.map(
    (item) =>
      `${item.name}: ${item.quantity} ${item.unit} left (alert at ${item.threshold})`,
  );
  const buildings = summary.topBuildings.map(
    (b) => `${b.building}: ${plural(b.open, "open report")}`,
  );

  const text = [
    `Hello ${name},`,
    "",
    `Here is GSUhub's week, ${period}.`,
    "",
    ...figures.map(([label, value]) => `${label}: ${value}`),
    "",
    "Low on stock:",
    ...(lowStock.length ? lowStock.map((l) => `  - ${l}`) : ["  Nothing."]),
    "",
    "Most open reports:",
    ...(buildings.length ? buildings.map((b) => `  - ${b}`) : ["  None open."]),
    "",
    `Open the dashboard: ${dashboardUrl}`,
    "",
    "You get this because you turned on the weekly summary in GSUhub's " +
    "Settings. Turn it off there.",
  ].join("\n");

  const list = (items: string[], empty: string) =>
    items.length
      ? `<ul>${items.map((i) => `<li>${escapeHtml(i)}</li>`).join("")}</ul>`
      : `<p>${escapeHtml(empty)}</p>`;
  const html = [
    `<p>Hello ${escapeHtml(name)},</p>`,
    `<p>Here is GSUhub's week, ${escapeHtml(period)}.</p>`,
    '<table cellpadding="6" style="border-collapse:collapse">',
    ...figures.map(
      ([label, value]) =>
        `<tr><td>${escapeHtml(label)}</td><td><strong>${
          escapeHtml(value)
        }</strong></td></tr>`,
    ),
    "</table>",
    "<h3>Low on stock</h3>",
    list(lowStock, "Nothing."),
    "<h3>Most open reports</h3>",
    list(buildings, "None open."),
    `<p><a href="${escapeHtml(dashboardUrl)}">Open the dashboard</a></p>`,
    '<p style="color:#64748B;font-size:12px">You get this because you ' +
    "turned on the weekly summary in GSUhub's Settings. Turn it off there.</p>",
  ].join("\n");

  return { subject, text, html };
}

/// The same length every time, whatever matches: no timing hint.
function sameSecret(given: string, expected: string): boolean {
  if (!expected) return false;
  let diff = given.length ^ expected.length;
  for (let i = 0; i < expected.length; i++) {
    diff |= (given.charCodeAt(i) || 0) ^ expected.charCodeAt(i);
  }
  return diff === 0;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}

/// The request handler. A POST, with the secret; the body may name the
/// day ({"day": "friday"}) to test a schedule, or ask for a dry run
/// ({"dryRun": true}), which sends nothing.
export function createHandler(
  config: SummaryConfig,
): (request: Request) => Promise<Response> {
  return async (request) => {
    if (request.method !== "POST") {
      return json({ error: "POST only." }, 405);
    }
    const given = request.headers.get("x-weekly-summary-secret") ?? "";
    if (!sameSecret(given, config.secret)) {
      return json({ error: "Not allowed." }, 401);
    }
    let body: { day?: unknown; dryRun?: unknown } = {};
    try {
      const raw = await request.text();
      if (raw.trim()) body = JSON.parse(raw);
    } catch {
      return json({ error: "The request body is not JSON." }, 400);
    }
    const day = typeof body.day === "string"
      ? body.day.toLowerCase()
      : weekdayIn(config.now(), config.timeZone);
    if (!(weekdays as readonly string[]).includes(day)) {
      return json({ error: `There is no day called ${day}.` }, 400);
    }

    const recipients = await config.rpc<Recipient[]>(
      "weekly_summary_recipients",
      { day },
    );
    if (recipients.length === 0) {
      return json({ day, recipients: 0, sent: 0 });
    }
    const summary = await config.rpc<Summary>("weekly_summary", {
      until: config.now().toISOString(),
    });
    const messages = recipients.map((r) => ({
      to: r.email,
      name: r.full_name,
      ...renderSummary(summary, r.full_name, config.dashboardUrl, config.timeZone),
    }));

    if (config.sender === null || body.dryRun === true) {
      return json({
        day,
        recipients: messages.length,
        sent: 0,
        notSent: config.sender === null
          ? "No email service is set up yet: see docs/weekly_summary.md."
          : "Dry run: nothing sent.",
        subject: messages[0].subject,
        to: messages.map((m) => m.to),
      });
    }

    const failed: string[] = [];
    for (const message of messages) {
      try {
        await config.sender(message);
      } catch {
        failed.push(message.to);
      }
    }
    return json(
      {
        day,
        recipients: messages.length,
        sent: messages.length - failed.length,
        failed,
      },
      failed.length ? 207 : 200,
    );
  };
}

/// The email service from the secrets: none yet. When GSU chooses one,
/// add its sender (senders.ts) and return it here when EMAIL_PROVIDER
/// names it.
export function senderFromEnv(
  _env: (name: string) => string | undefined,
): EmailSender | null {
  return null;
}

/// The configuration from the function's secrets.
export function configFromEnv(
  env: (name: string) => string | undefined,
  fetchImpl: typeof fetch = fetch,
): SummaryConfig {
  const url = env("SUPABASE_URL") ?? "";
  const key = env("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const rpc: Rpc = async <T>(fn: string, params: Record<string, unknown>) => {
    const response = await fetchImpl(`${url}/rest/v1/rpc/${fn}`, {
      method: "POST",
      headers: {
        apikey: key,
        authorization: `Bearer ${key}`,
        "content-type": "application/json",
      },
      body: JSON.stringify(params),
    });
    if (!response.ok) {
      throw new Error(`${fn} failed: ${response.status}`);
    }
    return await response.json() as T;
  };
  return {
    secret: env("WEEKLY_SUMMARY_SECRET") ?? "",
    dashboardUrl: env("DASHBOARD_URL") ?? "",
    timeZone: "Asia/Manila",
    sender: senderFromEnv(env),
    rpc,
    now: () => new Date(),
  };
}
