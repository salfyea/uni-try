"""Membaca caption acara (misalnya dari Instagram) menjadi isian formulir sesi.

Hanya aturan, tanpa AI dan tanpa layanan luar. Prinsipnya: tanggal yang salah lebih buruk daripada
tanggal kosong. Bila caption menyebut beberapa tanggal atau jam yang berbeda dan tidak ada petunjuk
mana yang benar, bidang itu dikosongkan dan semua kandidatnya dikembalikan supaya pengurus memilih.
Hasilnya hanya mengisi formulir; tidak ada yang disimpan atau diterbitkan dari sini.
"""

import re
from datetime import date, datetime, timedelta, timezone

WIB = timezone(timedelta(hours=7))
MAX_CAPTION = 4000

MONTHS = {
    "januari": 1, "jan": 1, "februari": 2, "feb": 2, "maret": 3, "mar": 3, "april": 4, "apr": 4, "mei": 5,
    "juni": 6, "jun": 6, "juli": 7, "jul": 7, "agustus": 8, "agu": 8, "agt": 8, "ags": 8, "agus": 8,
    "september": 9, "sep": 9, "sept": 9, "oktober": 10, "okt": 10, "november": 11, "nov": 11,
    "desember": 12, "des": 12,
}
WEEKDAYS = {"senin": 0, "selasa": 1, "rabu": 2, "kamis": 3, "jumat": 4, "jum'at": 4, "sabtu": 5, "minggu": 6, "ahad": 6}
DAY_NAMES = ["Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"]
CAMPUSES = ("ganesha", "jatinangor", "cirebon")

_MONTH = "|".join(sorted(MONTHS, key=len, reverse=True))
_WEEKDAY = "|".join(sorted(WEEKDAYS, key=len, reverse=True))
_EMOJI = re.compile("[\U00010000-\U0010ffff☀-➿️‍⭐⬆↔-↪]")
_URL = re.compile(r"https://[^\s<>\"')\]]+", re.I)

_TEXT_DATE = re.compile(rf"(?<![\d])(\d{{1,2}})(?:\s*(?:-|–|—|s\.?d\.?|sampai|&|dan)\s*(\d{{1,2}}))?\s+({_MONTH})\.?(?:\s+(\d{{4}}))?(?![a-z])", re.I)
_NUM_DATE = re.compile(r"(?<![\d.:])(\d{1,2})([/-])(\d{1,2})(?:[/-](\d{2,4}))?(?![\d:])")
_RELATIVE = re.compile(r"\b(hari ini|malam ini|besok|lusa)\b", re.I)
_RANGE = re.compile(r"(?<![\d])(\d{1,2})[.:](\d{2})\s*(?:wib|wita|wit)?\s*(?:-|–|—|s\.?d\.?|sampai|hingga|to)\s*(\d{1,2})[.:](\d{2})", re.I)
_CLOCK = re.compile(r"(?<![\d.:/-])(\d{1,2})[.:](\d{2})(?![\d])(?:\s*(wib|wita|wit))?", re.I)
_WORDY_TIME = re.compile(r"\b(?:jam|pukul|pkl|pk)\.?\s*(\d{1,2})(?:[.:](\d{2}))?\s*(pagi|siang|sore|malam)\b", re.I)
_ZONE = re.compile(r"\b(wib|wita|wit)\b", re.I)


def _clean(text):
    return re.sub(r"\s+", " ", _EMOJI.sub(" ", text)).strip(" \t-–—:|•*·_")


def _near(position, spans):
    """Jarak ke kata petunjuk terdekat (karakter); besar bila tidak ada."""
    return min((abs(position - s) for s in spans), default=10**9)


def _keyword_positions(text, words):
    return [m.start() for m in re.finditer("|".join(words), text, re.I)]


def _resolve_year(day, month, year, today):
    """Tahun yang tidak ditulis dianggap kemunculan terdekat dari kemarin sampai setahun ke depan."""
    if year is not None:
        return year if year >= 100 else 2000 + year
    candidate = today.year
    try:
        if date(candidate, month, day) < today - timedelta(days=1):
            candidate += 1
    except ValueError:
        pass
    return candidate


def _valid_date(year, month, day):
    try:
        return date(year, month, day)
    except ValueError:
        return None


def find_dates(text, today):
    """Daftar (tanggal, posisi, ada_tanggal_akhir, hari_yang_disebut)."""
    found = []
    for m in _TEXT_DATE.finditer(text):
        day, end_day, month, year = int(m.group(1)), m.group(2), MONTHS[m.group(3).lower()], m.group(4)
        year = _resolve_year(day, month, int(year) if year else None, today)
        value = _valid_date(year, month, day)
        if value:
            found.append((value, m.start(), end_day is not None, _weekday_before(text, m.start())))
    for m in _NUM_DATE.finditer(text):
        day, month, year = int(m.group(1)), int(m.group(3)), m.group(4)
        # "5-6 Desember" adalah rentang hari, dan "5-6" tanpa tahun lebih sering rentang daripada tanggal.
        if (m.group(2) == "-" and not year) or re.match(rf"\s*({_MONTH})(?![a-z])", text[m.end():], re.I):
            continue
        if not (1 <= month <= 12):
            continue
        value = _valid_date(_resolve_year(day, month, int(year) if year else None, today), month, day)
        if value:
            found.append((value, m.start(), False, _weekday_before(text, m.start())))
    for m in _RELATIVE.finditer(text):
        offset = {"hari ini": 0, "malam ini": 0, "besok": 1, "lusa": 2}[m.group(1).lower()]
        found.append((today + timedelta(days=offset), m.start(), False, None))
    return sorted(found, key=lambda item: item[1])


def _weekday_before(text, position):
    window = text[max(0, position - 14):position].lower()
    for name in re.findall(rf"({_WEEKDAY})", window):
        return WEEKDAYS[name]
    return None


def find_times(text):
    """Daftar (jam, menit, posisi, jam_akhir, menit_akhir, zona) dari yang paling spesifik."""
    out, covered = [], []
    for m in _RANGE.finditer(text):
        h1, m1, h2, m2 = (int(x) for x in m.groups())
        if h1 < 24 and h2 < 24 and m1 < 60 and m2 < 60:
            zone = _ZONE.search(text, m.end(), m.end() + 8)
            out.append((h1, m1, m.start(), h2, m2, zone.group(1).upper() if zone else None))
            covered.append((m.start(), m.end()))
    for m in _WORDY_TIME.finditer(text):
        hour, minute, part = int(m.group(1)), int(m.group(2) or 0), m.group(3).lower()
        if hour > 12 or minute > 59:
            continue
        if part in ("sore", "malam") and hour < 12:
            hour += 12
        elif part == "siang" and hour < 11:
            hour += 12
        elif part == "pagi" and hour == 12:
            hour = 0
        out.append((hour, minute, m.start(), None, None, None))
        covered.append((m.start(), m.end()))
    for m in _CLOCK.finditer(text):
        if any(a <= m.start() < b for a, b in covered):
            continue
        hour, minute = int(m.group(1)), int(m.group(2))
        if hour < 24 and minute < 60:
            out.append((hour, minute, m.start(), None, None, m.group(3).upper() if m.group(3) else None))
    return sorted(out, key=lambda item: item[2])


def _to_wib(hour, minute, zone):
    """WITA dan WIT dikonversi ke WIB; mengembalikan (jam, menit, ada_konversi)."""
    shift = {"WITA": 1, "WIT": 2}.get(zone or "", 0)
    if not shift:
        return hour, minute, False
    return (hour - shift) % 24, minute, True


def _line_value(text, labels, limit=160):
    pattern = re.compile(rf"^[ \t]*(?:[^\w\n]{{0,4}})?(?:{labels})[ \t]*[:\-–—]?[ \t]*(.+)$", re.I | re.M)
    for m in pattern.finditer(text):
        value = _clean(m.group(1))
        if value:
            return value[:limit]
    return None


def _title(text):
    labelled = _line_value(text, "judul|tema|nama acara|event", 120)
    if labelled and len(labelled) >= 5:
        return labelled
    for raw in text.splitlines():
        line = _clean(raw)
        if len(line) < 6 or line.startswith("#") or line.startswith("@"):
            continue
        if re.match(r"^(halo|hai|hi|dear|yuk|ayo|selamat)\b", line, re.I):
            continue
        if _URL.fullmatch(line) or re.fullmatch(r"[\d\W]+", line):
            continue
        if re.match(rf"^({_WEEKDAY})\b|^\d{{1,2}}[\s/.-]", line, re.I):
            continue
        return line[:120]
    return None


def _capacity(text):
    for pattern in (r"kuota[^\d\n]{0,12}(\d{1,6})", r"(?:maks(?:imal|\.)?|terbatas(?: untuk)?)\s*(\d{1,6})\s*(?:peserta|orang|slot|seat|kursi)?",
                    r"(\d{1,6})\s*(?:peserta|orang|slot|seat|kursi)\s*(?:saja|pertama|terbatas)"):
        m = re.search(pattern, text, re.I)
        if m and 0 < int(m.group(1)) < 100000:
            return int(m.group(1))
    return None


def _cost(text):
    if re.search(r"\b(gratis|free|tanpa biaya|tidak dipungut biaya)\b", text, re.I):
        return 0
    m = re.search(r"(?:htm|biaya|harga|tiket|investasi)[^\d\n]{0,12}rp\.?\s*([\d.,]+)", text, re.I) or re.search(r"\brp\.?\s*([\d.]{3,})", text, re.I)
    if m:
        digits = re.sub(r"[.,]", "", m.group(1))
        if digits.isdigit() and int(digits) < 10**8:
            return int(digits)
    return None


def _campus(text):
    low = text.lower()
    for name in CAMPUSES:
        if name in low:
            return name
    return None


def _location(text):
    value = _line_value(text, "lokasi|tempat|venue|location|bertempat di|dilaksanakan di|📍", 120)
    if value:
        return value
    m = re.search(r"(?:^|\n)[ \t]*(?:[^\w\n]{0,3})?di[ \t]+([A-Z][^\n,;.]{2,80})", text)
    return _clean(m.group(1)) if m else None


def parse_caption(caption, now=None):
    """Kamus isian formulir beserta peringatan. Tidak melempar kesalahan untuk teks apa pun."""
    text = str(caption or "")[:MAX_CAPTION]
    now = (now or datetime.now(timezone.utc)).astimezone(WIB)
    today = now.date()
    warnings, found = [], []
    ambiguous = {}
    result = {"title": None, "description": "", "location": None, "campus": None, "capacity": None, "cost": None,
              "date": None, "starts": None, "ends": None, "links": [], "online": False}

    hints_date = _keyword_positions(text, ["tanggal", "hari", "waktu", "jadwal", "date", "📅"])
    hints_time = _keyword_positions(text, ["acara", "mulai", "dimulai", "pukul", "jam", "waktu", "time", "🕒", "⏰", "kick"])

    # ---- tanggal
    dates = find_dates(text, today)
    distinct = sorted({d[0] for d in dates})
    chosen = None
    if len(distinct) == 1:
        chosen = dates[0]
    elif len(distinct) > 1:
        # Dipercaya hanya bila tepat satu tanggal berbeda yang tepat berada setelah kata "tanggal", "hari", dst.
        labelled = [d for d in dates if any(0 <= d[1] - h <= 18 for h in hints_date)]
        if labelled and len({d[0] for d in labelled}) == 1:
            chosen = labelled[0]
        else:
            ambiguous["date"] = [d.isoformat() for d in distinct]
            warnings.append("Caption menyebut beberapa tanggal berbeda. Pilih sendiri tanggal yang benar.")
    event_date = chosen[0] if chosen else None
    if chosen:
        value, _, is_range, weekday = chosen
        if is_range:
            warnings.append("Tanggal berupa rentang beberapa hari; yang terisi hanya hari pertama.")
        if weekday is not None and weekday != value.weekday():
            ambiguous["date"] = [value.isoformat()]
            warnings.append(f"Caption menulis hari {DAY_NAMES[weekday]}, tetapi {value.isoformat()} jatuh pada hari {DAY_NAMES[value.weekday()]}. Periksa tanggalnya.")
            event_date = None
        elif value < today:
            warnings.append("Tanggal ini sudah lewat. Periksa apakah tahunnya benar.")
    if event_date:
        result["date"] = event_date.isoformat()
        found.append("tanggal")

    # ---- jam
    times = find_times(text)
    pick = None
    if len({(t[0], t[1], t[3], t[4]) for t in times}) == 1 and times:
        pick = times[0]
    elif times:
        ranges = [t for t in times if t[3] is not None]
        if len({(t[0], t[1], t[3], t[4]) for t in ranges}) == 1 and ranges:
            pick = ranges[0]
        else:
            labelled = [t for t in times if any(0 <= t[2] - h <= 14 for h in hints_time)]
            if labelled and len({(t[0], t[1], t[3], t[4]) for t in labelled}) == 1:
                pick = labelled[0]
            else:
                ambiguous["time"] = sorted({f"{t[0]:02d}.{t[1]:02d}" for t in times})
                warnings.append("Caption menyebut beberapa jam berbeda. Isi jam mulai sendiri.")
    start_clock = end_clock = None
    if pick:
        h, mi, converted = _to_wib(pick[0], pick[1], pick[5])
        start_clock = (h, mi)
        if pick[3] is not None:
            h2, mi2, _ = _to_wib(pick[3], pick[4], pick[5])
            end_clock = (h2, mi2)
        if converted:
            warnings.append(f"Jam ditulis dalam {pick[5]} dan sudah diubah ke WIB.")
    zone = _ZONE.search(text)
    if zone and zone.group(1).upper() != "WIB" and not (pick and pick[5]):
        warnings.append(f"Caption menyebut {zone.group(1).upper()}; jam dibaca sebagai WIB. Periksa.")
    if start_clock and event_date:
        start = datetime(event_date.year, event_date.month, event_date.day, *start_clock)
        result["starts"] = start.strftime("%Y-%m-%dT%H:%M")
        found.append("jam mulai")
        if end_clock:
            end = datetime(event_date.year, event_date.month, event_date.day, *end_clock)
            if end <= start:
                end += timedelta(days=1)
            result["ends"] = end.strftime("%Y-%m-%dT%H:%M")
            found.append("jam selesai")
    elif start_clock:
        result["start_clock"] = f"{start_clock[0]:02d}:{start_clock[1]:02d}"
        found.append("jam mulai")
        if end_clock:
            result["end_clock"] = f"{end_clock[0]:02d}:{end_clock[1]:02d}"

    # ---- lainnya
    result["links"] = list(dict.fromkeys(url.rstrip(".,;") for url in _URL.findall(text)))[:5]
    result["location"] = _location(text)
    result["online"] = bool(re.search(r"\b(zoom|google meet|gmeet|meet\.google|teams|online|daring|webinar)\b", text, re.I))
    if result["location"]:
        found.append("lokasi")
    result["campus"] = _campus(text)
    if result["campus"]:
        found.append("kampus")
    result["capacity"] = _capacity(text)
    if result["capacity"]:
        found.append("kuota")
    result["cost"] = _cost(text)
    if result["cost"] is not None:
        found.append("biaya")
    result["title"] = _title(text)
    if result["title"]:
        found.append("judul")
    body = "\n".join(line.rstrip() for line in text.splitlines() if not re.fullmatch(r"[\s#\w.]*", line) or not line.strip().startswith("#"))
    result["description"] = re.sub(r"\n{3,}", "\n\n", body).strip()[:2000]
    if not found:
        warnings.append("Tidak ada tanggal, jam, atau tempat yang bisa dibaca dari caption ini.")
    return {**result, "found": found, "warnings": warnings, "ambiguous": ambiguous}
