"""Data contoh untuk demo UniTRY, disusun dari katalog organisasi ITB.

Nama dan ringkasan unit diambil dari katalog resmi (data/itb). Kegiatan, jadwal, lokasi, dan
fasilitatornya sengaja karangan dan diberi tanda "(contoh)", supaya tidak ada yang mengira itu
jadwal resmi unitnya. Jadwal selalu dihitung dari waktu sekarang, jadi menjalankan ulang
perintahnya menyegarkan sesi yang sudah lewat.
"""

import json
import os
from datetime import datetime, timedelta, timezone

from itb_catalog import https_links, load_catalog

WIB = timezone(timedelta(hours=7))
SEED_OWNER = "pengurus-contoh@unitry.invalid"
DEMO_ORGANIZER = os.getenv("DEMO_ORGANIZER_EMAIL", "pengurus-demo@mahasiswa.itb.ac.id").strip().lower()
MIN_UPCOMING = 2
NOTE = "Kegiatan ini contoh untuk demo UniTRY, bukan jadwal resmi unit."

# Tiap entri: unit di katalog, lalu satu kegiatan dengan jadwal mingguan.
# slots = (hari 0=Senin, jam WIB, menit, kampus, lokasi, kuota atau None)
SEEDS = [
    {
        "catalog": "ukm-aksantara", "category": "Teknologi", "topic": "robotika", "kind": "sprint", "level": "beginner",
        "title": "Terbangkan Drone Pertamamu",
        "activity": "Kenalan dengan dasar pesawat tanpa awak, mulai dari komponen, kendali, dan terbang uji di lapangan terbuka bersama tim riset UAV.",
        "expectations": "Kamu mencoba menerbangkan drone latih dan paham bagian-bagian utamanya. Tidak perlu pengalaman.",
        "requirements": "Mahasiswa aktif, bersedia mengikuti arahan keselamatan.", "bring": "Topi dan air minum",
        "dress": "Pakaian olahraga", "cost": 0, "duration": 90, "goals": ["coba-skill", "teman-proyek"], "formats": ["offline", "small_group"],
        "facilitator": "Tim Aksantara (contoh)", "oprec_days": 21,
        "slots": [(1, 15, 30, "ganesha", "Lapangan Sipil", 12), (3, 15, 30, "ganesha", "Lapangan Sipil", 12), (4, 14, 0, "jatinangor", "Lapangan Utama", 10)],
    },
    {
        "catalog": "ukm-unit-robotika-uro", "category": "Teknologi", "topic": "robotika", "kind": "sprint", "level": "beginner",
        "title": "Rakit Robot Line Follower",
        "activity": "Merakit dan memprogram robot pengikut garis dari komponen dasar, lalu mengujinya di lintasan.",
        "expectations": "Robotmu berjalan mengikuti garis di akhir sesi. Kerja berkelompok 3 orang.",
        "requirements": "Tidak perlu pengalaman. Laptop membantu.", "bring": "Laptop",
        "dress": "Bebas rapi", "cost": 0, "duration": 120, "goals": ["coba-skill", "teman-proyek"], "formats": ["offline", "small_group"],
        "facilitator": "Kak Dimas (contoh)", "oprec_days": 14,
        "slots": [(0, 16, 0, "ganesha", "Labtek VIII", 15), (2, 16, 0, "ganesha", "Labtek VIII", 15)],
    },
    {
        "catalog": "ukm-liga-film-mahasiswa-lfm-itb", "category": "Seni dan media", "topic": "seni", "kind": "sprint", "level": "beginner",
        "title": "Film Pendek Satu Menit dari HP",
        "activity": "Belajar menyusun cerita, mengambil gambar, dan menyunting film pendek satu menit hanya dengan ponsel.",
        "expectations": "Kamu pulang membawa film satu menit buatanmu sendiri.",
        "requirements": "Membawa ponsel dengan kamera.", "bring": "Ponsel dan powerbank",
        "dress": "Bebas", "cost": 0, "duration": 120, "goals": ["coba-skill", "cari-teman"], "formats": ["offline", "small_group"],
        "facilitator": "Kak Salsa (contoh)", "oprec_days": 10,
        "slots": [(2, 15, 0, "ganesha", "Campus Center Timur", 20), (5, 10, 0, "ganesha", "Campus Center Timur", 20)],
    },
    {
        "catalog": "ukm-keluarga-paduan-angklung-kpa-itb", "category": "Seni budaya", "topic": "seni", "kind": "meetup", "level": "all",
        "title": "Latihan Angklung Santai",
        "activity": "Ikut latihan terbuka, dipandu memainkan satu lagu bersama, tanpa perlu bisa membaca not.",
        "expectations": "Kamu memainkan satu angklung dan ikut membawakan satu lagu bersama.",
        "requirements": "", "bring": "", "dress": "Bebas", "cost": 0, "duration": 90, "goals": ["cari-teman", "coba-skill"], "formats": ["offline", "large_group"],
        "facilitator": "Pengurus KPA (contoh)", "oprec_days": None,
        "slots": [(1, 18, 30, "ganesha", "Sasana Budaya Ganesha", None), (3, 18, 30, "ganesha", "Sasana Budaya Ganesha", None)],
    },
    {
        "catalog": "ukm-studi-teater-mahasiswa-itb-stema-itb", "category": "Seni budaya", "topic": "seni", "kind": "sprint", "level": "beginner",
        "title": "Workshop Akting Dasar",
        "activity": "Latihan pernapasan, suara, dan ekspresi lewat permainan teater sederhana untuk pemula.",
        "expectations": "Kamu lebih santai berbicara di depan orang dan mencoba satu adegan pendek.",
        "requirements": "", "bring": "Botol minum", "dress": "Pakaian longgar", "cost": 0, "duration": 120, "goals": ["coba-skill", "cari-teman"],
        "formats": ["offline", "small_group"], "facilitator": "Kak Nadia (contoh)", "oprec_days": 18,
        "slots": [(2, 17, 0, "ganesha", "Sunken Court", 16), (4, 16, 0, "ganesha", "Sunken Court", 16)],
    },
    {
        "catalog": "ukm-paduan-suara-mahasiswa-itb-psm-itb", "category": "Seni budaya", "topic": "seni", "kind": "meetup", "level": "all",
        "title": "Ngumpul dan Melatih Suara",
        "activity": "Pemanasan vokal dan menyanyi bersama dalam suasana santai. Terbuka untuk yang belum pernah ikut paduan suara.",
        "expectations": "Kamu mencoba menyanyi dalam harmoni dan berkenalan dengan anggota.",
        "requirements": "", "bring": "", "dress": "Bebas", "cost": 0, "duration": 90, "goals": ["cari-teman", "coba-skill"], "formats": ["offline", "large_group"],
        "facilitator": "Pengurus PSM (contoh)", "oprec_days": None,
        "slots": [(0, 19, 0, "ganesha", "Aula Timur", None), (3, 19, 0, "ganesha", "Aula Timur", None)],
    },
    {
        "catalog": "ukm-unit-panahan-pasopati", "category": "Olahraga", "topic": "olahraga", "kind": "sprint", "level": "beginner",
        "title": "Coba Panahan untuk Pertama Kali",
        "activity": "Belajar sikap dasar, cara memegang busur, dan menembak sasaran dengan peralatan dipinjamkan.",
        "expectations": "Kamu menembak sasaran dari jarak pendek dengan teknik yang benar dan aman.",
        "requirements": "Mengikuti arahan keselamatan.", "bring": "Air minum", "dress": "Pakaian olahraga", "cost": 0, "duration": 90,
        "goals": ["coba-skill", "cari-teman"], "formats": ["offline", "small_group"], "facilitator": "Kak Bayu (contoh)", "oprec_days": 12,
        "slots": [(1, 16, 0, "ganesha", "Lapangan Panahan Saraga", 10), (5, 8, 0, "ganesha", "Lapangan Panahan Saraga", 10)],
    },
    {
        "catalog": "ukm-unit-basket-ganesha-ubg", "category": "Olahraga", "topic": "olahraga", "kind": "meetup", "level": "all",
        "title": "Basket Santai Jumat Sore",
        "activity": "Main basket tanpa tekanan, tim dibagi di tempat. Semua level boleh ikut.",
        "expectations": "Berkeringat, kenalan, dan main beberapa pertandingan singkat.",
        "requirements": "", "bring": "Air minum dan handuk", "dress": "Pakaian dan sepatu olahraga", "cost": 0, "duration": 90,
        "goals": ["cari-teman"], "formats": ["offline", "large_group"], "facilitator": "Pengurus UBG (contoh)", "oprec_days": None,
        "slots": [(4, 16, 0, "ganesha", "Lapangan Basket Saraga", None), (2, 16, 30, "jatinangor", "Lapangan Basket Jatinangor", None)],
    },
    {
        "catalog": "ukm-persatuan-catur-mahasiswa-percama", "category": "Olahraga", "topic": "olahraga", "kind": "meetup", "level": "all",
        "title": "Ngopi dan Catur",
        "activity": "Main catur santai dan belajar pembukaan dasar dari anggota yang berpengalaman.",
        "expectations": "Beberapa partai santai dan satu trik pembukaan baru.",
        "requirements": "", "bring": "", "dress": "Bebas", "cost": 0, "duration": 90, "goals": ["cari-teman", "coba-skill"], "formats": ["offline", "small_group"],
        "facilitator": "Pengurus Percama (contoh)", "oprec_days": None,
        "slots": [(3, 15, 0, "ganesha", "Kantin Barat", None)],
    },
    {
        "catalog": "ukm-techno-entrepreneur-club-itb-tec-itb", "category": "Kewirausahaan", "topic": "kewirausahaan", "kind": "sprint", "level": "beginner",
        "title": "Uji Ide Startup dalam 90 Menit",
        "activity": "Menyusun masalah, calon pengguna, dan solusi sederhana, lalu mengujinya lewat wawancara cepat.",
        "expectations": "Kamu punya satu ide yang sudah diuji ke tiga calon pengguna.",
        "requirements": "Membawa satu ide atau masalah yang ingin dipecahkan.", "bring": "Laptop atau buku catatan", "dress": "Bebas rapi", "cost": 0,
        "duration": 90, "goals": ["teman-proyek", "coba-skill"], "formats": ["offline", "small_group"], "facilitator": "Kak Raka (contoh)", "oprec_days": 20,
        "slots": [(1, 16, 0, "ganesha", "Gedung SBM", 20), (4, 15, 0, "jatinangor", "Gedung Jatinangor", 20)],
    },
    {
        "catalog": "ukm-ksr-pmi-unit", "category": "Sosial", "topic": "sosial", "kind": "sprint", "level": "beginner",
        "title": "Pelatihan Pertolongan Pertama Dasar",
        "activity": "Belajar menangani luka, pingsan, dan henti napas dengan praktik langsung, bersama relawan berpengalaman.",
        "expectations": "Kamu bisa melakukan langkah pertolongan pertama dasar dengan percaya diri.",
        "requirements": "", "bring": "Alat tulis", "dress": "Pakaian nyaman", "cost": 0, "duration": 120, "goals": ["kontribusi", "coba-skill"],
        "formats": ["offline", "small_group"], "facilitator": "Kak Citra (contoh)", "oprec_days": 16,
        "slots": [(2, 15, 30, "ganesha", "Poliklinik Kampus", 24), (5, 9, 0, "cirebon", "Ruang Serbaguna Cirebon", 20)],
    },
    {
        "catalog": "hmps-himpunan-mahasiswa-astronomi-itb-himastron-itb", "category": "Sains", "topic": "sains", "kind": "meetup", "level": "all",
        "title": "Mengamati Bintang Bersama",
        "activity": "Mengamati langit malam dengan teleskop dan belajar mengenali rasi bintang yang tampak.",
        "expectations": "Kamu melihat planet atau bintang lewat teleskop dan mengenali beberapa rasi.",
        "requirements": "", "bring": "Jaket", "dress": "Pakaian hangat", "cost": 0, "duration": 90, "goals": ["cari-teman", "coba-skill"], "formats": ["offline", "large_group"],
        "facilitator": "Pengurus Himastron (contoh)", "oprec_days": None,
        "slots": [(3, 19, 30, "ganesha", "Lapangan Observatorium", None)],
    },
    {
        "catalog": "chapter-gdgoc-itb", "category": "Teknologi", "topic": "ai", "kind": "sprint", "level": "beginner", "community": True,
        "title": "Kenalan dengan AI di Cloud",
        "activity": "Mencoba layanan AI berbasis cloud untuk membuat prototipe sederhana, dari mengenali gambar sampai merangkum teks.",
        "expectations": "Kamu membuat satu prototipe AI sederhana dan paham alurnya.",
        "requirements": "Laptop dengan akun Google.", "bring": "Laptop dan pengisi daya", "dress": "Bebas", "cost": 0, "duration": 120,
        "goals": ["coba-skill", "teman-proyek"], "formats": ["offline", "small_group"], "facilitator": "Tim GDGoC (contoh)", "oprec_days": 25,
        "slots": [(2, 16, 0, "ganesha", "Labtek V", 30), (4, 13, 30, "ganesha", "Labtek V", 30)],
    },
]


def next_slot(now, weekday, hour, minute, skip=0):
    """Waktu (epoch) hari dan jam WIB berikutnya yang jatuh setelah `now`; `skip` melompat per minggu."""
    local = now.astimezone(WIB)
    target = local.replace(hour=hour, minute=minute, second=0, microsecond=0)
    target += timedelta(days=(weekday - local.weekday()) % 7)
    if target <= local + timedelta(hours=6):
        target += timedelta(days=7)
    return int((target + timedelta(days=7 * skip)).timestamp())


def _owner(conn):
    row = conn.execute("select id from users where email=?", (SEED_OWNER,)).fetchone()
    if row:
        return row["id"]
    # Password kosong tidak pernah cocok dengan apa pun, dan domain .invalid tidak lolos validasi login.
    uid = conn.execute("insert into users(email,password) values (?,?) returning id", (SEED_OWNER, "")).fetchone()["id"]
    conn.execute("insert into consent values (?,?,?,1)", (uid, "seed", int(datetime.now(timezone.utc).timestamp())))
    return uid


def sample_owner_ids(conn):
    """Akun yang boleh memiliki unit contoh: pemilik bawaan dan akun pengurus demo (bila ada)."""
    return [r["id"] for r in conn.execute("select id from users where email in (?,?)", (SEED_OWNER, DEMO_ORGANIZER))]


def seed_catalog(conn, now=None, refresh_only=False):
    """Membuat atau menyegarkan data contoh. Aman diulang; yang dibuat orang lain tidak disentuh.

    Dengan `refresh_only` tidak ada yang dibuat dari nol: bila data contoh belum pernah dibuat
    (atau pemiliknya sudah dihapus) fungsi ini tidak berbuat apa-apa dan mengembalikan None.
    """
    now = now or datetime.now(timezone.utc)
    if refresh_only and not conn.execute("select 1 from users where email=?", (SEED_OWNER,)).fetchone():
        return None
    catalog = {o["id"]: o for o in load_catalog()["organizations"]}
    owner = _owner(conn)
    owners = sample_owner_ids(conn)
    created = {"orgs": 0, "activities": 0, "sessions": 0}
    for seed in SEEDS:
        entry = catalog.get(seed["catalog"])
        if not entry:
            continue
        name = f"{entry['name']} (contoh)"
        # Unit contoh bisa sudah dipindahkan ke akun pengurus demo; tetap dikenali supaya tidak dobel.
        org = conn.execute(f"select id from orgs where name=? and owner in ({','.join('?' * len(owners))})", (name, *owners)).fetchone()
        if org:
            oid = org["id"]
        else:
            oid = conn.execute("insert into orgs(name,owner) values (?,?) returning id", (name, owner)).fetchone()["id"]
            created["orgs"] += 1
        link = (https_links([entry.get("ig", "")]) or https_links(entry.get("sources", [])) or [None])[0]
        oprec = (now.astimezone(WIB) + timedelta(days=seed["oprec_days"])).date().isoformat() if seed["oprec_days"] else None
        conn.execute("""insert into provider_profile values (?,?,?,?,?) on conflict(org_id) do update set
                        description=excluded.description,category=excluded.category,join_url=excluded.join_url,oprec_until=excluded.oprec_until""",
                     (oid, f"{entry['summary']} {NOTE}", seed["category"], link, oprec))
        if seed.get("community"):
            conn.execute("insert into community_providers values (?) on conflict do nothing", (oid,))
        sprint = conn.execute("select id from sprints where org_id=? and title=?", (oid, seed["title"])).fetchone()
        if sprint:
            aid = sprint["id"]
        else:
            aid = conn.execute("insert into sprints(org_id,title,activity,topic,level) values (?,?,?,?,?) returning id",
                               (oid, seed["title"], f"{seed['activity']} ({NOTE})", seed["topic"], seed["level"])).fetchone()["id"]
            created["activities"] += 1
        conn.execute("""insert into activity_details values (?,?,?,?,?,?,?) on conflict(activity_id) do update set
                        kind=excluded.kind,expectations=excluded.expectations,requirements=excluded.requirements,
                        cost=excluded.cost,bring_items=excluded.bring_items,dress_code=excluded.dress_code""",
                     (aid, seed["kind"], seed["expectations"], seed["requirements"], seed["cost"], seed["bring"], seed["dress"]))
        conn.execute("""insert into activity_preferences values (?,?,?) on conflict(activity_id) do update set
                        goals=excluded.goals,formats=excluded.formats""",
                     (aid, json.dumps(seed["goals"]), json.dumps(seed["formats"])))
        upcoming = conn.execute("select count(*) as n from sessions where sprint_id=? and published=1 and starts>?",
                                (aid, int(now.timestamp()))).fetchone()["n"]
        week = 0
        while upcoming < max(MIN_UPCOMING, min(len(seed["slots"]), 3)):
            for weekday, hour, minute, campus, place, capacity in seed["slots"]:
                starts = next_slot(now, weekday, hour, minute, skip=week)
                if conn.execute("select 1 from sessions where sprint_id=? and starts=?", (aid, starts)).fetchone():
                    continue
                sid = conn.execute("""insert into sessions(sprint_id,starts,ends,location,facilitator,capacity,published)
                                      values (?,?,?,?,?,?,1) returning id""",
                                   (aid, starts, starts + seed["duration"] * 60, place, seed["facilitator"], capacity)).fetchone()["id"]
                conn.execute("insert into session_campus values (?,?) on conflict(session_id) do update set campus=excluded.campus", (sid, campus))
                created["sessions"] += 1
                upcoming += 1
            week += 1
            if week > 6:
                break
    return created


OPEN_HOUSE_TITLE = "Open House Unit (contoh)"


def seed_open_house(conn, now=None, refresh_only=False):
    """Satu Open House contoh yang selalu sedang berlangsung, dengan satu booth per unit contoh.
    Dengan `refresh_only`, tidak membuat apa pun dari nol: hanya memperpanjang yang sudah ada."""
    now = now or datetime.now(timezone.utc)
    stamp = int(now.timestamp())
    house = conn.execute("select id from open_houses where title=?", (OPEN_HOUSE_TITLE,)).fetchone()
    if not house and refresh_only:
        return None
    # Mulai kemarin dan berakhir seminggu lagi, supaya saat dicoba selalu masih berlangsung.
    starts, ends = stamp - 86400, stamp + 6 * 86400
    if house:
        hid = house["id"]
        conn.execute("update open_houses set starts=?, ends=?, published=1 where id=?", (starts, ends, hid))
    else:
        hid = conn.execute("""insert into open_houses(title,starts,ends,location,campus,published)
                              values (?,?,?,?,?,1) returning id""", (OPEN_HOUSE_TITLE, starts, ends, "Plaza Widya Nusantara (contoh)", "ganesha")).fetchone()["id"]
    owners = sample_owner_ids(conn)
    added = 0
    if owners:
        marks = ",".join("?" * len(owners))
        for org in conn.execute(f"select id from orgs where owner in ({marks}) and name like '%(contoh)' order by id", tuple(owners)).fetchall():
            if not conn.execute("select 1 from booths where open_house_id=? and org_id=?", (hid, org["id"])).fetchone():
                conn.execute("insert into booths(open_house_id,org_id,secret) values (?,?,?)", (hid, org["id"], os.urandom(32)))
                added += 1
    return {"open_house": hid, "booths_added": added}
