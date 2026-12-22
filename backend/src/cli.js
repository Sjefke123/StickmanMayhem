// node src/cli.js create-admin <username>   (password is read from ADMIN_PASSWORD or typed; it is never an argument)
import readline from 'node:readline/promises'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { openDb } from './db.js'; import { hashPw, validUser } from './auth.js';
const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..'); try { process.loadEnvFile(path.join(root, '.env')); } catch {}
const [cmd, user] = process.argv.slice(2);
if (cmd !== 'create-admin' || !validUser(user)) { console.error('Usage: node src/cli.js create-admin <username>  (3-16 letters, digits, _ or -)'); process.exit(1); }
let pw = process.env.ADMIN_PASSWORD; if (!pw) { const rl = readline.createInterface({ input: process.stdin, output: process.stdout }); pw = await rl.question('Password (12+ characters): '); rl.close(); }
if (!pw || pw.length < 12) { console.error('Use at least 12 characters.'); process.exit(1); }
const db = openDb(path.resolve(root, process.env.DATA_DIR || './data')), h = await hashPw(pw);
db.run("INSERT INTO users(username,pass,role,created) VALUES(?,?,'admin',?) ON CONFLICT(username) DO UPDATE SET pass=excluded.pass, role='admin'", user, h, Date.now()); db.run('DELETE FROM sessions WHERE user_id=(SELECT id FROM users WHERE username=?)', user);
console.log(`Admin ${user} is ready.`); db.close();
