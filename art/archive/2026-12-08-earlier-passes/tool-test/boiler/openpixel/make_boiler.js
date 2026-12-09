// Builds the OpenPixel v1 JSON for the boiler (48x48, transparent).
const fs = require('fs');
const W = 48, H = 48;
const out = process.argv[2];

const C = {
  ol: '#24160f',      // outline
  ironD: '#2e2a2b', ironM: '#4a4446', ironL: '#6e6668', ironH: '#9a9294',
  brD: '#5a3014', brS: '#7a4a20', brM: '#a8692a', brL: '#d69a45', brH: '#f2cf7a',
  rust: '#8a3b1e', rustL: '#b5552a',
  cuD: '#7a3a20', cuM: '#b8633a', cuL: '#e09060',
  face: '#e8dcb8', faceS: '#bfb08a', needle: '#b02a1a',
  g0: '#c8461a', g1: '#ff9a2e', g2: '#ffd36b', g3: '#fff2b0',
};

const mk = () => Array.from({ length: H }, () => Array(W).fill(null));
const body = mk(), glow = mk(), grille = mk();
const set = (L, x, y, c) => { if (x >= 0 && y >= 0 && x < W && y < H) L[y][x] = c; };
const mirror = (L, x, y, c) => { set(L, x, y, c); set(L, 47 - x, y, c); };

// ---- pipes (back) ----
for (let x = 2; x <= 9; x++) {
  mirror(body, x, 25, C.cuL); mirror(body, x, 26, C.cuL);
  mirror(body, x, 27, C.cuM); mirror(body, x, 28, C.cuD); mirror(body, x, 29, C.cuD);
}
for (let y = 23; y <= 31; y++) for (let x = 1; x <= 3; x++) {
  let c = x === 1 ? C.ironL : x === 2 ? C.ironM : C.ironD;
  if (y === 23) c = C.ironL; if (y === 31) c = C.ironD;
  mirror(body, x, y, c);
}
mirror(body, 2, 24, C.ironH); mirror(body, 2, 30, C.ironH);
for (let y = 25; y <= 29; y++) mirror(body, 8, y, C.ironM); // collar where pipe meets belly
mirror(body, 8, 25, C.ironL);

// ---- chimney ----
for (let y = 5; y <= 15; y++) for (let x = 17; x <= 22; x++) {
  const c = x === 17 ? C.ironL : x <= 19 ? C.ironM : x <= 21 ? C.ironD : C.ironD;
  set(body, x, y, c);
}
for (let x = 16; x <= 23; x++) { set(body, x, 3, C.ironL); set(body, x, 4, C.ironM); }
set(body, 16, 4, C.ironL);
for (let x = 17; x <= 22; x++) set(body, x, 9, C.ironL);           // riveted ring
for (const x of [18, 20, 22]) set(body, x, 9, C.ironH);
set(body, 18, 6, C.ironH);                                          // glint
for (let x = 18; x <= 21; x++) set(body, x, 5, C.rust);             // soot/rust under cap
set(body, 20, 6, C.rustL);

// ---- belly (sphere-ish, light from top-left) ----
const cx = 24, cy = 28, rx = 15.5, ry = 14.5;
const L = (() => { const v = [-0.55, -0.62, 0.56]; const n = Math.hypot(...v); return v.map(a => a / n); })();
const inBelly = (x, y) => { const nx = (x + 0.5 - cx) / rx, ny = (y + 0.5 - cy) / ry; return nx * nx + ny * ny <= 1; };
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  if (!inBelly(x, y)) continue;
  const nx = (x + 0.5 - cx) / rx, ny = (y + 0.5 - cy) / ry;
  const nz = Math.sqrt(Math.max(0, 1 - nx * nx - ny * ny));
  const d = nx * L[0] + ny * L[1] + nz * L[2];
  let c = d > 0.975 ? C.brH : d > 0.72 ? C.brL : d > 0.35 ? C.brM : d > 0.0 ? C.brS : C.brD;
  set(body, x, y, c);
}
// plate seams (vertical, darker) with sparse rivets
for (const sx of [15, 32]) for (let y = 14; y <= 41; y++) {
  if (!inBelly(sx, y) || !inBelly(sx, y - 1) || !inBelly(sx, y + 1)) continue;
  const cur = body[y][sx];
  const darker = { [C.brH]: C.brM, [C.brL]: C.brM, [C.brM]: C.brS, [C.brS]: C.brD, [C.brD]: C.brD }[cur] || cur;
  set(body, sx, y, darker);
  if ((y - 15) % 4 === 0) set(body, sx + (sx < 24 ? 1 : -1), y, cur === C.brD || cur === C.brS ? C.brM : C.brH);
}
// iron bands with rivets
const band = (y0, light) => {
  for (let x = 0; x < W; x++) {
    if (!inBelly(x, y0) && !inBelly(x, y0 + 1)) continue;
    set(body, x, y0, light ? C.ironL : C.ironM);
    set(body, x, y0 + 1, x > 30 ? C.ironD : C.ironM);
    if (x % 4 === 1) set(body, x, y0, C.ironH);
  }
};
band(21, true); band(39, false);

// rust patches (deliberate clusters)
[[33, 31], [34, 31], [33, 32], [34, 32], [35, 32], [34, 33], [35, 33], [34, 34], [35, 35]].forEach(([x, y]) => set(body, x, y, C.rust));
[[33, 30], [36, 33]].forEach(([x, y]) => set(body, x, y, C.rustL));
[[12, 23], [12, 24], [13, 23], [12, 25]].forEach(([x, y]) => set(body, x, y, C.rust));
[[27, 23], [28, 23], [28, 24]].forEach(([x, y]) => set(body, x, y, C.rust));

// ---- firebox door ----
const doorRows = { 29: [21, 26], 30: [19, 28] };
for (let y = 31; y <= 38; y++) doorRows[y] = [18, 29];
for (const [ys, [a, b]] of Object.entries(doorRows)) {
  const y = +ys;
  for (let x = a; x <= b; x++) set(body, x, y, (x === a || y === 29) ? C.ironL : (x === b || y === 38) ? C.ironD : C.ironM);
}
// opening (arched) where the glow shows
const open = { 31: [21, 26], 32: [20, 27] };
for (let y = 33; y <= 37; y++) open[y] = [20, 27];
for (const [ys, [a, b]] of Object.entries(open)) {
  const y = +ys;
  for (let x = a; x <= b; x++) {
    set(body, x, y, C.ol); // dark behind the glow
    const dx = Math.abs(x + 0.5 - 24) / 4, dy = (37.5 - (y + 0.5)) / 6.5;
    const r = Math.hypot(dx, dy);
    set(glow, x, y, r < 0.45 ? C.g3 : r < 0.7 ? C.g2 : r < 0.95 ? C.g1 : C.g0);
  }
}
// grate bars and handle (front layer)
for (const x of [22, 25]) for (let y = 32; y <= 37; y++) set(grille, x, y, C.ironD);
for (let x = 20; x <= 27; x++) set(grille, x, 35, C.ironD);
set(grille, 28, 34, C.ironH); set(grille, 28, 35, C.ironL); // handle
// warm spill on the lower band under the door
for (let x = 20; x <= 27; x++) set(body, x, 39, x % 4 === 1 ? C.g2 : C.cuM);

// ---- pressure gauge (upper right) ----
const gx = 31.5, gy = 16.5;
set(body, 31, 20, C.ironM); set(body, 32, 20, C.ironD); // stem
for (let y = 11; y <= 22; y++) for (let x = 26; x <= 37; x++) {
  const d = Math.hypot(x + 0.5 - gx, y + 0.5 - gy);
  if (d > 3.9) continue;
  if (d > 3.3) set(body, x, y, C.ol); else if (d > 2.4) set(body, x, y, (x + y) < 47 ? C.ironH : C.ironM);
  else set(body, x, y, (x + y) > 49 ? C.faceS : C.face);
}
set(body, 31, 16, C.ol); set(body, 32, 15, C.needle); set(body, 33, 14, C.needle);
set(body, 29, 16, C.faceS); set(body, 31, 14, C.faceS); set(body, 31, 18, C.faceS);

// ---- base plinth and feet ----
for (let x = 11; x <= 36; x++) { set(body, x, 42, C.ironL); set(body, x, 43, C.ironM); set(body, x, 44, C.ironD); }
for (let x = 13; x <= 34; x += 5) set(body, x, 43, C.ironH);
for (const x0 of [11, 33]) for (let y = 45; y <= 47; y++) for (let x = x0; x <= x0 + 3; x++) set(body, x, y, x === x0 ? C.ironM : C.ironD);

// ---- silhouette outline: opaque edge pixels become outline ----
const solid = (x, y) => x >= 0 && y >= 0 && x < W && y < H && body[y][x] !== null;
const edge = [];
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  if (!solid(x, y)) continue;
  if (!solid(x - 1, y) || !solid(x + 1, y) || !solid(x, y - 1) || !solid(x, y + 1)) edge.push([x, y]);
}
edge.forEach(([x, y]) => set(body, x, y, C.ol));
// inner outline between belly and pipes/chimney: keep crisp contact lines
for (let y = 24; y <= 30; y++) { if (body[y][9] && body[y][9] !== C.ol && inBelly(9, y) && !inBelly(8, y)) set(body, 9, y, C.ol); }

const asset = {
  version: 1, revision: 2, name: 'Boiler (deck prop, side view)', width: W, height: H, loop: true,
  layers: [
    { id: 'boiler', name: 'Boiler', visible: true, opacity: 1 },
    { id: 'fire_glow', name: 'Fire glow', visible: true, opacity: 1 },
    { id: 'door_grille', name: 'Door grille', visible: true, opacity: 1 },
  ],
  frames: [{ durationMs: 120, layers: [
    { layerId: 'boiler', pixels: body },
    { layerId: 'fire_glow', pixels: glow },
    { layerId: 'door_grille', pixels: grille },
  ] }],
};
fs.writeFileSync(out, JSON.stringify(asset));
console.log('wrote', out);
