import { startTour, seen, markSeen } from "/assets/tour.js";
const el = id => document.getElementById(id);
const data = form => Object.fromEntries(new FormData(form));
let token, orgs = [], activities = [], sessions = [];
const orgPath = () => "orgs/" + el("org").value;
const sprintPath = () => "sprints/" + el("activity").value;
const sessionPath = () => "sessions/" + el("session").value;
const roles = {owner: "Pemilik", staff: "Staf", facilitator: "Fasilitator"};

async function api(path, method="GET", payload) {
  const headers = {"Content-Type":"application/json"};
  if (token) headers.Authorization = "Bearer " + token;
  const response = await fetch("/api/" + path, {method, headers, body:JSON.stringify(payload)});
  if (response.status === 204) return;
  let result;
  try { result = await response.json(); } catch (_) { throw Error("Server tidak merespons dengan benar. Coba lagi."); }
  if (!response.ok) throw Error(result.error || "Terjadi kesalahan.");
  return result;
}

// Pesan singkat di bawah layar; hilang sendiri supaya tidak menutupi isi.
let noticeTimer;
function notify(text) {
  clearTimeout(noticeTimer);
  el("notice").textContent = text;
  if (text) noticeTimer = setTimeout(() => { el("notice").textContent = ""; }, 7000);
}

function bind(id,event,handler) {
  el(id).addEventListener(event,async e => {
    e.preventDefault();
    notify("");
    el("workspace").inert = true;
    document.body.classList.add("busy");
    try { await handler(); }
    catch (error) { notify(error.message); }
    finally { el("workspace").inert = false; document.body.classList.remove("busy"); }
  });
}
function options(id,records,label,empty,chosen) {
  const select = el(id);
  select.replaceChildren();
  if (empty) select.add(new Option(empty,""));
  for (const row of records) select.add(new Option(label(row),row.id));
  if (chosen && records.some(r=>r.id===Number(chosen))) select.value=chosen;
}
function fill(id,row) {
  const form=el(id);
  form.reset();
  for (const field of form.elements) {
    if (field.type==="checkbox") field.checked=(row[field.name] || []).includes(field.value);
    else if (field.name && row[field.name]!=null) field.value=row[field.name];
  }
}
function localDate(epoch) {
  const date=new Date(epoch*1000);
  return new Date(date-date.getTimezoneOffset()*60000).toISOString().slice(0,16);
}


function stat(value,label,className) {
  const tile=document.createElement("div"), number=document.createElement("strong"), text=document.createElement("span");
  tile.className="stat"+(className ? " "+className : "");
  number.textContent=value; text.textContent=label;
  tile.append(number,text);
  return tile;
}
function message(text) {
  const box=document.createElement("div");
  box.className="empty muted";
  const img=document.createElement("img");
  img.src="/assets/tri.svg"; img.alt="";
  const p=document.createElement("p");
  p.textContent=text;
  box.append(img,p);
  return box;
}

// Open House Unit: QR booth yang berganti dan daftar mahasiswa yang menyatakan tertarik.
let boothTimer;
async function showBoothQr() {
  clearTimeout(boothTimer);
  const id = el("boothPick").value;
  if (!id) return;
  try {
    const data = await api("booths/" + id + "/qr");
    el("boothQr").src = data.image;
    el("boothQr").hidden = false;
    el("boothState").textContent = "";
    boothTimer = setTimeout(showBoothQr, 15000);
  } catch (error) {
    el("boothQr").hidden = true;
    el("boothState").textContent = error.message;
  }
}
async function showBoothLeads(canSeeLeads) {
  el("boothLeads").hidden = !canSeeLeads;
  if (!canSeeLeads) return;
  const result = await api("booths/" + el("boothPick").value + "/leads");
  el("leadList").replaceChildren(...(result.leads.length ? result.leads.map(lead => {
    const li = document.createElement("li"), who = document.createElement("span");
    li.className = "person"; who.className = "who"; who.textContent = lead.email;
    li.append(who);
    return li;
  }) : [Object.assign(document.createElement("li"), {className: "muted", textContent: result.visits + " mahasiswa memindai booth ini; belum ada yang menyatakan tertarik."})]));
}
async function loadBooths(org) {
  clearTimeout(boothTimer);
  let mine = [];
  try { mine = (await api("me/booths")).filter(booth => booth.org.id === org.id); } catch (_) { mine = []; }
  el("booths").hidden = el("boothLink").hidden = !mine.length;
  if (!mine.length) return;
  options("boothPick", mine.map(b => ({id: b.id, label: b.open_house.title})), r => r.label, "", mine[0].id);
  const refresh = async () => { await showBoothQr(); await showBoothLeads(org.role !== "facilitator"); };
  el("boothPick").onchange = () => refresh().catch(error => notify(error.message));
  await refresh();
}

async function loadOrg(chosen) {
  const org=orgs.find(row=>row.id===Number(el("org").value));
  el("orgTitle").textContent = org?.name || "Dashboard pengurus";
  el("orgRole").textContent = org ? (roles[org.role] || org.role) : "";
  el("owner").hidden = el("profileLink").hidden = org?.role !== "owner";
  el("management").hidden = el("activityLink").hidden = !org || org.role === "facilitator";
  el("sessionLink").hidden = el("resultsLink").hidden = true;
  el("booths").hidden = el("boothLink").hidden = true;
  clearTimeout(boothTimer);
  if (!org) {el("overview").replaceChildren(message("Akun ini belum terhubung ke provider."));return;}
  if (org.role==="owner") {
    fill("profile",{...await api(orgPath()+"/profile"),name:org.name});
    el("members").replaceChildren();
    for (const member of await api(orgPath()+"/team")) {
      const li=document.createElement("li"), who=document.createElement("span"), role=document.createElement("span"), button=document.createElement("button");
      li.className="person"; who.className="who"; who.textContent=member.email;
      role.className="chip"; role.textContent=roles[member.role] || member.role;
      button.textContent="Cabut akses"; button.className="danger small"; button.type="button";
      button.onclick=async()=>{try{await api(orgPath()+"/team","DELETE",{email:member.email});await loadOrg();}catch(e){notify(e.message);}};
      li.append(who,role);
      if (member.role!=="owner") li.append(button);
      el("members").append(li);
    }
  }
  const summary=await api(orgPath()+"/overview");
  const next = stat(summary.next?.title || "Belum ada sesi terjadwal", "Sesi terdekat", "upcoming");
  if (summary.next) {
    const starts = new Date(summary.next.starts * 1000);
    const date = document.createElement("time");
    const day = document.createElement("b");
    const month = document.createElement("span");
    date.className = "ticket-date";
    date.dateTime = starts.toISOString();
    day.textContent = starts.getDate();
    month.textContent = starts.toLocaleDateString("id-ID", {month: "short"});
    date.append(day, month);

    const clock = document.createElement("p");
    clock.className = "ticket-clock";
    clock.textContent = starts.toLocaleString("id-ID", {weekday: "long", hour: "2-digit", minute: "2-digit"});
    next.append(clock, date);
  }
  const tiles = [stat(summary.drafts, "Sesi draf", "draft-stat")];
  if (summary.funnel) {
    const f = summary.funnel;
    tiles.push(stat(f.views, "Dilihat"), stat(f.booked, "Terdaftar", "booked-stat"), stat(f.attended, "Hadir", "attendance-stat"),
      stat(f.continuing, "Memilih lanjut"), stat(summary.saved_path_count, "Simpan langkah", "saved-stat"));
    for (const lesson of summary.trial_lessons || []) {
      const rating = lesson.average_rating == null ? "Belum ada rating" : "Rating " + lesson.average_rating.toFixed(1) + "/5";
      const tile = stat(lesson.completed, lesson.title, "trial-stat");
      const detail = document.createElement("span");
      detail.textContent = "Kelas selesai / " + rating;
      tile.append(detail);
      tiles.push(tile);
    }
  }
  const metrics = document.createElement("div");
  metrics.className = "stats";
  metrics.append(...tiles);
  el("overview").replaceChildren(next, metrics);
  await loadBooths(org);
  if (org.role==="facilitator") return;
  activities=await api(orgPath()+"/sprints");
  options("activity",activities,r=>r.title,"+ Kegiatan baru",chosen || activities[0]?.id);
  await loadActivity();
}
async function loadActivity(chosen) {
  const activity=activities.find(r=>r.id===Number(el("activity").value));
  fill("activityForm",activity || {});
  el("activityPanel").hidden = el("sessionLink").hidden = el("resultsLink").hidden = !activity;
  el("deleteActivity").hidden=!activity;
  if (!activity) return;
  sessions=await api(sprintPath()+"/sessions");
  options("session",sessions,r=>new Date(r.starts*1000).toLocaleString("id-ID")+" ("+(r.cancel_reason?"batal":r.published?"terbit":"draf")+")","+ Sesi baru",chosen || sessions[0]?.id);
  loadSession();
  const stats=await api(sprintPath()+"/results");
  const rows=[["Pengunjung unik",stats.views,"--accent:var(--sky)"],["Pendaftaran",stats.booked,"--accent:var(--butter)"],["Hadir",stats.attended,"--accent:var(--forest)"],["Memilih lanjut",stats.continuing,"--accent:var(--berry)"]];
  const top=Math.max(1,...rows.map(r=>r[1]));
  const funnel=document.createElement("div");
  funnel.className="funnel";
  for (const [label,value,accent] of rows) {
    const row=document.createElement("div"), name=document.createElement("span"), bar=document.createElement("div"), fillBar=document.createElement("i"), count=document.createElement("b");
    row.className="funnel-row"; name.textContent=label; bar.className="bar"; bar.setAttribute("style",accent);
    fillBar.style.width=Math.round(value/top*100)+"%"; bar.append(fillBar); count.textContent=value;
    row.append(name,bar,count); funnel.append(row);
  }
  const note=document.createElement("p");
  note.className="muted";
  note.textContent=stats.views+stats.booked+stats.attended===0 ? "Belum ada data. Angka muncul setelah sesi terbit dan ada pengunjung." : stats.reflections+" refleksi masuk.";
  el("results").replaceChildren(funnel,note);
  el("steps").replaceChildren();
  const labels={join:"Gabung",another_session:"Coba sesi lain",come_again:"Datang lagi",explore:"Jelajah",undecided:"Belum yakin"};
  for (const item of stats.next_steps) {
    const li=document.createElement("li");li.className="chip";li.textContent=(labels[item.next_step] || item.next_step)+" · "+item.total;el("steps").append(li);
  }
  if (!stats.next_steps.length) { const li=document.createElement("li");li.className="muted";li.textContent="Belum ada jawaban refleksi.";el("steps").append(li); }
}
function loadSession() {
  const row=sessions.find(r=>r.id===Number(el("session").value));
  const draft=row && !row.published && !row.cancel_reason;
  fill("sessionForm",row ? {...row,starts:localDate(row.starts),ends:localDate(row.ends)} : {});
  // Sesi yang sudah terbit atau batal tetap terlihat, tetapi hanya bisa dibaca.
  for (const field of el("sessionForm").elements) if (field.name) field.disabled=Boolean(row && !draft);
  el("deleteSession").hidden=el("publish").hidden=!draft;
  el("sessionForm").querySelector("button:not([type])").hidden=Boolean(row && !draft);
  el("cancel").hidden=!row?.published || row.starts*1000<=Date.now();
  el("cancelled").textContent=row?.cancel_reason ? "Dibatalkan ("+row.cancel_reason+")" : "";
  const chip=el("sessionState");
  chip.hidden=!row;
  if (row) {
    const state=row.cancel_reason ? ["Dibatalkan","cancelled"] : row.published ? ["Terbit","live"] : ["Draf","draft"];
    chip.textContent=state[0]; chip.className="chip "+state[1];
  }
}
el("profileLink").addEventListener("click", () => { el("owner").open = true; });

const tourSteps = [
  {target:"#org", title:"Pilih unit", text:"Satu akun bisa mengelola beberapa unit. Pilih unit yang mau diatur di sini."},
  {target:"#ringkasan", title:"Ringkasan unit", text:"Lihat sesi draf, sesi terdekat, dan perjalanan mahasiswa dari melihat kegiatan sampai hadir."},
  {target:"#kegiatan", title:"Kegiatan", text:"Buat kegiatan baru, atau tempel caption Instagram supaya formulirnya terisi sendiri."},
  {target:"#sesi", title:"Sesi", text:"Setiap kegiatan punya sesi dengan jadwal dan kuota. Simpan dulu sebagai draf, baru terbitkan kalau sudah siap."},
  {target:"#hasil", title:"Hasil kegiatan", text:"Pantau berapa mahasiswa yang mendaftar, hadir, dan berencana lanjut."},
  {target:".nav a[href=\"/dashboard/roster\"]", title:"Roster dan check-in", text:"Saat sesi berlangsung, buka halaman ini untuk menandai kehadiran dan menampilkan QR."},
];
function tour() { startTour(tourSteps, {onEnd: () => markSeen("dashboard")}); }
function showWorkspace() {
  el("loginWrap").hidden = true;
  el("workspace").hidden = false;
  // Tur otomatis hanya sekali per perangkat; sesudahnya lewat tombol Tur singkat.
  if (!seen("dashboard")) setTimeout(tour, 500);
}
el("tourBtn").addEventListener("click", tour);
async function enter(session) {
  token=session.token;
  localStorage.setItem("token", token);
  orgs=await api("me/orgs");options("org",orgs,r=>r.name);
  await loadOrg();el("login").reset();showWorkspace();
}
bind("login","submit",async()=>enter(await api("auth/login","POST",data(el("login")))));
bind("demoLogin","click",async()=>enter(await api("auth/demo","POST",{role:"organizer"})));
bind("logout","click",async()=>{
  localStorage.removeItem("token");
  await api("auth/logout","POST");
  location.reload();
});

// Auto-restore sesi dari refresh halaman atau dari login di halaman roster
const urlToken = new URLSearchParams(window.location.search).get("token") ||
                 new URLSearchParams(window.location.hash.substring(1)).get("token") ||
                 localStorage.getItem("token");
if (urlToken) {
  token = urlToken;
  localStorage.setItem("token", token);
  if (window.location.hash.includes("token")) {
    window.history.replaceState({}, document.title, window.location.pathname);
  }
  (async () => {
    try {
      orgs = await api("me/orgs");
      options("org", orgs, r => r.name);
      await loadOrg();
      showWorkspace();
    } catch (_) {
      localStorage.removeItem("token");
      token = null;
    }
  })();
}
bind("org","change",()=>loadOrg());
bind("activity","change",()=>loadActivity());
bind("session","change",loadSession);
bind("profile","submit",async()=>{
  const payload=data(el("profile"));await api(orgPath()+"/profile","PUT",payload);
  const id=el("org").value;orgs=await api("me/orgs");options("org",orgs,r=>r.name,null,id);await loadOrg();
  notify("Profil tersimpan.");
});
bind("team","submit",async()=>{await api(orgPath()+"/team","PUT",data(el("team")));el("team").reset();await loadOrg();notify("Pengurus tersimpan.");});
bind("activityForm","submit",async()=>{
  const id=el("activity").value, payload=data(el("activityForm"));payload.cost=Number(payload.cost);
  const formData=new FormData(el("activityForm"));
  for (const key of ["goals","formats"]) payload[key]=formData.getAll(key);
  const result=await api(id?sprintPath():orgPath()+"/sprints",id?"PUT":"POST",payload);await loadOrg(id || result.id);
  notify("Kegiatan tersimpan.");
});
bind("deleteActivity","click",async()=>{if(confirm("Hapus kegiatan ini?")){await api(sprintPath(),"DELETE");await loadOrg();}});
bind("sessionForm","submit",async()=>{
  const id=el("session").value,payload=data(el("sessionForm"));
  for (const k of ["starts","ends"]) payload[k]=Date.parse(payload[k])/1000;
  payload.capacity=payload.capacity ? Number(payload.capacity) : null;
  const result=await api(id?sessionPath():sprintPath()+"/sessions",id?"PUT":"POST",payload);
  await loadOrg(el("activity").value);await loadActivity(id || result.id);
  notify("Draf sesi tersimpan.");
});
bind("publish","click",async()=>{const id=el("session").value;await api(sessionPath()+"/publish","POST");await loadOrg(el("activity").value);await loadActivity(id);notify("Sesi diterbitkan.");});
bind("deleteSession","click",async()=>{if(confirm("Hapus draf sesi?")){await api(sessionPath(),"DELETE");await loadOrg(el("activity").value);}});
bind("cancel","submit",async()=>{
  const id=el("session").value;await api(sessionPath()+"/cancel","POST",data(el("cancel")));el("cancel").reset();await loadOrg(el("activity").value);await loadActivity(id);
  notify("Sesi dibatalkan dan peserta diberi tahu.");
});

// ---------- Isi dari caption ----------
// Hasilnya hanya mengisi formulir; tidak ada yang disimpan sebelum pengurus menekan tombol simpan.
function setField(form, name, value) {
  const field = form.elements[name];
  if (!field || value == null || value === "") return false;
  field.value = value;
  field.classList.add("autofilled");
  field.addEventListener("input", () => field.classList.remove("autofilled"), {once: true});
  return true;
}
async function readCaption() {
  const caption = el("captionText").value;
  if (!caption.trim()) throw Error("Tempel caption acaranya dulu.");
  return api(orgPath()+"/caption-draft", "POST", {caption});
}
function showCaption(result, filled, note) {
  const box = el("captionResult");
  box.replaceChildren();
  const summary = document.createElement("p");
  summary.textContent = filled.length ? note : "Tidak ada yang bisa diisi otomatis dari caption ini. Isi formulir secara manual.";
  box.append(summary);
  if (filled.length) {
    const chips = document.createElement("ul");
    chips.className = "chips";
    for (const name of filled) { const li = document.createElement("li"); li.className = "chip live"; li.textContent = name; chips.append(li); }
    box.append(chips);
  }
  const notes = [...result.warnings];
  if (result.ambiguous.date) notes.push("Tanggal yang terbaca " + result.ambiguous.date.join(", ") + ".");
  if (result.ambiguous.time) notes.push("Jam yang terbaca " + result.ambiguous.time.join(", ") + ".");
  if (result.start_clock && !result.starts) notes.push("Jam terbaca " + result.start_clock + (result.end_clock ? "-" + result.end_clock : "") + ", tetapi tanggalnya belum jelas. Isi tanggal sendiri.");
  if (result.date && !result.starts && !result.start_clock) notes.push("Tanggal terbaca " + result.date + ", tetapi jamnya belum jelas. Isi jam sendiri.");
  if (result.online) notes.push("Acara tampaknya daring; periksa kolom lokasi.");
  if (notes.length) {
    const list = document.createElement("ul");
    list.className = "warnings";
    for (const text of notes) { const li = document.createElement("li"); li.textContent = text; list.append(li); }
    box.append(list);
  }
}
bind("captionActivity","click",async()=>{
  const result = await readCaption();
  el("activity").value = "";
  await loadActivity();
  const form = el("activityForm"), filled = [];
  if (setField(form, "title", result.title)) filled.push("judul");
  if (setField(form, "activity", result.description)) filled.push("deskripsi");
  if (setField(form, "cost", result.cost)) filled.push("biaya");
  showCaption(result, filled, "Formulir kegiatan baru terisi. Pilih topik, periksa, lalu simpan.");
  form.scrollIntoView({behavior: "smooth", block: "start"});
});
bind("captionSession","click",async()=>{
  if (!el("activity").value) throw Error("Pilih kegiatannya dulu, atau buat kegiatan baru lebih dulu.");
  const result = await readCaption();
  el("session").value = "";
  loadSession();
  const form = el("sessionForm"), filled = [];
  if (setField(form, "starts", result.starts)) filled.push("mulai");
  if (setField(form, "ends", result.ends)) filled.push("selesai");
  if (setField(form, "location", result.location)) filled.push("lokasi");
  if (setField(form, "campus", result.campus)) filled.push("kampus");
  if (setField(form, "capacity", result.capacity)) filled.push("kuota");
  showCaption(result, filled, "Formulir sesi baru terisi. Isi fasilitator, periksa semuanya, lalu simpan sebagai draf.");
  form.scrollIntoView({behavior: "smooth", block: "center"});
});
