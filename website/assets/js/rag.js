// A small ragdoll you can throw around in the hero. Verlet points with fixed-length sticks.
const c = document.getElementById('rag'), still = matchMedia('(prefers-reduced-motion: reduce)').matches;
if (c && !still && innerWidth > 760) {
  const g = c.getContext('2d'); let W, H, P, S, drag = null, m = { x: 0, y: 0 }, seen = true, last = 0;
  const L = 46, J = [[0, 0], [0, L], [0, 2.1 * L], [-L * .7, 1.5 * L], [-L * 1.4, 1.9 * L], [L * .7, 1.5 * L], [L * 1.4, 1.9 * L], [-L * .4, 3 * L], [-L * .5, 3.9 * L], [L * .4, 3 * L], [L * .5, 3.9 * L]];
  const B = [[0, 1], [1, 2], [1, 3], [3, 4], [1, 5], [5, 6], [2, 7], [7, 8], [2, 9], [9, 10]], X = [[0, 2], [7, 9], [3, 5], [8, 10]];
  const size = () => { const r = c.getBoundingClientRect(), d = Math.min(devicePixelRatio, 2); W = r.width; H = r.height; c.width = W * d; c.height = H * d; g.setTransform(d, 0, 0, d, 0, 0); };
  const spawn = () => { P = J.map(([x, y]) => ({ x: W * .74 + x, y: 40 + y, px: W * .74 + x - 5, py: 40 + y })); S = [...B, ...X].map(([a, b], i) => ({ a, b, l: Math.hypot(P[a].x - P[b].x, P[a].y - P[b].y), soft: i >= B.length })); };
  function step() {
    for (const p of P) { const vx = (p.x - p.px) * .992, vy = (p.y - p.py) * .992; p.px = p.x; p.py = p.y; p.x += Math.max(-60, Math.min(60, vx)); p.y += Math.max(-60, Math.min(60, vy)) + .55; }
    for (let k = 0; k < 9; k++) {
      if (drag !== null) { P[drag].x += (m.x - P[drag].x) * .5; P[drag].y += (m.y - P[drag].y) * .5; }
      for (const s of S) { const a = P[s.a], b = P[s.b], dx = b.x - a.x, dy = b.y - a.y, d = Math.hypot(dx, dy) || 1; if (s.soft && d > s.l * .55) continue; const f = (d - (s.soft ? s.l * .55 : s.l)) / d * .5; a.x += dx * f; a.y += dy * f; b.x -= dx * f; b.y -= dy * f; }
      P.forEach((p, i) => { const r = i ? 14 : 32; if (p.y > H - r) { p.y = H - r; p.px += (p.x - p.px) * .12; } if (p.y < r) p.y = r; if (p.x < r) p.x = r; if (p.x > W - r) p.x = W - r; });
    }
  }
  function draw() {
    g.clearRect(0, 0, W, H); g.lineCap = g.lineJoin = 'round';
    for (const [col, w] of [['#0b0c12', 27], ['#ffc400', 17]]) { g.strokeStyle = g.fillStyle = col; g.lineWidth = w; for (const [a, b] of B) { g.beginPath(); g.moveTo(P[a].x, P[a].y); g.lineTo(P[b].x, P[b].y); g.stroke(); } g.beginPath(); g.arc(P[0].x, P[0].y, 27 + (w - 17) / 2, 0, 7); g.fill(); }
    const dot = (x, y, r, k) => { g.fillStyle = k; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };
    g.strokeStyle = '#ffe58a'; g.lineWidth = 3.4; for (const [a, b] of B.slice(1)) { const p = P[a], q = P[b], d = Math.hypot(q.x - p.x, q.y - p.y) || 1; let nx = (q.y - p.y) / d * 4, ny = -(q.x - p.x) / d * 4; if (nx + ny > 0) { nx = -nx; ny = -ny; } g.beginPath(); g.moveTo(p.x + (q.x - p.x) * .15 + nx, p.y + (q.y - p.y) * .15 + ny); g.lineTo(p.x + (q.x - p.x) * .85 + nx, p.y + (q.y - p.y) * .85 + ny); g.stroke(); }
    for (const i of [4, 6]) { dot(P[i].x, P[i].y, 16, '#0b0c12'); dot(P[i].x, P[i].y, 11, '#94711c'); dot(P[i].x - 3, P[i].y - 4, 3, '#dcc88f'); }
    for (const [k, i, d] of [[7, 8, -1], [9, 10, 1]]) { g.save(); g.translate(P[i].x, P[i].y); g.rotate(Math.atan2(P[i].y - P[k].y, P[i].x - P[k].x) - Math.PI / 2); g.scale(d, 1); g.beginPath(); g.moveTo(-10, -13); g.lineTo(9, -13); g.lineTo(11, -5); g.lineTo(23, 0); g.lineTo(23, 9); g.lineTo(-11, 9); g.closePath(); g.strokeStyle = '#0b0c12'; g.lineWidth = 10; g.stroke(); g.fillStyle = '#94711c'; g.fill(); g.fillStyle = '#f4f6fb'; g.fillRect(-11, 5, 34, 4); g.restore(); }
    dot(P[0].x - 9, P[0].y - 14, 5, '#fff0b8');
    const a = Math.atan2(P[1].y - P[0].y, P[1].x - P[0].x) - Math.PI / 2; g.save(); g.translate(P[0].x, P[0].y); g.rotate(a); g.fillStyle = '#ff2e63'; g.fillRect(-28, -18, 56, 9); for (const x of [-9, 9]) { g.fillStyle = '#0b0c12'; g.beginPath(); g.ellipse(x, 1, 9, 11.5, 0, 0, 7); g.fill(); g.fillStyle = '#fff'; g.beginPath(); g.ellipse(x, 1, 6.6, 9, 0, 0, 7); g.fill(); dot(x + 1, 2, 4.4, '#0b0c12'); dot(x - .5, -.5, 1.6, '#fff'); } g.strokeStyle = '#0b0c12'; g.lineWidth = 4; g.beginPath(); g.moveTo(-18, -12); g.lineTo(-3, -6); g.moveTo(18, -12); g.lineTo(3, -6); g.stroke(); g.restore();
  }
  const loop = t => { if (!seen) return; if (t - last > 15) { last = t; step(); draw(); } requestAnimationFrame(loop); };
  const at = e => { const r = c.getBoundingClientRect(); m.x = e.clientX - r.left; m.y = e.clientY - r.top; };
  c.addEventListener('pointerdown', e => { at(e); let b = 80; P.forEach((p, i) => { const d = Math.hypot(p.x - m.x, p.y - m.y); if (d < b) { b = d; drag = i; } }); if (drag !== null) { c.setPointerCapture(e.pointerId); c.style.cursor = 'grabbing'; } });
  c.addEventListener('pointermove', e => { at(e); if (drag === null) c.style.cursor = P.some(p => Math.hypot(p.x - m.x, p.y - m.y) < 45) ? 'grab' : ''; });
  for (const n of ['pointerup', 'pointercancel']) c.addEventListener(n, () => { drag = null; c.style.cursor = ''; });
  addEventListener('resize', () => { size(); }); size(); spawn();
  new IntersectionObserver(([e]) => { const was = seen; seen = e.isIntersecting; if (seen && !was) requestAnimationFrame(loop); }).observe(c); requestAnimationFrame(loop);
}
