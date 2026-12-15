// TopHop — The online room: a small scene where everyone in the room walks around together.
// Every computer's cubes are shown (yours full colour, the others softer). A computer is ready when all
// its cubes stand on the START platform; when every computer in the room is ready, the server starts
// the race. After a race everyone comes back here.
'use strict';

const START_W = 300;
let roomSent = null;          // the ready state we last told the server
let roomSendT = 0;

// Go to the room scene (after joining, or after a race)
function enterRoom() {
  if (net.status === 'playing') {                           // the race is over for us: back in the room
    netSend({ t: 'toRoom' });                               // (if it's still running, we leave it; the next one includes us)
    net.status = 'searching';
  }
  state = 'room'; ui.focus = 0; ui.help = false; net.readyWant = undefined;
  W = ARENA_W; resize();                                    // the same size on every computer
  camY = 0; time = time || 0; shake = 0; height = 0;
  particles = []; fireballs = []; warnings = []; texts = []; blades = []; jets = []; zaps = []; bubbles = []; dividers = []; gems = [];
  platforms = [
    { id: 0, x: WALL, y: GROUND_Y, w: W - 2 * WALL, h: 70, type: 'ground', dx: 0, dy: 0, t: 0, falling: false },
    { id: 1, x: W / 2 - START_W / 2, y: GROUND_Y - ROW_GAP, w: START_W, h: 30, type: 'normal', menu: 'start', dx: 0, dy: 0, t: 0, falling: false },
  ];
  // A few platforms to hop around on while waiting
  [[0.3, 2], [0.7, 2], [0.14, 3], [0.86, 3]].forEach(   // (none low by the walls: the corner portals are there; START leads up)
    ([f, row], k) => {
    platforms.push({ id: 2 + k, x: W * f - 60, y: GROUND_Y - row * ROW_GAP, w: 120, h: 16, type: 'normal', dx: 0, dy: 0, t: 0, falling: false });
  });
  // Your cubes: player 1 (WASD) and player 2 (arrow keys) if you're two on this computer
  players = [];
  for (let j = 0; j < net.local; j++) {
    const p = mkPlayer(j, W / 2 - 110 - j * 60);   // (between the wardrobe portal and START)
    p.slot = j; p.uid = 'me:' + j;
    players.push(p);
  }
  roomSent = null; roomSendT = 0;
  if (net.room) syncRoomCubes();
}

// Make the other computers' cubes match the room list (keeping the ones already there)
function syncRoomCubes() {
  const R = net.room;
  if (!R || state !== 'room') return;
  const want = [];
  R.players.forEach((m, k) => {
    if (k === R.me || m.racing) return;     // you, and anyone still in a race, aren't walking around here
    m.colors.forEach((ci, j) => want.push({ uid: m.id + ':' + j, ci, look: cleanLook((m.looks || [])[j]), name: j === 0 && m.name ? m.name : COLORS[ci].name }));
  });
  const mine = players.filter(p => !p.remote);
  const old = Object.fromEntries(players.filter(p => p.remote).map(p => [p.uid, p]));
  const others = want.map((w, k) => {
    let p = old[w.uid];
    if (!p) {
      p = mkPlayer(net.local + k, W / 2, w.ci, w.look);
      p.remote = true; p.uid = w.uid; p.dead = true;     // hidden until we hear where it is
    }
    p.name = w.name;
    const C = COLORS[w.ci]; p.color = C.c; p.dark = C.d; p.look = w.look;   // (a new look from their wardrobe)
    return p;
  });
  players = [...mine, ...others];
  players.forEach((p, i) => { p.i = i; });
}

// Positions from another computer in the room
function onRoomPeer(d, from) {
  if (state !== 'room' || d.k !== 'r') return;
  for (const s of d.p || []) {
    const r = players.find(p => p.remote && p.uid === from + ':' + s.j);
    if (!r) continue;
    r.net = { x: s.x, y: s.y, vx: s.vx, vy: s.vy, g: s.g, age: 0 };
    r.face = s.f; r.sq = s.q; r.typing = !!s.w; if (d.n) r.stats = d.n;   // (w: typing in the chat box — js/chat.js shows the three dots)
    if (r.dead) { r.dead = false; r.x = s.x; r.y = s.y; }
  }
}

const startPlatform = () => platforms.find(p => p.menu === 'start');
// Ready = actually standing on START: feet on its top, any part of the cube over it (an edge counts). Standing on
// a platform above it, or jumping off it, doesn't. (Cubes pass through each other, so everyone fits.)
const onStart = p => {
  const s = startPlatform();
  return !p.dead && p.onGround && p.x + p.w > s.x && p.x < s.x + s.w && Math.abs(p.y + p.h - s.y) <= 3;
};

function updateRoom(dt) {
  time += dt;
  if (privOpen()) return;   // typing a private room's password (js/private.js): everything waits
  if (net.bannerT > 0) net.bannerT -= dt;
  const click = ui.click; ui.click = null;
  if (pressed.Escape || (click && layoutButtons().some(b => b.id === 'cancel' && inside(b, click.x, click.y)))) { leaveOnline(); return; }
  if (click && cornerIcons().some(b => inside(b, click.x, click.y))) toggleMute();
  if (pressed.Enter && !chatOpen()) openChat();     // chat (js/chat.js)

  updateWorld(dt);
  for (const p of players) p.remote ? updateRemote(p, dt) : updatePlayer(p, dt);
  updateParticles(dt);
  checkWardrobeDoor(dt);   // the wardrobe portal, right of START (js/wardrobe.js)
  if (doorT) return;
  if (checkRoomExit(dt)) return;   // the EXIT portal by the right wall

  // Ready = all of this computer's cubes are on START. Tell the server when that changes.
  const ready = players.filter(p => !p.remote).every(onStart);
  if (ready !== roomSent) {
    roomSent = ready;
    netSend({ t: 'ready', on: ready });
    if (ready) sfx.beep(660);
  }
  // Tell the others in the room where our cubes are (~20 times a second)
  roomSendT -= dt;
  if (roomSendT <= 0) {
    roomSendT = 1 / 20;
    const r1 = v => Math.round(v * 10) / 10;
    relay({ k: 'r', p: players.filter(p => !p.remote).map(p => ({ j: p.slot, x: r1(p.x), y: r1(p.y), vx: Math.round(p.vx), vy: Math.round(p.vy), g: p.onGround, f: p.face, q: Math.round(p.sq * 100) / 100, w: !p.slot && chatOpen() ? 1 : 0 })), n: myStats() });
  }
}

// START platform: its name, and how many computers are on it
function drawStartPlatform(p) {
  const on = players.some(q => !q.remote && onStart(q));
  slab(p.x, p.y, p.w, p.h, on ? PAL.good : '#ffffff', PAL.good, EDGE);
  text('START', p.x + p.w / 2, p.y + 21, 18, on ? '#ffffff' : PAL.good, 'center', 900);
  const R = net.room;
  if (!R) return;
  const here = R.players.filter(m => !m.racing), n = here.filter(m => m.ready).length;
  text(`${n} / ${here.length} on START`, p.x + p.w / 2, p.y - 14, 14, n ? PAL.good : PAL.inkSoft, 'center', 900);
}

// Room screen text: title, who we're waiting for, and everyone in the room
function drawRoomHUD() {
  ctx.save(); ctx.translate(0, -OY);
  ctx.save(); OUTLINE = true;
  const priv = net.room && net.room.priv;
  text(priv ? 'PRIVATE LOBBY' : 'PUBLIC LOBBY', W / 2, 92, 44, PAL.ink, 'center', 900);
  if (priv) text('password: ' + net.code, W / 2, 152, 14, PAL.inkSoft, 'center', 800);
  text(roomLine(), W / 2, 128, 18, PAL.good, 'center', 900);
  OUTLINE = false; ctx.restore();
  const R = net.room;
  if (R) {
    const x = WALL + 20, top = 24, rh = 26;
    text(`PLAYERS  ${R.players.reduce((n, m) => n + m.colors.length, 0)}/${R.max}`, x, top + 14, 13, PAL.inkSoft, 'left', 900);
    // one line per player — two players on one computer are two players
    let row = 0;
    R.players.forEach((m, k) => m.colors.forEach((ci, j) => {
      const y = top + 26 + row++ * rh;
      cube(x, y, 16, COLORS[ci], cleanLook((m.looks || [])[j]));
      const nm = j === 0 && m.name ? m.name : COLORS[ci].name;
      const tagTxt = m.racing ? '  racing' : m.ready ? '  ✓' : '';
      text(nm + (k === R.me ? ' (you)' : '') + tagTxt, x + 28, y + 13, 14, m.ready ? PAL.good : PAL.ink, 'left', 800);
      // this computer's frame rate and ping (each computer once, on its first cube's line)
      const st = j ? null : k === R.me ? myStats() : (players.find(p => p.remote && p.uid === m.id + ':0') || {}).stats;
      if (st) {
        ctx.font = `800 14px ${FONT}`;
        const nx = x + 28 + ctx.measureText(nm + (k === R.me ? ' (you)' : '') + tagTxt).width + 12;
        ctx.fillStyle = STATS_COL[statsLevel(st)]; ctx.beginPath(); ctx.arc(nx + 4, y + 8, 4, 0, Math.PI * 2); ctx.fill();
        text(statsText(st), nx + 13, y + 13, 12, PAL.inkSoft, 'left', 800);
      }
    }));
  }
  ctx.restore();
  drawChatLog(); drawChatBubbles();
  drawBanner(150);
}
