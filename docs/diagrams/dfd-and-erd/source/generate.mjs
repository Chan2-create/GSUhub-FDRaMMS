#!/usr/bin/env node
// Draws the three diagrams GSUhub submits: the data flow diagram at Level 0
// (the context diagram) and Level 1 (the nine processes and their data
// stores), and the entity relationship diagram of the database.
//
//   node docs/diagrams/dfd-and-erd/source/generate.mjs          the SVGs, here
//   node docs/diagrams/dfd-and-erd/source/generate.mjs --png    and the PNGs, one folder up
//
// The DFDs are laid out by hand below, in Gane-Sarson notation like the
// 2026-10-08 set. The ERD is drawn from schema.json, which
// tool/sql_tests/dump_schema.mjs writes from the migrations; its boxes are
// placed by hand and its lines are routed on a grid. The PNGs are
// screenshots of the SVGs by Microsoft Edge, headless.

import { existsSync, mkdtempSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { execFileSync } from 'node:child_process';

const SRC = dirname(fileURLToPath(import.meta.url));
const OUT = resolve(SRC, '..');
const ROOT = resolve(SRC, '..', '..', '..', '..');

const INK = '#1d1d1f';
const LINE = '#2c2c2c';
const MUTED = '#55565a';
const FONT = 'Arial, Helvetica, sans-serif';
const SYSTEM = 'Facility Damage Reporting and Maintenance Management System';

// ------------------------------------------------------------------ text

// Rough Arial advance widths, in ems: enough to wrap text and size boxes.
const NARROW = new Set([...'il.,:;|!\'`']);
const SLIM = new Set([...'fjtrI()[]/ -']);
const WIDE = new Set([...'mwMW@%']);
function charWidth(ch) {
  if (ch === ' ') return 0.278;
  if (NARROW.has(ch)) return 0.24;
  if (SLIM.has(ch)) return 0.33;
  if (WIDE.has(ch)) return 0.86;
  if (/[0-9]/.test(ch)) return 0.556;
  if (/[A-Z]/.test(ch)) return 0.68;
  if (ch === '_') return 0.556;
  if (ch === '→' || ch === '—') return 1.0;
  return 0.53;
}
function tw(text, size, bold = false) {
  let em = 0;
  for (const ch of text) em += charWidth(ch);
  return em * size * (bold ? 1.07 : 1);
}
function wrap(text, size, maxW, bold = false) {
  const lines = [];
  let current = '';
  for (const word of text.split(' ')) {
    const next = current ? `${current} ${word}` : word;
    if (current && tw(next, size, bold) > maxW) {
      lines.push(current);
      current = word;
    } else {
      current = next;
    }
  }
  if (current) lines.push(current);
  return lines;
}

// ------------------------------------------------------------------- svg

const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const r2 = (v) => Math.round(v * 100) / 100;

function rect(x, y, w, h, { fill = '#fff', stroke = INK, sw = 1.5, rx = 0 } = {}) {
  return `<rect x="${r2(x)}" y="${r2(y)}" width="${r2(w)}" height="${r2(h)}"${rx ? ` rx="${rx}"` : ''} fill="${fill}" stroke="${stroke}" stroke-width="${stroke === 'none' ? 0 : sw}"/>`;
}
function line(x1, y1, x2, y2, { stroke = LINE, sw = 1.3, dash } = {}) {
  return `<line x1="${r2(x1)}" y1="${r2(y1)}" x2="${r2(x2)}" y2="${r2(y2)}" stroke="${stroke}" stroke-width="${sw}"${dash ? ` stroke-dasharray="${dash}"` : ''}/>`;
}
function txt(x, y, s, { size = 12, bold = false, italic = false, anchor = 'middle', fill = INK } = {}) {
  return `<text x="${r2(x)}" y="${r2(y)}" font-family="${FONT}" font-size="${size}"${bold ? ' font-weight="bold"' : ''}${italic ? ' font-style="italic"' : ''} text-anchor="${anchor}" fill="${fill}">${esc(s)}</text>`;
}
// Lines of text centred on cy; x is the anchor. A line is a string or
// {t, bold}. With bg, a white panel sits behind, to break a flow line.
function block(lines, x, cy, { size = 12, lh = size + 3, bold = false, anchor = 'middle', fill = INK, bg = false } = {}) {
  const items = lines.map((l) => (typeof l === 'string' ? { t: l, bold } : l));
  const h = items.length * lh;
  let out = '';
  if (bg) {
    const w = Math.max(...items.map((l) => tw(l.t, size, l.bold))) + 10;
    const left = anchor === 'middle' ? x - w / 2 : anchor === 'end' ? x - w + 5 : x - 5;
    out += rect(left, cy - h / 2 - 1, w, h + 2, { fill: '#fff', stroke: 'none' });
  }
  items.forEach((l, i) => {
    out += txt(x, cy - h / 2 + lh * (i + 0.5) + size * 0.35, l.t, { size, bold: l.bold, anchor, fill });
  });
  return out;
}
function arrow(points, { dash } = {}) {
  const d = points.map((p) => `${r2(p[0])},${r2(p[1])}`).join(' ');
  return `<polyline points="${d}" fill="none" stroke="${LINE}" stroke-width="1.3"${dash ? ` stroke-dasharray="${dash}"` : ''} marker-end="url(#arrow)"/>`;
}
function svgDoc(w, h, body) {
  return `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">
<defs><marker id="arrow" viewBox="0 0 10 10" refX="9.5" refY="5" markerWidth="9" markerHeight="9" orient="auto-start-reverse"><path d="M0,1 L10,5 L0,9 z" fill="${LINE}"/></marker></defs>
<rect x="0" y="0" width="${w}" height="${h}" fill="#ffffff"/>
${body}
</svg>
`;
}
function title(x, y, heading, sub) {
  return txt(x, y, heading, { size: 19, bold: true, anchor: 'start' }) +
    txt(x, y + 22, sub, { size: 12.5, anchor: 'start', fill: MUTED });
}
function noteBox(x, y, w, heading, lines, { size = 11.5 } = {}) {
  const h = 30 + lines.length * (size + 5) + 8;
  let s = rect(x, y, w, h, { fill: '#FAFAF7', stroke: '#B9B9B4', sw: 1, rx: 6 });
  s += txt(x + 12, y + 20, heading, { size: 12.5, bold: true, anchor: 'start' });
  lines.forEach((l, i) => {
    s += txt(x + 12, y + 40 + i * (size + 5), l, { size, anchor: 'start' });
  });
  return { svg: s, h };
}

// ---------------------------------------------------------- DFD shapes

function entity(x, y, w, h, lines, repeated = false) {
  let s = rect(x + 4, y + 4, w, h, { fill: '#B5B5B5', stroke: 'none' });
  s += rect(x, y, w, h, { fill: '#F0F0F0', sw: 1.6 });
  if (repeated) s += line(x + w - 16, y + h, x + w, y + h - 16, { stroke: INK, sw: 1.2 });
  s += block(lines, x + w / 2, y + h / 2, { size: 13, bold: true });
  return s;
}
function processBox(x, y, w, h, id, lines) {
  const hh = 24;
  let s = rect(x, y, w, h, { rx: 10, sw: 1.6 });
  s += `<path d="M${x},${y + hh} L${x},${y + 10} Q${x},${y} ${x + 10},${y} L${x + w - 10},${y} Q${x + w},${y} ${x + w},${y + 10} L${x + w},${y + hh} Z" fill="#DCE6F4" stroke="${INK}" stroke-width="1.6"/>`;
  s += txt(x + w / 2, y + hh / 2 + 4.5, id, { size: 13, bold: true });
  s += block(lines, x + w / 2, y + hh + (h - hh) / 2, { size: 13.5, lh: 17 });
  return s;
}
function store(x, y, w, h, id, name, repeated = false) {
  const idw = 42;
  let s = rect(x, y, idw, h, { fill: '#EDEDED', sw: 1.4 });
  if (repeated) s += line(x + 5, y, x + 5, y + h, { stroke: INK, sw: 1.2 });
  s += line(x, y, x + w, y, { stroke: INK, sw: 1.4 }) + line(x, y + h, x + w, y + h, { stroke: INK, sw: 1.4 });
  s += txt(x + idw / 2 + (repeated ? 2.5 : 0), y + h / 2 + 4.5, id, { size: 12.5, bold: true });
  s += block(wrap(name, 12.5, w - idw - 16), x + idw + 9, y + h / 2, { size: 12.5, lh: 15, anchor: 'start' });
  return s;
}

// --------------------------------------------------------- DFD Level 0

function dfdLevel0() {
  const W = 1500;
  const H = 990;
  const P = { x: 600, y: 400, w: 300, h: 170 };
  const cy = P.y + P.h / 2;
  const fac = { x: 40, y: cy - 40, w: 200, h: 80 };
  const adm = { x: 1260, y: cy - 40, w: 200, h: 80 };
  const osm = { x: 650, y: 120, w: 200, h: 70 };
  const per = { x: 650, y: 870, w: 200, h: 70 };
  const yIn = cy - 10;
  const yOut = cy + 10;
  let s = title(40, 44, 'GSUhub: Data Flow Diagram, Level 0 (Context Diagram)', `${SYSTEM} · Davao Oriental State University`);

  s += processBox(P.x, P.y, P.w, P.h, '0', [{ t: 'GSUhub', bold: true }, 'Facility Damage Reporting and', 'Maintenance Management System']);
  s += entity(fac.x, fac.y, fac.w, fac.h, ['Faculty / Staff', '(Requestor)']);
  s += entity(adm.x, adm.y, adm.w, adm.h, ['GSU', 'Administrator']);
  s += entity(osm.x, osm.y, osm.w, osm.h, ['OpenStreetMap', 'Tile Server']);
  s += entity(per.x, per.y, per.w, per.h, ['GSU Maintenance', 'Personnel']);

  const side = (edge, px, input, output) => {
    const mid = (edge + px) / 2;
    const maxW = Math.abs(px - edge) - 28;
    const a = wrap(input, 12.5, maxW);
    const b = wrap(output, 12.5, maxW);
    return arrow([[edge, yIn], [px, yIn]]) + arrow([[px, yOut], [edge, yOut]]) +
      block(a, mid, yIn - 8 - (a.length * 15.5) / 2, { size: 12.5 }) +
      block(b, mid, yOut + 9 + (b.length * 15.5) / 2, { size: 12.5 });
  };
  s += side(
    fac.x + fac.w, P.x,
    'sign-up and sign-in details; damage report: description, photos, building and room, QR code, geo-tag, perceived urgency; report selection, search and filter; read status; service ratings and comments',
    'account status; submission acknowledgment; report list and status timeline; notifications; work summary; rating confirmation',
  );
  s += side(
    adm.x, P.x + P.w,
    'sign-in details; account approvals and changes; review decision: damage category, priority ratings, official priority, duplicate handling; work-order assignment, tasks, sign-off decision; materials, deliveries, stock counts, material-request decisions; tool records, check-out and check-in requests; room and equipment records; classification and priority settings; date range and export request',
    'report queue with suggested category, priority score and duplicate flags; work-order board; accomplishment reports; stock levels and low-stock alerts; tool status and transaction history; notifications; dashboard, analytics, map view, exported file; audit log',
  );

  // OpenStreetMap, above
  s += arrow([[735, P.y], [735, osm.y + osm.h]]) + arrow([[765, osm.y + osm.h], [765, P.y]]);
  const topMid = (osm.y + osm.h + P.y) / 2;
  s += block(['map tile requests'], 722, topMid, { size: 12.5, anchor: 'end' });
  s += block(['map tiles'], 778, topMid, { size: 12.5, anchor: 'start' });

  // Maintenance personnel, below
  s += arrow([[735, per.y], [735, P.y + P.h]]) + arrow([[765, P.y + P.h], [765, per.y]]);
  const botMid = (P.y + P.h + per.y) / 2;
  s += block(
    wrap('sign-in details; work start, task updates and proof photos; materials used (QR scan); material requests; tool QR scans: borrow, confirm check-out, return, condition; accomplishment report: notes and photos', 12.5, 290),
    722, botMid, { size: 12.5, anchor: 'end' },
  );
  s += block(
    wrap('assigned work orders and daily tasks; notifications; material and tool details; material-request decisions; tool check-out and return requests; sign-off or rework notice', 12.5, 290),
    778, botMid, { size: 12.5, anchor: 'start' },
  );

  s += noteBox(40, 850, 380, 'Notation (Gane-Sarson)', [
    'Rounded box: process (0 = the whole system)',
    'Shaded box: external entity',
    'Arrow: data flow, labelled with its data',
  ]).svg;
  return { name: 'gsuhub-dfd-level0', w: W, h: H, svg: svgDoc(W, H, s) };
}

// --------------------------------------------------------- DFD Level 1

const G1 = { W: 1780, XE: 20, WE: 170, XPL: 370, WP: 200, XS: 775, WS: 230, XPR: 1210, XER: 1590, SLOT: 60, SH: 40, TOP: 14 };

const FACULTY = { key: 'faculty', name: ['Faculty / Staff', '(Requestor)'] };
const ADMIN = { key: 'admin', name: ['GSU', 'Administrator'] };
const PERSONNEL = { key: 'personnel', name: ['GSU Maintenance', 'Personnel'] };
const OSM = { key: 'osm', name: ['OpenStreetMap', 'Tile Server'] };

const STORES = {
  D1: ['User Accounts', 'users'],
  D2: ['Facilities and Equipment', 'facilities, assets'],
  D3: ['Damage Reports', 'damage_reports, report_status_history'],
  D4: ['Work Orders and Tasks', 'work_orders, tasks'],
  D5: ['Accomplishment Reports', 'accomplishment_reports'],
  D6: ['Inventory and Stock Ledger', 'inventory_items, inventory_transactions, work_order_materials_used, work_order_materials_allocated'],
  D7: ['Material Requests', 'material_requests'],
  D8: ['Tools, Loans and Tool Requests', 'tools, tool_loans, tool_requests'],
  D9: ['Service Feedback', 'feedback'],
  D10: ['Notifications', 'notifications'],
  D11: ['Audit Logs', 'audit_logs'],
  D12: ['Photo Storage', 'the photos bucket (Supabase Storage)'],
  D13: ['System Settings', 'app_config'],
};

// in = into the store, out = out of it. L is the left process's side.
const LEVEL1 = [
  {
    minH: 300,
    left: {
      id: '1.0', name: ['Manage Users', 'and Access'],
      side: [
        { ...FACULTY, cy: 78, in: 'sign-up details, sign-in details, password reset request', out: 'sign-up confirmation, sign-in result, account status' },
        { ...PERSONNEL, cy: 226, in: 'sign-in details, password reset request', out: 'sign-in result, set-password email' },
      ],
    },
    right: {
      side: [
        { ...ADMIN, cy: 236, px: 570, labelX: 1300, maxW: 420, in: 'sign-in details, account approvals, role and status changes, new personnel accounts', out: 'sign-in result, account and personnel lists, pending sign-ups' },
      ],
    },
    stores: [
      { id: 'D1', L: [['in', 'account changes'], ['out', 'account records']] },
      { id: 'D10', L: [['in', 'sign-up notice']] },
      { id: 'D11', L: [['in', 'audit entry']] },
    ],
  },
  {
    minH: 350,
    left: {
      id: '2.0', name: ['Submit Damage', 'Report'],
      side: [
        { ...OSM, cy: 44, in: 'map tiles', out: 'map tile requests' },
        { ...FACULTY, cy: 190, in: 'damage report: description, photos, building and room, QR code, geo-tag, perceived urgency', out: 'room list, QR match, suggested category, submission acknowledgment' },
        { store: 'D2', cy: 316, label: ['room and equipment', 'records'] },
      ],
    },
    right: {
      id: '3.0', name: ['Classify, Prioritize', 'and Review', 'Reports'],
      side: [
        { ...ADMIN, cy: 178, in: 'report selection; damage category; severity, safety, frequency and location ratings; official priority; approve or reject; merge or dismiss duplicates; keyword and weight settings', out: 'report queue, report details and photos, suggested category, priority score, recommended priority, duplicate flags' },
      ],
    },
    stores: [
      { id: 'D12', L: [['in', 'photo files']], R: [['out', 'photo evidence']] },
      { id: 'D3', L: [['in', 'new report, suggested category']], R: [['out', 'report records, history'], ['in', 'category, priority, status']] },
      { id: 'D13', L: [['out', 'classification keywords']], R: [['out', 'weights, duplicate rules'], ['in', 'updated settings']] },
      { id: 'D10', L: [['in', 'acknowledgment, admin notice']], R: [['in', 'review and status notices']] },
      { id: 'D11', L: [['in', 'audit entry']], R: [['in', 'audit entry']] },
    ],
  },
  {
    left: {
      id: '5.0', name: ['Perform', 'Maintenance', 'Work'],
      side: [
        { ...PERSONNEL, cy: 250, in: 'work start, task updates, proof photos, completion notes and photos, materials used', out: 'assigned work orders, daily tasks, work details, rework notes, notifications' },
      ],
    },
    right: {
      id: '4.0', name: ['Manage Work', 'Orders'],
      side: [
        { ...ADMIN, cy: 250, in: 'approved report, technician, tasks, schedule, reassignment, sign-off or rework decision', out: 'assignment queue, available personnel and workload, work-order board, accomplishment reports' },
      ],
    },
    stores: [
      { id: 'D3', L: [['in', 'in-progress status']], R: [['out', 'approved reports'], ['in', 'report status']] },
      { id: 'D1', R: [['out', 'personnel, workload']] },
      { id: 'D4', L: [['out', 'assigned work and tasks'], ['in', 'work start, task progress']], R: [['in', 'work orders, tasks, assignment'], ['out', 'work-order board']] },
      { id: 'D12', L: [['in', 'proof and completion photos']], R: [['out', 'photo evidence']] },
      { id: 'D5', L: [['in', 'accomplishment report']], R: [['out', 'report for sign-off'], ['in', 'sign-off or rework']] },
      { id: 'D6', L: [['in', 'materials deducted']] },
      { id: 'D10', L: [['in', 'work-started, review notices'], ['out', 'notifications']], R: [['in', 'assignment, sign-off notices']] },
      { id: 'D11', L: [['in', 'audit entry']], R: [['in', 'audit entry']] },
    ],
  },
  {
    left: {
      id: '6.0', name: ['Record Materials', 'and Tools Used'],
      side: [
        { ...PERSONNEL, cy: 190, in: 'material QR scan and quantity used; material request; tool QR scan to borrow, confirm a check-out or return; tool condition', out: 'material and tool details, request decisions, check-out and return requests, due and overdue reminders' },
      ],
    },
    right: {
      id: '7.0', name: ['Manage Inventory,', 'Tools and', 'Facilities'],
      side: [
        { ...ADMIN, cy: 190, in: 'material records, deliveries, stock counts; request decisions; tool records, check-out and check-in requests, cancellations; room and equipment records', out: 'stock levels, low-stock alerts, pending material requests, tool status, pending and overdue returns, transaction history, QR labels' },
      ],
    },
    stores: [
      { id: 'D6', L: [['out', 'material details'], ['in', 'materials used']], R: [['in', 'materials, deliveries, counts'], ['out', 'stock levels, low stock']] },
      { id: 'D7', L: [['in', 'material request'], ['out', 'request status']], R: [['out', 'pending requests'], ['in', 'approve or decline']] },
      { id: 'D8', L: [['out', 'tool details, pending requests'], ['in', 'scan confirmation, condition']], R: [['in', 'tools, check-out, check-in'], ['out', 'tool status, history']] },
      { id: 'D2', R: [['in', 'rooms, equipment, QR codes']] },
      { id: 'D10', L: [['in', 'confirmation notices']], R: [['in', 'request and alert notices']] },
      { id: 'D11', L: [['in', 'audit entry']], R: [['in', 'audit entry']] },
    ],
  },
  {
    left: {
      id: '8.0', name: ['Track Reports', 'and Rate', 'Service'],
      side: [
        { ...FACULTY, cy: 190, in: 'report selection, search and filter, read status; ratings for response time, service quality and satisfaction; comments', out: 'report list, status timeline, notifications, work summary, rating confirmation' },
      ],
    },
    right: {
      id: '9.0', name: ['Monitor', 'Operations and', 'Generate Reports'],
      side: [
        { ...ADMIN, cy: 118, in: 'date range, filters, export request', out: 'dashboard, analytics, map view, notifications, audit log, CSV file' },
        { ...OSM, cy: 318, in: 'map tiles', out: 'map tile requests' },
      ],
    },
    stores: [
      { id: 'D3', L: [['out', 'own reports, status timeline'], ['in', 'closed status']], R: [['out', 'report data']] },
      { id: 'D10', L: [['out', 'notifications'], ['in', 'read status']], R: [['out', 'admin notices']] },
      { id: 'D9', L: [['in', 'service rating']], R: [['out', 'ratings']] },
      { id: 'D4', L: [['out', 'work summary']], R: [['out', 'work-order data']] },
      { id: 'D6', R: [['out', 'stock and usage data']] },
      { id: 'D11', L: [['in', 'audit entry']], R: [['out', 'activity log']] },
    ],
  },
];

function rowHeight(spec) {
  return Math.max(spec.minH ?? 0, G1.TOP + spec.stores.length * G1.SLOT + 6);
}

// The flows between a process and a store, across the gap xa..xb.
function storeFlows(flows, sy, xa, xb, storeAtRight) {
  const ys = flows.length === 1 ? [sy + G1.SH / 2] : [sy + 10, sy + 30];
  const mid = (xa + xb) / 2;
  let s = '';
  flows.forEach(([dir, label], i) => {
    const toStore = dir === 'in';
    const from = storeAtRight === toStore ? xa : xb;
    const to = storeAtRight === toStore ? xb : xa;
    s += arrow([[from, ys[i]], [to, ys[i]]]);
    s += block([label], mid, i === 0 ? ys[i] : ys[i] + 12, { size: 12, bg: true });
  });
  return s;
}

function sideItem(item, y, left, repeated) {
  const cy = y + item.cy;
  const ex = left ? G1.XE : G1.XER;
  const px = item.px ?? (left ? G1.XPL : G1.XPR + G1.WP);
  if (item.store) {
    const w = G1.WE + 16;
    return store(ex, cy - 20, w, 40, item.store, STORES[item.store][0], repeated(item.store)) +
      arrow([[ex + w, cy], [px, cy]]) +
      block(item.label, (ex + w + px) / 2, cy, { size: 12, bg: true });
  }
  const edge = left ? ex + G1.WE : ex;
  const mid = item.labelX ?? (edge + px) / 2;
  const maxW = item.maxW ?? Math.abs(px - edge) - 22;
  const a = wrap(item.in, 12, maxW);
  const b = wrap(item.out, 12, maxW);
  return entity(ex, cy - 36, G1.WE, 72, item.name, repeated(item.key)) +
    arrow([[edge, cy - 10], [px, cy - 10]]) +
    arrow([[px, cy + 10], [edge, cy + 10]]) +
    block(a, mid, cy - 10 - 7 - (a.length * 15) / 2, { size: 12, bg: true }) +
    block(b, mid, cy + 10 + 8 + (b.length * 15) / 2, { size: 12, bg: true });
}

function dfdLevel1() {
  // An entity or store drawn more than once carries the repeat mark.
  const seen = {};
  const count = (key) => { seen[key] = (seen[key] ?? 0) + 1; };
  for (const row of LEVEL1) {
    row.stores.forEach((st) => count(st.id));
    for (const half of [row.left, row.right]) {
      for (const item of half?.side ?? []) count(item.store ?? item.key);
    }
  }
  const repeated = (key) => seen[key] > 1;

  let s = title(20, 40, 'GSUhub: Data Flow Diagram, Level 1', `${SYSTEM} · the nine processes inside process 0 and the data they keep`);
  let y = 92;
  for (const row of LEVEL1) {
    const h = rowHeight(row);
    if (row.left?.id) s += processBox(G1.XPL, y, G1.WP, h, row.left.id, row.left.name);
    if (row.right?.id) s += processBox(G1.XPR, y, G1.WP, h, row.right.id, row.right.name);
    row.stores.forEach((st, i) => {
      const sy = y + G1.TOP + i * G1.SLOT;
      s += store(G1.XS, sy, G1.WS, G1.SH, st.id, STORES[st.id][0], repeated(st.id));
      s += storeFlows(st.L ?? [], sy, G1.XPL + G1.WP, G1.XS, true);
      s += storeFlows(st.R ?? [], sy, G1.XS + G1.WS, G1.XPR, false);
    });
    for (const item of row.left?.side ?? []) s += sideItem(item, y, true, repeated);
    for (const item of row.right?.side ?? []) s += sideItem(item, y, false, repeated);
    y += h + 58;
  }

  const notation = noteBox(20, y - 10, 500, 'Notation (Gane-Sarson)', [
    'Rounded box: process, numbered 1.0 to 9.0',
    'Shaded box: external entity. A slash in its corner: drawn more than once',
    'Open box: data store. A second line in its ID box: drawn more than once',
    'Arrow: data flow, labelled with its data',
    'Entities and stores are repeated to keep the flows short.',
  ]);
  s += notation.svg;
  const keyLines = Object.entries(STORES).map(([id, [name, tables]]) => `${id}  ${name}: ${tables}`);
  const key = noteBox(550, y - 10, 1210, 'Data stores and the database tables behind them (see the ERD)', keyLines);
  s += key.svg;
  const H = Math.ceil(y - 10 + Math.max(notation.h, key.h) + 24);
  return { name: 'gsuhub-dfd-level1', w: G1.W, h: H, svg: svgDoc(G1.W, H, s) };
}

// ------------------------------------------------------------------ ERD

const GRID = 8;
const snap = (v) => Math.ceil(v / GRID) * GRID;
const ERD_ROW = 16;
const ERD_HEAD = 28;
const ERD_TAG = 50;

// References the database functions keep without a foreign-key constraint:
// arrays, history columns that must outlive what they name, and JSON.
const LOGICAL = {
  'report_status_history.changed_by': 'users',
  'work_orders.assigned_personnel_ids': 'users',
  'work_orders.report_ids': 'damage_reports',
  'damage_reports.dismissed_duplicate_ids': 'damage_reports',
  'work_order_materials_used.inventory_item_id': 'inventory_items',
  'work_order_materials_allocated.inventory_item_id': 'inventory_items',
  'material_requests.items': 'inventory_items',
  'inventory_transactions.work_order_id': 'work_orders',
  'inventory_transactions.accomplishment_report_id': 'accomplishment_reports',
  'inventory_transactions.performed_by': 'users',
  'tools.current_loan_id': 'tool_loans',
  'audit_logs.actor_id': 'users',
  'app_config.updated_by': 'users',
};
const TYPE = {
  'timestamp with time zone': 'timestamptz',
  'double precision': 'float8',
  integer: 'int',
  boolean: 'bool',
  ARRAY: 'text[]',
};
const GROUPS = {
  people: { label: 'Accounts', fill: '#E3DEFA', tables: ['users'] },
  reports: { label: 'Facilities and damage reports', fill: '#DCE9F9', tables: ['facilities', 'assets', 'damage_reports', 'report_status_history', 'feedback'] },
  work: { label: 'Work orders', fill: '#DDF0E1', tables: ['work_orders', 'tasks', 'accomplishment_reports'] },
  inventory: { label: 'Inventory and materials', fill: '#FBEBC8', tables: ['inventory_items', 'inventory_transactions', 'material_requests', 'work_order_materials_used', 'work_order_materials_allocated'] },
  tools: { label: 'Tools', fill: '#F6DDE4', tables: ['tools', 'tool_loans', 'tool_requests'] },
  system: { label: 'Notices, audit and settings', fill: '#E9E9E9', tables: ['notifications', 'audit_logs', 'app_config'] },
};

// Where each table sits (its top-left corner), on the 8 px grid.
const PLACE = {
  tool_requests: [448, 104],
  tools: [888, 104],
  tool_loans: [1328, 104],
  facilities: [48, 600],
  assets: [48, 896],
  report_status_history: [48, 1192],
  damage_reports: [448, 600],
  feedback: [448, 1240],
  users: [888, 600],
  work_orders: [888, 968],
  tasks: [1328, 600],
  accomplishment_reports: [1328, 888],
  notifications: [1736, 600],
  audit_logs: [1736, 864],
  app_config: [1736, 1112],
  material_requests: [248, 1528],
  work_order_materials_allocated: [656, 1528],
  work_order_materials_used: [1064, 1528],
  inventory_transactions: [1472, 1528],
  inventory_items: [856, 1856],
};

// child, parent, the child's side, the parent's side, then:
// opt = the child may name no parent; dash = no constraint (LOGICAL);
// one = at most one child per parent.
const LINKS = [
  ['damage_reports', 'users', 'R', 'L'],
  ['damage_reports', 'facilities', 'L', 'R', { opt: true }],
  ['damage_reports', 'assets', 'L', 'R', { opt: true }],
  ['damage_reports', 'damage_reports', 'T', 'T', { opt: true }],
  ['damage_reports', 'work_orders', 'R', 'L', { opt: true }],
  ['assets', 'facilities', 'T', 'B'],
  ['report_status_history', 'damage_reports', 'R', 'L'],
  ['report_status_history', 'users', 'R', 'L', { dash: true }],
  ['feedback', 'damage_reports', 'T', 'B', { one: true }],
  ['feedback', 'work_orders', 'R', 'L'],
  ['feedback', 'users', 'R', 'L'],
  ['work_orders', 'users', 'T', 'B'],
  ['work_orders', 'facilities', 'L', 'R', { opt: true }],
  ['tasks', 'work_orders', 'L', 'R'],
  ['tasks', 'users', 'L', 'R'],
  ['accomplishment_reports', 'work_orders', 'L', 'R'],
  ['accomplishment_reports', 'users', 'L', 'R'],
  ['material_requests', 'work_orders', 'T', 'B'],
  ['material_requests', 'users', 'T', 'L'],
  ['material_requests', 'inventory_items', 'B', 'L', { dash: true }],
  ['work_order_materials_allocated', 'work_orders', 'T', 'B'],
  ['work_order_materials_allocated', 'users', 'T', 'L'],
  ['work_order_materials_allocated', 'inventory_items', 'B', 'T', { dash: true }],
  ['work_order_materials_used', 'work_orders', 'T', 'B'],
  ['work_order_materials_used', 'users', 'T', 'R'],
  ['work_order_materials_used', 'inventory_items', 'B', 'T', { dash: true }],
  ['inventory_transactions', 'inventory_items', 'B', 'R'],
  ['inventory_transactions', 'work_orders', 'T', 'B', { opt: true, dash: true }],
  ['inventory_transactions', 'accomplishment_reports', 'T', 'B', { opt: true, dash: true }],
  ['inventory_transactions', 'users', 'T', 'R', { dash: true }],
  ['tools', 'users', 'B', 'T', { opt: true }],
  ['tool_loans', 'tools', 'L', 'R'],
  ['tool_loans', 'users', 'B', 'T'],
  ['tool_loans', 'work_orders', 'B', 'R', { opt: true }],
  ['tool_requests', 'tools', 'R', 'L'],
  ['tool_requests', 'users', 'B', 'T'],
  ['tool_requests', 'work_orders', 'B', 'L', { opt: true }],
  ['tool_requests', 'tool_loans', 'R', 'B', { opt: true, ck: 9999 }],
  ['notifications', 'users', 'L', 'R'],
  ['audit_logs', 'users', 'L', 'R', { dash: true }],
  ['app_config', 'users', 'L', 'R', { opt: true, dash: true }],
];

function erdNodes(schema) {
  const pk = new Set(schema.primaryKeys.map((k) => `${k.table_name}.${k.column_name}`));
  const fk = new Map(schema.foreignKeys.map((k) => [`${k.table_name}.${k.column_name}`, k.ref_table]));
  const group = {};
  for (const [key, g] of Object.entries(GROUPS)) for (const t of g.tables) group[t] = key;
  const nodes = {};
  for (const [table, columns] of Object.entries(schema.tables)) {
    if (!PLACE[table]) throw new Error(`ERD: no place for table ${table}; add it to PLACE and GROUPS.`);
    const rows = columns.map((c) => {
      const id = `${table}.${c.name}`;
      const tags = [];
      if (pk.has(id)) tags.push('PK');
      if (fk.has(id)) tags.push('FK');
      else if (LOGICAL[id]) tags.push('FK*');
      const target = fk.get(id) ?? LOGICAL[id];
      return { tag: tags.join(' '), name: c.name, right: target ? `→ ${target}` : (TYPE[c.type] ?? c.type), pk: pk.has(id) };
    });
    const nameW = Math.max(...rows.map((r) => tw(r.name, 11.5, r.pk)));
    const rightW = Math.max(...rows.map((r) => tw(r.right, 11)));
    const w = snap(Math.max(tw(table, 13, true) + 40, ERD_TAG + nameW + 22 + rightW + 10));
    const h = snap(ERD_HEAD + rows.length * ERD_ROW + 8);
    nodes[table] = { table, rows, x: PLACE[table][0], y: PLACE[table][1], w, h, group: group[table] };
  }
  return nodes;
}

function drawTable(node) {
  const { x, y, w, h, table, rows } = node;
  let s = rect(x + 3, y + 3, w, h, { fill: '#D9D9D9', stroke: 'none' });
  s += rect(x, y, w, h, { sw: 1.3 });
  s += rect(x, y, w, ERD_HEAD, { fill: GROUPS[node.group].fill, sw: 1.3 });
  s += txt(x + w / 2, y + ERD_HEAD / 2 + 4.5, table, { size: 13, bold: true });
  rows.forEach((row, i) => {
    const base = y + ERD_HEAD + 4 + i * ERD_ROW + 12;
    if (row.tag) s += txt(x + 8, base, row.tag, { size: 9.5, bold: true, anchor: 'start', fill: row.tag.startsWith('PK') ? '#8A5A00' : '#1F4E8C' });
    s += txt(x + ERD_TAG, base, row.name, { size: 11.5, bold: row.pk, anchor: 'start' });
    s += txt(x + w - 8, base, row.right, { size: 11, anchor: 'end', fill: MUTED });
  });
  return s;
}

// A tiny binary heap of [priority, value].
class Heap {
  constructor() { this.a = []; }
  get size() { return this.a.length; }
  push(p, v) {
    const a = this.a;
    a.push([p, v]);
    let i = a.length - 1;
    while (i > 0) {
      const up = (i - 1) >> 1;
      if (a[up][0] <= a[i][0]) break;
      [a[up], a[i]] = [a[i], a[up]];
      i = up;
    }
  }
  pop() {
    const a = this.a;
    const top = a[0];
    const last = a.pop();
    if (a.length) {
      a[0] = last;
      let i = 0;
      for (;;) {
        const l = 2 * i + 1;
        const r = l + 1;
        let m = i;
        if (l < a.length && a[l][0] < a[m][0]) m = l;
        if (r < a.length && a[r][0] < a[m][0]) m = r;
        if (m === i) break;
        [a[m], a[i]] = [a[i], a[m]];
        i = m;
      }
    }
    return top;
  }
}

const DIRS = { R: [1, 0], B: [0, 1], L: [-1, 0], T: [0, -1] };
const DX = [1, 0, -1, 0];
const DY = [0, 1, 0, -1];

// Routes every link as an orthogonal line on the 8 px grid: around the
// tables, apart from the lines already drawn, crossing them when it must.
function routeLinks(nodes, links, W, H, obstacles = []) {
  const cols = Math.ceil(W / GRID) + 1;
  const rows = Math.ceil(H / GRID) + 1;
  const blocked = new Uint8Array(cols * rows);
  const usedH = new Uint8Array(cols * rows);
  const usedV = new Uint8Array(cols * rows);
  const PAD = 16;
  const STUB = 24;
  for (const n of [...Object.values(nodes), ...obstacles]) {
    for (let r = Math.max(0, (n.y - PAD) / GRID); r <= Math.min(rows - 1, (n.y + n.h + PAD) / GRID); r++) {
      for (let c = Math.max(0, (n.x - PAD) / GRID); c <= Math.min(cols - 1, (n.x + n.w + PAD) / GRID); c++) {
        blocked[r * cols + c] = 1;
      }
    }
  }

  // Ports: the links on one side of a table, spread along it in the order
  // of where they lead, so neighbours do not cross on the way out.
  const sides = {};
  links.forEach((link, i) => {
    const [child, parent, cs, ps] = link;
    const opts = link[4] ?? {};
    (sides[`${child}.${cs}`] ??= []).push({ i, end: 'child', other: nodes[parent], key: opts.ck, self: child === parent ? 0 : null });
    (sides[`${parent}.${ps}`] ??= []).push({ i, end: 'parent', other: nodes[child], key: opts.pk, self: child === parent ? 1 : null });
  });
  const ports = links.map(() => ({}));
  for (const [key, list] of Object.entries(sides)) {
    const [table, side] = key.split('.');
    const n = nodes[table];
    const along = side === 'L' || side === 'R';
    const centre = (p) => p.key ?? (along ? p.other.y + p.other.h / 2 : p.other.x + p.other.w / 2);
    list.sort((a, b) => (a.self ?? 0) - (b.self ?? 0) || centre(a) - centre(b));
    const length = along ? n.h : n.w;
    list.forEach((p, k) => {
      const offset = Math.round(((k + 1) * length) / (list.length + 1) / GRID) * GRID;
      const x = side === 'L' ? n.x : side === 'R' ? n.x + n.w : n.x + offset;
      const y = side === 'T' ? n.y : side === 'B' ? n.y + n.h : n.y + offset;
      ports[p.i][p.end] = { x, y, side };
    });
  }
  // Straighten: where two tables face each other, the end on the quieter
  // side moves level with the other end, if nothing else is in its way.
  const OPPOSITE = { R: 'L', L: 'R', T: 'B', B: 'T' };
  links.forEach((link, i) => {
    const [child, parent, cs, ps] = link;
    if (child === parent || OPPOSITE[cs] !== ps) return;
    const axis = cs === 'L' || cs === 'R' ? 'y' : 'x';
    const size = axis === 'y' ? 'h' : 'w';
    const countC = sides[`${child}.${cs}`].length;
    const countP = sides[`${parent}.${ps}`].length;
    const [moveEnd, moveTable, moveSide, keepEnd] = countC <= countP
      ? ['child', child, cs, 'parent'] : ['parent', parent, ps, 'child'];
    const target = ports[i][keepEnd][axis];
    const node = nodes[moveTable];
    if (target < node[axis] + 16 || target > node[axis] + node[size] - 16) return;
    const clash = sides[`${moveTable}.${moveSide}`].some((p) => p.i !== i && Math.abs(ports[p.i][p.end][axis] - target) < 16);
    if (!clash) ports[i][moveEnd][axis] = target;
  });
  const stubEnd = (p) => ({ x: p.x + DIRS[p.side][0] * STUB, y: p.y + DIRS[p.side][1] * STUB });
  const at = (p) => (p.y / GRID) * cols + p.x / GRID;
  for (const p of ports) {
    for (const end of [p.child, p.parent]) {
      const e = stubEnd(end);
      if (end.side === 'L' || end.side === 'R') usedH[at(e)] = 1; else usedV[at(e)] = 1;
    }
  }

  const order = links.map((_, i) => i).sort((a, b) => {
    const d = (i) => Math.abs(ports[i].child.x - ports[i].parent.x) + Math.abs(ports[i].child.y - ports[i].parent.y);
    return d(a) - d(b);
  });
  const paths = [];
  for (const i of order) {
    const from = stubEnd(ports[i].child);
    const to = stubEnd(ports[i].parent);
    // Its own two ends are not in its way.
    for (const end of [from, to]) { usedH[at(end)] = 0; usedV[at(end)] = 0; }
    const goalC = to.x / GRID;
    const goalR = to.y / GRID;
    const h = (c, r) => Math.abs(c - goalC) + Math.abs(r - goalR);
    const dist = new Float64Array(cols * rows * 4).fill(Infinity);
    const prev = new Int32Array(cols * rows * 4).fill(-1);
    const heap = new Heap();
    const startDir = 'RBLT'.indexOf(ports[i].child.side);
    const start = at(from) * 4 + startDir;
    dist[start] = 0;
    heap.push(h(from.x / GRID, from.y / GRID), start);
    let found = -1;
    while (heap.size) {
      const [f, state] = heap.pop();
      const d = state & 3;
      const cell = state >> 2;
      const c = cell % cols;
      const r = (cell - c) / cols;
      if (f - h(c, r) > dist[state] + 1e-9) continue;
      if (c === goalC && r === goalR) { found = state; break; }
      for (let nd = 0; nd < 4; nd++) {
        if (nd === (d + 2) % 4) continue;
        const nc = c + DX[nd];
        const nr = r + DY[nd];
        if (nc < 0 || nr < 0 || nc >= cols || nr >= rows) continue;
        const next = nr * cols + nc;
        if (blocked[next]) continue;
        let cost = 1;
        if (nd !== d) cost += 6 + (usedH[cell] || usedV[cell] ? 40 : 0);
        if (nd % 2 === 0) {
          if (usedH[next]) cost += 120;
          else if ((nr > 0 && usedH[next - cols]) || (nr < rows - 1 && usedH[next + cols])) cost += 7;
          if (usedV[next]) cost += 3;
        } else {
          if (usedV[next]) cost += 120;
          else if ((nc > 0 && usedV[next - 1]) || (nc < cols - 1 && usedV[next + 1])) cost += 7;
          if (usedH[next]) cost += 3;
        }
        const state2 = next * 4 + nd;
        if (dist[state] + cost < dist[state2]) {
          dist[state2] = dist[state] + cost;
          prev[state2] = state;
          heap.push(dist[state2] + h(nc, nr), state2);
        }
      }
    }
    if (found < 0) throw new Error(`ERD: no route for ${links[i][0]} -> ${links[i][1]}`);
    const cells = [];
    for (let s = found; s >= 0; s = prev[s]) cells.push(s >> 2);
    cells.reverse();
    for (let k = 0; k < cells.length; k++) {
      const horizontal = (k > 0 && Math.abs(cells[k] - cells[k - 1]) === 1) || (k + 1 < cells.length && Math.abs(cells[k + 1] - cells[k]) === 1);
      const vertical = (k > 0 && Math.abs(cells[k] - cells[k - 1]) === cols) || (k + 1 < cells.length && Math.abs(cells[k + 1] - cells[k]) === cols);
      if (horizontal) usedH[cells[k]] = 1;
      if (vertical) usedV[cells[k]] = 1;
    }
    const points = [[ports[i].child.x, ports[i].child.y]];
    for (const cell of cells) points.push([(cell % cols) * GRID, Math.floor(cell / cols) * GRID]);
    points.push([ports[i].parent.x, ports[i].parent.y]);
    // Drop the points in the middle of a straight run.
    const path = points.filter((p, k) => {
      if (k === 0 || k === points.length - 1) return true;
      const a = points[k - 1];
      const b = points[k + 1];
      return !((a[0] === p[0] && p[0] === b[0]) || (a[1] === p[1] && p[1] === b[1]));
    });
    paths[i] = { path, child: ports[i].child, parent: ports[i].parent };
  }
  return paths;
}

// The crow's-foot mark where a line meets a table.
function endMark(port, kind) {
  const [dx, dy] = DIRS[port.side];
  const at = (d, o = 0) => [port.x + dx * d - dy * o, port.y + dy * d + dx * o];
  const seg = (a, b) => line(a[0], a[1], b[0], b[1], { stroke: LINE, sw: 1.3 });
  const bar = (d) => seg(at(d, -6), at(d, 6));
  const ring = (d) => { const [cx, cy] = at(d); return `<circle cx="${cx}" cy="${cy}" r="4" fill="#fff" stroke="${LINE}" stroke-width="1.3"/>`; };
  const foot = () => seg(at(12), at(0, -7)) + seg(at(12), at(0, 7));
  if (kind === 'one') return bar(6) + bar(11);
  if (kind === 'zeroOne') return bar(6) + ring(15);
  return foot() + ring(17); // zero or many
}

function erd() {
  const schema = JSON.parse(readFileSync(join(SRC, 'schema.json'), 'utf8'));
  const nodes = erdNodes(schema);
  const W = snap(Math.max(...Object.values(nodes).map((n) => n.x + n.w)) + 48);
  const H = snap(Math.max(...Object.values(nodes).map((n) => n.y + n.h)) + 48);
  const legend = { x: 48, y: 104, w: 352, h: 400 };
  const routes = routeLinks(nodes, LINKS, W, H, [legend]);

  const migrations = join(ROOT, 'supabase', 'migrations');
  const latest = existsSync(migrations) ? readdirSync(migrations).filter((f) => f.endsWith('.sql')).sort().pop() : null;
  const tables = Object.keys(nodes).length;
  let s = title(48, 44, 'GSUhub: Entity Relationship Diagram',
    `${SYSTEM} · Supabase Postgres, public schema · ${tables} tables${latest ? ` · as of migration ${latest.replace('.sql', '')}` : ''}`);

  // Lines first, tables over them.
  LINKS.forEach((link, i) => {
    const { path, child, parent } = routes[i];
    const opts = link[4] ?? {};
    s += `<polyline points="${path.map((p) => p.join(',')).join(' ')}" fill="none" stroke="${LINE}" stroke-width="1.3" stroke-linejoin="round"${opts.dash ? ' stroke-dasharray="6 4"' : ''}/>`;
    s += endMark(child, opts.one ? 'zeroOne' : 'zeroMany');
    s += endMark(parent, opts.opt ? 'zeroOne' : 'one');
  });
  for (const node of Object.values(nodes)) s += drawTable(node);

  // Legend, in the free corner above the facilities.
  const lx = legend.x;
  const ly = legend.y;
  s += rect(lx, ly, legend.w, legend.h, { fill: '#FAFAF7', stroke: '#B9B9B4', sw: 1, rx: 6 });
  s += txt(lx + 14, ly + 24, 'How to read it', { size: 13, bold: true, anchor: 'start' });
  const sample = (y, kind, label) => {
    const port = { x: lx + 14, y, side: 'R' };
    return line(lx + 14, y, lx + 74, y) + endMark(port, kind) + txt(lx + 88, y + 4, label, { size: 11.5, anchor: 'start' });
  };
  s += sample(ly + 50, 'one', 'exactly one');
  s += sample(ly + 74, 'zeroOne', 'zero or one');
  s += sample(ly + 98, 'zeroMany', 'zero or many');
  s += line(lx + 14, ly + 124, lx + 74, ly + 124) + txt(lx + 88, ly + 128, 'foreign key the database enforces', { size: 11.5, anchor: 'start' });
  s += line(lx + 14, ly + 148, lx + 74, ly + 148, { dash: '6 4' }) + txt(lx + 88, ly + 152, 'reference kept by the database', { size: 11.5, anchor: 'start' });
  s += txt(lx + 88, ly + 167, 'functions, with no constraint', { size: 11.5, anchor: 'start' });
  const tag = (y, t, colour, label) => txt(lx + 14, y, t, { size: 9.5, bold: true, anchor: 'start', fill: colour }) + txt(lx + 88, y, label, { size: 11.5, anchor: 'start' });
  s += tag(ly + 196, 'PK', '#8A5A00', 'primary key');
  s += tag(ly + 216, 'FK', '#1F4E8C', 'foreign key (→ the table it names)');
  s += tag(ly + 236, 'FK*', '#1F4E8C', 'reference with no constraint: an array,');
  s += txt(lx + 88, ly + 251, 'JSON, or history that outlives its record', { size: 11.5, anchor: 'start' });
  Object.values(GROUPS).forEach((g, i) => {
    const y = ly + 272 + i * 20;
    s += rect(lx + 14, y, 28, 13, { fill: g.fill, sw: 1 }) + txt(lx + 52, y + 11, g.label, { size: 11.5, anchor: 'start' });
  });
  return { name: 'gsuhub-erd', w: W, h: H, svg: svgDoc(W, H, s) };
}

// ------------------------------------------------------------------ main

function findEdge() {
  const candidates = [
    process.env.EDGE_PATH,
    'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
    'C:/Program Files/Microsoft/Edge/Application/msedge.exe',
  ];
  return candidates.find((p) => p && existsSync(p));
}

const args = process.argv.slice(2);
const wanted = args.filter((a) => !a.startsWith('--'));
const diagrams = [dfdLevel0, dfdLevel1, erd]
  .map((draw) => draw())
  .filter((d) => wanted.length === 0 || wanted.some((w) => d.name.includes(w)));

for (const d of diagrams) {
  writeFileSync(join(SRC, `${d.name}.svg`), d.svg);
  console.log(`${d.name}.svg  ${d.w} x ${d.h}`);
}
if (args.includes('--png')) {
  const edge = findEdge();
  if (!edge) throw new Error('Microsoft Edge was not found; set EDGE_PATH to msedge.exe.');
  const profile = mkdtempSync(join(tmpdir(), 'gsuhub-diagrams-'));
  for (const d of diagrams) {
    const png = join(OUT, `${d.name}.png`);
    execFileSync(edge, [
      '--headless=new', '--disable-gpu', '--hide-scrollbars', '--force-device-scale-factor=2',
      `--user-data-dir=${profile}`, `--screenshot=${png}`, `--window-size=${d.w},${d.h}`,
      pathToFileURL(join(SRC, `${d.name}.svg`)).href,
    ], { stdio: 'ignore' });
    console.log(`${d.name}.png  ${d.w * 2} x ${d.h * 2}`);
  }
}
