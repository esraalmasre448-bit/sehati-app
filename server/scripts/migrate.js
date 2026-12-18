import 'dotenv/config';
import { readdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { pool } from '../src/db.js';
const root = fileURLToPath(new URL('../../database/migrations/', import.meta.url));
try {
  await pool.query('CREATE SCHEMA IF NOT EXISTS sehati');
  await pool.query('CREATE TABLE IF NOT EXISTS sehati.schema_migrations (version varchar(64) PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())');
  const files = (await readdir(root)).filter(n => /^\\d{3}_.+\\.sql$/.test(n)).sort();
  for (const file of files) {
    const version = file.replace(/\\.sql$/, '');
    const found = await pool.query('SELECT 1 FROM sehati.schema_migrations WHERE version=$1', [version]);
    if (found.rowCount) { process.stdout.write('SKIP ' + version + '\\n'); continue; }
    await pool.query(await readFile(join(root, file), 'utf8'));
    await pool.query('INSERT INTO sehati.schema_migrations(version) VALUES($1) ON CONFLICT DO NOTHING', [version]);
    process.stdout.write('APPLIED ' + version + '\\n');
  }
} catch (error) {
  process.stderr.write('Migration failed: ' + error.message + '\\n');
  process.exitCode = 1;
} finally { await pool.end(); }
