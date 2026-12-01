// TopHop — The logo, in the game's own look: the letters T O P H O P built from thick rounded strokes, each
// drawn like a cube (a soft pastel face inside a deep outline), standing on little platforms that climb like
// stairs, with a cube hopping on the top one. Plain canvas drawing, so it scales to any size.
'use strict';

// The pastel pairs [soft, deep] the art style is built from
const SOFT = {
  rose:    ['#f7a8c4', '#d97a9f'],
  apricot: ['#ffc7a1', '#e39a6c'],
  butter:  ['#ffe7a0', '#d9b85c'],
  mint:    ['#a8e6cf', '#6cbf9f'],
  sky:     ['#a8d4f5', '#6fa5d6'],
  lilac:   ['#c8b6f2', '#9a84d6'],
};

// Letter paths, drawn on a grid of unit u: x = left edge of the letter's strokes, top / bot = stroke centres.
// Each returns its width (to the next letter).
const LOGO_LETTERS = {
  T(c, x, top, bot, u) {
    const w = 2.3 * u;
    c.moveTo(x, top); c.lineTo(x + w, top);                               // bar
    c.moveTo(x + w / 2, top); c.lineTo(x + w / 2, bot);                   // stem
    return w;
  },
  O(c, x, top, bot, u) {
    const R = (bot - top) / 2, rx = R * 0.88, cx = x + rx;
    c.moveTo(cx + rx, top + R); c.ellipse(cx, top + R, rx, R, 0, 0, Math.PI * 2);
    return 2 * rx;
  },
  H(c, x, top, bot, u) {
    const w = 1.9 * u, mid = top + (bot - top) * 0.5;
    c.moveTo(x, top); c.lineTo(x, bot); c.moveTo(x + w, top); c.lineTo(x + w, bot);
    c.moveTo(x, mid); c.lineTo(x + w, mid);
    return w;
  },
  U(c, x, top, bot, u) {
    const r = 1.05 * u;
    c.moveTo(x, top); c.lineTo(x, bot - r);
    c.arc(x + r, bot - r, r, Math.PI, 0, true);                          // round the bottom
    c.lineTo(x + 2 * r, top);
    return 2 * r;
  },
  P(c, x, top, bot, u) {
    const mid = top + (bot - top) * 0.55, r = (mid - top) / 2;
    c.moveTo(x, bot); c.lineTo(x, top);                                   // stem
    c.lineTo(x + 0.9 * u, top); c.arc(x + 0.9 * u, top + r, r, -Math.PI / 2, Math.PI / 2); c.lineTo(x, mid);   // bowl
    return 0.9 * u + r;
  },
  C(c, x, top, bot, u) {
    const R = (bot - top) / 2, cx = x + R;
    c.moveTo(cx + R * Math.cos(0.3 * Math.PI), top + R + R * Math.sin(0.3 * Math.PI));
    c.arc(cx, top + R, R, 0.3 * Math.PI, 1.7 * Math.PI);
    return 2 * R * 0.93;
  },
  L(c, x, top, bot, u) {
    c.moveTo(x, top); c.lineTo(x, bot); c.lineTo(x + 1.45 * u, bot);
    return 1.45 * u;
  },
  B(c, x, top, bot, u) {
    const mid = top + (bot - top) * 0.47, r1 = (mid - top) / 2, r2 = (bot - mid) / 2;
    c.moveTo(x, bot); c.lineTo(x, top);                                   // stem
    c.lineTo(x + 0.75 * u, top); c.arc(x + 0.75 * u, top + r1, r1, -Math.PI / 2, Math.PI / 2); c.lineTo(x, mid);   // upper bowl
    c.moveTo(x, mid); c.lineTo(x + 0.85 * u, mid); c.arc(x + 0.85 * u, mid + r2, r2, -Math.PI / 2, Math.PI / 2); c.lineTo(x, bot);   // lower bowl, a little bigger
    return 0.85 * u + r2;
  },
};
// (the portals' rainbow, in the style's pastel pairs, left to right)
const LOGO_WORD = [['T', SOFT.rose], ['O', SOFT.apricot], ['P', SOFT.butter], ['H', SOFT.mint], ['O', SOFT.sky], ['P', SOFT.lilac]];

// Draw the logo centred on cx with its lowest step's top at baseY. u = size unit (the strokes are u thick).
// t = time in seconds (the cube hops, the shapes drift; pass 0 for a still image). opts.cube = the cube's
// colours [soft, deep]; opts.noShapes leaves out the rising shapes.
// The look is the game's own: each letter is drawn like a cube — a soft face inside a deep outline — and stands
// on its own little platform (white, lilac outline, like the start scene's), the platforms climbing like stairs
// from left to right. At the top, a cube hops on the last P.
function drawLogoArt(c, cx, baseY, u, t = 0, opts = {}) {
  const letters = LOGO_WORD;
  const edge = 0.26 * u, gap = u + 2 * edge + 0.16 * u, H = 5 * u, step = 0.5 * u;   // edge: the outline, like a cube's
  const pe = 0.2 * u;                                                     // the platforms' thickness
  const widths = letters.map(([L]) => { c.beginPath(); return LOGO_LETTERS[L](c, 0, 0, H, u); });
  const total = widths.reduce((a, b) => a + b, 0) + gap * (letters.length - 1);
  const rise = step * (letters.length - 1);
  const base = c.globalAlpha;   // (respects a fade already in progress)
  c.save();
  c.lineCap = 'round'; c.lineJoin = 'round';
  // Where each letter goes: left to right, each standing a step higher than the last
  const xs = [], floors = [];
  let x = cx - total / 2;
  letters.forEach((_, k) => { xs.push(x); floors.push(baseY + rise / 2 - k * step); x += widths[k] + gap; });
  // The staircase they stand on: one block per letter, white with the lilac outline of the game's platforms
  // (all the outlines first, then all the faces, so the steps join into one solid piece)
  const half = (gap - u - 2 * edge) / 2, bottomY = baseY + rise / 2 + 1.1 * u, rr = 0.35 * u;
  const stepRect = k => {
    const x0 = xs[k] - u / 2 - edge - half - (k === 0 ? 0.25 * u : 0);
    const x1 = xs[k] + widths[k] + u / 2 + edge + half + (k === letters.length - 1 ? 0.25 * u : 0);
    return [x0, floors[k], x1 - x0, bottomY - floors[k]];
  };
  // (rounded only where a corner sticks out: each step's top-left, the top-right of the last, the two ends below)
  const last = letters.length - 1;
  const radii = (k, e) => [rr + e, k === last ? rr + e : 0, k === last ? rr + e : 0, k === 0 ? rr + e : 0];
  c.fillStyle = SOFT.lilac[1];
  letters.forEach((_, k) => { const [x0, y0, w0, h0] = stepRect(k); c.beginPath(); c.roundRect(x0 - pe, y0 - pe, w0 + 2 * pe, h0 + 2 * pe, radii(k, pe)); c.fill(); });
  c.fillStyle = '#ffffff';
  letters.forEach((_, k) => { const [x0, y0, w0, h0] = stepRect(k); c.beginPath(); c.roundRect(x0, y0, w0 + (k < last ? 1 : 0), h0, radii(k, 0)); c.fill(); });
  c.fillStyle = 'rgba(154,132,214,0.18)';   // a soft band along each step's front, like the floor's blocks
  letters.forEach((_, k) => { const [x0, y0, w0] = stepRect(k); c.beginPath(); c.roundRect(x0 + 0.3 * u, y0 + 0.35 * u, w0 - 0.6 * u, 0.3 * u, 0.15 * u); c.fill(); });
  const tops = [];
  letters.forEach(([L, [soft, deep]], k) => {
    const x = xs[k], bot = floors[k] - u / 2 - edge, top = bot - H + u;
    tops.push(top);
    // a soft shadow, the deep outline, then the soft face — drawn like a cube
    const path = () => { c.beginPath(); LOGO_LETTERS[L](c, x, top, bot, u); };
    c.globalAlpha = base * 0.13; c.strokeStyle = '#4a3b63'; c.lineWidth = u + 2 * edge; c.save(); c.translate(0.2 * u, 0.12 * u); path(); c.stroke(); c.restore();
    c.globalAlpha = base;
    c.strokeStyle = deep; c.lineWidth = u + 2 * edge; path(); c.stroke();
    c.strokeStyle = soft; c.lineWidth = u; path(); c.stroke();
    // a little shine along the top of the face
    c.globalAlpha = base * 0.45; c.strokeStyle = '#ffffff'; c.lineWidth = u * 0.22;
    c.save(); c.beginPath(); c.rect(x - u, top - u, widths[k] + 2 * u, u * 0.55); c.clip();
    c.translate(-0.12 * u, 0.02 * u); path(); c.stroke(); c.restore();
    c.globalAlpha = base;
  });
  // The cube, hopping on top of the last P (the highest letter) — a squash as it lands, a stretch as it leaves
  const k = letters.length - 1, cs = 1.8 * u;
  const ph2 = (t * 1.4) % 1, hop = Math.sin(ph2 * Math.PI), land = Math.max(0, 1 - ph2 / 0.12) + Math.max(0, (ph2 - 0.9) / 0.1);
  const sy = 1 - 0.18 * land + 0.08 * hop, sx = 1 / sy;
  const restY = tops[k] - u / 2 - edge, cw = cs * sx, ch = cs * sy;
  const cubeX = xs[k] + widths[k] * 0.45 - cw / 2, cubeY = restY - ch - hop * 0.8 * u;
  const [cSoft, cDeep] = opts.cube || ['#ff4fa3', '#c21f72'];
  const r = Math.min(cw, ch) * 0.24, b = cs * 0.1;
  c.globalAlpha = base * 0.15 * (1 - hop * 0.6); c.fillStyle = '#4a3b63';   // its shadow on the letter
  c.beginPath(); c.ellipse(cubeX + cw / 2, restY + 0.05 * u, cw * (0.45 - hop * 0.15), 0.12 * u, 0, 0, Math.PI * 2); c.fill();
  c.globalAlpha = base;
  c.fillStyle = cDeep; c.beginPath(); c.roundRect(cubeX, cubeY, cw, ch, r); c.fill();
  c.fillStyle = cSoft; c.beginPath(); c.roundRect(cubeX + b, cubeY + b, cw - 2 * b, ch - 2 * b, Math.max(0, r - b)); c.fill();
  c.fillStyle = '#4a3b63';
  const blink = (t % 4.2) > 4.05;
  for (const ex of [0.36, 0.64]) {
    const ew = cw * 0.11, eh = blink ? ch * 0.05 : ch * 0.24;
    c.beginPath(); c.roundRect(cubeX + cw * ex - ew / 2, cubeY + ch * 0.32 + (blink ? ch * 0.1 : 0), ew, eh, ew / 2); c.fill();
  }
  // A few shapes rising around it
  if (opts.noShapes) { c.globalAlpha = base; c.restore(); return; }
  const SH = ['dot', 'tri', 'ring', 'plus', 'sq'], cols = Object.values(SOFT);
  for (let n = 0; n < 16; n++) {
    const h = m => ((Math.sin(n * 127.1 + m * 311.7) * 43758.5453) % 1 + 1) % 1;
    const side = n % 2 ? 1 : -1, lane = (n >> 1) % 4;
    const ry = ((n >> 3) * 0.5 + lane * 0.27 + h(2) * 0.1 + t * 0.05) % 1;
    const yy = baseY - ry * 6.2 * u;
    const xx = cx + side * (total / 2 + 1.3 * u + lane * 0.95 * u + h(1) * 0.3 * u);
    c.globalAlpha = base * 0.8 * Math.sin(ry * Math.PI);
    drawShape(c, SH[(n + lane) % SH.length], xx, yy, (0.15 + h(4) * 0.1) * u, cols[(n + lane) % cols.length][1], t * (0.4 + h(6) * 0.6) + n);
  }
  c.globalAlpha = base;
  c.restore();
}

// One of the style's small shapes (particles, scenery): 'dot', 'tri', 'ring', 'plus', 'sq', centred on x, y
function drawShape(c, kind, x, y, r, col, rot = 0) {
  c.save(); c.translate(x, y); c.rotate(rot);
  c.fillStyle = col; c.strokeStyle = col;
  c.beginPath();
  if (kind === 'dot') { c.arc(0, 0, r, 0, Math.PI * 2); c.fill(); }
  else if (kind === 'tri') { c.moveTo(0, -r * 1.15); c.lineTo(r, r * 0.6); c.lineTo(-r, r * 0.6); c.closePath(); c.fill(); }
  else if (kind === 'ring') { c.lineWidth = r * 0.45; c.arc(0, 0, r * 0.8, 0, Math.PI * 2); c.stroke(); }
  else if (kind === 'plus') { const a = r * 0.34; c.fillRect(-r, -a, 2 * r, 2 * a); c.fillRect(-a, -r, 2 * a, 2 * r); }
  else if (kind === 'bar') { c.roundRect(-r * 1.4, -r * 0.42, r * 2.8, r * 0.84, r * 0.42); c.fill(); }
  else { c.roundRect(-r * 0.8, -r * 0.8, r * 1.6, r * 1.6, r * 0.3); c.fill(); }
  c.restore();
}

// The logo in the start scene: small, set into the middle of the floor between the two players' keys,
// with the best height under it — nothing in the tower can ever cover it there
function drawFloorLogo() {
  const C = COLORS[myColor];   // (the cube on it is in your colour)
  drawLogoArt(ctx, W / 2, GROUND_Y + 99, 10, time, { noShapes: true, cube: [C.c, C.d] });
  if (best > 0) text('BEST ' + best + ' m', W / 2, GROUND_Y + 142, 13, PAL.inkSoft, 'center', 800);
}
