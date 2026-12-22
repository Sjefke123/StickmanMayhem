import crypto from 'node:crypto'; import { promisify } from 'node:util';
const scrypt = promisify(crypto.scrypt), DAY = 864e5;
export const sha = s => crypto.createHash('sha256').update(s).digest('hex');
export async function hashPw(pw) { const salt = crypto.randomBytes(16); return salt.toString('hex') + ':' + (await scrypt(pw, salt, 64)).toString('hex'); }
export async function checkPw(pw, stored) { const [s, h] = (stored || '00:00').split(':'); const k = await scrypt(pw, Buffer.from(s, 'hex'), 64), b = Buffer.from(h, 'hex'); return k.length === b.length && crypto.timingSafeEqual(k, b); }
export function newSession(db, uid) { const t = crypto.randomBytes(32).toString('base64url'); db.run('INSERT INTO sessions VALUES(?,?,?)', sha(t), uid, Date.now() + 60 * DAY); return t; }
export const userByToken = (db, t) => t ? db.get('SELECT u.* FROM sessions s JOIN users u ON u.id=s.user_id WHERE s.hash=? AND s.expires>? AND u.banned=0', sha(t), Date.now()) : null;
export const RANK = { player: 0, moderator: 1, editor: 2, admin: 3 };
export const safeEq = (a, b) => { const x = Buffer.from(sha(a || '')), y = Buffer.from(sha(b || '')); return crypto.timingSafeEqual(x, y); };
export const validUser = u => typeof u === 'string' && /^[A-Za-z0-9_-]{3,16}$/.test(u);
