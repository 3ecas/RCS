// TopHop — The game's icon: a rounded square with TOP over HOP in chunky rounded letters (pastel faces, ink
// outline), the O of HOP being the game's own cube, hopping. Used in the start scene, and exported as the
// browser tab icon (icons/). Plain canvas drawing at any size.
'use strict';

const ICON_INK = '#4a3b63';
// Draw the icon with its top-left corner at x, y, S pixels square, on canvas c. t = time (the cube hops).
function drawAppIcon(c, x, y, S, t = 0) {
  const u = S / 512;
  c.save();
  c.translate(x, y);
  // the tile: a soft cream square, rounded, inside a rainbow rim (the portals' colours) and a deep outline
  const R = 116 * u;
  const rim = c.createLinearGradient(0, 0, S, S);
  ['#f7a8c4', '#ffc7a1', '#ffe7a0', '#a8e6cf', '#a8d4f5', '#c8b6f2'].forEach((col, k, a) => rim.addColorStop(k / (a.length - 1), col));
  c.fillStyle = '#9a84d6'; c.beginPath(); c.roundRect(0, 0, S, S, R); c.fill();
  c.fillStyle = rim; c.beginPath(); c.roundRect(10 * u, 10 * u, S - 20 * u, S - 20 * u, R - 10 * u); c.fill();
  const bg = c.createLinearGradient(0, 0, 0, S);
  bg.addColorStop(0, '#fffaf7'); bg.addColorStop(1, '#f4ecff');
  c.fillStyle = bg; c.beginPath(); c.roundRect(36 * u, 36 * u, S - 72 * u, S - 72 * u, R - 34 * u); c.fill();
  // a few small shapes drifting up the background
  for (const [sx, sy, kind, col, r] of [[96, 120, 'dot', '#a8d4f5', 11], [420, 104, 'tri', '#f7a8c4', 13], [436, 300, 'ring', '#c8b6f2', 14],
                                        [80, 300, 'plus', '#a8e6cf', 13], [250, 70, 'sq', '#ffe7a0', 10]]) {
    c.globalAlpha = 0.9; drawShape(c, kind, sx * u, (sy - (t * 14) % 6) * u, r * u, col, t * 0.5 + sx);
  }
  c.globalAlpha = 1;
  // the letters: pastel faces, ink outlines, a soft drop under them
  const size = 172 * u;
  c.font = `700 ${size}px ${FONT}`; c.textAlign = 'center'; c.textBaseline = 'alphabetic';
  c.lineJoin = 'round';
  const word = (letters, baseY) => {
    const gap = -6 * u, ws = letters.map(([ch]) => ch === 'cube' ? size * 0.7 : c.measureText(ch).width);
    let lx = S / 2 - (ws.reduce((a, b) => a + b, 0) + gap * (letters.length - 1)) / 2;
    letters.forEach(([ch, face], k) => {
      const cx = lx + ws[k] / 2;
      if (ch === 'cube') drawIconCube(c, cx, baseY, size, u, t);
      else {
        for (const [dy, col, lw, fill] of [[9 * u, 'rgba(74,59,99,0.22)', 30 * u, false], [0, ICON_INK, 26 * u, false], [0, face, 0, true]]) {
          if (fill) { c.fillStyle = col; c.fillText(ch, cx, baseY); }
          else { c.strokeStyle = col; c.lineWidth = lw; c.strokeText(ch, cx, baseY + dy); }
        }
        // a little shine near the top of each letter
        c.save(); c.beginPath(); c.rect(cx - ws[k], baseY - size * 0.72, ws[k] * 2, size * 0.1); c.clip();
        c.globalAlpha = 0.5; c.fillStyle = '#ffffff'; c.fillText(ch, cx, baseY); c.restore();
      }
      lx += ws[k] + gap;
    });
  };
  word([['T', '#f7a8c4'], ['O', '#ffc7a1'], ['P', '#ffe7a0']], 236 * u);
  word([['H', '#a8e6cf'], ['cube'], ['P', '#c8b6f2']], 420 * u);
  c.restore();
}

// The O of HOP: the game's pink cube with its eyes, hopping (squashing as it lands), with a shadow under it
function drawIconCube(c, cx, baseY, size, u, t) {
  const ph = (t * 1.2) % 1, hop = Math.sin(ph * Math.PI), land = Math.max(0, 1 - ph / 0.12);
  const s = size * 0.54, sy = 1 - 0.14 * land, sx = 1 / sy, w = s * sx, h = s * sy;
  const floor = baseY - 4 * u, y = floor - h - hop * 26 * u, x = cx - w / 2;
  c.fillStyle = 'rgba(74,59,99,0.18)';
  c.beginPath(); c.ellipse(cx, floor + 4 * u, w * (0.42 - hop * 0.12), 9 * u, 0, 0, Math.PI * 2); c.fill();
  const r = w * 0.24, b = 26 * u * 0.5;
  c.fillStyle = ICON_INK; c.beginPath(); c.roundRect(x - b, y - b, w + 2 * b, h + 2 * b, r + b); c.fill();   // the same ink outline as the letters
  c.fillStyle = '#c21f72'; c.beginPath(); c.roundRect(x, y, w, h, r); c.fill();
  const e = s * 0.09;
  c.fillStyle = '#ff4fa3'; c.beginPath(); c.roundRect(x + e, y + e, w - 2 * e, h - 2 * e, Math.max(0, r - e)); c.fill();
  c.fillStyle = ICON_INK;
  const blink = (t % 4.2) > 4.05;
  for (const ex of [0.36, 0.64]) {
    const ew = w * 0.11, eh = blink ? h * 0.05 : h * 0.26;
    c.beginPath(); c.roundRect(x + w * ex - ew / 2, y + h * 0.3 + (blink ? h * 0.1 : 0), ew, eh, ew / 2); c.fill();
  }
}
