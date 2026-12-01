// TopHop — The style's pastel pairs and small shapes, and the best height on the start scene's floor.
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

// The start scene's floor, in the middle between the two players' keys: your best height (no logo there)
function drawFloorLogo() {
  if (best > 0) text('BEST ' + best + ' m', W / 2, GROUND_Y + 82, 16, PAL.inkSoft, 'center', 800);
}
