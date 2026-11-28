const el = id => document.getElementById(id);
const data = form => Object.fromEntries(new FormData(form));
let token, orgs = [], activities = [], sessions = [];
const orgPath = () => "orgs/" + el("org").value;
const sprintPath = () => "sprints/" + el("activity").value;
const sessionPath = () => "sessions/" + el("session").value;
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
function bind(id,event,handler) {
  el(id).addEventListener(event,async e => {
    e.preventDefault();
    el("notice").textContent = "";
    el("workspace").inert = true;
    try { await handler(); }
    catch (error) { el("notice").textContent = error.message; }
    finally { el("workspace").inert = false; }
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
async function loadOrg(chosen) {
  const org=orgs.find(row=>row.id===Number(el("org").value));
  el("owner").hidden=org?.role!=="owner";
  el("management").hidden=!org || org.role==="facilitator";
  if (!org) {el("overview").textContent="Akun ini belum terhubung ke provider.";return;}
  if (org.role==="owner") {
    fill("profile",{...await api(orgPath()+"/profile"),name:org.name});
    el("members").replaceChildren();
    for (const member of await api(orgPath()+"/team")) {
      const li=document.createElement("li"), button=document.createElement("button");
      li.textContent=member.email+" ("+member.role+") ";
      button.textContent="Cabut akses";
      button.onclick=async()=>{try{await api(orgPath()+"/team","DELETE",{email:member.email});await loadOrg();}catch(e){el("notice").textContent=e.message;}};
      li.append(button);el("members").append(li);
    }
  }
  const summary=await api(orgPath()+"/overview");
  el("overview").textContent=summary.drafts+" sesi draf. Sesi terdekat: "+(summary.next ? summary.next.title+" - "+new Date(summary.next.starts*1000).toLocaleString("id-ID") : "belum ada")+".";
  if (summary.funnel) {
    const f=summary.funnel;
    el("overview").textContent += " Seluruh kegiatan: "+f.views+" dilihat, "+f.booked+" terdaftar, "+f.attended+" hadir, "+f.continuing+" lanjut.";
  }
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
  el("results").textContent=stats.views+" pengunjung unik / "+stats.booked+" pendaftaran / "+stats.attended+" hadir / "+stats.continuing+" memilih lanjut. "+stats.reflections+" refleksi.";
  el("steps").replaceChildren();
  const labels={join:"Gabung",another_session:"Coba sesi lain",come_again:"Datang lagi",explore:"Jelajah",undecided:"Belum yakin"};
  for (const item of stats.next_steps) {
    const li=document.createElement("li");li.textContent=labels[item.next_step]+" - "+item.total;el("steps").append(li);
  }
}
function loadSession() {
  const row=sessions.find(r=>r.id===Number(el("session").value));
  const draft=row && !row.published && !row.cancel_reason;
  fill("sessionForm",row ? {...row,starts:localDate(row.starts),ends:localDate(row.ends)} : {});
  el("sessionForm").hidden=Boolean(row && !draft);
  el("deleteSession").hidden=el("publish").hidden=!draft;
  el("cancel").hidden=!row?.published || row.starts*1000<=Date.now();
  el("cancelled").textContent=row?.cancel_reason || "";
}
bind("login","submit",async()=>{
  token=(await api("auth/login","POST",data(el("login")))).token;
  localStorage.setItem("token", token);
  orgs=await api("me/orgs");options("org",orgs,r=>r.name);
  await loadOrg();el("login").reset();el("login").hidden=true;
  if(el("ssoContainer")) el("ssoContainer").hidden=true;
  el("workspace").hidden=false;
});
bind("logout","click",async()=>{
  localStorage.removeItem("token");
  await api("auth/logout","POST");
  location.reload();
});

// Auto-restore sesi jika login dari SSO ITB atau refresh halaman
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
      el("login").hidden = true;
      if (el("ssoContainer")) el("ssoContainer").hidden = true;
      el("workspace").hidden = false;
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
});
bind("team","submit",async()=>{await api(orgPath()+"/team","PUT",data(el("team")));el("team").reset();await loadOrg();});
bind("activityForm","submit",async()=>{
  const id=el("activity").value, payload=data(el("activityForm"));payload.cost=Number(payload.cost);
  const formData=new FormData(el("activityForm"));
  for (const key of ["goals","formats"]) payload[key]=formData.getAll(key);
  const result=await api(id?sprintPath():orgPath()+"/sprints",id?"PUT":"POST",payload);await loadOrg(id || result.id);
});
bind("deleteActivity","click",async()=>{if(confirm("Hapus kegiatan ini?")){await api(sprintPath(),"DELETE");await loadOrg();}});
bind("sessionForm","submit",async()=>{
  const id=el("session").value,payload=data(el("sessionForm"));
  for (const k of ["starts","ends"]) payload[k]=Date.parse(payload[k])/1000;
  payload.capacity=payload.capacity ? Number(payload.capacity) : null;
  const result=await api(id?sessionPath():sprintPath()+"/sessions",id?"PUT":"POST",payload);
  await loadOrg(el("activity").value);await loadActivity(id || result.id);
});
bind("publish","click",async()=>{const id=el("session").value;await api(sessionPath()+"/publish","POST");await loadOrg(el("activity").value);await loadActivity(id);});
bind("deleteSession","click",async()=>{if(confirm("Hapus draf sesi?")){await api(sessionPath(),"DELETE");await loadOrg(el("activity").value);}});
bind("cancel","submit",async()=>{
  const id=el("session").value;await api(sessionPath()+"/cancel","POST",data(el("cancel")));el("cancel").reset();await loadOrg(el("activity").value);await loadActivity(id);
});
