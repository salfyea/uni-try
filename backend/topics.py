"""Kosakata topik kegiatan.

Topik yang diketik bebas cepat berantakan ("robot", "Robotika", "robotik" jadi tiga topik),
padahal mahasiswa mencari dan disodori rekomendasi berdasarkan topik. Daftar ini memberi satu
nama baku per topik dan beberapa nama lain yang dipetakan ke sana. Topik di luar daftar tetap
diterima (hanya dirapikan), supaya pengurus tidak terhalang oleh daftar yang belum lengkap.
"""

# slug: (label, nama lain)
TOPICS = {
    "robotika": ("Robotika", ["robot", "robotik", "drone", "uav", "mekatronika", "otomasi"]),
    "ai": ("AI dan data", ["kecerdasan buatan", "machine learning", "ml", "data", "data science", "sains data"]),
    "teknologi": ("Teknologi", ["tech", "coding", "ngoding", "programming", "pemrograman", "software", "informatika"]),
    "desain": ("Desain", ["design", "ui", "ux", "ui/ux", "desain grafis", "ilustrasi"]),
    "seni": ("Seni", ["art", "teater", "tari", "budaya", "seni budaya", "seni dan budaya"]),
    "musik": ("Musik", ["music", "paduan suara", "angklung", "gamelan", "band", "vokal"]),
    "film": ("Film dan media", ["media", "fotografi", "video", "sinema", "jurnalistik"]),
    "olahraga": ("Olahraga", ["sport", "sports", "futsal", "basket", "voli", "panahan", "renang", "kebugaran", "fitness"]),
    "kewirausahaan": ("Kewirausahaan", ["bisnis", "startup", "wirausaha", "entrepreneur", "entrepreneurship", "usaha"]),
    "sosial": ("Sosial", ["relawan", "volunteer", "kemanusiaan", "pengabdian", "pengabdian masyarakat"]),
    "sains": ("Sains", ["science", "astronomi", "fisika", "kimia", "biologi", "matematika", "riset", "penelitian"]),
    "alam": ("Alam", ["lingkungan", "outdoor", "pecinta alam", "mendaki", "hiking"]),
    "bahasa": ("Bahasa", ["debat", "bahasa inggris", "public speaking", "pidato"]),
    "kepemimpinan": ("Kepemimpinan", ["leadership", "organisasi", "kaderisasi", "manajemen"]),
}

_LOOKUP = {}
for _slug, (_label, _aliases) in TOPICS.items():
    for _name in (_slug, _label, *_aliases):
        _LOOKUP.setdefault(_name.casefold(), _slug)


def clean(raw):
    """Spasi berlebih dibuang dan panjangnya dibatasi."""
    return " ".join(str(raw).split())[:200]


def normalize_topic(raw):
    """Nama baku bila dikenal; bila tidak, teks aslinya yang sudah dirapikan."""
    cleaned = clean(raw)
    return _LOOKUP.get(cleaned.casefold(), cleaned)


def choices():
    return [{"slug": slug, "label": label} for slug, (label, _) in TOPICS.items()]
