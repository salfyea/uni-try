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
const when = epoch => new Date(epoch*1000).toLocaleString("id-ID", {weekday:"short", day:"numeric", month:"short", hour:"2-digit", minute:"2-digit"});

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

async function loadOrg(chosen) {
  const org=orgs.find(row=>row.id===Number(el("org").value));
  el("owner").hidden=org?.role!=="owner";
  el("management").hidden=!org || org.role==="facilitator";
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
  const tiles=[stat(summary.drafts,"Sesi draf")];
  if (summary.funnel) {
    const f=summary.funnel;
    tiles.push(stat(f.views,"Dilihat"),stat(f.booked,"Terdaftar"),stat(f.attended,"Hadir"),stat(f.continuing,"Memilih lanjut"));
  }
  const next=stat(summary.next ? summary.next.title : "Belum ada","Sesi terdekat"+(summary.next ? " · "+when(summary.next.starts) : ""),"wide-text");
  next.style.gridColumn="1 / -1";
  el("overview").replaceChildren(next,...tiles);
  if (org.role==="facilitator") return;
  activities=await api(orgPath()+"/sprints");
  options("activity",activities,r=>r.title,"+ Kegiatan baru",chosen || activities[0]?.id);
  await loadActivity();
}
async function loadActivity(chosen) {
  const activity=activities.find(r=>r.id===Number(el("activity").value));
  fill("activityForm",activity || {});
  el("activityPanel").hidden=!activity;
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
  el("cancelled").textContent=row?.cancel_reason ? "Dibatalkan: "+row.cancel_reason : "";
  const chip=el("sessionState");
  chip.hidden=!row;
  if (row) {
    const state=row.cancel_reason ? ["Dibatalkan","cancelled"] : row.published ? ["Terbit","live"] : ["Draf","draft"];
    chip.textContent=state[0]; chip.className="chip "+state[1];
  }
}
function showWorkspace() {
  el("loginWrap").hidden = true;
  el("workspace").hidden = false;
}
bind("login","submit",async()=>{
  token=(await api("auth/login","POST",data(el("login")))).token;
  localStorage.setItem("token", token);
  orgs=await api("me/orgs");options("org",orgs,r=>r.name);
  await loadOrg();el("login").reset();showWorkspace();
});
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
