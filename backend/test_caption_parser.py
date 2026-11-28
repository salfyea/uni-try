import random
import tempfile
import time
import unittest
from datetime import date, datetime
from pathlib import Path
from unittest.mock import patch

from app import app, db, digest
from caption_parser import MAX_CAPTION, WIB, parse_caption

# Minggu 29 November 2026, siang WIB. Jadi 5 Desember 2026 adalah hari Sabtu.
NOW = datetime(2026, 11, 29, 12, 0, tzinfo=WIB)


def parse(text):
    return parse_caption(text, now=NOW)


FULL = """🚀 Workshop Rakit Robot Line Follower!

Yuk belajar merakit robot dari nol bareng mentor.

📅 Sabtu, 5 Desember 2026
🕒 09.00 - 12.00 WIB
📍 Labtek VIII, Kampus Ganesha
👥 Kuota 30 peserta · GRATIS!

Daftar di https://bit.ly/daftar-robot atau http://tidak-aman.example
#robotika #itb #workshop
"""


class TypicalCaption(unittest.TestCase):
    def test_a_complete_caption_fills_everything(self):
        r = parse(FULL)
        self.assertEqual(r["title"], "Workshop Rakit Robot Line Follower!")
        self.assertEqual((r["date"], r["starts"], r["ends"]), ("2026-12-05", "2026-12-05T09:00", "2026-12-05T12:00"))
        self.assertEqual(r["location"], "Labtek VIII, Kampus Ganesha")
        self.assertEqual((r["campus"], r["capacity"], r["cost"]), ("ganesha", 30, 0))
        self.assertEqual(r["warnings"], [])
        self.assertEqual(r["ambiguous"], {})
        self.assertEqual(set(r["found"]), {"judul", "tanggal", "jam mulai", "jam selesai", "lokasi", "kampus", "kuota", "biaya"})

    def test_only_https_links_are_returned(self):
        self.assertEqual(parse(FULL)["links"], ["https://bit.ly/daftar-robot"])
        self.assertEqual(parse("http://a.example javascript:alert(1) ftp://x.example")["links"], [])

    def test_hashtags_are_dropped_from_the_description_but_the_text_is_kept(self):
        description = parse(FULL)["description"]
        self.assertIn("belajar merakit robot", description)
        self.assertNotIn("#robotika", description)

    def test_it_is_deterministic(self):
        self.assertEqual(parse(FULL), parse(FULL))


class Dates(unittest.TestCase):
    def test_numeric_and_abbreviated_forms(self):
        for text in ("Sabtu 5/12 jam 3 sore", "Sabtu, 5-12-2026 pukul 15.00", "5 Des 2026 jam 15:00", "Sabtu 5 Desember jam 3 sore"):
            r = parse(text)
            self.assertEqual((r["date"], r["starts"]), ("2026-12-05", "2026-12-05T15:00"), text)

    def test_relative_words(self):
        self.assertEqual(parse("besok pukul 19.30 WIB")["starts"], "2026-11-30T19:30")
        self.assertEqual(parse("Lusa jam 8 malam")["starts"], "2026-12-01T20:00")
        self.assertEqual(parse("hari ini 16.00")["date"], "2026-11-29")

    def test_a_missing_year_means_the_next_occurrence(self):
        self.assertEqual(parse("2 Januari")["date"], "2027-01-02")
        self.assertEqual(parse("1 Desember")["date"], "2026-12-01")
        # Kemarin masih dianggap tahun ini; lebih lama dari itu pindah ke tahun depan.
        self.assertEqual(parse("28 November")["date"], "2026-11-28")
        self.assertEqual(parse("20 November")["date"], "2027-11-20")

    def test_a_past_date_is_kept_but_flagged(self):
        r = parse("3 November 2026 pukul 10.00")
        self.assertEqual(r["date"], "2026-11-03")
        self.assertTrue(any("sudah lewat" in w for w in r["warnings"]))

    def test_a_weekday_that_contradicts_the_date_is_not_trusted(self):
        r = parse("Jumat, 5 Desember 2026 pukul 10.00")
        self.assertIsNone(r["date"])
        self.assertIsNone(r["starts"])
        self.assertTrue(any("Jumat" in w and "Sabtu" in w for w in r["warnings"]))
        self.assertEqual(r["ambiguous"]["date"], ["2026-12-05"])

    def test_several_different_dates_are_never_guessed(self):
        r = parse("Pendaftaran 1 Desember 2026. Pelaksanaan 5 Desember 2026 pukul 09.00.")
        self.assertIsNone(r["date"])
        self.assertEqual(r["ambiguous"]["date"], ["2026-12-01", "2026-12-05"])
        self.assertTrue(any("beberapa tanggal" in w for w in r["warnings"]))

    def test_a_date_labelled_as_such_wins_over_other_dates(self):
        r = parse("Deadline daftar 1 Desember 2026\n\nTanggal: 5 Desember 2026\n\nJam 09.00")
        self.assertEqual(r["date"], "2026-12-05")

    def test_the_same_date_written_twice_is_one_date(self):
        self.assertEqual(parse("5 Desember 2026 ... jangan lupa 5 Des 2026")["date"], "2026-12-05")

    def test_a_multi_day_range_takes_the_first_day_and_warns(self):
        r = parse("5-6 Desember 2026")
        self.assertEqual(r["date"], "2026-12-05")
        self.assertTrue(any("rentang" in w for w in r["warnings"]))

    def test_impossible_dates_are_ignored(self):
        for text in ("31 Februari 2026", "32 Desember", "0/0", "13/13/2026", "29 Februari 2027"):
            self.assertIsNone(parse(text)["date"], text)

    def test_a_numeric_date_followed_by_a_word_that_merely_starts_like_a_month_is_kept(self):
        for text in ("Sabtu 5/12 desain poster", "5/12 menarik sekali", "5/12 oktaf"):
            self.assertEqual(parse(text)["date"], "2026-12-05", text)
        self.assertEqual(parse("5-6 Desember 2026")["ambiguous"], {})

    def test_clock_times_are_not_mistaken_for_dates(self):
        r = parse("Jam 15.30 sampai 17.45")
        self.assertIsNone(r["date"])
        self.assertEqual(r["start_clock"], "15:30")


class Times(unittest.TestCase):
    def test_spoken_times(self):
        cases = {"jam 8 malam": "20:00", "pukul 9 pagi": "09:00", "jam 12 siang": "12:00", "jam 1 siang": "13:00",
                 "jam 4 sore": "16:00", "pukul 7.30 malam": "19:30"}
        for text, clock in cases.items():
            self.assertEqual(parse(text)["start_clock"], clock, text)

    def test_a_range_gives_start_and_end_and_a_range_past_midnight_rolls_over(self):
        r = parse("5 Desember 2026, 15.30 - 17.00")
        self.assertEqual((r["starts"], r["ends"]), ("2026-12-05T15:30", "2026-12-05T17:00"))
        late = parse("5 Desember 2026, 22.00 - 01.00 WIB")
        self.assertEqual(late["ends"], "2026-12-06T01:00")

    def test_other_time_zones_are_converted_to_wib(self):
        r = parse("5 Desember 2026 pukul 10.00 WITA")
        self.assertEqual(r["starts"], "2026-12-05T09:00")
        self.assertTrue(any("WITA" in w for w in r["warnings"]))
        self.assertEqual(parse("5 Desember 2026 pukul 10.00-12.00 WIT")["ends"], "2026-12-05T10:00")

    def test_several_different_times_are_not_guessed_but_a_labelled_start_is_used(self):
        r = parse("Sesi 1 jam 09.00, sesi 2 jam 13.00")
        self.assertNotIn("start_clock", r)
        self.assertEqual(r["ambiguous"]["time"], ["09.00", "13.00"])
        self.assertTrue(any("beberapa jam" in w for w in r["warnings"]))
        for text in ("Registrasi ulang 08.00\n\nMulai pukul 09.00 tepat", "Registrasi 08.30, acara 09.00"):
            self.assertEqual(parse(text)["start_clock"], "09:00", text)

    def test_invalid_times_are_ignored(self):
        for text in ("25.00", "12.75", "99:99"):
            self.assertNotIn("start_clock", parse(text), text)

    def test_a_time_without_a_date_is_reported_separately_and_never_makes_a_start(self):
        r = parse("Jam 09.00 - 11.00 di Aula")
        self.assertIsNone(r["starts"])
        self.assertEqual((r["start_clock"], r["end_clock"]), ("09:00", "11:00"))


class OtherFields(unittest.TestCase):
    def test_capacity_forms(self):
        cases = {"Kuota: 25": 25, "kuota 40 orang": 40, "maks 40 orang": 40, "20 peserta pertama": 20, "terbatas untuk 15 peserta": 15}
        for text, expected in cases.items():
            self.assertEqual(parse(text)["capacity"], expected, text)
        self.assertIsNone(parse("kuota 99999999")["capacity"])
        self.assertIsNone(parse("tanpa kuota")["capacity"])

    def test_cost_forms(self):
        self.assertEqual(parse("HTM Rp 25.000")["cost"], 25000)
        self.assertEqual(parse("Biaya: Rp. 5.000.000")["cost"], 5000000)
        self.assertEqual(parse("Gratis!")["cost"], 0)
        self.assertEqual(parse("free entry")["cost"], 0)
        self.assertIsNone(parse("tidak disebut")["cost"])
        self.assertIsNone(parse("Rp 99999999999999")["cost"])

    def test_location_forms_and_online_flag(self):
        self.assertEqual(parse("Lokasi: Aula Timur")["location"], "Aula Timur")
        self.assertEqual(parse("Tempat : Sunken Court")["location"], "Sunken Court")
        self.assertEqual(parse("bertempat di Campus Center Barat")["location"], "Campus Center Barat")
        self.assertEqual(parse("📍 Labtek V")["location"], "Labtek V")
        self.assertTrue(parse("Via Zoom, link di bio")["online"])
        self.assertFalse(parse("Lokasi: Aula Timur")["online"])

    def test_campus_words(self):
        self.assertEqual(parse("Kampus Jatinangor")["campus"], "jatinangor")
        self.assertEqual(parse("di ITB Cirebon")["campus"], "cirebon")
        self.assertIsNone(parse("di Labtek")["campus"])

    def test_the_title_skips_greetings_hashtags_and_bare_dates(self):
        text = "Halo teman-teman!\n#itb #robot\n5 Desember 2026\nWorkshop Desain Poster\nLokasi: Aula"
        self.assertEqual(parse(text)["title"], "Workshop Desain Poster")
        self.assertEqual(parse("Judul: Lomba Debat Kampus\nLain-lain")["title"], "Lomba Debat Kampus")
        self.assertIsNone(parse("#itb #unit")["title"])


class Robustness(unittest.TestCase):
    def test_nothing_readable_says_so(self):
        r = parse("Halo semuanya, sampai jumpa!")
        self.assertEqual(r["found"], ["judul"] if r["title"] else [])
        r = parse("")
        self.assertEqual((r["found"], r["date"], r["title"]), ([], None, None))
        self.assertTrue(r["warnings"])

    def test_odd_inputs_never_raise(self):
        samples = [None, 0, [], {}, "", "   ", "\n\n", "😀😀😀", "<script>alert(1)</script>", "\x00\x01\x02", "日本語のテキスト 12/12", "a" * 100000,
                   "9" * 5000, "/" * 3000, "12.12.12.12.12", "-" * 4000 + "5 Desember", "5 " * 2000 + "Desember"]
        for sample in samples:
            result = parse(sample)
            self.assertIsInstance(result["warnings"], list)

    def test_a_very_long_caption_is_cut_and_stays_fast(self):
        started = time.time()
        result = parse(("5 Desember 2026 pukul 09.00 " + "x" * 200 + "\n") * 5000)
        self.assertLess(time.time() - started, 3)
        self.assertLessEqual(len(result["description"]), 2000)

    def test_random_text_never_breaks_the_invariants(self):
        rng = random.Random(7)
        alphabet = "0123456789 ./:-–WIBwibjampukulDesemberSabtuSenin kuota Rp lokasi\n#📍"
        for _ in range(400):
            text = "".join(rng.choice(alphabet) for _ in range(rng.randint(0, 120)))
            r = parse(text)
            if r["starts"]:
                datetime.strptime(r["starts"], "%Y-%m-%dT%H:%M")
                self.assertTrue(r["date"])
            if r["ends"]:
                self.assertGreater(r["ends"], r["starts"])
            if r["date"]:
                date.fromisoformat(r["date"])
            self.assertTrue(r["capacity"] is None or 0 < r["capacity"] < 100000)
            self.assertTrue(r["cost"] is None or 0 <= r["cost"] < 10**8)


class Endpoint(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "caption.sqlite"))
        self.patcher.start()
        assert app.test_cli_runner().invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()
        now = int(time.time())
        with app.app_context(), db() as conn:
            conn.execute("insert into users values (1,'owner@mahasiswa.itb.ac.id',''),(2,'student@mahasiswa.itb.ac.id',''),(3,'fac@mahasiswa.itb.ac.id',''),(4,'other@mahasiswa.itb.ac.id','')")
            conn.execute("insert into orgs values(1,'club',1),(2,'other club',4)")
            conn.execute("insert into provider_members values(1,3,'facilitator')")
            for uid in range(1, 5):
                conn.execute("insert into tokens values(?,?,?)", (digest(f"u{uid}"), uid, now + 3600))

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def call(self, uid, caption, org=1):
        headers = {"Authorization": f"Bearer u{uid}"} if uid else {}
        return self.client.post(f"/api/orgs/{org}/caption-draft", headers=headers, json={"caption": caption})

    def test_the_owner_gets_values_and_nothing_is_saved(self):
        before = [self.count(t) for t in ("sprints", "sessions", "orgs")]
        response = self.call(1, FULL)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["title"], "Workshop Rakit Robot Line Follower!")
        self.assertEqual(response.json["capacity"], 30)
        self.assertEqual(response.headers["Cache-Control"], "no-store")
        self.assertEqual(before, [self.count(t) for t in ("sprints", "sessions", "orgs")])

    def count(self, table):
        with app.app_context():
            return db().execute(f"select count(*) from {table}").fetchone()[0]

    def test_only_the_team_that_can_edit_may_use_it(self):
        self.assertEqual(self.call(None, FULL).status_code, 401)
        self.assertEqual(self.call(2, FULL).status_code, 403)  # mahasiswa biasa
        self.assertEqual(self.call(3, FULL).status_code, 403)  # fasilitator tidak mengelola kegiatan
        self.assertEqual(self.call(4, FULL).status_code, 403)  # pemilik provider lain
        self.assertEqual(self.call(1, FULL, org=2).status_code, 403)

    def test_bad_bodies_are_rejected_with_a_clear_message(self):
        for payload in ({}, {"caption": ""}, {"caption": "   "}, {"caption": 5}, {"caption": ["x"]}, {"caption": None}):
            response = self.client.post("/api/orgs/1/caption-draft", headers={"Authorization": "Bearer u1"}, json=payload)
            self.assertEqual(response.status_code, 400, payload)
            self.assertIn("caption", response.json["error"].lower())
        too_long = self.call(1, "x" * (MAX_CAPTION + 1))
        self.assertEqual(too_long.status_code, 400)
        self.assertIn("terlalu panjang", too_long.json["error"])


if __name__ == "__main__":
    unittest.main()
