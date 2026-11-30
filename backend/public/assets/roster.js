import { startTour, seen, markSeen } from "/assets/tour.js";
const el = id => document.getElementById(id);
let token;
async function api(path, options = {}) {
  const headers = {"Content-Type":"application/json"};
  if (token) headers.Authorization = "Bearer " + token;
  const res = await fetch("/api/" + path, {...options, headers});
  if (res.status === 204) return;
  let data;
  try { data = await res.json(); } catch (_) { throw new Error("Server tidak merespons dengan benar. Coba lagi."); }
  if (!res.ok) throw new Error(data.error || "Terjadi kesalahan.");
  return data;
}
// Pesan singkat di bawah layar; hilang sendiri.
let noticeTimer;
function report(error) {
  clearTimeout(noticeTimer);
  el("status").textContent = error.message;
  noticeTimer = setTimeout(() => { el("status").textContent = ""; }, 7000);
}
let timer;
let revision = 0;
function stopQr() {
  revision++;
  clearTimeout(timer);
  el("qr").hidden = true;
  el("qrBox").hidden = true;
}
el("showQr").onclick = async () => {
  stopQr();
  const version = revision;
  async function update() {
    try {
      const data = await api("sessions/" + el("sessions").value + "/qr");
      if (revision !== version) return;
      el("qr").src = data.image;
      el("qr").hidden = false;
      el("qrBox").hidden = false;
      timer = setTimeout(update, 20000);
    } catch (error) { if (revision === version) { stopQr(); report(error); } }
  }
  await update();
};
async function roster() {
  stopQr();
  el("participants").replaceChildren();
  el("summary").hidden = true;
  if (!el("sessions").value) return;
  const people = await api("sessions/" + el("sessions").value + "/participants");
  for (const person of people) {
    const li = document.createElement("li"), who = document.createElement("span"), state = document.createElement("span");
    li.className = "person";
    who.className = "who"; who.textContent = person.email;
    state.className = "chip " + (person.attended ? "live" : "draft");
    state.textContent = person.attended ? "Hadir" : "Terdaftar";
    li.append(who, state);
    if (!person.attended) {
      const button = document.createElement("button");
      button.textContent = "Tandai hadir";
      button.className = "secondary small";
      button.onclick = async () => {
        button.disabled = true;
        try {
          await api("sessions/" + el("sessions").value + "/participants/" + person.user_id + "/attendance", {method:"PUT"});
          await roster();
        } catch (error) { button.disabled = false; report(error); }
      };
      li.append(button);
    }
    el("participants").append(li);
  }
  if (!people.length) {
    const li = document.createElement("li");
    li.className = "empty muted";
    li.textContent = "Belum ada peserta terdaftar untuk sesi ini.";
    el("participants").append(li);
  }
  const present = people.filter(person => person.attended).length;
  el("summary").textContent = present + " hadir dari " + people.length;
  el("summary").hidden = false;
}
async function openPanel() {
  el("sessions").replaceChildren();
  for (const org of await api("me/orgs")) {
    for (const activity of await api("orgs/" + org.id + "/sprints")) {
      for (const session of await api("sprints/" + activity.id + "/sessions")) {
        el("sessions").add(new Option(activity.title + " - " + new Date(session.starts*1000).toLocaleString("id-ID"),session.id));
      }
    }
  }
  el("loginWrap").hidden = true;
  el("panel").hidden = false;
  if (!seen("roster")) setTimeout(tour, 500);
  if (!el("sessions").value) report(new Error("Belum ada sesi untuk akun ini."));
  await roster();
}
const tourSteps = [
  {target:"#sessions", title:"Pilih sesi", text:"Semua sesi dari unit yang kamu kelola ada di sini. Pilih sesi yang sedang berlangsung."},
  {target:"#refresh", title:"Muat peserta", text:"Ambil daftar terbaru mahasiswa yang sudah mendaftar ke sesi itu."},
  {target:"#showQr", title:"QR check-in", text:"Tampilkan QR ini di lokasi. Kodenya berganti tiap 20 detik, jadi foto QR tidak bisa dipakai nanti."},
  {target:"#participants", title:"Daftar kehadiran", text:"Tandai peserta yang hadir secara manual kalau mereka tidak bisa memindai QR."},
];
function tour() { startTour(tourSteps, {onEnd: () => markSeen("roster")}); }
el("tourBtn").onclick = tour;
async function enter(session) {
  token = session.token;
  try { localStorage.setItem("token", token); } catch (_) {}
  await openPanel();
}
el("login").onsubmit = async event => {
  event.preventDefault();
  try {
    const credentials = Object.fromEntries(new FormData(event.target));
    const session = await api("auth/login", {method:"POST",body:JSON.stringify(credentials)});
    event.target.reset();
    await enter(session);
  } catch (error) { report(error); }
};
el("demoLogin").onclick = async () => {
  try { await enter(await api("auth/demo", {method:"POST",body:JSON.stringify({role:"organizer"})})); }
  catch (error) { report(error); }
};
// Reuse the session from the dashboard so accounts that sign in with ITB SSO can open the roster too.
try {
  const saved = localStorage.getItem("token");
  if (saved) {
    token = saved;
    openPanel().catch(() => { token = undefined; localStorage.removeItem("token"); el("loginWrap").hidden = false; el("panel").hidden = true; el("status").textContent = ""; });
  }
} catch (_) {}
el("refresh").onclick = el("sessions").onchange = () => roster().catch(report);
el("logout").onclick = () => api("auth/logout",{method:"POST"}).catch(() => {}).then(() => { try { localStorage.removeItem("token"); } catch (_) {} location.reload(); });
