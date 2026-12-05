// Writes the public schema (tables, columns, primary keys, foreign keys) as
// JSON, for the ERD in docs/diagrams/dfd-and-erd. It applies every
// migration to PGlite, as run.mjs does, and reads the catalogue, so the
// diagram is drawn from the database and not from memory.
//
//   cd tool/sql_tests && node dump_schema.mjs
//   node ../../docs/diagrams/dfd-and-erd/source/generate.mjs --png

import { PGlite } from '@electric-sql/pglite';
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '..', '..');
const migrations = join(root, 'supabase', 'migrations');
const out = join(root, 'docs', 'diagrams', 'dfd-and-erd', 'source', 'schema.json');

const db = new PGlite();
await db.exec(readFileSync(join(here, 'supabase_stub.sql'), 'utf8'));
for (const file of readdirSync(migrations).filter((f) => f.endsWith('.sql')).sort()) {
  await db.exec(readFileSync(join(migrations, file), 'utf8'));
}

const columns = await db.query(`
  select c.table_name, c.column_name, c.data_type, c.is_nullable
  from information_schema.columns c
  join information_schema.tables t
    on t.table_schema = c.table_schema and t.table_name = c.table_name
  where c.table_schema = 'public' and t.table_type = 'BASE TABLE'
  order by c.table_name, c.ordinal_position`);
const primaryKeys = await db.query(`
  select tc.table_name, kcu.column_name
  from information_schema.table_constraints tc
  join information_schema.key_column_usage kcu
    on kcu.constraint_name = tc.constraint_name and kcu.table_schema = tc.table_schema
  where tc.table_schema = 'public' and tc.constraint_type = 'PRIMARY KEY'
  order by 1, 2`);
const foreignKeys = await db.query(`
  select cl.relname as table_name, a.attname as column_name,
         cf.relname as ref_table, af.attname as ref_column
  from pg_constraint co
  join pg_class cl on cl.oid = co.conrelid
  join pg_namespace n on n.oid = cl.relnamespace
  join pg_class cf on cf.oid = co.confrelid
  join pg_attribute a on a.attrelid = co.conrelid and a.attnum = any (co.conkey)
  join pg_attribute af on af.attrelid = co.confrelid and af.attnum = any (co.confkey)
  where co.contype = 'f' and n.nspname = 'public'
  order by 1, 2`);

const tables = {};
for (const row of columns.rows) {
  (tables[row.table_name] ??= []).push({
    name: row.column_name,
    type: row.data_type,
    nullable: row.is_nullable === 'YES',
  });
}
writeFileSync(
  out,
  JSON.stringify({ tables, primaryKeys: primaryKeys.rows, foreignKeys: foreignKeys.rows }, null, 1) + '\n',
);
console.log(`${Object.keys(tables).length} tables, ${foreignKeys.rows.length} foreign keys -> ${out}`);
