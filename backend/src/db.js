import { DatabaseSync } from 'node:sqlite';
import fs from 'node:fs'; import path from 'node:path';
export function openDb(dir) {
  fs.mkdirSync(path.join(dir, 'releases'), { recursive: true }); fs.mkdirSync(path.join(dir, 'media'), { recursive: true });
  const db = new DatabaseSync(path.join(dir, 'mayhem.db'));
  db.exec(`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=4000;
  CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY, username TEXT UNIQUE COLLATE NOCASE NOT NULL, pass TEXT NOT NULL, role TEXT NOT NULL DEFAULT 'player', banned INTEGER NOT NULL DEFAULT 0, created INTEGER NOT NULL, seen INTEGER NOT NULL DEFAULT 0);
  CREATE TABLE IF NOT EXISTS sessions(hash TEXT PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, expires INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS saves(user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE, json TEXT NOT NULL, level INTEGER NOT NULL DEFAULT 1, best_wave INTEGER NOT NULL DEFAULT 0, updated INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS online(user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE, wins INTEGER NOT NULL DEFAULT 0, losses INTEGER NOT NULL DEFAULT 0, kos INTEGER NOT NULL DEFAULT 0, damage INTEGER NOT NULL DEFAULT 0);
  CREATE TABLE IF NOT EXISTS friends(a INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, b INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, ok INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(a,b));
  CREATE TABLE IF NOT EXISTS releases(id INTEGER PRIMARY KEY, platform TEXT NOT NULL, version TEXT NOT NULL, version_code INTEGER NOT NULL, changelog TEXT NOT NULL DEFAULT '', min_os TEXT NOT NULL DEFAULT '', file TEXT NOT NULL DEFAULT '', url TEXT NOT NULL DEFAULT '', size INTEGER NOT NULL DEFAULT 0, sha256 TEXT NOT NULL DEFAULT '', published INTEGER NOT NULL DEFAULT 0, created INTEGER NOT NULL, downloads INTEGER NOT NULL DEFAULT 0, UNIQUE(platform, version_code));
  CREATE TABLE IF NOT EXISTS news(id INTEGER PRIMARY KEY, slug TEXT UNIQUE NOT NULL, title TEXT NOT NULL, tag TEXT NOT NULL DEFAULT 'news', body TEXT NOT NULL, published INTEGER NOT NULL DEFAULT 0, created INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS media(id INTEGER PRIMARY KEY, kind TEXT NOT NULL, title TEXT NOT NULL, file TEXT NOT NULL, created INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS threads(id INTEGER PRIMARY KEY, user_id INTEGER REFERENCES users(id) ON DELETE SET NULL, cat TEXT NOT NULL, title TEXT NOT NULL, body TEXT NOT NULL, hidden INTEGER NOT NULL DEFAULT 0, locked INTEGER NOT NULL DEFAULT 0, created INTEGER NOT NULL, bumped INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS replies(id INTEGER PRIMARY KEY, thread_id INTEGER NOT NULL REFERENCES threads(id) ON DELETE CASCADE, user_id INTEGER REFERENCES users(id) ON DELETE SET NULL, body TEXT NOT NULL, hidden INTEGER NOT NULL DEFAULT 0, created INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS reports(id INTEGER PRIMARY KEY, kind TEXT NOT NULL, contact TEXT NOT NULL DEFAULT '', body TEXT NOT NULL, meta TEXT NOT NULL DEFAULT '', user_id INTEGER REFERENCES users(id) ON DELETE SET NULL, status TEXT NOT NULL DEFAULT 'open', created INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS config(k TEXT PRIMARY KEY, v TEXT NOT NULL);
  CREATE TABLE IF NOT EXISTS hits(day TEXT NOT NULL, path TEXT NOT NULL, n INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(day,path));
  CREATE TABLE IF NOT EXISTS audit(id INTEGER PRIMARY KEY, who TEXT NOT NULL, action TEXT NOT NULL, created INTEGER NOT NULL);`);
  // columns and tables added after 1.0.0; existing databases are upgraded in place
  const add = (t, c, d) => { if (!db.prepare(`PRAGMA table_info(${t})`).all().some(x => x.name === c)) db.exec(`ALTER TABLE ${t} ADD COLUMN ${c} ${d}`); };
  for (const [c, d] of [['elo', 1000], ['peak', 1000], ['ranked', 0], ['streak', 0], ['best_streak', 0]]) add('online', c, `INTEGER NOT NULL DEFAULT ${d}`);
  add('saves', 'best_endless', 'INTEGER NOT NULL DEFAULT 0'); add('saves', 'trusted_xp', 'INTEGER NOT NULL DEFAULT 0'); add('saves', 'flags', 'INTEGER NOT NULL DEFAULT 0');
  db.exec(`CREATE TABLE IF NOT EXISTS matches(id INTEGER PRIMARY KEY, mode TEXT NOT NULL, arena TEXT NOT NULL, created INTEGER NOT NULL);
  CREATE TABLE IF NOT EXISTS match_players(match_id INTEGER NOT NULL REFERENCES matches(id) ON DELETE CASCADE, user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, won INTEGER NOT NULL, kos INTEGER NOT NULL, damage INTEGER NOT NULL, delta INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(match_id,user_id));
  CREATE INDEX IF NOT EXISTS mp_user ON match_players(user_id,match_id);`);
  const cache = new Map(); const q = s => { let p = cache.get(s); if (!p) cache.set(s, p = db.prepare(s)); return p; };
  return { raw: db, get: (s, ...a) => q(s).get(...a), all: (s, ...a) => q(s).all(...a), run: (s, ...a) => q(s).run(...a), tx: f => { db.exec('BEGIN IMMEDIATE'); try { const r = f(); db.exec('COMMIT'); return r; } catch (e) { db.exec('ROLLBACK'); throw e; } }, close: () => { cache.clear(); db.close(); } };
}
