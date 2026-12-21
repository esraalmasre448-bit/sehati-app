import 'dotenv/config';
import { pool } from '../src/db.js';
const email = (process.argv[2] || '').trim().toLowerCase();
if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
  process.stderr.write('Usage: npm run promote-admin -- user@example.com\n');
  process.exitCode = 2;
} else {
  try {
    const r = await pool.query("UPDATE sehati.users SET role='admin',updated_at=now() WHERE lower(email)=$1 RETURNING id,email,role", [email]);
    if (!r.rowCount) { process.stderr.write('No account found. Register it first.\n'); process.exitCode = 1; }
    else process.stdout.write(JSON.stringify(r.rows[0]) + '\n');
  } catch (e) { process.stderr.write('Admin promotion failed: ' + e.message + '\n'); process.exitCode = 1; }
  finally { await pool.end(); }
}
