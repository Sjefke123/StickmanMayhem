import test from 'node:test'; import assert from 'node:assert/strict'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import crypto from 'node:crypto';
import { createServer } from '../backend/src/server.js';
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sm-')), S = createServer({ DATA_DIR: dir, SM_INTERNAL_KEY: 'k', HOST: '127.0.0.1' }); let base;
const call = async (m, p, b, t, h = {}) => { const r = await fetch(base + '/api/v1' + p, { method: m, body: b === undefined ? undefined : Buffer.isBuffer(b) ? b : JSON.stringify(b), headers: { ...(t ? { Authorization: 'Bearer ' + t } : {}), ...h } }); return { s: r.status, d: await r.json(), h: r.headers }; };
const internal = (p, b, k = 'k') => fetch(base + p, { method: 'POST', headers: { 'X-Internal-Key': k }, body: JSON.stringify(b) });
test.before(async () => { base = 'http://127.0.0.1:' + await S.listen(0); }); test.after(() => S.close());
let ann, bob, adm;
test('accounts', async () => {
  let r = await call('POST', '/auth/register', { username: 'Ann', password: 'password1' }); assert.equal(r.s, 200); ann = r.d.token; assert.match(r.h.get('set-cookie'), /HttpOnly; SameSite=Strict/);
  bob = (await call('POST', '/auth/register', { username: 'Bob', password: 'password2' })).d.token;
  assert.equal((await call('POST', '/auth/register', { username: 'ann', password: 'password1' })).s, 409); assert.equal((await call('POST', '/auth/register', { username: 'a', password: 'password1' })).s, 400); assert.equal((await call('POST', '/auth/register', { username: 'abcd', password: 'short' })).s, 400);
  assert.equal((await call('POST', '/auth/login', { username: 'Ann', password: 'nope' })).s, 401); assert.equal((await call('POST', '/auth/login', { username: 'ANN', password: 'password1' })).s, 200);
  assert.equal((await call('GET', '/me')).s, 401); assert.equal((await call('GET', '/me', undefined, ann)).d.user.username, 'Ann');
  const raw = JSON.stringify(S.db.all('SELECT * FROM users')) + JSON.stringify(S.db.all('SELECT * FROM sessions')); assert.ok(!raw.includes('password1') && !raw.includes(ann));
});
test('cloud save and boards', async () => {
  assert.equal((await call('PUT', '/me/save', { save: { xp: 500, coins: 5, stats: { best_wave: 7 } } }, ann)).s, 200); assert.equal((await call('GET', '/me/save', undefined, ann)).d.save.xp, 500); assert.equal((await call('PUT', '/me/save', { save: 'x' }, ann)).s, 400);
  assert.deepEqual((await call('GET', '/leaderboard?board=best_wave')).d.rows, [{ username: 'Ann', value: 7 }]); assert.equal((await call('GET', '/leaderboard?board=zz')).s, 400);
  assert.equal((await internal('/internal/result', { players: [{ username: 'Ann', won: true, kos: 2, damage: 90.4 }] }, 'wrong')).status, 403); assert.equal((await internal('/internal/result', { players: [{ username: 'Ann', won: true, kos: 2, damage: 90.4 }, { username: 'Bob', won: false, kos: 0, damage: 5 }] })).status, 200);
  assert.deepEqual((await call('GET', '/leaderboard')).d.rows, [{ username: 'Ann', value: 1 }]); assert.equal((await call('GET', '/players/ann')).d.online.kos, 2);
});
test('ranked, profiles and edited saves', async () => {
  const play = (w, l, mode = 'ranked') => internal('/internal/result', { mode, arena: 'castle', players: [{ username: w, won: true, kos: 2, damage: 200 }, { username: l, won: false, kos: 0, damage: 50 }] }).then(r => r.json());
  const e = await play('Bob', 'Ann'); assert.deepEqual(e.elo, { Bob: [1016, 16], Ann: [984, -16] }); assert.deepEqual((await call('GET', '/leaderboard?board=elo')).d.rows.map(r => r.username), ['Bob', 'Ann']);
  const p = (await call('GET', '/players/Ann')).d; assert.equal(p.matches[0].delta, -16); assert.deepEqual(p.matches[0].others, ['Bob']); assert.equal(p.online.streak, 0);
  await play('Bob', 'Ann', '1v1'); assert.equal((await call('GET', '/me', undefined, bob)).d.online.elo, 1016, 'casual leaves the rating alone'); for (let i = 0; i < 8; i++) await play('Bob', 'Ann'); assert.equal((await play('Bob', 'Ann')).elo.Bob[1], 0, 'no farming the same opponent');
  assert.equal((await call('PUT', '/me/save', { save: { xp: 290000, weapons: ['sword', 'fish'], owned: ['skin:paper'], stats: { best_endless: 44 } } }, ann)).d.level < 25, true, 'impossible growth does not reach the board'); assert.deepEqual((await call('GET', '/leaderboard?board=best_endless')).d.rows, [{ username: 'Ann', value: 44 }]);
  const v = await (await internal('/internal/verify', { token: ann })).json(); assert.ok(v.username === 'Ann' && v.saved && v.weapons.includes('fish') && v.owned[0] === 'skin:paper'); assert.equal((await (await internal('/internal/verify', { token: 'nope' })).json()).username, '');
});
test('friends and presence', async () => {
  assert.equal((await call('POST', '/friends', { username: 'bob' }, ann)).s, 200); assert.equal((await call('GET', '/friends', undefined, bob)).d.friends[0].status, 'incoming'); assert.equal((await call('POST', '/friends/accept', { username: 'Ann' }, bob)).s, 200);
  assert.equal((await call('GET', '/status')).d.game_server, false); assert.equal((await call('GET', '/status')).d.online, null);
  await internal('/internal/presence', { users: { Bob: 'ABCDE' }, online: 1, battles: 0 }); const f = (await call('GET', '/friends', undefined, ann)).d.friends[0]; assert.ok(f.online && f.room === 'ABCDE'); assert.equal((await call('GET', '/status')).d.online, 1);
});
test('community', async () => {
  assert.equal((await call('POST', '/threads', { cat: 'bug', title: 'Hello there', body: 'text here' })).s, 401); const id = (await call('POST', '/threads', { cat: 'bug', title: '<b>Hello</b>', body: 'text here' }, ann)).d.id;
  assert.equal((await call('POST', `/threads/${id}/replies`, { body: 'yo' }, bob)).s, 200); assert.equal((await call('GET', '/threads/' + id)).d.replies.length, 1); assert.equal((await call('GET', '/threads?cat=bug')).d.threads[0].replies, 1); assert.equal((await call('POST', '/reports', { kind: 'bug', body: 'it broke' })).s, 200);
});
test('admin roles, releases, downloads', async () => {
  for (const p of ['overview', 'releases', 'news', 'reports', 'users', 'community']) { assert.equal((await call('GET', '/admin/' + p)).s, 401, p); assert.equal((await call('GET', '/admin/' + p, undefined, ann)).s, 403, p); }
  S.db.run("UPDATE users SET role='admin' WHERE username='Bob'"); adm = bob; assert.equal((await call('GET', '/admin/overview', undefined, adm)).s, 200);
  const mk = await call('POST', '/admin/releases', { platform: 'android', version: '9.0.0', version_code: 900, changelog: 'New stuff' }, adm); assert.equal(mk.s, 200); const id = mk.d.id;
  assert.equal((await call('PATCH', '/admin/releases/' + id, { published: true }, adm)).s, 400, 'cannot publish without a file'); assert.equal((await call('PUT', `/admin/releases/${id}/file`, Buffer.from('not an apk at all'), adm)).s, 400);
  const apk = Buffer.concat([Buffer.from('504b0304', 'hex'), crypto.randomBytes(200000)]), h = crypto.createHash('sha256').update(apk).digest('hex'); assert.equal((await call('PUT', `/admin/releases/${id}/file`, apk, adm)).d.sha256, h);
  const before = (await call('GET', '/release/latest')).d.release; assert.notEqual(before?.version, '9.0.0'); await call('PATCH', '/admin/releases/' + id, { published: true }, adm); const r = (await call('GET', '/release/latest')).d.release; assert.equal(r.version, '9.0.0');
  const f = await fetch(base + r.url), got = Buffer.from(await f.arrayBuffer()); assert.equal(crypto.createHash('sha256').update(got).digest('hex'), r.sha256); assert.equal(f.headers.get('content-type'), 'application/vnd.android.package-archive'); const pr = await fetch(base + r.url, { headers: { Range: 'bytes=10-19' } }); assert.equal(pr.status, 206); assert.equal((await pr.arrayBuffer()).byteLength, 10);
  assert.equal((await call('POST', '/admin/news', { title: 'Big news', body: 'Body text', published: true, tag: 'news' }, adm)).s, 200); assert.ok((await call('GET', '/news')).d.news.some(n => n.title === 'Big news'));
  const uid = S.db.get("SELECT id FROM users WHERE username='Ann'").id; await call('PATCH', '/admin/users/' + uid, { role: 'moderator' }, adm); assert.equal((await call('GET', '/admin/reports', undefined, ann)).s, 200); assert.equal((await call('POST', '/admin/releases', {}, ann)).s, 403); assert.equal((await call('PATCH', '/admin/users/' + S.db.get("SELECT id FROM users WHERE username='Bob'").id, { banned: true }, ann)).s, 403);
  await call('PATCH', '/admin/users/' + uid, { banned: true }, adm); assert.equal((await call('GET', '/me', undefined, ann)).s, 401);
});
test('web safety', async () => {
  const ck = 'sm_session=' + adm; assert.equal((await call('PUT', '/admin/config', { announcement: 'x' }, null, { Cookie: ck })).s, 401, 'cookie write without header is refused'); assert.equal((await call('PUT', '/admin/config', { announcement: 'x' }, null, { Cookie: ck, 'X-Requested-With': 'mayhem' })).s, 200);
  for (const p of ['/../backend/package.json', '/%2e%2e/backend/package.json', '/game/%2e%2e%2f%2e%2e%2fREADME.md', '/media-files/%2e%2e%2fmayhem.db', '/src/build.js']) { const r = await fetch(base + p); assert.equal(r.status, 404, p); }
  assert.equal((await call('POST', '/auth/login', Buffer.from('x'.repeat(100000)))).s, 413); let last; for (let i = 0; i < 15; i++) last = (await call('POST', '/auth/login', { username: 'Zed', password: 'x' })).s; assert.equal(last, 429); assert.ok((await fetch(base + '/')).headers.get('content-security-policy').includes("object-src 'none'"));
});
