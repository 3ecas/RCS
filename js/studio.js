// TopHop — The Cube Studio (behind the wardrobe portal): dress your cube by drawing on it.
// Pick its colour and eyes, then add up to ART_MAX layers — shapes or your own drawings — and with the mouse
// move them (drag), resize them (the corner handle, or the wheel), turn them (the round handle on top) and
// colour them. Layers can be put in front of / behind each other, copied and deleted, and everything can be
// undone. The design is saved on this computer and sent online, so everyone sees it. (Art: js/look.js.)
'use strict';

const studio = { who: 0, tool: -1, sel: -1, color: 3, penW: 12, drag: null, undo: [], btns: [], saved: false };

// Where things go (arena coordinates, 880 × 900)
const ST = { x0: 180, y0: 112, x1: 640, y1: 552 };      // the stage you draw on
const SC = { x: 310, y: 232, s: 200 };                  // the cube on it (its art can stick out onto the stage)
const toCube = (x, y) => [(x - SC.x) / SC.s * 1000, (y - SC.y) / SC.s * 1000];
const fromCube = (u, v) => [SC.x + u / 1000 * SC.s, SC.y + v / 1000 * SC.s];

const studioLook = () => localLook(studio.who);
const studioArt = () => { const l = studioLook(); if (!l.a) l.a = []; return l.a; };
const studioColor = () => localColor(studio.who);

function openStudio() {
  studio.who = 0; studio.tool = -1; studio.sel = -1; studio.drag = null; studio.undo = [];
  for (let k = 0; k < (players || []).length; k++) {
    const l = localLook(players[k].slot || k);
    l.h = 0; l.p = 0;           // (hats and patterns are gone: you draw your own now)
  }
}

// ---- undo ----
function snapshot() {
  studio.undo.push(JSON.stringify({ a: studioArt(), f: studioLook().f, c: studioColor() }));
  if (studio.undo.length > 60) studio.undo.shift();
}
function undoStudio() {
  const s = studio.undo.pop();
  if (!s) return;
  const o = JSON.parse(s), l = studioLook();
  l.a = cleanArt(o.a); l.f = o.f; setStudioColor(o.c);
  studio.sel = Math.min(studio.sel, l.a.length - 1);
  sfx.beep(380);
}
function setStudioColor(c) {
  if (studio.who === 0) myColor = c; else p2Color = c;
  const p = players && players.find(q => !q.remote && (q.slot || 0) === studio.who);
  if (p) { p.color = COLORS[c].c; p.dark = COLORS[c].d; p.name = COLORS[c].name; }
}

// ---- the buttons and swatches (made fresh each frame, so drawing and clicking always agree) ----
function studioLayout() {
  const B = [], art = studioArt(), sel = studio.sel >= 0 && art[studio.sel];
  // tabs, when two players share this computer
  const mine = (players || []).filter(p => !p.remote);
  if (mine.length > 1) mine.forEach((p, k) => B.push({ id: 'tab', who: p.slot || k, x: W / 2 - 130 + k * 140, y: 84, w: 120, h: 30, label: 'PLAYER ' + (k + 1) }));
  // add: the shapes and the pen, two columns
  ART_KINDS.forEach((name, k) => B.push({ id: 'add', kind: k, x: 40 + (k % 2) * 68, y: 140 + Math.floor(k / 2) * 68, w: 60, h: 60, tip: k === ART_PEN ? 'Draw' : name }));
  B.push({ id: 'penw', d: -1, x: 40, y: 494, w: 40, h: 34 }, { id: 'penw', d: 1, x: 128, y: 494, w: 40, h: 34 });
  // layers, top one first
  art.forEach((L, i) => {
    const row = art.length - 1 - i;
    B.push({ id: 'layer', i, x: 656, y: 140 + row * 36, w: 186, h: 32 });
  });
  const by = 140 + ART_MAX * 36 + 6;
  [['up', '▲'], ['down', '▼'], ['copy', '⧉'], ['del', '✕']].forEach(([id, label], k) =>
    B.push({ id, x: 656 + k * 48, y: by, w: 42, h: 34, label, off: !sel || (id === 'copy' && art.length >= ART_MAX) }));
  // colours of the selected layer (and of the next one you add)
  ART_COLORS.forEach((col, k) => B.push({ id: 'col', k, x: 64 + (k % 12) * 64, y: 602 + Math.floor(k / 12) * 42, w: 52, h: 34 }));
  // the cube's own colour, and its eyes
  COLORS.forEach((C, k) => B.push({ id: 'body', k, x: 64 + k * 42, y: 712, w: 34, h: 34 }));
  B.push({ id: 'eyes', d: -1, x: 64, y: 770, w: 40, h: 38 }, { id: 'eyes', d: 1, x: 300, y: 770, w: 40, h: 38 });
  B.push({ id: 'undo', x: 400, y: 770, w: 120, h: 38, label: 'UNDO', off: !studio.undo.length },
         { id: 'clear', x: 532, y: 770, w: 120, h: 38, label: 'CLEAR', off: !art.length },
         { id: 'done', x: 664, y: 770, w: 152, h: 38, label: 'DONE', good: true });
  return B;
}

function studioPress(b) {
  const art = studioArt();
  switch (b.id) {
    case 'tab': studio.who = b.who; studio.sel = -1; studio.tool = -1; studio.undo = []; break;
    case 'add':
      if (b.kind === ART_PEN) { studio.tool = studio.tool === ART_PEN ? -1 : ART_PEN; studio.sel = -1; break; }
      if (art.length >= ART_MAX) { sfx.beep(200); return; }
      snapshot();
      art.push([b.kind, 500 + (Math.random() - 0.5) * 120, 500 + (Math.random() - 0.5) * 120, 360, 0, studio.color]);
      studio.sel = art.length - 1; studio.tool = -1;
      break;
    case 'penw': studio.penW = clamp(studio.penW + b.d * 4, 4, 40); break;
    case 'layer': studio.sel = b.i; studio.tool = -1; break;
    case 'up': case 'down': {
      const i = studio.sel, j = i + (b.id === 'up' ? 1 : -1);
      if (i < 0 || j < 0 || j >= art.length) return;
      snapshot(); [art[i], art[j]] = [art[j], art[i]]; studio.sel = j;
      break;
    }
    case 'copy': {
      if (studio.sel < 0 || art.length >= ART_MAX) return;
      snapshot();
      const L = JSON.parse(JSON.stringify(art[studio.sel])); L[1] += 70; L[2] += 70;
      art.splice(studio.sel + 1, 0, L); studio.sel++;
      break;
    }
    case 'del':
      if (studio.sel < 0) return;
      snapshot(); art.splice(studio.sel, 1); studio.sel = Math.min(studio.sel, art.length - 1);
      break;
    case 'col':
      studio.color = b.k;
      if (studio.sel >= 0) { snapshot(); art[studio.sel][5] = b.k; }
      break;
    case 'body': snapshot(); setStudioColor(b.k); break;
    case 'eyes': { snapshot(); const l = studioLook(); l.f = (l.f + b.d + FACES.length) % FACES.length; break; }
    case 'undo': undoStudio(); return;
    case 'clear': if (art.length) { snapshot(); art.length = 0; studio.sel = -1; } break;
    case 'done': closeStudio(); return;
  }
  sfx.beep(600);
}

// ---- the selected layer's handles (stage coordinates) ----
function layerFrame(L) {
  const [cx, cy] = fromCube(L[1], L[2]), s = L[3] / 1000 * SC.s, a = L[4] * Math.PI / 180;
  const rot = (dx, dy) => [cx + dx * Math.cos(a) - dy * Math.sin(a), cy + dx * Math.sin(a) + dy * Math.cos(a)];
  return { cx, cy, s, a, rot, scale: rot(s / 2, s / 2), turn: rot(0, -s / 2 - 26) };
}
function hitLayer(L, x, y) {
  const f = layerFrame(L), dx = x - f.cx, dy = y - f.cy;
  const lx = dx * Math.cos(-f.a) - dy * Math.sin(-f.a), ly = dx * Math.sin(-f.a) + dy * Math.cos(-f.a);
  const h = Math.max(f.s / 2, 12);
  return Math.abs(lx) <= h && Math.abs(ly) <= h;
}
const onStage = (x, y) => x >= ST.x0 && x <= ST.x1 && y >= ST.y0 && y <= ST.y1;

function updateWardrobe(dt) {
  time += dt;
  if (doorT) return;
  const click = ui.click; ui.click = null;
  if (click && cornerIcons().some(b => inside(b, click.x, click.y))) toggleMute();
  if (pressed.Escape) { closeStudio(); return; }
  const art = studioArt(), mx = ui.mx, my = ui.my;
  studio.btns = studioLayout();
  if (click) {
    const b = studio.btns.find(q => inside(q, click.x, click.y));
    if (b) { if (!b.off) studioPress(b); }
    else if (onStage(click.x, click.y)) {
      const L = studio.sel >= 0 ? art[studio.sel] : null, f = L && layerFrame(L);
      if (studio.tool === ART_PEN) {
        if (art.length >= ART_MAX) sfx.beep(200);
        else studio.drag = { type: 'pen', pts: [toCube(click.x, click.y)] };
      } else if (f && Math.hypot(click.x - f.turn[0], click.y - f.turn[1]) < 14) {
        snapshot(); studio.drag = { type: 'turn' };
      } else if (f && Math.hypot(click.x - f.scale[0], click.y - f.scale[1]) < 14) {
        snapshot(); studio.drag = { type: 'scale' };
      } else {
        let hit = -1;
        for (let i = art.length - 1; i >= 0; i--) if (hitLayer(art[i], click.x, click.y)) { hit = i; break; }
        studio.sel = hit;
        if (hit >= 0) { snapshot(); studio.drag = { type: 'move', ox: click.x, oy: click.y, x: art[hit][1], y: art[hit][2] }; }
      }
    } else studio.sel = -1;
  }
  // dragging
  const d = studio.drag;
  if (d) {
    const L = studio.sel >= 0 ? art[studio.sel] : null;
    if (d.type === 'pen') {
      const p = toCube(clamp(mx, ST.x0, ST.x1), clamp(my, ST.y0, ST.y1)), last = d.pts[d.pts.length - 1];
      if (Math.hypot(p[0] - last[0], p[1] - last[1]) > 14 && d.pts.length < 60) d.pts.push(p);
      if (!ui.mdown) { finishPen(d.pts); studio.drag = null; }
    } else if (!L || !ui.mdown) studio.drag = null;
    else if (d.type === 'move') {
      L[1] = clamp(Math.round(d.x + (mx - d.ox) / SC.s * 1000), -650, 1650);
      L[2] = clamp(Math.round(d.y + (my - d.oy) / SC.s * 1000), -650, 1650);
    } else if (d.type === 'scale') {
      const f = layerFrame(L);
      L[3] = clamp(Math.round(Math.hypot(mx - f.cx, my - f.cy) * Math.SQRT2 / SC.s * 1000), 40, 1600);
    } else if (d.type === 'turn') {
      const f = layerFrame(L);
      let deg = Math.round(Math.atan2(my - f.cy, mx - f.cx) * 180 / Math.PI + 90);
      if (keys.ShiftLeft || keys.ShiftRight) deg = Math.round(deg / 15) * 15;     // (Shift: in steps of 15°)
      L[4] = ((deg + 540) % 360) - 180;
    }
  }
  // the wheel resizes, keys for the rest
  const L = studio.sel >= 0 ? art[studio.sel] : null;
  if (ui.wheel) {
    if (L) { if (!studio.wheeled) snapshot(); studio.wheeled = true; L[3] = clamp(Math.round(L[3] * Math.pow(0.999, ui.wheel)), 40, 1600); }
    ui.wheel = 0;
  } else studio.wheeled = false;
  const ctrl = keys.ControlLeft || keys.ControlRight || keys.MetaLeft || keys.MetaRight;
  if (ctrl && pressed.KeyZ) undoStudio();
  if (L) {
    if (pressed.Delete || pressed.Backspace) { studioPress({ id: 'del' }); return; }
    if (pressed.KeyQ || pressed.KeyE) { snapshot(); L[4] = ((L[4] + (pressed.KeyQ ? -15 : 15) + 540) % 360) - 180; }
    const nx = (pressed.ArrowRight ? 1 : 0) - (pressed.ArrowLeft ? 1 : 0), ny = (pressed.ArrowDown ? 1 : 0) - (pressed.ArrowUp ? 1 : 0);
    if (nx || ny) { snapshot(); L[1] = clamp(L[1] + nx * 20, -650, 1650); L[2] = clamp(L[2] + ny * 20, -650, 1650); }
  }
}

// A finished drawing becomes a layer: centred on what was drawn, its points scaled into −100…100
function finishPen(pts) {
  const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]);
  const cx = (Math.min(...xs) + Math.max(...xs)) / 2, cy = (Math.min(...ys) + Math.max(...ys)) / 2;
  const half = Math.max(20, (Math.max(...xs) - Math.min(...xs)) / 2, (Math.max(...ys) - Math.min(...ys)) / 2);
  const flat = [];
  for (const [x, y] of pts) flat.push(Math.round((x - cx) / half * 100), Math.round((y - cy) / half * 100));
  const size = half * 2, thick = clamp(Math.round(studio.penW / (SC.s / 1000) / size * 100 * 0.5), 2, 60);
  snapshot();
  const art = studioArt();
  art.push([ART_PEN, Math.round(cx), Math.round(cy), Math.round(clamp(size, 40, 1600)), 0, studio.color, flat, thick]);
  studio.sel = -1;            // (the pen stays ready for the next line; click a layer to change it)
  sfx.beep(700);
}

function closeStudio() {
  if (doorT) return;
  for (const p of players || []) if (!p.remote) p.look = { ...localLook(p.slot || 0), a: cleanArt(localLook(p.slot || 0).a) };
  myLook.a = cleanArt(myLook.a); p2Look.a = cleanArt(p2Look.a);
  saveLook(); saveColor();
  try { localStorage.setItem('tophop.custom', '1'); } catch (e) {}
  startDoor(false);
}

// ---- drawing ----
function studioButton(b, hover, fill = '#ffffff', edge = SOFT.lilac[1]) {
  ctx.globalAlpha = b.off ? 0.4 : 1;
  ctx.fillStyle = 'rgba(74,59,99,0.12)'; ctx.beginPath(); ctx.roundRect(b.x, b.y + 4, b.w, b.h, 12); ctx.fill();
  ctx.fillStyle = hover && !b.off ? mixHex(fill, SOFT.lilac[0], 0.35) : fill; ctx.beginPath(); ctx.roundRect(b.x, b.y, b.w, b.h, 12); ctx.fill();
  ctx.strokeStyle = edge; ctx.lineWidth = EDGE; ctx.stroke();
  ctx.globalAlpha = 1;
}

function drawStudio() {
  const art = studioArt(), look = studioLook(), C = COLORS[studioColor()], mx = ui.mx, my = ui.my;
  const B = studio.btns.length ? studio.btns : studioLayout();
  // the room: soft cream with lilac stripes
  ctx.fillStyle = '#fff8f1'; ctx.fillRect(-OX, -OY, VW, VH);
  ctx.fillStyle = 'rgba(200,182,242,0.13)';
  for (let x = -OX - 60 + ((OX | 0) % 60); x < W + OX; x += 60) ctx.fillRect(x, -OY, 30, VH);
  text('CUBE STUDIO', W / 2, 62, 40, PAL.ink, 'center', 900);
  // the stage
  ctx.fillStyle = 'rgba(74,59,99,0.1)'; ctx.beginPath(); ctx.roundRect(ST.x0, ST.y0 + 6, ST.x1 - ST.x0, ST.y1 - ST.y0, 24); ctx.fill();
  ctx.fillStyle = '#ffffff'; ctx.beginPath(); ctx.roundRect(ST.x0, ST.y0, ST.x1 - ST.x0, ST.y1 - ST.y0, 24); ctx.fill();
  ctx.strokeStyle = SOFT.lilac[1]; ctx.lineWidth = EDGE; ctx.stroke();
  ctx.save(); ctx.beginPath(); ctx.roundRect(ST.x0, ST.y0, ST.x1 - ST.x0, ST.y1 - ST.y0, 24); ctx.clip();
  ctx.fillStyle = 'rgba(154,132,214,0.18)';
  for (let x = ST.x0 + 20; x < ST.x1; x += 20) for (let y = ST.y0 + 20; y < ST.y1; y += 20) { ctx.beginPath(); ctx.arc(x, y, 1.4, 0, Math.PI * 2); ctx.fill(); }
  ctx.fillStyle = 'rgba(74,59,99,0.1)'; ctx.beginPath(); ctx.ellipse(SC.x + SC.s / 2, SC.y + SC.s + 12, SC.s * 0.45, 12, 0, 0, Math.PI * 2); ctx.fill();
  drawCubeArt(SC.x, SC.y, SC.s, SC.s, { c: C.c, d: C.d }, look, 0, Math.sin(time * 1.3) > 0.985 ? -1 : 1);
  // a drawing in progress
  const d = studio.drag;
  if (d && d.type === 'pen' && d.pts.length) {
    ctx.strokeStyle = ART_COLORS[studio.color]; ctx.lineWidth = studio.penW; ctx.lineCap = 'round'; ctx.lineJoin = 'round';
    ctx.beginPath(); d.pts.forEach(([u, v], i) => { const [x, y] = fromCube(u, v); i ? ctx.lineTo(x, y) : ctx.moveTo(x, y); });
    ctx.lineTo(clamp(mx, ST.x0, ST.x1), clamp(my, ST.y0, ST.y1)); ctx.stroke();
  }
  ctx.restore();
  // the selected layer: a dashed frame, a corner handle to resize, a round handle on top to turn
  const L = studio.sel >= 0 ? art[studio.sel] : null;
  if (L) {
    const f = layerFrame(L), h = f.s / 2;
    ctx.save(); ctx.translate(f.cx, f.cy); ctx.rotate(f.a);
    ctx.setLineDash([6, 5]); ctx.strokeStyle = '#7a64c8'; ctx.lineWidth = 2; ctx.strokeRect(-h - 4, -h - 4, f.s + 8, f.s + 8); ctx.setLineDash([]);
    ctx.beginPath(); ctx.moveTo(0, -h - 4); ctx.lineTo(0, -h - 26); ctx.stroke();
    ctx.restore();
    for (const [[x, y], round] of [[f.turn, true], [f.scale, false]]) {
      ctx.fillStyle = '#ffffff'; ctx.strokeStyle = '#7a64c8'; ctx.lineWidth = 3;
      ctx.beginPath(); round ? ctx.arc(x, y, 9, 0, Math.PI * 2) : ctx.roundRect(x - 8, y - 8, 16, 16, 4); ctx.fill(); ctx.stroke();
    }
  }
  const hint = studio.tool === ART_PEN ? 'Draw on the stage with the mouse — each line becomes a layer'
    : L ? 'Drag to move · corner: size · top: turn · wheel: size · Q/E turn · arrows nudge · Del removes'
    : art.length ? 'Click a layer to change it, or add a shape on the left' : 'Add a shape on the left, or pick ✎ to draw';
  text(hint, (ST.x0 + ST.x1) / 2, ST.y1 + 26, 14, PAL.inkSoft, 'center', 800);

  // buttons
  text('ADD', 104, 128, 15, PAL.inkSoft, 'center', 900);
  text(`LAYERS  ${art.length}/${ART_MAX}`, 749, 128, 15, art.length >= ART_MAX ? PAL.spike : PAL.inkSoft, 'center', 900);
  text('COLOUR', 64, 594, 13, PAL.inkSoft, 'left', 900);
  text('CUBE', 64, 704, 13, PAL.inkSoft, 'left', 900);
  for (const b of B) {
    const hover = inside(b, mx, my);
    if (b.id === 'tab') {
      studioButton(b, hover, b.who === studio.who ? SOFT.lilac[0] : '#ffffff');
      text(b.label, b.x + b.w / 2, b.y + 20, 13, PAL.ink, 'center', 900);
    } else if (b.id === 'add') {
      const on = b.kind === ART_PEN && studio.tool === ART_PEN;
      studioButton({ ...b, off: b.kind !== ART_PEN && art.length >= ART_MAX }, hover, on ? SOFT.lilac[0] : '#ffffff');
      if (b.kind === ART_PEN) {     // a pencil
        ctx.save(); ctx.translate(b.x + 30, b.y + 30); ctx.rotate(-0.75);
        ctx.fillStyle = ART_COLORS[studio.color]; ctx.beginPath(); ctx.roundRect(-6, -16, 12, 26, 3); ctx.fill();
        ctx.strokeStyle = PAL.ink; ctx.lineWidth = 2; ctx.stroke();
        ctx.fillStyle = '#ffe7a0'; ctx.beginPath(); ctx.moveTo(-6, 10); ctx.lineTo(6, 10); ctx.lineTo(0, 20); ctx.closePath(); ctx.fill(); ctx.stroke();
        ctx.restore();
      } else drawArtLayer(ctx, [b.kind, 500, 500, 700, 0, studio.color], b.x + 15, b.y + 15, 30);
      if (hover) text(b.tip, b.x + b.w / 2, b.y + b.h + 12, 11, PAL.inkSoft, 'center', 800);
    } else if (b.id === 'penw') {
      studioButton(b, hover); text(b.d < 0 ? '−' : '+', b.x + b.w / 2, b.y + 24, 20, PAL.ink, 'center', 900);
    } else if (b.id === 'layer') {
      const sel = b.i === studio.sel, Lb = art[b.i];
      studioButton(b, hover, sel ? SOFT.lilac[0] : '#ffffff', sel ? '#7a64c8' : SOFT.lilac[1]);
      drawArtLayer(ctx, [Lb[0], 500, 500, Lb[0] === ART_PEN ? 900 : 720, Lb[0] === ART_PEN ? Lb[4] : Lb[4], Lb[5], Lb[6], Lb[7]], b.x + 8, b.y + 4, 24);
      text(`${b.i + 1}  ${ART_KINDS[Lb[0]]}`, b.x + 42, b.y + 21, 14, PAL.ink, 'left', 800);
    } else if (b.id === 'col' || b.id === 'body') {
      const col = b.id === 'col' ? ART_COLORS[b.k] : COLORS[b.k].c, on = b.id === 'col' ? b.k === studio.color : b.k === studioColor();
      ctx.fillStyle = b.id === 'body' ? COLORS[b.k].d : mixHex(col, PAL.ink, 0.35);
      ctx.beginPath(); ctx.roundRect(b.x, b.y, b.w, b.h, 9); ctx.fill();
      ctx.fillStyle = col; ctx.beginPath(); ctx.roundRect(b.x + 3, b.y + 3, b.w - 6, b.h - 6, 7); ctx.fill();
      if (on) { ctx.strokeStyle = PAL.ink; ctx.lineWidth = 3; ctx.beginPath(); ctx.roundRect(b.x - 4, b.y - 4, b.w + 8, b.h + 8, 12); ctx.stroke(); }
      else if (hover) { ctx.strokeStyle = SOFT.lilac[1]; ctx.lineWidth = 2; ctx.beginPath(); ctx.roundRect(b.x - 3, b.y - 3, b.w + 6, b.h + 6, 11); ctx.stroke(); }
    } else if (b.id === 'eyes') {
      studioButton(b, hover); text(b.d < 0 ? '◀' : '▶', b.x + b.w / 2, b.y + 26, 16, PAL.ink, 'center', 900);
    } else {
      studioButton(b, hover, b.good ? PAL.good : '#ffffff', b.good ? '#35946f' : SOFT.lilac[1]);
      text(b.label, b.x + b.w / 2, b.y + (b.h > 36 ? 25 : 23), b.label.length > 1 ? 16 : 18, b.good ? '#ffffff' : PAL.ink, 'center', 900);
    }
  }
  // the pen's thickness, between its − and +
  ctx.fillStyle = ART_COLORS[studio.color]; ctx.strokeStyle = PAL.ink; ctx.lineWidth = 1.5;
  ctx.beginPath(); ctx.arc(104, 511, Math.max(2, studio.penW / 2), 0, Math.PI * 2); ctx.fill(); ctx.stroke();
  text('PEN SIZE', 104, 486, 11, PAL.inkSoft, 'center', 900);
  // eyes: their name between the arrows, with a little preview
  text('EYES', 64, 762, 13, PAL.inkSoft, 'left', 900);
  drawCubeArt(116, 772, 34, 34, { c: C.c, d: C.d }, { f: look.f }, 0, 1);
  text(FACES[look.f] || '', 222, 796, 16, PAL.ink, 'center', 900);
}
