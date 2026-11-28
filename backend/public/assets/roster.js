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
function report(error) { el("status").textContent = error.message; }
let timer;
let revision = 0;
function stopQr() {
  revision++;
  clearTimeout(timer);
  el("qr").hidden = true;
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
      timer = setTimeout(update, 20000);
    } catch (error) { if (revision === version) { stopQr(); report(error); } }
  }
  await update();
};
async function roster() {
  stopQr();
  el("participants").replaceChildren();
  if (!el("sessions").value) return;
  const people = await api("sessions/" + el("sessions").value + "/participants");
  for (const person of people) {
    const li = document.createElement("li");
    li.textContent = person.email + (person.attended ? " - Hadir" : " - Terdaftar");
    if (!person.attended) {
      const button = document.createElement("button");
      button.textContent = "Tandai hadir";
      button.onclick = async () => {
        try {
          await api("sessions/" + el("sessions").value + "/participants/" + person.user_id + "/attendance", {method:"PUT"});
          await roster();
        } catch (error) { report(error); }
      };
      li.append(" ",button);
    }
    el("participants").append(li);
  }
  el("status").textContent = people.length + " peserta";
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
  el("login").hidden = true;
  el("panel").hidden = false;
  el("status").textContent = "Belum ada sesi untuk akun ini.";
  await roster();
}
el("login").onsubmit = async event => {
  event.preventDefault();
  try {
    const credentials = Object.fromEntries(new FormData(event.target));
    token = (await api("auth/login", {method:"POST",body:JSON.stringify(credentials)})).token;
    event.target.reset();
    await openPanel();
  } catch (error) { report(error); }
};
// Reuse the session from the dashboard so accounts that sign in with ITB SSO can open the roster too.
try {
  const saved = localStorage.getItem("token");
  if (saved) {
    token = saved;
    openPanel().catch(() => { token = undefined; localStorage.removeItem("token"); el("login").hidden = false; el("panel").hidden = true; el("status").textContent = ""; });
  }
} catch (_) {}
el("refresh").onclick = el("sessions").onchange = () => roster().catch(report);
el("logout").onclick = () => api("auth/logout",{method:"POST"}).catch(() => {}).then(() => { try { localStorage.removeItem("token"); } catch (_) {} location.reload(); });
