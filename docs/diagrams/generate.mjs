#!/usr/bin/env node
// Draws GSUhub's architecture diagrams, each as a draw.io source and an
// SVG, in the look of the Stage 1 set (2026-10-08).
//
//   node docs/diagrams/generate.mjs              every diagram below
//   node docs/diagrams/generate.mjs <name> ...   only those
//
// Coordinates are explicit: each diagram is laid out by hand below, and
// every link is an orthogonal polyline. Text is wrapped to its box with an
// estimate of Arial's widths, so check the SVG after a change.

import { writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const OUT = dirname(fileURLToPath(import.meta.url));
const INK = '#1d1d1f';
const LINE = '#2c2c2c';
const MUTED = '#3d3d40';
const FONT = 'Arial, Helvetica, sans-serif';
const DEPTH = 14;

const PALETTES = {
  device: { fill: '#EEF4FB', side: '#D6E3F3', stroke: '#5F7FA8' },
  inner: { fill: '#FFFFFF', side: '#E3E7EE', stroke: INK },
  cloud: { fill: '#F4F4F4', side: '#E0E0E0', stroke: '#6E6E6E' },
  external: { fill: '#F5F5F5', side: '#E4E4E4', stroke: '#8C8C8C' },
  firebase: { fill: '#FFF7E8', side: '#F6E2B8', stroke: '#B88A2E' },
  firebaseItem: { fill: '#FFFFFF', side: '#F6E2B8', stroke: '#B88A2E' },
  supabase: { fill: '#EEF8F1', side: '#CDEBD8', stroke: '#3E8E5E' },
  supabaseItem: { fill: '#FFFFFF', side: '#CDEBD8', stroke: '#3E8E5E' },
  github: { fill: '#F4F4F4', side: '#E0E0E0', stroke: '#6E6E6E' },
  plain: { fill: '#FFFFFF', side: '#E6E6E6', stroke: INK },
  note: { fill: '#FAFAF7', side: '#FAFAF7', stroke: '#B9B9B4' },
  status: { fill: '#FEF5E7', side: '#FEF5E7', stroke: '#C77C0E' },
  dev: { fill: '#F3F8F1', side: '#D5E8D4', stroke: '#6A9A57' },
  prod: { fill: '#FFF9F2', side: '#F6E2C8', stroke: '#C98A45' },
  devPanel: { fill: '#FFFFFF', side: '#D5E8D4', stroke: '#6A9A57' },
  prodPanel: { fill: '#FFFFFF', side: '#F2D9B8', stroke: '#C98A45' },
  firebasePanel: { fill: '#FFFFFF', side: '#F6E2B8', stroke: '#B88A2E' },
  supabasePanel: { fill: '#FFFFFF', side: '#CDEBD8', stroke: '#3E8E5E' },
  clientPanel: { fill: '#FFFFFF', side: '#D6E3F3', stroke: '#5F7FA8' },
  greyPanel: { fill: '#F7F7F7', side: '#E4E4E4', stroke: '#8C8C8C' },
};

// ------------------------------------------------------------------ text

// Rough Arial advance widths, in ems: enough to wrap and to size label
// backgrounds. Unknown characters count as a lower-case letter.
const NARROW = new Set([...'il.,:;|!\'`ïí']);
const SLIM = new Set([...'fjtrI()[]/ -']);
const WIDE = new Set([...'mwMW@%']);
function charWidth(ch) {
  if (ch === ' ') return 0.278;
  if (NARROW.has(ch)) return 0.24;
  if (SLIM.has(ch)) return 0.33;
  if (WIDE.has(ch)) return 0.86;
  if (/[0-9]/.test(ch)) return 0.556;
  if (/[A-Z]/.test(ch)) return 0.68;
  if (ch === '·' || ch === '·') return 0.28;
  if (ch === '—' || ch === '…') return 1.0;
  if (ch === '«' || ch === '»') return 0.56;
  return 0.53;
}
function textWidth(text, size, bold = false) {
  let em = 0;
  for (const ch of text) em += charWidth(ch);
  return em * size * (bold ? 1.07 : 1);
}

// A line of text: '**bold**', '_italic_', '«stereotype»', or plain.
function parseLine(raw, base) {
  if (typeof raw === 'object') return { size: base, ...raw };
  if (raw.startsWith('**') && raw.endsWith('**')) {
    return { t: raw.slice(2, -2), b: true, size: base + 1 };
  }
  if (raw.startsWith('_') && raw.endsWith('_') && raw.length > 1) {
    return { t: raw.slice(1, -1), i: true, size: base };
  }
  if (raw.startsWith('«')) {
    return { t: raw, i: true, size: base - 1.5, color: MUTED };
  }
  return { t: raw, size: base };
}

function wrap(line, width) {
  if (!line.t || textWidth(line.t, line.size, line.b) <= width) return [line];
  const words = line.t.split(' ');
  const out = [];
  let current = '';
  for (const word of words) {
    const next = current ? `${current} ${word}` : word;
    if (current && textWidth(next, line.size, line.b) > width) {
      out.push({ ...line, t: current });
      current = word;
    } else {
      current = next;
    }
  }
  if (current) out.push({ ...line, t: current });
  return out;
}

function layoutLines(lines, width, base) {
  return lines.flatMap((raw) => wrap(parseLine(raw, base), width));
}

const lineHeight = (line) => line.size * 1.24;

function escapeXml(s) {
  return String(s)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}

const r1 = (n) => Math.round(n * 10) / 10;

// SVG text for [lines] inside the box (x, y, w, h).
function svgText(lines, box, align) {
  const total = lines.reduce((sum, l) => sum + lineHeight(l), 0);
  let top;
  if (align === 'c') top = box.y + (box.h - total) / 2;
  else top = box.y;
  const out = [];
  for (const line of lines) {
    const h = lineHeight(line);
    const baseline = top + h * 0.5 + line.size * 0.35;
    const anchor = align === 'tl' ? 'start' : 'middle';
    const x = align === 'tl' ? box.x : box.x + box.w / 2;
    if (line.t) {
      out.push(
        `<text x="${r1(x)}" y="${r1(baseline)}" font-size="${line.size}"` +
          (line.b ? ' font-weight="bold"' : '') +
          (line.i ? ' font-style="italic"' : '') +
          ` fill="${line.color ?? INK}" text-anchor="${anchor}">${escapeXml(line.t)}</text>`,
      );
    }
    top += h;
  }
  return out.join('');
}

// The same lines as a draw.io HTML label.
function htmlLabel(lines) {
  return lines
    .map((l) => {
      let t = escapeXml(l.t ?? '');
      if (l.b) t = `<b>${t}</b>`;
      if (l.i) t = `<i>${t}</i>`;
      if (l.size && l.size !== 12.5) t = `<font style="font-size:${l.size}px">${t}</font>`;
      if (l.color) t = `<font color="${l.color}">${t}</font>`;
      return t;
    })
    .join('<br>');
}

// ----------------------------------------------------------------- nodes
//
// kind:
//   cube      UML node: a 3-D box, label top-left
//   artifact  a box with a page icon, label centred
//   panel     a box with a coloured title band and centred body
//   frame     a dashed rounded container, title top-left
//   box       a rounded box, label centred (or top-left with align)
//   actor     a plain box with a bold name, as on the context diagram
//   pill      a rounded box for a network
//   text      text only

function nodeSvg(n) {
  const p = PALETTES[n.palette ?? 'plain'];
  const { x, y, w, h } = n;
  const parts = [];
  const pad = n.pad ?? 12;
  let textBox;
  const base = n.size ?? 12.5;
  switch (n.kind) {
    case 'cube': {
      const d = DEPTH;
      parts.push(
        `<polygon points="${x},${y + d} ${x + d},${y} ${x + w},${y} ${x + w - d},${y + d}" fill="${p.side}" stroke="${p.stroke}" stroke-width="1.5" stroke-linejoin="round"/>`,
        `<polygon points="${x + w - d},${y + d} ${x + w},${y} ${x + w},${y + h - d} ${x + w - d},${y + h}" fill="${p.side}" stroke="${p.stroke}" stroke-width="1.5" stroke-linejoin="round"/>`,
        `<rect x="${x}" y="${y + d}" width="${w - d}" height="${h - d}" fill="${p.fill}" stroke="${p.stroke}" stroke-width="1.5"/>`,
      );
      textBox = { x: x + pad, y: y + d + 10, w: w - d - pad * 2, h: h - d - 20 };
      break;
    }
    case 'artifact': {
      parts.push(
        `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="2" fill="${p.fill}" stroke="${p.stroke}" stroke-width="1.5"/>`,
        `<path d="M${x + w - 24},${y + 8} H${x + w - 16} L${x + w - 11},${y + 13} V${y + 24} H${x + w - 24} Z" fill="#FFFFFF" stroke="${p.stroke}" stroke-width="1"/>`,
        `<path d="M${x + w - 16},${y + 8} V${y + 13} H${x + w - 11}" fill="none" stroke="${p.stroke}" stroke-width="1"/>`,
      );
      textBox = { x: x + pad, y: y + 10, w: w - pad * 2 - 18, h: h - 20 };
      break;
    }
    case 'panel': {
      const band = n.band ?? 28;
      parts.push(
        `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="6" fill="${p.fill}" stroke="${p.stroke}" stroke-width="1.5"/>`,
        `<path d="M${x},${y + band} V${y + 6} Q${x},${y} ${x + 6},${y} H${x + w - 6} Q${x + w},${y} ${x + w},${y + 6} V${y + band} Z" fill="${p.side}" stroke="${p.stroke}" stroke-width="1.5"/>`,
      );
      const title = layoutLines([`**${n.title}**`], w - 16, 13);
      parts.push(svgText(title, { x, y: y + 2, w, h: band - 4 }, 'c'));
      textBox = { x: x + pad, y: y + band + 8, w: w - pad * 2, h: h - band - 16 };
      break;
    }
    case 'frame': {
      parts.push(
        `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="12" fill="${p.fill}" stroke="${p.stroke}" stroke-width="1.6" stroke-dasharray="7 5"/>`,
      );
      textBox = { x: x + 16, y: y + 10, w: w - 32, h: h - 20 };
      break;
    }
    case 'box':
    case 'pill':
    case 'actor': {
      const rx = n.kind === 'pill' ? 14 : n.kind === 'actor' ? 0 : 6;
      if (n.kind === 'actor') {
        parts.push(`<rect x="${x + 5}" y="${y + 5}" width="${w}" height="${h}" fill="#A9A9A9"/>`);
      }
      parts.push(
        `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${rx}" fill="${p.fill}" stroke="${p.stroke}" stroke-width="${n.kind === 'pill' ? 2 : 1.5}"${n.dashed ? ' stroke-dasharray="6 4"' : ''}/>`,
      );
      textBox = { x: x + pad, y: y + 8, w: w - pad * 2, h: h - 16 };
      break;
    }
    case 'text':
      textBox = { x, y, w, h };
      break;
    default:
      throw new Error(`Unknown kind ${n.kind}`);
  }
  const align = n.align ?? (['cube', 'frame'].includes(n.kind) ? 'tl' : 'c');
  const lines = layoutLines(n.lines ?? [], textBox.w, base);
  n._lines = lines;
  parts.push(svgText(lines, textBox, align));
  return `<g data-node="${n.id}" data-kind="${n.kind}">${parts.join('')}</g>`;
}

function nodeDrawio(n) {
  const p = PALETTES[n.palette ?? 'plain'];
  const common = `html=1;whiteSpace=wrap;fontFamily=Arial;fontSize=${n.size ?? 12.5};fontColor=${INK};strokeWidth=1.5;`;
  const align = n.align ?? (['cube', 'frame'].includes(n.kind) ? 'tl' : 'c');
  const alignStyle =
    align === 'tl'
      ? 'align=left;verticalAlign=top;spacingLeft=8;spacingTop=4;'
      : 'align=center;verticalAlign=middle;';
  const geo = `<mxGeometry x="${n.x}" y="${n.y}" width="${n.w}" height="${n.h}" as="geometry"/>`;
  const value = escapeXml(htmlLabel(n._lines ?? []));
  const cells = [];
  switch (n.kind) {
    case 'cube':
      cells.push(
        `<mxCell id="${n.id}" value="${value}" style="shape=cube;size=${DEPTH};direction=south;boundedLbl=1;fillColor=${p.fill};strokeColor=${p.stroke};${alignStyle}${common}" vertex="1" parent="1">${geo}</mxCell>`,
      );
      break;
    case 'artifact':
      cells.push(
        `<mxCell id="${n.id}" value="${value}" style="rounded=1;absoluteArcSize=1;arcSize=4;fillColor=${p.fill};strokeColor=${p.stroke};${alignStyle}${common}" vertex="1" parent="1">${geo}</mxCell>`,
        `<mxCell id="${n.id}_icon" value="" style="shape=note;size=5;fillColor=#FFFFFF;strokeColor=${p.stroke};strokeWidth=1;" vertex="1" parent="${n.id}"><mxGeometry x="${n.w - 24}" y="8" width="13" height="16" as="geometry"/></mxCell>`,
      );
      break;
    case 'panel':
      cells.push(
        `<mxCell id="${n.id}" value="${escapeXml(`<b>${escapeXml(n.title)}</b>`)}" style="swimlane;rounded=1;absoluteArcSize=1;arcSize=12;startSize=${n.band ?? 28};collapsible=0;fillColor=${p.side};swimlaneFillColor=${p.fill};strokeColor=${p.stroke};fontSize=13;${'html=1;whiteSpace=wrap;fontFamily=Arial;'}fontColor=${INK};strokeWidth=1.5;" vertex="1" parent="1">${geo}</mxCell>`,
        `<mxCell id="${n.id}_t" value="${value}" style="text;${alignStyle}${common}strokeColor=none;fillColor=none;" vertex="1" parent="${n.id}"><mxGeometry x="4" y="${n.band ?? 28}" width="${n.w - 8}" height="${n.h - (n.band ?? 28)}" as="geometry"/></mxCell>`,
      );
      break;
    case 'frame':
      cells.push(
        `<mxCell id="${n.id}" value="${value}" style="rounded=1;absoluteArcSize=1;arcSize=24;dashed=1;dashPattern=7 5;fillColor=${p.fill};strokeColor=${p.stroke};${alignStyle}${common}" vertex="1" parent="1">${geo}</mxCell>`,
      );
      break;
    case 'box':
    case 'pill':
    case 'actor':
      if (n.kind === 'actor') {
        cells.push(
          `<mxCell id="${n.id}_sh" value="" style="rounded=0;html=1;fillColor=#A9A9A9;strokeColor=none;" vertex="1" parent="1"><mxGeometry x="${n.x + 5}" y="${n.y + 5}" width="${n.w}" height="${n.h}" as="geometry"/></mxCell>`,
        );
      }
      cells.push(
        `<mxCell id="${n.id}" value="${value}" style="rounded=${n.kind === 'actor' ? 0 : 1};absoluteArcSize=1;arcSize=${n.kind === 'pill' ? 28 : 12};${n.dashed ? 'dashed=1;' : ''}fillColor=${p.fill};strokeColor=${p.stroke};${alignStyle}${common}" vertex="1" parent="1">${geo}</mxCell>`,
      );
      break;
    case 'text':
      cells.push(
        `<mxCell id="${n.id}" value="${value}" style="text;strokeColor=none;fillColor=none;${alignStyle}${common}" vertex="1" parent="1">${geo}</mxCell>`,
      );
      break;
  }
  return cells.join('\n        ');
}

// ----------------------------------------------------------------- links
//
// { id, points: [[x,y], ...], arrows: 'none'|'end'|'start'|'both',
//   dashed, label: [...lines], at: [x, y] (the label's centre) }

function labelBox(e) {
  const lines = layoutLines(e.label ?? [], e.labelWidth ?? 220, 12.5);
  const w = Math.max(...lines.map((l) => textWidth(l.t, l.size, l.b)), 0) + 10;
  const h = lines.reduce((s, l) => s + lineHeight(l), 0) + 4;
  return { lines, w, h };
}

function edgeSvg(e) {
  const d = e.points.map(([x, y], i) => `${i ? 'L' : 'M'}${x},${y}`).join(' ');
  const start = e.arrows === 'start' || e.arrows === 'both';
  const end = e.arrows === 'end' || e.arrows === 'both';
  const parts = [
    `<path data-edge="${e.id}" d="${d}" fill="none" stroke="${LINE}" stroke-width="1.4"` +
      (e.dashed ? ' stroke-dasharray="6 4"' : '') +
      (end ? ' marker-end="url(#aE)"' : '') +
      (start ? ' marker-start="url(#aS)"' : '') +
      '/>',
  ];
  return parts.join('');
}

function edgeLabelSvg(e) {
  if (!e.label) return '';
  const { lines, w, h } = labelBox(e);
  const [cx, cy] = e.at;
  const box = { x: cx - w / 2, y: cy - h / 2, w, h };
  return (
    `<g data-elabel="${e.id}"><rect x="${r1(box.x)}" y="${r1(box.y)}" width="${r1(w)}" height="${r1(h)}" fill="${e.labelFill ?? '#FFFFFF'}"/>` +
    svgText(lines, { x: box.x, y: box.y + 2, w, h: h - 4 }, 'c') +
    '</g>'
  );
}

function edgeDrawio(e) {
  const start = e.arrows === 'start' || e.arrows === 'both';
  const end = e.arrows === 'end' || e.arrows === 'both';
  const [first, ...rest] = e.points;
  const last = rest.pop();
  const points = rest.map(([x, y]) => `<mxPoint x="${x}" y="${y}"/>`).join('');
  const style =
    `edgeStyle=none;rounded=0;html=1;strokeColor=${LINE};strokeWidth=1.4;` +
    `endArrow=${end ? 'block' : 'none'};endFill=1;endSize=7;` +
    `startArrow=${start ? 'block' : 'none'};startFill=1;startSize=7;` +
    (e.dashed ? 'dashed=1;dashPattern=6 4;' : '');
  const cells = [
    `<mxCell id="${e.id}" value="" style="${style}" edge="1" parent="1"><mxGeometry relative="1" as="geometry"><mxPoint x="${first[0]}" y="${first[1]}" as="sourcePoint"/><mxPoint x="${last[0]}" y="${last[1]}" as="targetPoint"/>${points ? `<Array as="points">${points}</Array>` : ''}</mxGeometry></mxCell>`,
  ];
  if (e.label) {
    const { lines, w, h } = labelBox(e);
    const [cx, cy] = e.at;
    cells.push(
      `<mxCell id="${e.id}_label" value="${escapeXml(htmlLabel(lines))}" style="text;html=1;align=center;verticalAlign=middle;whiteSpace=wrap;fontFamily=Arial;fontSize=12.5;fontColor=${INK};labelBackgroundColor=#FFFFFF;fillColor=#FFFFFF;strokeColor=none;" vertex="1" parent="1"><mxGeometry x="${r1(cx - w / 2)}" y="${r1(cy - h / 2)}" width="${r1(w)}" height="${r1(h)}" as="geometry"/></mxCell>`,
    );
  }
  return cells.join('\n        ');
}

// --------------------------------------------------------------- output

function render(diagram) {
  const { name, title, width, height, nodes, edges } = diagram;
  // Containers first, so what they hold is drawn on top of them.
  const order = [...nodes].sort((a, b) => (b.layer ?? 0) - (a.layer ?? 0));
  const nodeSvgs = order.map(nodeSvg);
  const svg = [
    `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" font-family="${FONT}">`,
    `<title>${escapeXml(title)}</title>`,
    '<defs><marker id="aE" viewBox="0 0 10 10" refX="10" refY="5" markerWidth="10" markerHeight="10" markerUnits="userSpaceOnUse" orient="auto"><path d="M0,1 L10,5 L0,9 z" fill="#2c2c2c"/></marker>' +
      '<marker id="aS" viewBox="0 0 10 10" refX="0" refY="5" markerWidth="10" markerHeight="10" markerUnits="userSpaceOnUse" orient="auto"><path d="M10,1 L0,5 L10,9 z" fill="#2c2c2c"/></marker></defs>',
    `<rect x="0" y="0" width="${width}" height="${height}" fill="#FFFFFF"/>`,
    // Containers, then links, then the nodes they join, then labels.
    ...nodeSvgs.filter((_, i) => (order[i].layer ?? 0) > 0),
    ...edges.map(edgeSvg),
    ...nodeSvgs.filter((_, i) => (order[i].layer ?? 0) <= 0),
    ...edges.map(edgeLabelSvg),
    '</svg>',
  ].join('\n');

  const cells = [
    ...order.filter((n) => (n.layer ?? 0) > 0).map(nodeDrawio),
    ...edges.map(edgeDrawio),
    ...order.filter((n) => (n.layer ?? 0) <= 0).map(nodeDrawio),
  ];
  const drawio = [
    '<mxfile host="app.diagrams.net" agent="GSUhub diagram generator (docs/diagrams/generate.mjs)" version="24.7.17" type="device">',
    `  <diagram id="${name}" name="${escapeXml(title)}">`,
    `    <mxGraphModel dx="${width}" dy="${height}" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="${width}" pageHeight="${height}" math="0" shadow="0">`,
    '      <root>',
    '        <mxCell id="0"/>',
    '        <mxCell id="1" parent="0"/>',
    ...cells.map((c) => `        ${c}`),
    '      </root>',
    '    </mxGraphModel>',
    '  </diagram>',
    '</mxfile>',
    '',
  ].join('\n');

  writeFileSync(join(OUT, `${name}.svg`), `${svg}\n`);
  writeFileSync(join(OUT, `${name}.drawio`), drawio);
  return name;
}

// ============================================================== diagrams

const DIAGRAMS = {};

// ------------------------------------------------------------ deployment

DIAGRAMS.GSUhub_Deployment_Diagram = () => ({
  name: 'GSUhub_Deployment_Diagram',
  title: 'Deployment Diagram of GSUhub (production environment)',
  width: 1780,
  height: 1150,
  nodes: [
    {
      id: 'STATUS', kind: 'box', palette: 'status', x: 30, y: 16, w: 1720, h: 80,
      lines: [
        { t: 'Deployment status, 2026-10-21: live, with three release steps to go', b: true, size: 15 },
        'The Firebase and Supabase projects are live, and a report has gone through its whole lifecycle on them (2026-10-20). Still to do (docs/manual_deploy.md, Going live §5): apply Objective 7\'s five migrations, redeploy the console (gsuhub-dorsu.vercel.app still serves the build from before Objective 1), and build the APK.',
      ],
    },
    // Clients
    {
      id: 'ADMPC', kind: 'cube', palette: 'device', layer: 2, x: 30, y: 110, w: 440, h: 480,
      lines: ['«device»', "**Administrator's computer**", 'desktop or laptop with internet access'],
    },
    {
      id: 'BROWSER', kind: 'cube', palette: 'inner', layer: 1, x: 60, y: 205, w: 380, h: 365,
      lines: [
        '«execution environment»',
        '**Web browser**',
        'a current desktop browser',
        'downloads and runs GSUhub Web Admin',
        '(Dart compiled to JavaScript)',
        'console at /#/admin/…',
      ],
    },
    {
      id: 'PHONE', kind: 'cube', palette: 'device', layer: 2, x: 30, y: 650, w: 440, h: 460,
      lines: ['«device»', '**Android phone**', 'Android 8.0 or later (API level 26+)', 'app installed directly from the APK file'],
    },
    {
      id: 'APK', kind: 'artifact', palette: 'plain', x: 60, y: 745, w: 380, h: 340,
      lines: [
        '«artifact»',
        '**GSUhub Mobile App**',
        'app-release.apk · package com.dorsu.gsuhub',
        'Flutter app compiled to native ARM code',
        'the faculty and staff app and the',
        'maintenance personnel app, by role',
        'Firebase Android SDK · supabase (Dart)',
        'camera, GPS, QR scanner, local notifications',
      ],
    },
    // Middle column
    {
      id: 'VERCEL', kind: 'cube', palette: 'cloud', layer: 2, x: 600, y: 110, w: 430, h: 235,
      lines: ['«cloud»', '**Vercel (static web hosting)**', 'gsuhub-dorsu.vercel.app (free subdomain)'],
    },
    {
      id: 'WEBA', kind: 'artifact', palette: 'plain', x: 625, y: 190, w: 380, h: 140,
      lines: [
        '«artifact»',
        '**GSUhub Web Admin**',
        'Flutter web release build (build/web)',
        'main.dart.js · canvaskit/ · assets/ · vercel.json',
        'firebase-messaging-sw.js (web push worker)',
      ],
    },
    {
      id: 'CDN', kind: 'cube', palette: 'external', x: 600, y: 420, w: 430, h: 95,
      lines: ['«cloud»', '**Google static CDN (www.gstatic.com)**', 'CanvasKit renderer and Firebase JS SDK files'],
    },
    {
      id: 'FB', kind: 'cube', palette: 'firebase', layer: 2, x: 600, y: 575, w: 430, h: 330,
      lines: ['«cloud»', '**Firebase project gsuhub-dorsu**', 'Google Cloud · Spark (no-cost) plan'],
    },
    {
      id: 'AUTH', kind: 'cube', palette: 'firebaseItem', x: 625, y: 655, w: 380, h: 115,
      lines: [
        '«service»',
        '**Firebase Authentication**',
        'email and password sign-in; ID tokens',
        'reset and set-password emails',
      ],
    },
    {
      id: 'FCM', kind: 'cube', palette: 'firebaseItem', x: 625, y: 785, w: 380, h: 105,
      lines: ['«service»', '**Firebase Cloud Messaging**', 'device tokens only: no sender (closed-app push needs Cloud Functions on Blaze)'],
    },
    {
      id: 'OSM', kind: 'cube', palette: 'external', x: 600, y: 990, w: 430, h: 90,
      lines: ['«external service»', '**OpenStreetMap tile server**', 'map tiles for the report form\'s geo-tag map'],
    },
    // Supabase
    {
      id: 'SB', kind: 'cube', palette: 'supabase', layer: 2, x: 1150, y: 110, w: 600, h: 900,
      lines: ['«cloud»', '**Supabase project GSUhub-FDRaMMS**', 'free plan · region Southeast Asia (Singapore)'],
    },
    {
      id: 'API', kind: 'cube', palette: 'supabaseItem', x: 1180, y: 200, w: 540, h: 110,
      lines: [
        '«service»',
        '**Data API (PostgREST)**',
        'reads, filtered by row level security; every change',
        'is one of 46 database functions that checks the caller',
      ],
    },
    {
      id: 'PG', kind: 'cube', palette: 'supabaseItem', x: 1180, y: 330, w: 540, h: 140,
      lines: [
        '«database»',
        '**PostgreSQL 17**',
        '19 tables · row level security on every one',
        'stock ledger, audit log and status history insert-only',
        'triggers write the administrators\' notices',
      ],
    },
    {
      id: 'RT', kind: 'cube', palette: 'supabaseItem', x: 1180, y: 490, w: 540, h: 95,
      lines: ['«service»', '**Realtime**', 'sends changes to 18 tables to the screens showing them'],
    },
    {
      id: 'EF', kind: 'cube', palette: 'supabaseItem', x: 1180, y: 640, w: 540, h: 135,
      lines: [
        '«edge function»',
        '**firebase-token-exchange (Deno)**',
        'checks a Firebase ID token against Google\'s keys,',
        'returns a short-lived Supabase token for that uid',
        '(signed with the project\'s imported ES256 key)',
      ],
    },
    {
      id: 'ST', kind: 'cube', palette: 'supabaseItem', x: 1180, y: 795, w: 540, h: 100,
      lines: ['«storage»', '**Storage: private bucket "photos"**', 'images up to 10 MB · ten-year signed links'],
    },
    {
      id: 'NOAPI', kind: 'text', x: 1180, y: 915, w: 540, h: 70, size: 12.5,
      lines: [
        '_No server of our own and no Cloud Functions: both apps_',
        '_sign in with Firebase, trade the token at the edge function,_',
        '_then call Supabase directly through its client library._',
      ],
    },
    {
      id: 'LEG', kind: 'box', palette: 'note', align: 'tl', x: 1150, y: 1035, w: 600, h: 95, pad: 12,
      lines: [
        '**Legend**',
        '3-D box: node (device, runtime or cloud service)   ·   box with page icon: artifact on a node',
        'line: communication path, labelled with the protocol   ·   every node is a production node',
      ],
    },
  ],
  edges: [
    { id: 'e1', points: [[440, 255], [600, 255]], label: ['HTTPS', '(web app files)'], at: [520, 255] },
    { id: 'e2', points: [[440, 382], [1150, 382]], label: ['HTTPS + WebSocket · supabase (Dart): token exchange, data, live updates, photos'], labelWidth: 600, at: [815, 382] },
    { id: 'e3', points: [[440, 467], [600, 467]], label: ['HTTPS: CanvasKit,', 'Firebase JS SDK'], at: [520, 467] },
    { id: 'e4', points: [[440, 545], [535, 545], [535, 620], [600, 620]], label: ['HTTPS · Firebase', 'JS SDK (sign-in)'], at: [535, 582] },
    { id: 'e5', points: [[440, 810], [600, 810]], label: ['HTTPS · Firebase', 'Android SDK'], at: [520, 810] },
    { id: 'e6', points: [[440, 945], [1150, 945]], label: ['HTTPS + WebSocket · supabase (Dart): token exchange, data, live updates, photos'], labelWidth: 600, at: [815, 945] },
    { id: 'e7', points: [[440, 1035], [600, 1035]], label: ['HTTPS: map tiles'], labelWidth: 120, at: [520, 1035] },
    { id: 'e8', points: [[1005, 712], [1180, 712]], label: ['HTTPS: Google\'s', 'public keys'], at: [1090, 712] },
  ],
});

// --------------------------------------------------- application architecture

DIAGRAMS.GSUhub_Application_Architecture = () => ({
  name: 'GSUhub_Application_Architecture',
  title: 'System Application Architecture of GSUhub',
  width: 1760,
  height: 1430,
  nodes: [
    {
      id: 'PROD', kind: 'frame', palette: 'prod', layer: 3, x: 20, y: 30, w: 1720, h: 1050,
      lines: [{ t: 'PRODUCTION / LIVE ENVIRONMENT', b: true, size: 14 }],
    },
    // People
    { id: 'ADM', kind: 'box', palette: 'plain', x: 40, y: 190, w: 170, h: 70, lines: ['**GSU Administrator**', 'uses a web browser'] },
    { id: 'FAC', kind: 'box', palette: 'plain', x: 40, y: 600, w: 170, h: 80, lines: ['**Faculty / Staff**', '(Requestor)', 'uses an Android phone'] },
    { id: 'PER', kind: 'box', palette: 'plain', x: 40, y: 760, w: 170, h: 80, lines: ['**Maintenance**', '**Personnel**', 'uses an Android phone'] },
    // Clients
    {
      id: 'WEBF', kind: 'frame', palette: 'device', layer: 2, x: 260, y: 100, w: 430, h: 270,
      lines: ["**Web browser — administrator's computer**"],
    },
    {
      id: 'WEB', kind: 'panel', palette: 'clientPanel', x: 280, y: 145, w: 390, h: 200,
      title: 'GSUhub Web Admin — client 1',
      lines: [
        'Flutter web build (Dart compiled to JavaScript)',
        'files downloaded from Vercel, then run in the browser',
        'admin console at /#/admin/…',
        '(the phone apps also open at /#/staff/login)',
      ],
    },
    {
      id: 'MOBF', kind: 'frame', palette: 'device', layer: 2, x: 260, y: 525, w: 430, h: 400,
      lines: ['**Android device — Android 8.0 or later**'],
    },
    {
      id: 'MOB', kind: 'panel', palette: 'clientPanel', x: 280, y: 570, w: 390, h: 330,
      title: 'GSUhub Mobile App — client 2',
      lines: [
        'Android APK com.dorsu.gsuhub (API 26+)',
        '',
        'faculty and staff: report damage, track it, rate the work',
        '',
        'maintenance personnel: work orders and tasks, accomplishment reports, materials, tools',
        '',
        'one sign-in page; the account\'s role decides the app',
        'camera, GPS, QR scanner, local notifications',
      ],
    },
    // Middle column
    { id: 'CDN', kind: 'panel', palette: 'greyPanel', x: 740, y: 100, w: 260, h: 95, title: 'Google static CDN', lines: ['external service', 'CanvasKit, Firebase JS SDK (web)'] },
    { id: 'VERCEL', kind: 'panel', palette: 'greyPanel', x: 740, y: 225, w: 260, h: 110, title: 'Vercel — static web hosting', lines: ['serves build/web over HTTPS', 'gsuhub-dorsu.vercel.app'] },
    { id: 'NET', kind: 'pill', palette: 'plain', x: 770, y: 420, w: 200, h: 70, lines: ['**Internet**', '**(HTTPS / TLS)**'] },
    { id: 'OSM', kind: 'panel', palette: 'greyPanel', x: 740, y: 760, w: 260, h: 100, title: 'OpenStreetMap', lines: ['external service', 'map tiles for the geo-tag map (mobile)'] },
    {
      id: 'NOTE', kind: 'text', x: 715, y: 905, w: 520, h: 100,
      lines: [
        '_No custom backend server and no Cloud Functions. Both clients sign in_',
        '_with Firebase, trade the ID token at the edge function, then read and_',
        '_change data through Supabase\'s API, where row level security and the_',
        '_database functions decide what each account may do._',
      ],
    },
    // Firebase
    {
      id: 'FBF', kind: 'frame', palette: 'firebase', layer: 2, x: 1270, y: 60, w: 450, h: 310,
      lines: ['**Firebase project gsuhub-dorsu**', 'sign-in and device tokens · Google Cloud, Spark plan'],
    },
    {
      id: 'FCM', kind: 'panel', palette: 'firebasePanel', x: 1300, y: 125, w: 390, h: 95,
      title: 'Firebase Cloud Messaging',
      lines: ['device push tokens (users.fcm_token)', 'no sender: a push to a closed app needs Cloud Functions (Blaze)'],
    },
    {
      id: 'AUTH', kind: 'panel', palette: 'firebasePanel', x: 1300, y: 240, w: 390, h: 115,
      title: 'Firebase Authentication',
      lines: ['email and password accounts (uid) · ID tokens', 'reset and set-password emails', 'the administrator creates technician accounts'],
    },
    // Supabase
    {
      id: 'SBF', kind: 'frame', palette: 'supabase', layer: 2, x: 1270, y: 395, w: 450, h: 670,
      lines: ['**Supabase project GSUhub-FDRaMMS**', 'data, photos and live updates · Singapore, free plan'],
    },
    {
      id: 'EF', kind: 'panel', palette: 'supabasePanel', x: 1300, y: 465, w: 390, h: 100,
      title: 'Edge Function: firebase-token-exchange',
      lines: ['Firebase ID token in, Supabase token out', '(sub = the Firebase uid, role authenticated)'],
    },
    {
      id: 'API', kind: 'panel', palette: 'supabasePanel', x: 1300, y: 595, w: 390, h: 95,
      title: 'Data API (PostgREST)',
      lines: ['reads under row level security', 'every change calls one of 46 database functions'],
    },
    {
      id: 'PG', kind: 'panel', palette: 'supabasePanel', x: 1300, y: 720, w: 390, h: 140,
      title: 'PostgreSQL 17 — the database',
      lines: [
        '19 tables, row level security on each',
        'each function checks the caller, then writes the change, its history, notices and audit entry in one transaction',
        'stock moves only through the insert-only ledger',
      ],
    },
    {
      id: 'RT', kind: 'panel', palette: 'supabasePanel', x: 1300, y: 890, w: 390, h: 70,
      title: 'Realtime',
      lines: ['sends changes to 18 tables to the open screens'],
    },
    {
      id: 'ST', kind: 'panel', palette: 'supabasePanel', x: 1300, y: 975, w: 390, h: 75,
      title: 'Storage — private bucket "photos"',
      lines: ['report, task and work photos · 10 MB · signed links'],
    },
    // Development
    {
      id: 'DEV', kind: 'frame', palette: 'dev', layer: 3, x: 20, y: 1110, w: 1720, h: 300,
      lines: [{ t: 'DEVELOPMENT ENVIRONMENT — this PC, for building and testing only', b: true, size: 14 }],
    },
    {
      id: 'PC', kind: 'panel', palette: 'devPanel', x: 40, y: 1155, w: 360, h: 235,
      title: 'Developer PC (Windows 11)',
      lines: [
        'VS Code',
        'Flutter 3.47.4 · Dart 3.13.3',
        'Android SDK command-line tools',
        'JDK 17 (Android builds) · JDK 21 (Auth emulator)',
        'Node.js 24 · Docker Desktop',
        'Git, pushed to GitHub',
        '(Chan2-create/GSUhub-FDRaMMS)',
      ],
    },
    { id: 'SRC', kind: 'panel', palette: 'devPanel', x: 430, y: 1155, w: 300, h: 110, title: 'Source code: lib/', lines: ['one Flutter/Dart codebase builds', 'the web console and the Android app'] },
    {
      id: 'DBG', kind: 'panel', palette: 'devPanel', x: 790, y: 1155, w: 400, h: 110,
      title: 'Debug build on localhost',
      lines: ['tool\\run_local.cmd, or flutter run', 'web: Edge · Android: a connected phone', 'orange EMULATOR banner on screen'],
    },
    {
      id: 'LOC', kind: 'panel', palette: 'devPanel', x: 1250, y: 1155, w: 470, h: 110,
      title: 'Local services (localhost)',
      lines: ['Supabase stack in Docker: API :54321 · Postgres :54322', 'Firebase Auth emulator :9099', 'demo data: supabase/seed.sql and the seed accounts'],
    },
    {
      id: 'PATH', kind: 'box', palette: 'note', align: 'tl', x: 430, y: 1290, w: 760, h: 100,
      lines: [
        '**Path to production**',
        'push to main → GitHub Actions builds build/web → Vercel (or scripts\\deploy_web.ps1 by hand)',
        'scripts\\build_apk.ps1 → signed app-release.apk → installed on Android phones',
        'npx supabase db push → the migrations · npx supabase functions deploy → the token exchange',
      ],
    },
    {
      id: 'TESTS', kind: 'box', palette: 'note', align: 'tl', x: 1250, y: 1290, w: 470, h: 100,
      lines: [
        '**Tests on this PC (docs/testing.md)**',
        'flutter test: 764 unit and widget tests',
        'pgTAP on the local stack: 696 database tests',
        'end-to-end flows against the local stack: 3',
      ],
    },
  ],
  edges: [
    { id: 'a1', points: [[210, 225], [280, 225]], arrows: 'end', label: ['uses'], at: [245, 225] },
    { id: 'a2', points: [[210, 640], [280, 640]], arrows: 'end', label: ['uses'], at: [245, 640] },
    { id: 'a3', points: [[210, 800], [280, 800]], arrows: 'end', label: ['uses'], at: [245, 800] },
    { id: 'a4', points: [[670, 300], [715, 300], [715, 440], [770, 440]], arrows: 'both', label: ['HTTPS: app files, Firebase', 'JS SDK, supabase (Dart)'], at: [715, 398] },
    { id: 'a5', points: [[670, 640], [715, 640], [715, 470], [770, 470]], arrows: 'both', label: ['HTTPS: Firebase Android', 'SDK, supabase (Dart)'], at: [715, 498] },
    { id: 'a6', points: [[870, 420], [870, 335]], arrows: 'both', label: ['app files'], at: [870, 378] },
    { id: 'a7', points: [[970, 430], [1030, 430], [1030, 150], [1000, 150]], arrows: 'both', label: ['CanvasKit,', 'JS SDK'], at: [1030, 378] },
    { id: 'a8', points: [[970, 445], [1150, 445], [1150, 300], [1270, 300]], arrows: 'both', label: ['sign-in, ID token,', 'device token'], at: [1210, 300] },
    { id: 'a9', points: [[970, 480], [1270, 480]], arrows: 'both', label: ['token exchange, data, live updates, photos'], labelWidth: 280, at: [1120, 480] },
    { id: 'a10', points: [[870, 490], [870, 760]], arrows: 'both', label: ['map tiles (mobile)'], at: [870, 625] },
    { id: 'a11', points: [[1660, 355], [1660, 465]], arrows: 'end', label: ["Google's", 'public keys'], at: [1660, 445] },
    { id: 'a12', points: [[1495, 690], [1495, 720]], arrows: 'end', label: ['SQL, as the caller'], at: [1495, 705] },
    { id: 'a13', points: [[1495, 860], [1495, 890]], arrows: 'end', label: ['every change'], at: [1495, 875] },
    { id: 'a14', points: [[730, 1210], [790, 1210]], arrows: 'end', label: ['flutter run'], at: [760, 1210] },
    { id: 'a15', points: [[1190, 1210], [1250, 1210]], arrows: 'both', label: ['localhost'], at: [1220, 1210] },
  ],
});

// ------------------------------------------------ development vs production

DIAGRAMS.GSUhub_Development_vs_Production = () => ({
  name: 'GSUhub_Development_vs_Production',
  title: 'GSUhub: development environment and production environment',
  width: 1720,
  height: 1020,
  nodes: [
    {
      id: 'DEV', kind: 'frame', palette: 'dev', layer: 3, x: 20, y: 40, w: 790, h: 960,
      lines: [{ t: 'DEVELOPMENT — this PC, for building and testing', b: true, size: 14 }],
    },
    {
      id: 'PC', kind: 'cube', palette: 'devPanel', layer: 2, x: 40, y: 85, w: 750, h: 700,
      lines: ['«device»', '**Developer PC**', 'Windows 11 · project folder D:\\Capstone System'],
    },
    {
      id: 'TOOLS', kind: 'panel', palette: 'devPanel', x: 65, y: 175, w: 335, h: 200,
      title: 'Development tools',
      lines: [
        'VS Code',
        'Flutter 3.47.4 · Dart 3.13.3',
        'Android SDK command-line tools',
        '(no Android Studio, no Android Emulator)',
        'JDK 17 (Gradle) · JDK 21 (Auth emulator)',
        'Node.js 24 · Docker Desktop · Git',
      ],
    },
    {
      id: 'TESTS', kind: 'panel', palette: 'devPanel', x: 65, y: 395, w: 335, h: 115,
      title: 'Automated tests',
      lines: ['flutter test: unit and widget tests', 'pgTAP and the end-to-end flows,', 'on the local Supabase stack'],
    },
    {
      id: 'LOCALF', kind: 'panel', palette: 'devPanel', x: 65, y: 530, w: 335, h: 110,
      title: 'Local-only files (gitignored)',
      lines: ['lib/firebase_options.dart', 'android/key.properties and the keystore', 'supabase/functions/.env (local secrets)'],
    },
    {
      id: 'STACK', kind: 'cube', palette: 'inner', x: 420, y: 175, w: 345, h: 140,
      lines: [
        '«execution environment»',
        '**Supabase stack (Docker)**',
        'API, Storage, Realtime :54321 · Postgres :54322',
        'the token exchange, with local secrets',
        'demo data: supabase/seed.sql',
      ],
    },
    {
      id: 'DBG', kind: 'panel', palette: 'devPanel', x: 420, y: 350, w: 330, h: 125,
      title: 'Debug build of the app',
      lines: ['tool\\run_local.cmd, or flutter run', '(Edge, localhost:5556 with -Server)', 'orange EMULATOR banner on screen', 'Android: a phone, EMULATOR_HOST = this PC'],
    },
    {
      id: 'EMU', kind: 'cube', palette: 'inner', x: 420, y: 510, w: 345, h: 130,
      lines: ['«execution environment»', '**Firebase Auth emulator**', 'localhost :9099, on Java 21', 'accounts: dart run tool/seed.dart auth'],
    },
    {
      id: 'REL', kind: 'panel', palette: 'devPanel', x: 65, y: 660, w: 685, h: 110,
      title: 'Release steps (scripts/, docs/manual_deploy.md)',
      lines: [
        'npx supabase db push · npx supabase functions deploy firebase-token-exchange',
        'scripts\\deploy_web.ps1 (or GitHub Actions on a push to main) · scripts\\build_apk.ps1',
      ],
    },
    {
      id: 'GH', kind: 'cube', palette: 'github', x: 40, y: 840, w: 750, h: 140,
      lines: [
        '«cloud»',
        '**GitHub repository (remote)**',
        'github.com/Chan2-create/GSUhub-FDRaMMS',
        'a push to main runs the "Deploy web" workflow: build, release check, Vercel',
      ],
    },
    // Production
    {
      id: 'PROD', kind: 'frame', palette: 'prod', layer: 3, x: 900, y: 40, w: 800, h: 960,
      lines: [{ t: 'PRODUCTION — live (see the deployment diagram for what is left to release)', b: true, size: 14 }],
    },
    {
      id: 'VERCEL', kind: 'cube', palette: 'cloud', x: 930, y: 110, w: 330, h: 170,
      lines: ['«cloud»', '**Vercel**', 'hosts GSUhub Web Admin (build/web)', 'gsuhub-dorsu.vercel.app', "opened in the administrator's browser"],
    },
    {
      id: 'FBP', kind: 'cube', palette: 'firebase', x: 1350, y: 110, w: 330, h: 220,
      lines: ['«cloud»', '**Firebase project gsuhub-dorsu**', 'Authentication: email and password', 'Cloud Messaging: device tokens', '', 'Spark (no-cost) plan'],
    },
    {
      id: 'SBP', kind: 'cube', palette: 'supabase', x: 930, y: 470, w: 330, h: 290,
      lines: [
        '«cloud»',
        '**Supabase project GSUhub-FDRaMMS**',
        'PostgreSQL 17: 19 tables,',
        'row level security, 46 functions',
        'Storage: private bucket "photos"',
        'Realtime',
        'Edge Function: firebase-token-exchange',
        '',
        'Singapore · free plan',
      ],
    },
    {
      id: 'PHONES', kind: 'cube', palette: 'device', x: 1350, y: 470, w: 330, h: 170,
      lines: ['«device»', '**Android phones**', 'GSUhub Mobile App (release APK)', 'com.dorsu.gsuhub · Android 8.0+', 'installed directly from the APK file'],
    },
    {
      id: 'SAME', kind: 'box', palette: 'note', align: 'tl', x: 930, y: 845, w: 750, h: 120,
      lines: [
        '**Same code, different backend**',
        'Debug builds use the Supabase stack and the Auth emulator on this PC; release builds use the live',
        'projects (lib/core/config/env.dart, app_config.dart). USE_LIVE_FIREBASE=true runs a debug build',
        'against live, with SUPABASE_URL and the publishable key. The app refuses to start with a secret',
        'key, or with the Auth emulator paired with a hosted database.',
      ],
    },
  ],
  edges: [
    { id: 'd1', points: [[585, 315], [585, 350]], arrows: 'both', label: ['localhost (HTTP)'], at: [655, 333] },
    { id: 'd2', points: [[585, 475], [585, 510]], arrows: 'both', label: ['localhost (HTTP)'], at: [655, 493] },
    { id: 'd3', points: [[400, 785], [400, 840]], arrows: 'end', label: ['git push'], at: [440, 812] },
    { id: 'p1', points: [[1260, 195], [1350, 195]], arrows: 'both', label: ['sign-in', '(JS SDK)'], at: [1305, 195] },
    { id: 'p2', points: [[1515, 330], [1515, 470]], arrows: 'both', label: ['sign-in, device token', '(Android SDK)'], at: [1515, 400] },
    { id: 'p3', points: [[1350, 560], [1260, 560]], arrows: 'both', label: ['data, photos,', 'live updates'], at: [1305, 560] },
    { id: 'p4', points: [[1095, 280], [1095, 470]], arrows: 'both', label: ['data, photos, live updates', '(supabase Dart)'], at: [1095, 375] },
    { id: 'r1', points: [[750, 680], [855, 680], [855, 230], [930, 230]], arrows: 'end', label: ['build/web:', 'deploy_web.ps1', 'or Actions'], at: [855, 450] },
    { id: 'r2', points: [[750, 715], [930, 715]], arrows: 'end', label: ['db push,', 'functions deploy'], at: [855, 715] },
    { id: 'r3', points: [[750, 750], [790, 750], [790, 800], [1515, 800], [1515, 640]], arrows: 'end', label: ['build_apk.ps1: signed APK, installed on each phone by hand'], labelWidth: 420, at: [1190, 800] },
  ],
});

// ----------------------------------------------------------- run

const wanted = process.argv.slice(2);
const names = wanted.length ? wanted : Object.keys(DIAGRAMS);
for (const name of names) {
  if (!DIAGRAMS[name]) {
    console.error(`No diagram called ${name}. Known: ${Object.keys(DIAGRAMS).join(', ')}`);
    process.exit(1);
  }
  console.log(`wrote ${render(DIAGRAMS[name]())}.svg and .drawio`);
}
