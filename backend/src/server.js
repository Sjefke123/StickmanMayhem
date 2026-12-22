// Stickman Mayhem backend: website, API, admin and the WebSocket gateway to the game server. No npm packages needed.
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import net from 'node:net'; import zlib from 'node:zlib'; import crypto from 'node:crypto';
import { spawn } from 'node:child_process'; import { fileURLToPath } from 'node:url'; import { pipeline } from 'node:stream/promises'; import { Transform } from 'node:stream';
import { openDb } from './db.js'; import { hashPw, checkPw, newSession, userByToken, sha, RANK, safeEq, validUser } from './auth.js';

const here = path.dirname(fileURLToPath(import.meta.url)), ROOT = path.join(here, '../..');
const MIME = { '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.json': 'application/json', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp', '.svg': 'image/svg+xml', '.ico': 'image/x-icon', '.woff2': 'font/woff2', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.mp4': 'video/mp4', '.webm': 'video/webm', '.xml': 'application/xml', '.txt': 'text/plain; charset=utf-8', '.apk': 'application/vnd.android.package-archive', '.aab': 'application/octet-stream', '.zip': 'application/zip', '.webmanifest': 'application/manifest+json' };
class Err extends Error { constructor(code, msg) { super(msg); this.code = code; } }
const bad = m => new Err(400, m), now = () => Date.now();

export function createServer(opt = {}) {
  const env = { ...process.env, ...opt }, dataDir = path.resolve(here, '..', env.DATA_DIR || './data'), site = env.SITE_DIR || path.join(ROOT, 'website'), web = env.WEB_DIR || path.join(ROOT, 'build/web');
  const db = openDb(dataDir), key = env.SM_INTERNAL_KEY || crypto.randomBytes(32).toString('hex'), gamePort = +(env.SM_GAME_PORT || 9080), https = (env.PUBLIC_URL || '').startsWith('https');
  let live = { at: 0 }; const presence = new Map();
  seed();

  function seed() {
    const f = path.join(site, 'data/releases.json');
    if (fs.existsSync(f)) for (const r of JSON.parse(fs.readFileSync(f)).releases) {
      const src = path.join(ROOT, r.path || ''); if (!r.path || !fs.existsSync(src)) continue;
      db.run('INSERT OR IGNORE INTO releases(platform,version,version_code,changelog,min_os,file,size,sha256,published,created) VALUES(?,?,?,?,?,?,?,?,1,?)', r.platform, r.version, r.version_code, r.changelog, r.min_os, 'build:' + r.path, r.size, r.sha256, Date.parse(r.date));
    }
    const n = path.join(site, 'data/news.json');
    if (fs.existsSync(n)) for (const x of JSON.parse(fs.readFileSync(n)).news) db.run('INSERT OR IGNORE INTO news(slug,title,tag,body,published,created) VALUES(?,?,?,?,1,?)', x.slug, x.title, x.tag, x.body, Date.parse(x.date));
  }

  // --- helpers ---------------------------------------------------------------------------------------------------
  const buckets = new Map();
  const ip = q => (env.TRUST_PROXY === '1' && q.headers['x-forwarded-for'] ? q.headers['x-forwarded-for'].split(',').pop().trim() : q.socket.remoteAddress) || '?';
  function limit(q, name, max, ms) { const k = name + ip(q), b = buckets.get(k); if (!b || b.t < now()) { buckets.set(k, { n: 1, t: now() + ms }); return; } if (++b.n > max) throw new Err(429, 'Too many requests. Wait a moment and try again.'); }
  const sweep = setInterval(() => { for (const [k, b] of buckets) if (b.t < now()) buckets.delete(k); db.run('DELETE FROM sessions WHERE expires<?', now()); }, 60e3); sweep.unref();
  async function body(q, max = 64e3) { let n = 0; const a = []; for await (const c of q) { n += c.length; if (n > max) throw new Err(413, 'That is too large.'); a.push(c); } if (!n) return {}; try { const j = JSON.parse(Buffer.concat(a)); if (!j || typeof j !== 'object') throw 0; return j; } catch { throw bad('Invalid JSON.'); } }
  const str = (v, min, max, what) => { if (typeof v !== 'string' || v.trim().length < min || v.length > max) throw bad(`${what}: use ${min} to ${max} characters.`); return v.trim(); };
  const cookie = q => /(?:^|; )sm_session=([^;]+)/.exec(q.headers.cookie || '')?.[1];
  function who(q) {
    const h = q.headers.authorization; if (h?.startsWith('Bearer ')) return userByToken(db, h.slice(7));
    if (q.method !== 'GET' && q.headers['x-requested-with'] !== 'mayhem') return null; // cookie writes need our own header (CSRF)
    return userByToken(db, cookie(q));
  }
  const need = (q, role = 'player') => { const u = who(q); if (!u) throw new Err(401, 'Sign in first.'); if (RANK[u.role] < RANK[role]) throw new Err(403, 'Your account may not do this.'); return u; };
  const log = (u, a) => db.run('INSERT INTO audit(who,action,created) VALUES(?,?,?)', u.username, a, now());
  const pub = u => ({ username: u.username, role: u.role, created: u.created });
  const setCookie = (s, t) => s.setHeader('Set-Cookie', `sm_session=${t}; Path=/; HttpOnly; SameSite=Strict; Max-Age=${t ? 5184000 : 0}${https ? '; Secure' : ''}`);
  const rel = r => r && ({ id: r.id, platform: r.platform, version: r.version, version_code: r.version_code, changelog: r.changelog, min_os: r.min_os, size: r.size, sha256: r.sha256, date: new Date(r.created).toISOString(), url: r.url || `/downloads/${r.id}/${fileName(r)}`, file: r.url ? '' : fileName(r) });
  const EXT = { android: '.apk', windows: '.zip', linux: '.zip', aab: '.aab' }, fileName = r => `StickmanMayhem-${r.version}-${r.platform}${EXT[r.platform]}`;
  const relPath = r => r.file.startsWith('build:') ? path.join(ROOT, r.file.slice(6)) : path.join(dataDir, 'releases', r.file);
  const cfg = () => Object.fromEntries(db.all('SELECT k,v FROM config').map(r => [r.k, r.v]));
  const status = () => { const on = now() - live.at < 15e3; return { api: true, game_server: on, online: on ? live.online : null, battles: on ? live.battles : null, queued: on ? live.queued : null }; };
  const slug = s => s.toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 60) || 'post';
  async function upload(q, file, max) {
    const h = crypto.createHash('sha256'); let n = 0, first; const tmp = file + '.part';
    const t = new Transform({ transform(c, _e, cb) { first ??= Buffer.from(c.subarray(0, 12)); n += c.length; if (n > max) return cb(new Err(413, 'That file is too large.')); h.update(c); cb(null, c); } });
    try { await pipeline(q, t, fs.createWriteStream(tmp)); } catch (e) { fs.rmSync(tmp, { force: true }); throw e; }
    if (!n) { fs.rmSync(tmp, { force: true }); throw bad('The file is empty.'); }
    return { size: n, sha256: h.digest('hex'), first, keep: () => fs.renameSync(tmp, file), drop: () => fs.rmSync(tmp, { force: true }) };
  }

  // --- API -------------------------------------------------------------------------------------------------------
  const R = []; const on = (m, p, f) => R.push([m, new RegExp('^' + p.replace(/:(\w+)/g, '(?<$1>[^/]+)') + '$'), f]);
  on('GET', '/status', () => ({ ...status(), version: rel(db.get("SELECT * FROM releases WHERE platform='android' AND published=1 ORDER BY version_code DESC LIMIT 1"))?.version ?? null }));
  on('GET', '/config', () => { const c = cfg(); return { announcement: c.announcement || '', maintenance: c.maintenance === '1', contact: env.CONTACT_EMAIL || '' }; });
  on('GET', '/release/latest', (q, _p, u) => ({ release: rel(db.get('SELECT * FROM releases WHERE platform=? AND published=1 ORDER BY version_code DESC LIMIT 1', u.searchParams.get('platform') || 'android')) || null }));
  on('GET', '/releases', () => ({ releases: db.all('SELECT * FROM releases WHERE published=1 ORDER BY created DESC, id DESC LIMIT 100').map(rel) }));
  on('GET', '/news', () => ({ news: db.all('SELECT slug,title,tag,body,created FROM news WHERE published=1 ORDER BY created DESC LIMIT 100').map(n => ({ ...n, date: new Date(n.created).toISOString() })) }));
  on('GET', '/media', () => ({ media: db.all('SELECT id,kind,title,file FROM media ORDER BY id DESC').map(m => ({ ...m, url: '/media-files/' + m.file })) }));
  on('GET', '/leaderboard', (_q, _p, u) => {
    const b = u.searchParams.get('board') || 'wins';
    const on_ = (c, w, x = '') => `SELECT u.username,o.${c} value FROM online o JOIN users u ON u.id=o.user_id WHERE ${w} AND u.banned=0 ORDER BY value DESC${x} LIMIT 100`, sv = (c, w) => `SELECT u.username,s.${c} value FROM saves s JOIN users u ON u.id=s.user_id WHERE s.${c}>${w} AND u.banned=0 ORDER BY value DESC LIMIT 100`;
    const s = { wins: on_('wins', 'o.wins>0', ',o.losses'), elo: on_('elo', 'o.ranked>0', ',o.wins DESC'), streak: on_('best_streak', 'o.best_streak>1'), best_wave: sv('best_wave', 0), best_endless: sv('best_endless', 0), level: sv('level', 1) }[b];
    if (!s) throw bad('Unknown board.'); return { board: b, verified: ['wins', 'elo', 'streak'].includes(b), rows: db.all(s) };
  });
  const profile = u => ({ username: u.username, joined: u.created, online: db.get('SELECT wins,losses,kos,damage,elo,peak,ranked,streak,best_streak FROM online WHERE user_id=?', u.id) || null, ...(db.get('SELECT level,best_wave,best_endless FROM saves WHERE user_id=?', u.id) || {}),
    matches: db.all('SELECT m.id,m.mode,m.arena,m.created,p.won,p.kos,p.damage,p.delta FROM match_players p JOIN matches m ON m.id=p.match_id WHERE p.user_id=? ORDER BY m.id DESC LIMIT 15', u.id).map(m => ({ ...m, won: !!m.won, others: db.all('SELECT u.username FROM match_players p JOIN users u ON u.id=p.user_id WHERE p.match_id=? AND p.user_id<>?', m.id, u.id).map(x => x.username) })) });
  on('GET', '/players/:name', (_q, p) => { const u = db.get('SELECT * FROM users WHERE username=? AND banned=0', decodeURIComponent(p.name)); if (!u) throw new Err(404, 'Player not found.'); return profile(u); });
  on('POST', '/auth/register', async (q, _p, _u, s) => {
    limit(q, 'reg', 8, 36e5); const b = await body(q); if (!validUser(b.username)) throw bad('Username: 3 to 16 letters, digits, _ or -.');
    if (typeof b.password !== 'string' || b.password.length < 8 || b.password.length > 200) throw bad('Password: at least 8 characters.');
    if (db.get('SELECT 1 FROM users WHERE username=?', b.username)) throw new Err(409, 'That username is taken.');
    const h = await hashPw(b.password); let id; try { id = db.run('INSERT INTO users(username,pass,created) VALUES(?,?,?)', b.username, h, now()).lastInsertRowid; } catch { throw new Err(409, 'That username is taken.'); }
    const t = newSession(db, id); setCookie(s, t); return { token: t, user: pub(db.get('SELECT * FROM users WHERE id=?', id)) };
  });
  on('POST', '/auth/login', async (q, _p, _u, s) => {
    limit(q, 'login', 12, 9e5); const b = await body(q), u = db.get('SELECT * FROM users WHERE username=?', String(b.username || ''));
    if (!await checkPw(String(b.password || ''), u?.pass) || !u) throw new Err(401, 'Wrong username or password.'); if (u.banned) throw new Err(403, 'This account is blocked.');
    const t = newSession(db, u.id); setCookie(s, t); return { token: t, user: pub(u) };
  });
  on('POST', '/auth/logout', (q, _p, _u, s) => { const t = q.headers.authorization?.slice(7) || cookie(q); if (t && who(q)) db.run('DELETE FROM sessions WHERE hash=?', sha(t)); setCookie(s, ''); return { ok: true }; });
  on('GET', '/me', q => { const u = need(q); return { user: pub(u), online: profile(u).online, matches: profile(u).matches, progress: db.get('SELECT level,best_wave,best_endless,updated FROM saves WHERE user_id=?', u.id) || null }; });
  on('DELETE', '/me', async (q, _p, _u, s) => { const u = need(q), b = await body(q); if (!await checkPw(String(b.password || ''), u.pass)) throw new Err(403, 'Wrong password.'); db.run('DELETE FROM users WHERE id=?', u.id); setCookie(s, ''); return { ok: true }; });
  on('GET', '/me/save', q => { const u = need(q), r = db.get('SELECT json,updated FROM saves WHERE user_id=?', u.id); return { save: r ? JSON.parse(r.json) : null, updated: r?.updated ?? 0 }; });
  on('PUT', '/me/save', async q => {
    const u = need(q); limit(q, 'save', 60, 6e4); const s = (await body(q)).save; if (!s || typeof s !== 'object' || !Number.isFinite(s.xp)) throw bad('Invalid save.');
    const old = db.get('SELECT * FROM saves WHERE user_id=?', u.id), xp = Math.max(0, Math.min(s.xp, 3e5));
    // The game runs on the player's own device, so a save can be edited. Boards only follow growth that is possible: a generous amount per hour since the last save.
    const room = old ? (old.trusted_xp || 0) + 3000 + (now() - old.updated) / 36e5 * 9000 : 3e5, ok = Math.floor(Math.min(xp, room)), odd = xp > room + 2000 ? 1 : 0;
    let l = 1; while (ok >= 30 * l * (l + 3) && l < 99) l++;
    const top = (v, m) => Math.max(0, Math.min(m, Math.floor(+v || 0))), w = top(s.stats?.best_wave, 200), e = top(s.stats?.best_endless, 2000);
    db.run('INSERT INTO saves(user_id,json,level,best_wave,updated,best_endless,trusted_xp,flags) VALUES(?,?,?,?,?,?,?,?) ON CONFLICT(user_id) DO UPDATE SET json=excluded.json,level=excluded.level,best_wave=max(best_wave,excluded.best_wave),best_endless=max(best_endless,excluded.best_endless),trusted_xp=excluded.trusted_xp,flags=flags+excluded.flags,updated=excluded.updated', u.id, JSON.stringify(s), l, w, now(), e, ok, odd); return { ok: true, level: l };
  });
  on('GET', '/friends', q => { const u = need(q); const on = now() - live.at < 15e3;
    return { friends: db.all('SELECT u.username, f.ok, f.a FROM friends f JOIN users u ON u.id=CASE WHEN f.a=? THEN f.b ELSE f.a END WHERE f.a=? OR f.b=? ORDER BY u.username', u.id, u.id, u.id).map(f => { const k = f.username.toLowerCase(), o = f.ok && on && presence.has(k); return { username: f.username, status: f.ok ? 'friend' : f.a === u.id ? 'outgoing' : 'incoming', online: !!o, room: (o && presence.get(k)) || '' }; }) }; });
  on('POST', '/friends', async q => { const u = need(q); limit(q, 'friend', 30, 6e5); const f = db.get('SELECT * FROM users WHERE username=? AND banned=0', String((await body(q)).username || '')); if (!f) throw new Err(404, 'Player not found.'); if (f.id === u.id) throw bad('You cannot add yourself.');
    if (db.get('SELECT 1 FROM friends WHERE a=? AND b=?', f.id, u.id)) db.run('UPDATE friends SET ok=1 WHERE a=? AND b=?', f.id, u.id); else db.run('INSERT OR IGNORE INTO friends(a,b) VALUES(?,?)', u.id, f.id); return { ok: true }; });
  on('POST', '/friends/accept', async q => { const u = need(q), f = db.get('SELECT id FROM users WHERE username=?', String((await body(q)).username || '')); if (!f || !db.run('UPDATE friends SET ok=1 WHERE a=? AND b=?', f.id, u.id).changes) throw new Err(404, 'No request from that player.'); return { ok: true }; });
  on('DELETE', '/friends/:name', (q, p) => { const u = need(q), f = db.get('SELECT id FROM users WHERE username=?', decodeURIComponent(p.name)); if (f) db.run('DELETE FROM friends WHERE (a=? AND b=?) OR (a=? AND b=?)', u.id, f.id, f.id, u.id); return { ok: true }; });
  const CATS = ['discussion', 'feedback', 'bug', 'suggestion'];
  on('GET', '/threads', (_q, _p, u) => { const c = u.searchParams.get('cat'); return { threads: db.all(`SELECT t.id,t.cat,t.title,t.created,t.bumped,t.locked,u.username author,(SELECT count(*) FROM replies r WHERE r.thread_id=t.id AND r.hidden=0) replies FROM threads t LEFT JOIN users u ON u.id=t.user_id WHERE t.hidden=0 AND (?1='' OR t.cat=?1) ORDER BY t.bumped DESC LIMIT 100`, CATS.includes(c) ? c : '') }; });
  on('GET', '/threads/:id', (_q, p) => { const t = db.get('SELECT t.*,u.username author FROM threads t LEFT JOIN users u ON u.id=t.user_id WHERE t.id=? AND t.hidden=0', +p.id); if (!t) throw new Err(404, 'Topic not found.'); delete t.user_id; return { thread: t, replies: db.all('SELECT r.id,r.body,r.created,u.username author,u.role FROM replies r LEFT JOIN users u ON u.id=r.user_id WHERE r.thread_id=? AND r.hidden=0 ORDER BY r.id LIMIT 500', t.id) }; });
  on('POST', '/threads', async q => { const u = need(q); limit(q, 'thread', 6, 6e5); const b = await body(q); if (!CATS.includes(b.cat)) throw bad('Pick a category.'); return { id: Number(db.run('INSERT INTO threads(user_id,cat,title,body,created,bumped) VALUES(?,?,?,?,?,?)', u.id, b.cat, str(b.title, 4, 100, 'Title'), str(b.body, 4, 5000, 'Message'), now(), now()).lastInsertRowid) }; });
  on('POST', '/threads/:id/replies', async (q, p) => { const u = need(q); limit(q, 'reply', 20, 6e5); const t = db.get('SELECT * FROM threads WHERE id=? AND hidden=0', +p.id); if (!t) throw new Err(404, 'Topic not found.'); if (t.locked) throw new Err(403, 'This topic is closed.'); db.run('INSERT INTO replies(thread_id,user_id,body,created) VALUES(?,?,?,?)', t.id, u.id, str((await body(q)).body, 1, 5000, 'Message'), now()); db.run('UPDATE threads SET bumped=? WHERE id=?', now(), t.id); return { ok: true }; });
  on('POST', '/reports', async q => { limit(q, 'report', 6, 6e5); const b = await body(q); if (!['problem', 'bug', 'player', 'post', 'contact'].includes(b.kind)) throw bad('Pick a type.'); return { ok: true, id: Number(db.run('INSERT INTO reports(kind,contact,body,meta,user_id,created) VALUES(?,?,?,?,?,?)', b.kind, String(b.contact || '').slice(0, 200), str(b.body, 5, 5000, 'Message'), String(b.meta || '').slice(0, 500), who(q)?.id ?? null, now()).lastInsertRowid) }; });

  // --- admin -----------------------------------------------------------------------------------------------------
  on('GET', '/admin/overview', q => { need(q, 'moderator'); const c = s => db.get(s).n; return { status: { ...status(), fps: now() - live.at < 15e3 ? live.fps : null, uptime: Math.floor(process.uptime()), memory: process.memoryUsage().rss }, users: c('SELECT count(*) n FROM users'), week: db.get('SELECT count(*) n FROM users WHERE created>?', now() - 6048e5).n, battles: c('SELECT count(*) n FROM matches'), reports: c("SELECT count(*) n FROM reports WHERE status='open'"), threads: c('SELECT count(*) n FROM threads'), downloads: db.all('SELECT platform,version,downloads FROM releases ORDER BY id DESC LIMIT 20'), hits: db.all('SELECT day,sum(n) n FROM hits GROUP BY day ORDER BY day DESC LIMIT 30'), pages: db.all('SELECT path,sum(n) n FROM hits GROUP BY path ORDER BY n DESC LIMIT 15'), audit: db.all('SELECT who,action,created FROM audit ORDER BY id DESC LIMIT 40') }; });
  on('GET', '/admin/releases', q => { need(q, 'editor'); return { releases: db.all('SELECT * FROM releases ORDER BY id DESC').map(r => ({ ...rel(r), published: r.published, downloads: r.downloads, ready: !!(r.url || r.size) })) }; });
  on('POST', '/admin/releases', async q => { const u = need(q, 'admin'), b = await body(q); if (!EXT[b.platform]) throw bad('Unknown platform.'); if (!/^\d+\.\d+\.\d+$/.test(b.version)) throw bad('Version: use 1.2.3.'); if (!Number.isInteger(b.version_code) || b.version_code < 1) throw bad('Build number must be a whole number.');
    if (b.url && !/^https:\/\//.test(b.url)) throw bad('The link must start with https://.'); if (b.url && !/^[0-9a-f]{64}$/.test(b.sha256 || '')) throw bad('An external link needs its SHA-256 checksum.');
    let id; try { id = Number(db.run('INSERT INTO releases(platform,version,version_code,changelog,min_os,url,size,sha256,created) VALUES(?,?,?,?,?,?,?,?,?)', b.platform, b.version, b.version_code, str(b.changelog, 3, 8000, 'Changelog'), String(b.min_os || '').slice(0, 60), b.url || '', b.url ? +b.size || 0 : 0, b.url ? b.sha256 : '', now()).lastInsertRowid); } catch (e) { if (e instanceof Err) throw e; throw new Err(409, 'That build number already exists for this platform.'); } log(u, `created release ${b.platform} ${b.version}`); return { id }; });
  on('PUT', '/admin/releases/:id/file', async (q, p) => { const u = need(q, 'admin'), r = db.get('SELECT * FROM releases WHERE id=?', +p.id); if (!r) throw new Err(404, 'Release not found.'); const name = `${r.id}${EXT[r.platform]}`, up = await upload(q, path.join(dataDir, 'releases', name), 400e6);
    if (up.first?.readUInt32BE(0) !== 0x504b0304) { up.drop(); throw bad('This is not a valid APK, AAB or ZIP file.'); } up.keep(); db.run("UPDATE releases SET file=?,url='',size=?,sha256=? WHERE id=?", name, up.size, up.sha256, r.id); log(u, `uploaded ${r.platform} ${r.version} sha256 ${up.sha256.slice(0, 12)}`); return { size: up.size, sha256: up.sha256 }; });
  on('PATCH', '/admin/releases/:id', async (q, p) => { const u = need(q, 'admin'), b = await body(q), r = db.get('SELECT * FROM releases WHERE id=?', +p.id); if (!r) throw new Err(404, 'Release not found.'); if (b.published && !r.url && !r.size) throw bad('Upload the file first.'); db.run('UPDATE releases SET published=?,changelog=? WHERE id=?', b.published === undefined ? r.published : b.published ? 1 : 0, b.changelog === undefined ? r.changelog : str(b.changelog, 3, 8000, 'Changelog'), r.id); log(u, `updated release ${r.platform} ${r.version}${b.published !== undefined ? (b.published ? ' (published)' : ' (hidden)') : ''}`); return { ok: true }; });
  on('DELETE', '/admin/releases/:id', (q, p) => { const u = need(q, 'admin'), r = db.get('SELECT * FROM releases WHERE id=?', +p.id); if (!r) throw new Err(404, 'Release not found.'); if (r.file && !r.file.startsWith('build:')) fs.rmSync(relPath(r), { force: true }); db.run('DELETE FROM releases WHERE id=?', r.id); log(u, `deleted release ${r.platform} ${r.version}`); return { ok: true }; });
  on('GET', '/admin/news', q => { need(q, 'editor'); return { news: db.all('SELECT * FROM news ORDER BY created DESC') }; });
  on('POST', '/admin/news', async q => { const u = need(q, 'editor'), b = await body(q); const t = str(b.title, 3, 140, 'Title'), x = str(b.body, 3, 20000, 'Text'), tag = ['news', 'update', 'patch', 'community'].includes(b.tag) ? b.tag : 'news'; log(u, `saved post "${t}"`);
    if (b.id) { db.run('UPDATE news SET title=?,body=?,tag=?,published=? WHERE id=?', t, x, tag, b.published ? 1 : 0, +b.id); return { id: +b.id }; } let s = slug(t); if (db.get('SELECT 1 FROM news WHERE slug=?', s)) s += '-' + now().toString(36); return { id: Number(db.run('INSERT INTO news(slug,title,tag,body,published,created) VALUES(?,?,?,?,?,?)', s, t, tag, x, b.published ? 1 : 0, now()).lastInsertRowid) }; });
  on('DELETE', '/admin/news/:id', (q, p) => { const u = need(q, 'editor'); db.run('DELETE FROM news WHERE id=?', +p.id); log(u, `deleted post ${p.id}`); return { ok: true }; });
  on('PUT', '/admin/media', async (q, _p, u) => { const a = need(q, 'editor'), ext = path.extname(u.searchParams.get('name') || '').toLowerCase(), kind = { '.png': 'screenshot', '.jpg': 'screenshot', '.webp': 'screenshot', '.mp4': 'trailer', '.webm': 'trailer' }[ext]; if (!kind) throw bad('Use PNG, JPG, WebP, MP4 or WebM.');
    const f = crypto.randomBytes(8).toString('hex') + ext, up = await upload(q, path.join(dataDir, 'media', f), 150e6), h = up.first.toString('latin1'); if (!(h.startsWith('\x89PNG') || h.startsWith('\xff\xd8') || h.startsWith('RIFF') || h.slice(4, 8) === 'ftyp' || h.startsWith('\x1aE\xdf\xa3'))) { up.drop(); throw bad('The file does not match its type.'); } up.keep(); log(a, `uploaded media ${f}`); return { id: Number(db.run('INSERT INTO media(kind,title,file,created) VALUES(?,?,?,?)', kind, String(u.searchParams.get('title') || 'Untitled').slice(0, 100), f, now()).lastInsertRowid) }; });
  on('DELETE', '/admin/media/:id', (q, p) => { const u = need(q, 'editor'), m = db.get('SELECT * FROM media WHERE id=?', +p.id); if (m) { fs.rmSync(path.join(dataDir, 'media', m.file), { force: true }); db.run('DELETE FROM media WHERE id=?', m.id); log(u, `deleted media ${m.file}`); } return { ok: true }; });
  on('GET', '/admin/reports', q => { need(q, 'moderator'); return { reports: db.all("SELECT r.*,u.username FROM reports r LEFT JOIN users u ON u.id=r.user_id ORDER BY r.status='open' DESC,r.id DESC LIMIT 200") }; });
  on('PATCH', '/admin/reports/:id', async (q, p) => { const u = need(q, 'moderator'), s = (await body(q)).status; if (!['open', 'closed'].includes(s)) throw bad('Unknown status.'); db.run('UPDATE reports SET status=? WHERE id=?', s, +p.id); log(u, `report ${p.id} ${s}`); return { ok: true }; });
  on('GET', '/admin/community', q => { need(q, 'moderator'); return { threads: db.all('SELECT t.id,t.cat,t.title,t.hidden,t.locked,t.created,u.username author FROM threads t LEFT JOIN users u ON u.id=t.user_id ORDER BY t.id DESC LIMIT 200'), replies: db.all('SELECT r.id,r.thread_id,r.body,r.hidden,u.username author FROM replies r LEFT JOIN users u ON u.id=r.user_id ORDER BY r.id DESC LIMIT 200') }; });
  on('PATCH', '/admin/threads/:id', async (q, p) => { const u = need(q, 'moderator'), b = await body(q); for (const k of ['hidden', 'locked']) if (b[k] !== undefined) db.run(`UPDATE threads SET ${k}=? WHERE id=?`, b[k] ? 1 : 0, +p.id); log(u, `topic ${p.id} ${JSON.stringify(b).slice(0, 60)}`); return { ok: true }; });
  on('PATCH', '/admin/replies/:id', async (q, p) => { const u = need(q, 'moderator'); db.run('UPDATE replies SET hidden=? WHERE id=?', (await body(q)).hidden ? 1 : 0, +p.id); log(u, `reply ${p.id} moderated`); return { ok: true }; });
  on('GET', '/admin/users', (q, _p, u) => { need(q, 'moderator'); return { users: db.all("SELECT id,username,role,banned,created FROM users WHERE username LIKE ? ESCAPE '\\' ORDER BY id DESC LIMIT 100", '%' + (u.searchParams.get('q') || '').replace(/[%_\\]/g, '\\$&') + '%') }; });
  on('PATCH', '/admin/users/:id', async (q, p) => { const u = need(q, 'moderator'), b = await body(q), t = db.get('SELECT * FROM users WHERE id=?', +p.id); if (!t) throw new Err(404, 'User not found.'); if (t.id === u.id) throw bad('You cannot change your own account here.'); if (RANK[t.role] >= RANK[u.role] && u.role !== 'admin') throw new Err(403, 'Your account may not do this.');
    if (b.role !== undefined) { need(q, 'admin'); if (!(b.role in RANK)) throw bad('Unknown role.'); db.run('UPDATE users SET role=? WHERE id=?', b.role, t.id); } if (b.banned !== undefined) { db.run('UPDATE users SET banned=? WHERE id=?', b.banned ? 1 : 0, t.id); if (b.banned) db.run('DELETE FROM sessions WHERE user_id=?', t.id); } log(u, `user ${t.username} ${JSON.stringify(b).slice(0, 60)}`); return { ok: true }; });
  on('PUT', '/admin/config', async q => { const u = need(q, 'admin'), b = await body(q); for (const k of ['announcement', 'maintenance']) if (b[k] !== undefined) db.run('INSERT INTO config VALUES(?,?) ON CONFLICT(k) DO UPDATE SET v=excluded.v', k, String(b[k]).slice(0, 300)); log(u, 'changed game configuration'); return { ok: true }; });

  // --- game server callbacks (shared secret) ---------------------------------------------------------------------
  // Only the game server can report a battle. Ranked battles move the Elo rating of both players; the same two players count at most six times a day.
  function result(b) {
    const seen = new Set(), ps = (b.players || []).slice(0, 4).map(r => ({ r, u: db.get('SELECT id,username FROM users WHERE username=?', String(r.username)) })).filter(x => x.u && !seen.has(x.u.id) && seen.add(x.u.id)); if (!ps.length) return { ok: true, elo: {} };
    return db.tx(() => {
      const elo = {}, delta = new Map(); for (const { u } of ps) db.run('INSERT OR IGNORE INTO online(user_id) VALUES(?)', u.id);
      const id = db.run('INSERT INTO matches(mode,arena,created) VALUES(?,?,?)', String(b.mode || '').slice(0, 12), String(b.arena || '').slice(0, 24), now()).lastInsertRowid;
      if (b.mode === 'ranked' && ps.length === 2 && ps[0].r.won !== ps[1].r.won) {
        const n = db.get("SELECT count(*) n FROM matches m JOIN match_players x ON x.match_id=m.id AND x.user_id=? JOIN match_players y ON y.match_id=m.id AND y.user_id=? WHERE m.mode='ranked' AND m.created>?", ps[0].u.id, ps[1].u.id, now() - 864e5).n;
        if (n < 6) { const [w, l] = ps[0].r.won ? ps : [ps[1], ps[0]], e = x => db.get('SELECT elo FROM online WHERE user_id=?', x.u.id).elo, d = Math.max(1, Math.round(32 / (1 + 10 ** ((e(w) - e(l)) / 400)))); delta.set(w.u.id, d); delta.set(l.u.id, -Math.min(d, e(l) - 100)); }
      }
      for (const { r, u } of ps) { const won = r.won ? 1 : 0, d = delta.get(u.id) || 0, kos = Math.max(0, Math.min(200, r.kos | 0)), dmg = Math.max(0, Math.min(1e5, Math.round(+r.damage || 0)));
        db.run('UPDATE online SET wins=wins+?,losses=losses+?,kos=kos+?,damage=damage+?,elo=elo+?,peak=max(peak,elo+?),ranked=ranked+?,streak=CASE WHEN ? THEN streak+1 ELSE 0 END,best_streak=max(best_streak,CASE WHEN ? THEN streak+1 ELSE 0 END) WHERE user_id=?', won, 1 - won, kos, dmg, d, d, b.mode === 'ranked' ? 1 : 0, won, won, u.id);
        db.run('INSERT INTO match_players VALUES(?,?,?,?,?,?)', id, u.id, won, kos, dmg, d); elo[u.username] = [db.get('SELECT elo FROM online WHERE user_id=?', u.id).elo, d]; }
      return { ok: true, elo };
    });
  }
  async function internal(q, p) {
    if (!safeEq(q.headers['x-internal-key'], key)) throw new Err(403, 'Forbidden'); const b = await body(q, 256e3);
    if (p === '/internal/verify') { const u = userByToken(db, b.token); if (!u) return { username: '' };
      const r = db.get('SELECT json,level FROM saves WHERE user_id=?', u.id), v = r ? JSON.parse(r.json) : null; return { username: u.username, elo: db.get('SELECT elo FROM online WHERE user_id=?', u.id)?.elo ?? 1000, level: r?.level ?? 1, saved: !!v, weapons: Array.isArray(v?.weapons) ? v.weapons.slice(0, 80).map(String) : [], owned: Array.isArray(v?.owned) ? v.owned.slice(0, 200).map(String) : [] }; }
    if (p === '/internal/presence') { live = { at: now(), online: b.online | 0, battles: b.battles | 0, queued: b.queued | 0, fps: b.fps | 0 }; presence.clear(); for (const k in b.users) presence.set(k.toLowerCase(), b.users[k]); return { ok: true, maintenance: cfg().maintenance === '1' }; }
    if (p === '/internal/result') return result(b);
    throw new Err(404, 'Not found');
  }

  // --- static files ----------------------------------------------------------------------------------------------
  const ZIP = new Set(['.html', '.css', '.js', '.json', '.svg', '.wasm', '.pck', '.txt', '.xml', '.webmanifest']), gz = new Map();
  function sendFile(q, s, f, extra = {}) {
    let st; try { st = fs.statSync(f); if (st.isDirectory()) return false; } catch { return false; }
    const ext = path.extname(f), tag = `"${st.size.toString(36)}-${Math.floor(st.mtimeMs).toString(36)}"`;
    const h = { 'Content-Type': MIME[ext] || 'application/octet-stream', ETag: tag, 'Cache-Control': ext === '.html' || ext === '.json' ? 'no-cache' : 'public, max-age=3600', ...extra };
    if (q.headers['if-none-match'] === tag) { s.writeHead(304, h); s.end(); return true; }
    if (ZIP.has(ext) && st.size > 900 && /\bgzip\b/.test(q.headers['accept-encoding'] || '') && !extra['Content-Disposition']) {
      let e = gz.get(f); if (!e || e.tag !== tag) gz.set(f, e = { tag, buf: new Promise((ok, no) => fs.readFile(f, (er, d) => er ? no(er) : zlib.gzip(d, { level: 6 }, (e2, z) => e2 ? no(e2) : ok(z)))) });
      e.buf.then(z => { s.writeHead(200, { ...h, 'Content-Encoding': 'gzip', Vary: 'Accept-Encoding', 'Content-Length': z.length, ...(ext === '.wasm' || ext === '.pck' ? { 'X-Full-Length': st.size } : {}) }); s.end(q.method === 'HEAD' ? undefined : z); }).catch(() => { gz.delete(f); s.writeHead(500); s.end(); }); return true;
    }
    const m = /^bytes=(\d+)-(\d*)$/.exec(q.headers.range || ''); let a = 0, b = st.size - 1, code = 200;
    if (m && +m[1] < st.size) { a = +m[1]; b = m[2] ? Math.min(+m[2], b) : b; code = 206; h['Content-Range'] = `bytes ${a}-${b}/${st.size}`; }
    s.writeHead(code, { ...h, 'Accept-Ranges': 'bytes', 'Content-Length': b - a + 1 }); if (q.method === 'HEAD') s.end(); else fs.createReadStream(f, { start: a, end: b }).on('error', () => s.destroy()).pipe(s); return true;
  }
  const inside = (base, p) => { const f = path.normalize(path.join(base, p)); return f === base || f.startsWith(base + path.sep) ? f : null; };

  const server = http.createServer(async (q, s) => {
    const u = new URL(q.url, 'http://x'); let p; try { p = decodeURIComponent(u.pathname); } catch { s.writeHead(400); return s.end(); }
    const play = p.startsWith('/game/');
    s.setHeader('X-Content-Type-Options', 'nosniff'); s.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin'); s.setHeader('X-Frame-Options', 'SAMEORIGIN'); if (https) s.setHeader('Strict-Transport-Security', 'max-age=31536000');
    s.setHeader('Content-Security-Policy', `default-src 'self'; script-src 'self' ${play ? "'unsafe-inline' 'unsafe-eval' " : ''}'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' blob:; connect-src 'self' ws: wss: https: blob: data:; worker-src 'self' blob:; frame-ancestors 'self'; base-uri 'self'; form-action 'self'; object-src 'none'`);
    const json = (c, o) => { s.writeHead(c, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' }); s.end(JSON.stringify(o)); };
    try {
      if (p.startsWith('/internal/')) return json(200, await internal(q, p));
      if (p.startsWith('/api/v1/')) {
        s.setHeader('Access-Control-Allow-Origin', '*'); // tokens travel in a header, cookies are never sent cross-site
        if (q.method === 'OPTIONS') { s.writeHead(204, { 'Access-Control-Allow-Methods': 'GET,POST,PUT,PATCH,DELETE', 'Access-Control-Allow-Headers': 'Authorization,Content-Type,X-Requested-With', 'Access-Control-Max-Age': '86400' }); return s.end(); }
        limit(q, 'api', 400, 6e4); const path_ = u.pathname.slice(7);
        for (const [m, re, f] of R) { const x = m === q.method && re.exec(path_); if (x) return json(200, await f(q, x.groups || {}, u, s)); }
        throw new Err(404, 'Not found.');
      }
      if (q.method !== 'GET' && q.method !== 'HEAD') throw new Err(405, 'Method not allowed.');
      let m = /^\/downloads\/(\d+)\//.exec(p);
      if (m) { const r = db.get('SELECT * FROM releases WHERE id=? AND published=1', +m[1]); if (r?.file && fs.existsSync(relPath(r))) { if (q.method === 'GET' && !(q.headers.range && !q.headers.range.startsWith('bytes=0-'))) db.run('UPDATE releases SET downloads=downloads+1 WHERE id=?', r.id); if (sendFile(q, s, relPath(r), { 'Content-Disposition': `attachment; filename="${fileName(r)}"` })) return; } }
      m = /^\/downloads\/StickmanMayhem-(android|windows|linux)\.(?:apk|zip)$/.exec(p); // fixed links used by the static pages
      if (m) { const r = db.get('SELECT * FROM releases WHERE platform=? AND published=1 ORDER BY version_code DESC LIMIT 1', m[1]); if (r) { s.writeHead(302, { Location: rel(r).url, 'Cache-Control': 'no-store' }); return s.end(); } }
      if (p.startsWith('/media-files/')) { const f = inside(path.join(dataDir, 'media'), p.slice(13)); if (f && sendFile(q, s, f)) return; }
      if (play) { const f = inside(web, p.slice(6) || 'index.html'); if (f && sendFile(q, s, f)) return; }
      const f = inside(site, p.endsWith('/') ? p + 'index.html' : p);
      if (f && !p.startsWith('/src/')) { if (f.endsWith('.html') && q.method === 'GET') db.run('INSERT INTO hits VALUES(?,?,1) ON CONFLICT(day,path) DO UPDATE SET n=n+1', new Date().toISOString().slice(0, 10), fs.existsSync(f) ? p.slice(0, 80) : '(404)'); if (sendFile(q, s, f)) return; }
      const nf = path.join(site, '404.html'); s.writeHead(404, { 'Content-Type': MIME['.html'] }); s.end(fs.existsSync(nf) ? fs.readFileSync(nf) : 'Not found');
    } catch (e) { const c = e instanceof Err ? e.code : 500; if (c === 500) console.error(e); if (s.headersSent) return s.destroy(); if (c === 413 || q.readableEnded === false) s.setHeader('Connection', 'close'); json(c, { error: c === 500 ? 'Something went wrong on the server.' : e.message }); }
  });
  const conns = new Map();
  server.on('upgrade', (q, sock, head) => { // raw WebSocket gateway: one public port for site, API and battles
    sock.on('error', () => {}); const a = ip(q); if (new URL(q.url, 'http://x').pathname !== '/ws/game' || (conns.get(a) || 0) >= 20) { sock.end('HTTP/1.1 404 Not Found\r\n\r\n'); return; }
    conns.set(a, (conns.get(a) || 0) + 1); sock.on('close', () => { const n = conns.get(a) - 1; n > 0 ? conns.set(a, n) : conns.delete(a); });
    const up = net.connect(gamePort, env.SM_GAME_HOST || '127.0.0.1', () => { let h = `GET / HTTP/1.1\r\n`; for (let i = 0; i < q.rawHeaders.length; i += 2) if (!/^(x-forwarded|cookie|authorization)/i.test(q.rawHeaders[i])) h += `${q.rawHeaders[i]}: ${q.rawHeaders[i + 1]}\r\n`; up.write(h + '\r\n'); if (head.length) up.write(head); up.pipe(sock); sock.pipe(up); });
    up.setNoDelay(true); sock.setNoDelay(true); up.on('error', () => sock.destroy()); up.on('close', () => sock.destroy()); sock.on('close', () => up.destroy());
  });
  let child, stop = false;
  function startGame() { if (!env.SM_GAME_BIN || stop) return; child = spawn(env.SM_GAME_BIN, [...(env.SM_GAME_ARGS || '').split(' ').filter(Boolean), '--headless', '--', '--server'], { stdio: 'inherit', env: { ...process.env, SM_BACKEND: `http://127.0.0.1:${server.address().port}`, SM_INTERNAL_KEY: key, SM_GAME_PORT: String(gamePort) } }); child.on('error', e => console.error('Game server:', e.message)); child.on('exit', c => { if (!stop) { console.error('Game server stopped with code', c, '- restarting in 3 s'); setTimeout(startGame, 3000); } }); }
  return { server, db, key, listen: port => new Promise(ok => server.listen(port, env.HOST || '0.0.0.0', () => { startGame(); ok(server.address().port); })), close: () => new Promise(ok => { stop = true; child?.kill(); clearInterval(sweep); server.closeAllConnections(); server.close(() => { db.close(); ok(); }); }) };
}
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try { process.loadEnvFile(path.join(here, '../.env')); } catch {}
  const s = createServer(), port = await s.listen(+(process.env.PORT || 8080)); console.log(`Stickman Mayhem on http://localhost:${port}`);
  for (const g of ['SIGINT', 'SIGTERM']) process.on(g, () => s.close().then(() => process.exit(0)));
}
