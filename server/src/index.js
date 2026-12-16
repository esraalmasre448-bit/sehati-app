'use strict';
const fs = require('fs');
const path = require('path');
const Fastify = require('fastify');
const { Pool } = require('pg');

const app = Fastify({ logger: true });
const pool = process.env.DATABASE_URL
  ? new Pool({ connectionString: process.env.DATABASE_URL, max: 10 })
  : null;

async function dbOk() {
  if (!pool) return false;
  try { await pool.query('select 1'); return true; } catch (e) { return false; }
}

async function migrate() {
  if (!pool) return;
  await pool.query('create table if not exists schema_migrations (name text primary key, applied_at timestamptz not null default now())');
  const dir = path.join(__dirname, '..', 'migrations');
  const files = fs.readdirSync(dir).filter(f => f.endsWith('.sql')).sort();
  for (const f of files) {
    const done = await pool.query('select 1 from schema_migrations where name=$1', [f]);
    if (done.rowCount) continue;
    const client = await pool.connect();
    try {
      await client.query('begin');
      await client.query(fs.readFileSync(path.join(dir, f), 'utf8'));
      await client.query('insert into schema_migrations(name) values ($1)', [f]);
      await client.query('commit');
      app.log.info({ migration: f }, 'applied');
    } catch (e) {
      await client.query('rollback');
      throw e;
    } finally {
      client.release();
    }
  }
}

app.get('/health', async () => ({
  ok: true,
  service: 'sehati-server',
  db: await dbOk(),
  time: new Date().toISOString(),
}));

async function start() {
  for (let i = 0; i < 20; i++) {
    try { await migrate(); break; }
    catch (e) {
      if (i === 19) throw e;
      app.log.warn('database not ready, retrying...');
      await new Promise(r => setTimeout(r, 2000));
    }
  }
  await app.listen({ port: Number(process.env.PORT || 3000), host: '0.0.0.0' });
}
start().catch(e => { app.log.error(e); process.exit(1); });
