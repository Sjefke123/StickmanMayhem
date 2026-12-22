// End-to-end online test: real backend + real dedicated server + separate headless game clients.
import { spawn } from 'node:child_process'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { createServer } from '../backend/src/server.js';
const root = path.resolve(import.meta.dirname, '..'), godot = process.env.GODOT || 'godot', dir = fs.mkdtempSync(path.join(os.tmpdir(), 'smo-'));
const S = createServer({ DATA_DIR: path.join(dir, 'db'), SM_INTERNAL_KEY: 'test-key', HOST: '127.0.0.1', SM_GAME_PORT: '9187', SM_GAME_BIN: godot, SM_GAME_ARGS: '--path ' + path.join(root, 'game') });
const base = 'http://127.0.0.1:' + await S.listen(0), sleep = ms => new Promise(r => setTimeout(r, ms)); let failed = 0;
const ok = (c, m) => { console.log((c ? 'ok   ' : 'FAIL ') + m); if (!c) failed++; };
const token = async u => (await (await fetch(base + '/api/v1/auth/register', { method: 'POST', body: JSON.stringify({ username: u, password: 'password1' }) })).json()).token;
const bot = (name, ...a) => { const o = { out: '' }; const p = spawn(godot, ['--headless', '--path', path.join(root, 'game'), '--', '--netbot', 'url=' + base, 'name=' + name, ...a], { env: { ...process.env, HOME: process.env.HOME, XDG_DATA_HOME: path.join(dir, name) } }); p.stdout.on('data', d => o.out += d); p.stderr.on('data', d => o.out += d); o.done = new Promise(r => p.on('exit', c => { o.code = c; r(); })); return o; };
const until = async (f, ms) => { for (let t = 0; t < ms; t += 100) { if (await f()) return true; await sleep(100); } return false; };
const status = async () => (await fetch(base + '/api/v1/status')).json();
ok(await until(async () => (await status()).game_server, 15000), 'dedicated server reports itself to the backend');
const [ta, tb] = [await token('Alpha'), await token('Bravo')];
const a = bot('Alpha', 'token=' + ta, 'do=queue', 'mode=ranked', 'drop=1'), b = bot('Bravo', 'token=' + tb, 'do=queue', 'mode=ranked'), h = bot('Host', 'do=create', 'n=2');
await until(() => /ROOM (\w{5})/.test(h.out), 15000); const code = /ROOM (\w{5})/.exec(h.out)?.[1]; const j = bot('Joiner', 'do=join:' + code), x = bot('Lost', 'do=join:ZZZZZ');
await Promise.all([a, b, h, j, x].map(p => p.done));
for (const [p, n] of [[a, 'Alpha'], [b, 'Bravo'], [h, 'Host'], [j, 'Joiner']]) ok(p.code === 0 && /RESULT/.test(p.out) && +/moved=(\d+)/.exec(p.out)[1] > 100, `${n} finished a battle: ${/RESULT.*/.exec(p.out)?.[0]}`);
ok(/dropping connection/.test(a.out) && (a.out.match(/"t":"welcome"/g) || []).length === 2, 'dropped player reconnected into the running battle');
const w = o => /winner=(-?\d+)/.exec(o.out)?.[1]; ok(w(a) === w(b), 'both players saw the same winner'); ok(/Room not found/.test(x.out), 'wrong room code is refused');
const lb = await (await fetch(base + '/api/v1/leaderboard')).json(); ok(w(a) === '-1' || (lb.rows.length === 1 && lb.rows[0].value === 1), 'winner is on the leaderboard: ' + JSON.stringify(lb.rows));
const el = await (await fetch(base + '/api/v1/leaderboard?board=elo')).json(), prof = await (await fetch(base + '/api/v1/players/Alpha')).json(); ok(el.rows.length === 2 && (w(a) === '-1' || el.rows[0].value > 1000 && el.rows[1].value < 1000) && prof.matches[0].mode === 'ranked', 'ranked battle changed both ratings: ' + JSON.stringify(el.rows));
// leaving a ranked battle halfway is a loss; guests and secret weapons are refused
const q = bot('Quit', 'token=' + ta, 'do=queue', 'mode=ranked', 'quit=1'), r2 = bot('Stay', 'token=' + tb, 'do=queue', 'mode=ranked'), g = bot('Guest', 'do=queue', 'mode=ranked', 'loadout=pencil,fish'); await Promise.all([q, r2, g].map(p => p.done));
const p2 = await (await fetch(base + '/api/v1/players/Alpha')).json(); ok(p2.matches.length === 2 && !p2.matches[0].won && /RESULT/.test(r2.out), 'walking out counts as a loss'); ok(/Sign in to play ranked/.test(g.out), 'a guest cannot play ranked');
const s1 = bot('Cheat', 'do=create', 'n=2', 'loadout=pencil,fish'); await until(() => /ROOM (\w{5})/.test(s1.out), 15000); const s2 = bot('Fair', 'do=join:' + /ROOM (\w{5})/.exec(s1.out)?.[1]); await Promise.all([s1.done, s2.done]); ok(/LOADOUTS .*sword/.test(s2.out) && !/LOADOUTS .*(pencil|fish)/.test(s2.out), 'secret weapons without an account are swapped: ' + /LOADOUTS.*/.exec(s2.out)?.[0]);
ok(![a, b, h, j, q, r2, s1, s2].some(p => /SCRIPT ERROR/.test(p.out)), 'no script errors in the clients'); if (failed) for (const p of [a, b, h, j]) console.log(p.out.slice(-1500), '\n----');
await S.close(); process.exit(failed ? 1 : 0);
