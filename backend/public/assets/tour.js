// Tur singkat: menyorot satu bagian halaman, menjelaskannya, lalu pindah ke bagian berikutnya.
// Dipakai dashboard dan roster. Semua teks lewat textContent, tidak ada HTML dari luar.
const reduceMotion = () => window.matchMedia("(prefers-reduced-motion: reduce)").matches;

function visible(el) {
  return Boolean(el && !el.closest("[hidden]") && (el.offsetWidth || el.offsetHeight || el.getClientRects().length));
}

export function startTour(steps, { onEnd } = {}) {
  const usable = steps.filter(step => visible(document.querySelector(step.target)));
  if (!usable.length) return;
  const opener = document.activeElement;
  let index = 0;

  const spot = document.createElement("div");
  spot.className = "tour-spot";
  const card = document.createElement("div");
  card.className = "tour-card";
  card.setAttribute("role", "dialog");
  card.setAttribute("aria-modal", "true");
  card.setAttribute("aria-labelledby", "tourTitle");
  const count = document.createElement("p");
  count.className = "eyebrow";
  const title = document.createElement("h2");
  title.id = "tourTitle";
  const text = document.createElement("p");
  text.className = "tour-text";
  const actions = document.createElement("div");
  actions.className = "tour-actions";
  const skip = button("Lewati", "secondary small");
  const back = button("Kembali", "secondary small");
  const next = button("Lanjut", "small");
  actions.append(skip, back, next);
  card.append(count, title, text, actions);
  document.body.append(spot, card);

  function button(label, cls) {
    const b = document.createElement("button");
    b.type = "button";
    b.className = cls;
    b.textContent = label;
    return b;
  }

  // Bagian yang lebih tinggi dari layar diwakili judulnya, supaya sorotan tidak menutupi semuanya.
  function focusOf() {
    const target = document.querySelector(usable[index].target);
    if (target && target.getBoundingClientRect().height > window.innerHeight * 0.6) {
      const head = target.querySelector("header, h2, summary");
      if (visible(head)) return head;
    }
    return target;
  }

  function place() {
    const target = focusOf();
    if (!visible(target)) return;
    const r = target.getBoundingClientRect();
    const pad = 8;
    const top = Math.max(r.top - pad, 4);
    const bottom = Math.min(r.bottom + pad, window.innerHeight - 4);
    Object.assign(spot.style, {
      top: top + "px", left: Math.max(r.left - pad, 4) + "px",
      width: Math.min(r.width + pad * 2, window.innerWidth - 8) + "px", height: Math.max(bottom - top, 24) + "px",
    });
    const cardHeight = card.offsetHeight, cardWidth = Math.min(card.offsetWidth, window.innerWidth - 16);
    let y = bottom + 12;
    if (y + cardHeight > window.innerHeight - 8) y = top - cardHeight - 12;
    if (y < 8) y = window.innerHeight - cardHeight - 12; // target terlalu tinggi: kartu di dasar layar
    const x = Math.min(Math.max(r.left, 8), window.innerWidth - cardWidth - 8);
    Object.assign(card.style, { top: Math.max(y, 8) + "px", left: x + "px" });
  }

  function show() {
    const step = usable[index];
    count.textContent = "Langkah " + (index + 1) + " dari " + usable.length;
    title.textContent = step.title;
    text.textContent = step.text;
    back.hidden = index === 0;
    next.textContent = index === usable.length - 1 ? "Selesai" : "Lanjut";
    const whole = document.querySelector(step.target);
    const tall = whole.getBoundingClientRect().height > window.innerHeight * 0.6;
    (tall ? focusOf() : whole).scrollIntoView({ block: tall ? "start" : "center", behavior: reduceMotion() ? "auto" : "smooth" });
    place();
    // Setelah gulir selesai, posisi dihitung ulang.
    setTimeout(place, reduceMotion() ? 0 : 350);
    next.focus({ preventScroll: true });
  }

  function end() {
    window.removeEventListener("resize", place);
    window.removeEventListener("scroll", place, true);
    document.removeEventListener("keydown", keys, true);
    spot.remove();
    card.remove();
    if (opener && opener.focus) opener.focus({ preventScroll: true });
    if (onEnd) onEnd();
  }

  function keys(event) {
    if (event.key === "Escape") { event.preventDefault(); end(); }
    else if (event.key === "ArrowRight") { event.preventDefault(); next.click(); }
    else if (event.key === "ArrowLeft" && index > 0) { event.preventDefault(); back.click(); }
    else if (event.key === "Tab") {
      // Fokus tetap di kartu tur selama tur berjalan.
      const items = [...card.querySelectorAll("button:not([hidden])")];
      const at = items.indexOf(document.activeElement);
      event.preventDefault();
      items[(at + (event.shiftKey ? -1 : 1) + items.length) % items.length].focus();
    }
  }

  skip.onclick = end;
  back.onclick = () => { if (index > 0) { index--; show(); } };
  next.onclick = () => { if (index < usable.length - 1) { index++; show(); } else end(); };
  window.addEventListener("resize", place);
  window.addEventListener("scroll", place, true);
  document.addEventListener("keydown", keys, true);
  show();
}

// Satu penanda per perangkat supaya tur otomatis tampil sekali saja.
export function seen(key) {
  try { return localStorage.getItem("tour_" + key) === "1"; } catch (_) { return false; }
}
export function markSeen(key) {
  try { localStorage.setItem("tour_" + key, "1"); } catch (_) {}
}
