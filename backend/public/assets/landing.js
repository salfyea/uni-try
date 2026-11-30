// Adegan kampus pixel-art untuk hero: aula bergaya ITB, patung Ganesha, dan jam taman. Digambar di kanvas kecil lalu diperbesar tanpa dihaluskan.
// Waktu mengikuti jam WIB pengunjung (pagi/siang, sore, malam) dan bisa diganti dengan tombol.

document.documentElement.classList.add("js");
const $ = id => document.getElementById(id);
const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;

const PALETTES = {
  day: {
    label: "Siang di kampus", theme: "#6ec6f5",
    sky: ["#5db8f0", "#d9f3ff"], far: "#9fd8c4", near: "#78c28f", grass: "#5eab59", grass2: "#549f50", path: "#e6d2a8", path2: "#d9c293",
    wall: "#f1e6d0", shade: "#d8c9a8", roof: "#b9573d", glass: "#7fb6e6", lit: "#7fb6e6", trunk: "#6b4a2b", leaf: "#3f9a4f", leaf2: "#2f7f43", cloud: "#ffffff", lamp: "#4a4f5c", lampGlow: null,
  },
  dusk: {
    label: "Sore di kampus", theme: "#6a4f9f",
    sky: ["#46367f", "#ffa56d"], far: "#8a5f95", near: "#6f4f86", grass: "#4a7c58", grass2: "#406f4e", path: "#c9a98a", path2: "#b99577",
    wall: "#e2c9b8", shade: "#bf9fa0", roof: "#8e3f4f", glass: "#ffd27a", lit: "#ffd27a", trunk: "#4e3550", leaf: "#356c53", leaf2: "#285a47", cloud: "#ffc1a0", lamp: "#34304a", lampGlow: "#ffd27a",
  },
  night: {
    label: "Malam di kampus", theme: "#0a1030",
    sky: ["#070d2b", "#26407a"], far: "#1b2d5a", near: "#15244d", grass: "#1c4636", grass2: "#183c2f", path: "#3a4a74", path2: "#33426a",
    wall: "#56648f", shade: "#47547d", roof: "#2c3560", glass: "#27345f", lit: "#ffd86b", trunk: "#2a2438", leaf: "#1f4f45", leaf2: "#193f3a", cloud: "#47598f", lamp: "#1a1f35", lampGlow: "#ffe08a",
  },
};
const ORDER = ["day", "dusk", "night"];
const GREETING = { day: "Selamat pagi, petualang", dusk: "Selamat sore, petualang", night: "Selamat malam, petualang" };

// Jam WIB tanpa bergantung zona waktu HP.
function wibHour(now = new Date()) {
  return (now.getUTCHours() + 7 + now.getUTCMinutes() / 60) % 24;
}
function timeForHour(h) {
  if (h >= 5 && h < 16.5) return "day";
  if (h >= 16.5 && h < 18.8) return "dusk";
  return "night";
}

let mode = timeForHour(wibHour());
try { const saved = sessionStorage.getItem("unitry-time"); if (ORDER.includes(saved)) mode = saved; } catch (_) { /* tanpa penyimpanan juga baik */ }

const canvas = $("scene");
const ctx = canvas.getContext("2d");
let W = 0, H = 0, px = 4, base = null, tick = 0, seed = 7;

function rng() { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }
function hex(c) { return [1, 3, 5].map(i => parseInt(c.slice(i, i + 2), 16)); }
function mix(a, b, t) { const x = hex(a), y = hex(b); return "#" + x.map((v, i) => Math.round(v + (y[i] - v) * t).toString(16).padStart(2, "0")).join(""); }

const BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]];

function sizeCanvas() {
  const box = canvas.parentElement.getBoundingClientRect();
  px = box.width < 600 ? 3 : 4;
  W = Math.ceil(box.width / px);
  H = Math.ceil(box.height / px);
  canvas.width = W;
  canvas.height = H;
}

function rect(c, color, x, y, w, h) { c.fillStyle = color; c.fillRect(Math.round(x), Math.round(y), w, h); }

function disc(c, color, cx, cy, r) {
  for (let y = -r; y <= r; y++) for (let x = -r; x <= r; x++) if (x * x + y * y <= r * r + 1) rect(c, color, cx + x, cy + y, 1, 1);
}

function tree(c, p, x, ground, size) {
  const trunkH = Math.round(size * 0.7);
  rect(c, p.trunk, x - 1, ground - trunkH, 3, trunkH);
  for (let layer = 0; layer < 3; layer++) {
    const r = size - layer * 2 + 1;
    const cy = ground - trunkH - layer * 4 - 2;
    disc(c, layer === 1 ? p.leaf2 : p.leaf, x, cy, Math.max(r, 3));
  }
  rect(c, p.leaf2, x + 2, ground - trunkH - 3, 2, 2);
}

// Aula berarkade dengan atap tumpang yang curam dan ujung atap melengkung ke atas, seperti aula kampus ITB.
function aula(c, p, x, ground, w) {
  const wallH = 17, top = ground - wallH, lit = mode !== "day";
  const tile = mix(p.roof, "#000000", 0.2);
  rect(c, p.wall, x, top, w, wallH);
  rect(c, p.shade, x, ground - 2, w, 2);        // sloof
  rect(c, p.shade, x - 3, top - 1, w + 6, 2);   // bibir atap
  for (let cx = x + 2; cx + 6 <= x + w; cx += 7) {
    rect(c, p.shade, cx, top + 2, 1, wallH - 4); // tiang
    rect(c, p.shade, cx + 2, top + 4, 3, 1);     // lengkung jendela
    rect(c, lit && (cx * 3) % 4 !== 0 ? p.lit : p.glass, cx + 2, top + 5, 3, 8);
  }
  for (let r = 0; r < 9; r++) rect(c, r % 2 ? tile : p.roof, x - 4 + r, top - 2 - r, w + 8 - 2 * r, 1);   // atap bawah
  for (let r = 0; r < 8; r++) rect(c, r % 2 ? tile : p.roof, x + 7 + r, top - 11 - r, w - 14 - 2 * r, 1); // atap atas
  rect(c, p.shade, x + 14, top - 19, w - 28, 1);                                                          // bubungan
  rect(c, p.shade, x + Math.floor(w / 2) - 1, top - 24, 2, 5);                                           // mahkota atap
  // ujung atap yang terangkat
  rect(c, p.roof, x - 6, top - 4, 3, 2); rect(c, p.roof, x - 7, top - 6, 2, 2);
  rect(c, p.roof, x + w + 3, top - 4, 3, 2); rect(c, p.roof, x + w + 5, top - 6, 2, 2);
  // jendela dormer di tengah atap
  const mx = x + Math.floor(w / 2);
  rect(c, p.shade, mx - 4, top - 10, 8, 6);
  rect(c, lit ? p.lit : p.glass, mx - 3, top - 9, 6, 4);
  rect(c, p.shade, mx - 4, top - 11, 8, 1);
}

const STONE = { day: "#c9c5b5", dusk: "#a8909a", night: "#6b749a" };

// Patung Ganesha di tengah halaman: telinga lebar, belalai melengkung, dan mahkota emas di atas alas batu.
function ganesha(c, cx, ground) {
  const stone = STONE[mode], dark = mix(stone, "#000000", 0.3), light = mix(stone, "#ffffff", 0.35);
  rect(c, dark, cx - 8, ground - 3, 17, 3);                                   // alas
  rect(c, stone, cx - 7, ground - 5, 15, 2);
  rect(c, stone, cx - 4, ground - 14, 9, 9);                                  // perut
  rect(c, dark, cx + 3, ground - 13, 2, 7);
  rect(c, stone, cx - 3, ground - 21, 7, 7);                                  // kepala
  rect(c, stone, cx - 8, ground - 22, 5, 8); rect(c, stone, cx + 4, ground - 22, 5, 8); // telinga
  rect(c, light, cx - 7, ground - 20, 2, 5); rect(c, light, cx + 5, ground - 20, 2, 5);
  rect(c, dark, cx - 2, ground - 18, 1, 1); rect(c, dark, cx + 2, ground - 18, 1, 1);   // mata
  rect(c, light, cx, ground - 17, 2, 8);                                      // belalai
  rect(c, light, cx + 2, ground - 10, 2, 1); rect(c, light, cx + 3, ground - 11, 1, 1);
  rect(c, "#f4efe0", cx - 2, ground - 15, 1, 2); rect(c, "#f4efe0", cx + 3, ground - 15, 1, 2); // gading
  rect(c, "#f2b84b", cx - 3, ground - 24, 7, 2); rect(c, "#f2b84b", cx - 1, ground - 26, 3, 2); // mahkota
}

// Jam taman di tepi jalan. Jarumnya digambar di frame() dan menunjukkan waktu WIB.
const CLOCK_AT = 0.3;
function clockPost(c, p, cx, base) {
  rect(c, p.lamp, cx, base - 18, 1, 18);
  rect(c, p.lamp, cx - 2, base - 1, 5, 1);
  disc(c, p.lamp, cx, base - 23, 5);
  disc(c, "#fffbe8", cx, base - 23, 4);
}

const LAMPS = [0.16, 0.45, 0.86];
function lamp(c, p, x, ground) {
  rect(c, p.lamp, x, ground - 22, 1, 22);
  rect(c, p.lamp, x - 2, ground - 24, 5, 2);
  rect(c, p.lampGlow || "#fff6cf", x - 1, ground - 22, 3, 2);
}

// Lapisan statis digambar sekali ke kanvas tersembunyi, lalu disalin tiap bingkai.
function paintBase(p) {
  const sky = document.createElement("canvas");
  sky.width = W; sky.height = H;
  const cs = sky.getContext("2d");
  const layer = document.createElement("canvas");
  layer.width = W; layer.height = H;
  const c = layer.getContext("2d");
  seed = 7;
  // langit dengan dither
  const bands = 9;
  for (let y = 0; y < H; y++) {
    const t = (y / H) * (bands - 1);
    const lo = Math.floor(t), frac = t - lo;
    for (let x = 0; x < W; x++) {
      const up = BAYER[y % 4][x % 4] / 16 < frac ? 1 : 0;
      cs.fillStyle = mix(p.sky[0], p.sky[1], Math.min(1, (lo + up) / (bands - 1)));
      cs.fillRect(x, y, 1, 1);
    }
  }
  const ground = H - 22;
  // bukit jauh dan dekat
  for (let x = 0; x < W; x++) {
    const far = ground - 26 - Math.round(7 * Math.sin(x / 23) + 5 * Math.sin(x / 9 + 1));
    rect(c, p.far, x, far, 1, ground - far);
    const near = ground - 12 - Math.round(4 * Math.sin(x / 15 + 2));
    rect(c, p.near, x, near, 1, ground - near);
  }
  // dua aula yang saling berhadapan, dengan patung Ganesha di antaranya
  aula(c, p, Math.round(W * 0.05), ground, Math.max(46, Math.round(W * 0.35)));
  aula(c, p, Math.round(W * 0.62), ground, Math.max(42, Math.round(W * 0.33)));
  ganesha(c, Math.round(W * 0.5), ground + 2);
  // pohon
  [[0.43, 9], [0.585, 8], [0.01, 8], [0.99, 8]].forEach(([f, s]) => tree(c, p, Math.round(W * f), ground + 1, s));
  // rumput dan jalan
  rect(c, p.grass, 0, ground, W, H - ground);
  for (let x = 0; x < W; x += 2) for (let y = ground + 1; y < H; y += 3) if (rng() < 0.18) rect(c, p.grass2, x, y, 2, 1);
  rect(c, p.path, 0, ground + 7, W, 7);
  for (let x = 0; x < W; x += 3) if (rng() < 0.4) rect(c, p.path2, x, ground + 8 + Math.floor(rng() * 5), 2, 1);
  // lampu dan bangku
  LAMPS.forEach(f => lamp(c, p, Math.round(W * f), ground + 7));
  clockPost(c, p, Math.round(W * CLOCK_AT), ground + 7);
  const bx = Math.round(W * 0.68);
  rect(c, p.trunk, bx, ground + 3, 10, 2); rect(c, p.trunk, bx, ground + 5, 1, 2); rect(c, p.trunk, bx + 9, ground + 5, 1, 2);
  return { sky, layer, ground };
}

function stars() {
  const list = [];
  seed = 99;
  for (let i = 0; i < Math.round(W * H / 260); i++) list.push({ x: Math.floor(rng() * W), y: Math.floor(rng() * H * 0.55), phase: rng() * 6 });
  return list;
}
let starList = [];

const clouds = [];
function seedClouds() {
  clouds.length = 0;
  seed = 31;
  for (let i = 0; i < 4; i++) clouds.push({ x: rng() * W, y: 10 + rng() * H * 0.28, w: 14 + Math.floor(rng() * 14), v: 0.012 + rng() * 0.02 });
}

const walkers = [
  { f: 0.1, v: 0.045, dir: 1, shirt: "#e0584f", hair: "#2b1d16" },
  { f: 0.55, v: 0.03, dir: -1, shirt: "#4f7cc9", hair: "#5a3a22" },
  { f: 0.85, v: 0.055, dir: -1, shirt: "#f2b84b", hair: "#1d1d26" },
];
function drawWalker(c, w, ground, t) {
  const x = Math.round(w.x), y = ground + 6;
  const step = Math.floor(t / 6) % 2;
  rect(c, "#2a3157", x + (step ? 0 : 1), y - 3, 1, 3);
  rect(c, "#2a3157", x + (step ? 2 : 1), y - 3, 1, 3);
  rect(c, w.shirt, x, y - 8, 3, 5);
  rect(c, "#f0c9a1", x, y - 11, 3, 3);
  rect(c, w.hair, x, y - 12, 3, 2);
  rect(c, mode === "night" ? "#2b3a63" : "#5b3b7a", x + (w.dir > 0 ? -1 : 3), y - 7, 1, 4); // tas
}

function sun(c, p, hour) {
  // Matahari atau bulan bergerak mengikuti jam, selalu terlihat di langit bagian atas kanan.
  const isNight = mode === "night";
  const t = isNight ? ((hour >= 18.8 ? hour - 18.8 : hour + 5.2) / 10.2) : mode === "dusk" ? 0.9 : Math.min(1, Math.max(0, (hour - 5) / 11.5));
  const cx = Math.round(W * (0.58 + 0.34 * t));
  const arc = Math.sin(Math.PI * Math.min(1, t));
  const cy = Math.round(H * 0.5 - arc * H * 0.32);
  if (isNight) {
    disc(c, "#f6f2d4", cx, cy, 6);
    disc(c, "#0e1740", cx + 3, cy - 2, 5);
    rect(c, "#d9d4ae", cx - 2, cy + 2, 1, 1);
  } else if (mode === "dusk") {
    disc(c, "#ffd59a", cx, cy + 14, 9);
    disc(c, "#ffefc9", cx, cy + 14, 6);
  } else {
    disc(c, "#ffe27a", cx, cy, 8);
    disc(c, "#fff3b0", cx, cy, 5);
  }
}

function frame() {
  const p = PALETTES[mode];
  if (!base) { base = paintBase(p); starList = stars(); seedClouds(); walkers.forEach(w => { w.x = w.f * W; }); }
  const hour = wibHour();
  ctx.clearRect(0, 0, W, H);
  // urutan: langit, bintang, matahari/bulan, awan, lalu bukit dan gedung di depannya
  ctx.drawImage(base.sky, 0, 0);
  if (mode === "night") {
    starList.forEach(s => {
      const on = reduced || Math.sin(tick / 20 + s.phase) > -0.5;
      if (on) rect(ctx, "#ffffff", s.x, s.y, 1, 1);
    });
  }
  sun(ctx, p, hour);
  clouds.forEach(cl => {
    for (let i = 0; i < cl.w; i += 2) {
      const bump = Math.round(Math.sin(i / cl.w * Math.PI) * 4);
      rect(ctx, p.cloud, cl.x + i, cl.y - bump, 2, 3 + bump);
    }
    rect(ctx, p.cloud, cl.x - 2, cl.y + 2, cl.w + 4, 2);
  });
  ctx.drawImage(base.layer, 0, 0);
  // lampu menyala
  if (p.lampGlow) LAMPS.forEach(f => {
    const lx = Math.round(W * f), ly = base.ground + 7 - 21;
    for (let r = 7; r >= 3; r -= 2) disc(ctx, p.lampGlow + (r > 5 ? "22" : "44"), lx, ly, r);
    rect(ctx, p.lampGlow, lx - 1, ly - 1, 3, 2);
  });
  // jam taman menunjukkan waktu WIB sungguhan
  const cxm = Math.round(W * CLOCK_AT), cym = base.ground + 7 - 23;
  const m = (hour % 1) * 60, hh = hour % 12;
  const hand = (len, ang, color) => {
    for (let i = 1; i <= len; i++) rect(ctx, color, cxm + Math.round(Math.sin(ang) * i), cym - Math.round(Math.cos(ang) * i), 1, 1);
  };
  hand(2, (hh + m / 60) / 12 * Math.PI * 2, "#1c211d");
  hand(3, m / 60 * Math.PI * 2, "#1c211d");
  walkers.forEach(w => drawWalker(ctx, w, base.ground, tick));
}

function advance() {
  tick++;
  clouds.forEach(cl => { cl.x += cl.v * 4; if (cl.x > W + 6) cl.x = -cl.w - 6; });
  walkers.forEach(w => {
    w.x += w.v * 4 * w.dir;
    if (w.x > W + 4) w.x = -4;
    if (w.x < -4) w.x = W + 4;
  });
}

let last = 0, running = false;
function loop(now) {
  if (!running) return;
  if (now - last > 80) { last = now; advance(); frame(); }
  requestAnimationFrame(loop);
}
function start() {
  if (reduced || running) return;
  running = true;
  requestAnimationFrame(loop);
}
function stop() { running = false; }

function apply() {
  const p = PALETTES[mode];
  document.body.dataset.time = mode;
  $("timeLabel").textContent = p.label;
  $("greeting").textContent = GREETING[mode];
  document.querySelector('meta[name="theme-color"]').setAttribute("content", p.theme);
  base = null;
  frame();
}

function rebuild() { sizeCanvas(); base = null; apply(); }

$("timeToggle").addEventListener("click", () => {
  mode = ORDER[(ORDER.indexOf(mode) + 1) % ORDER.length];
  try { sessionStorage.setItem("unitry-time", mode); } catch (_) { /* abaikan */ }
  apply();
});
let resizeTimer;
addEventListener("resize", () => { clearTimeout(resizeTimer); resizeTimer = setTimeout(rebuild, 150); });
document.addEventListener("visibilitychange", () => (document.hidden ? stop() : start()));
// Hentikan animasi saat hero keluar dari layar.
new IntersectionObserver(([entry]) => (entry.isIntersecting ? start() : stop())).observe(canvas.parentElement);

rebuild();
start();

// Navigasi memakai latar solid setelah keluar dari hero supaya tetap terbaca di atas bagian terang.
const nav = $("nav");
if (nav) {
  const onScroll = () => nav.classList.toggle("solid", scrollY > 40);
  addEventListener("scroll", onScroll, { passive: true });
  onScroll();
}

// ---------- Ikon kecil di kartu fitur (8x8) ----------
const ICONS = {
  map: ["..oooo..", ".o....o.", "o..gg..o", "o.gggg.o", "o..gg..o", "o.y..y.o", ".o....o.", "..oooo.."],
  story: ["bbbbbbb.", "b.....b.", "b.ccc.b.", "b.....b.", "b.cc..b.", "bbbbbbb.", "..b.....", "...b...."],
  stamp: ["..rrrr..", ".r....r.", ".r.rr.r.", ".r.rr.r.", ".r....r.", "..rrrr..", "..yyyy..", ".yyyyyy."],
  flag: ["kk......", "krrrr...", "krrrrr..", "krrrr...", "k.......", "k.......", "k.......", "kkkk...."],
  booth: ["yyyyyyyy", "ryryryry", "rrrrrrrr", "k......k", "k.bbbb.k", "k.bbbb.k", "k......k", "kkkkkkkk"],
  buddy: ["..hh.hh.", ".hhhhhhh", "..bb.bb.", ".bbbbbbb", "..bb.bb.", "..bb.bb.", "..d..d..", ".dd..dd."],
  quest: ["bbbbbbb.", "b.....b.", "b.y.y.b.", "b.....b.", "bbbbbbb.", "..b.....", ".b......", "........"],
  trial: ["gg......", "gg.rr...", "...rr.yy", "......yy", "bb......", "bb.rr...", "...rr.yy", "......yy"],
  persona: ["..hhhh..", ".hhhhhh.", ".hkhhkh.", ".hhhhhh.", ".hhrrhh.", "..hhhh..", ".bbbbbb.", "bbbbbbbb"],
  path: ["......kk", "......kr", ".....y..", "....yy..", "..yyyy..", ".yyyyy..", "yyyyyy..", "oooooooo"],
};
const COLORS = { o: "#2f5d46", g: "#5eab59", y: "#f2b84b", b: "#4f7cc9", c: "#9aa8c9", r: "#e0584f", k: "#1c211d", h: "#f0c9a1", d: "#2a3157" };
document.querySelectorAll("canvas[data-icon]").forEach(el => {
  const c = el.getContext("2d");
  (ICONS[el.dataset.icon] || []).forEach((row, y) => [...row].forEach((ch, x) => { if (COLORS[ch]) { c.fillStyle = COLORS[ch]; c.fillRect(x, y, 1, 1); } }));
});

// ---------- QR hiasan di panel unit: pola acak, bukan kode sungguhan ----------
(function decoQr() {
  const el = $("qrDeco");
  if (!el) return;
  const c = el.getContext("2d");
  let s = 5;
  const r = () => { s = (s * 16807) % 2147483647; return s / 2147483647; };
  c.fillStyle = "#fff"; c.fillRect(0, 0, 21, 21);
  c.fillStyle = "#0c1530";
  for (let y = 0; y < 21; y++) for (let x = 0; x < 21; x++) if (r() > 0.55) c.fillRect(x, y, 1, 1);
  [[0, 0], [14, 0], [0, 14]].forEach(([ox, oy]) => {
    c.fillStyle = "#fff"; c.fillRect(ox, oy, 7, 7);
    c.fillStyle = "#0c1530"; c.fillRect(ox, oy, 7, 7);
    c.fillStyle = "#fff"; c.fillRect(ox + 1, oy + 1, 5, 5);
    c.fillStyle = "#0c1530"; c.fillRect(ox + 2, oy + 2, 3, 3);
  });
})();

// ---------- Tri menyapa saat diketuk ----------
const TRI_LINES = [
  "Hai! Aku Tri. Aku yang menemani sesi pertamamu.",
  "Tidak ada seleksi. Cukup datang dan coba.",
  "Sesinya penuh? Masuk daftar tunggu, kursi datang otomatis.",
  "Kalau sudah siap, ketuk Aku mahasiswa.",
];
(function triSays() {
  const btn = $("mascotBtn"), bubble = $("triSays");
  if (!btn || !bubble) return;
  let i = 0, hide;
  btn.addEventListener("click", () => {
    bubble.textContent = TRI_LINES[i++ % TRI_LINES.length];
    if (!reduced) { btn.classList.remove("hop"); void btn.offsetWidth; btn.classList.add("hop"); }
    clearTimeout(hide);
    hide = setTimeout(() => { bubble.textContent = ""; }, 5000);
  });
})();

// ---------- Coba sendiri: contoh rekomendasi mengikuti minat yang dipilih ----------
const PICKS = {
  ai: {
    title: "Build Your First AI Mini-Project (contoh)", pills: ["Pemula", "45 menit", "Ganesha"], interest: "AI & Data",
    next: ["Redesign a Campus App Screen (contoh)", ["Pemula", "60 menit"]],
  },
  robot: {
    title: "Rakit dan Program Robot Pertamamu (contoh)", pills: ["Pemula", "60 menit", "Ganesha"], interest: "Robotika",
    next: ["Logika Robot, Bantu Tri Sampai Bendera (contoh)", ["Pemula", "20 menit"]],
  },
  desain: {
    title: "Redesign a Campus App Screen (contoh)", pills: ["Pemula", "60 menit", "Jatinangor"], interest: "Desain",
    next: ["Build Your First AI Mini-Project (contoh)", ["Pemula", "45 menit"]],
  },
  seni: {
    title: "Sketsa Pixel Art Bareng Anggota (contoh)", pills: ["Semua level", "40 menit", "Ganesha"], interest: "Seni",
    next: ["Cerita dan Karya, Sesi Santai (contoh)", ["Pemula", "30 menit"]],
  },
};
(function minatPicker() {
  const buttons = [...document.querySelectorAll(".pick-btn")];
  if (!buttons.length) return;
  const fill = (el, items, tag) => el.replaceChildren(...items.map(text => { const n = document.createElement(tag); n.textContent = text; return n; }));
  buttons.forEach(btn => btn.addEventListener("click", () => {
    const p = PICKS[btn.dataset.pick];
    if (!p) return;
    buttons.forEach(b => b.setAttribute("aria-pressed", String(b === btn)));
    $("recTitle").textContent = p.title;
    fill($("recPills"), p.pills, "span");
    fill($("recReasons"), ["Sesuai minatmu di " + p.interest, "Pas untuk tujuanmu (coba skill baru)", "Masuk jadwal kosongmu"], "li");
    $("recTitle2").textContent = p.next[0];
    fill($("recPills2"), p.next[1], "span");
    $("pickLive").textContent = "Contoh rekomendasi untuk minat " + p.interest + ": " + p.title;
    const card = document.querySelector(".rec.main");
    if (card && !reduced) { card.classList.add("swap"); setTimeout(() => card.classList.remove("swap"), 260); }
  }));
})();

// ---------- CTA melayang: tampil setelah hero, sembunyi di dekat ajakan lain ----------
(function stickyCta() {
  const cta = $("stickyCta");
  if (!cta || !("IntersectionObserver" in window)) return;
  const watched = [document.querySelector(".hero"), document.querySelector(".units"), document.querySelector(".final")].filter(Boolean);
  const inView = new Set();
  const show = on => { cta.classList.toggle("show", on); cta.setAttribute("aria-hidden", String(!on)); cta.tabIndex = on ? 0 : -1; };
  const io = new IntersectionObserver(entries => {
    entries.forEach(e => (e.isIntersecting ? inView.add(e.target) : inView.delete(e.target)));
    show(inView.size === 0);
  }, { threshold: 0.15 });
  watched.forEach(el => io.observe(el));
})();

// ---------- Muncul pelan saat di-scroll ----------
const reveals = document.querySelectorAll(".reveal");
if (reduced || !("IntersectionObserver" in window)) {
  reveals.forEach(el => el.classList.add("in"));
} else {
  const io = new IntersectionObserver(entries => entries.forEach(e => { if (e.isIntersecting) { e.target.classList.add("in"); io.unobserve(e.target); } }), { threshold: 0.12 });
  reveals.forEach(el => io.observe(el));
}
