import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

from app import app, db

WIB = timezone(timedelta(hours=7))


def day(offset):
    return (datetime.now(WIB).date() + timedelta(days=offset)).isoformat()


class OpenRecruitments(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "oprec.sqlite"))
        self.patcher.start()
        assert app.test_cli_runner().invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()
        with app.app_context(), db() as conn:
            conn.execute("insert into users values (1,'owner@mahasiswa.itb.ac.id','')")
            for org, name in enumerate(["Tutup kemarin", "Tutup hari ini", "Tutup lusa", "Tutup bulan depan", "Tanpa oprec", "Disembunyikan", "Belum diverifikasi", "Komunitas"], start=1):
                conn.execute("insert into orgs values(?,?,1)", (org, name))
            rows = [
                (1, "Teknologi", "https://daftar.example/a", day(-1)),
                (2, "Desain", "https://daftar.example/b", day(0)),
                (3, "Seni", "javascript:alert(1)", day(2)),
                (4, "Olahraga", "http://tidak-aman.example", day(30)),
                (5, "Lain", None, None),
                (6, "Lain", "https://daftar.example/f", day(5)),
                (7, "Lain", "https://daftar.example/g", day(5)),
                (8, "Sosial", None, day(1)),
            ]
            for org, category, url, until in rows:
                conn.execute("insert into provider_profile values (?,?,?,?,?)", (org, "d", category, url, until))
            conn.execute("insert into provider_moderation values (6,'hidden'),(7,'pending')")
            conn.execute("insert into community_providers values (8)")

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def test_lists_only_open_visible_providers_soonest_deadline_first(self):
        response = self.client.get("/api/oprec")
        self.assertEqual(response.status_code, 200)
        names = [item["provider"]["name"] for item in response.json]
        # Hari ini masih terbuka, kemarin tidak; yang disembunyikan atau belum diverifikasi tidak muncul.
        self.assertEqual(names, ["Tutup hari ini", "Komunitas", "Tutup lusa", "Tutup bulan depan"])

    def test_it_is_public(self):
        # Tanpa token pun bisa dibaca.
        self.assertEqual(self.client.get("/api/oprec").status_code, 200)

    def test_only_https_join_links_survive_and_types_are_reported(self):
        by_name = {item["provider"]["name"]: item for item in self.client.get("/api/oprec").json}
        self.assertEqual(by_name["Tutup hari ini"]["join_url"], "https://daftar.example/b")
        self.assertIsNone(by_name["Tutup lusa"]["join_url"])  # javascript:
        self.assertIsNone(by_name["Tutup bulan depan"]["join_url"])  # http:
        self.assertIsNone(by_name["Komunitas"]["join_url"])
        self.assertEqual(by_name["Komunitas"]["provider"]["type"], "community")
        self.assertEqual(by_name["Tutup hari ini"]["provider"]["type"], "ukm")

    def test_deadline_is_the_end_of_the_chosen_day_in_wib(self):
        item = next(i for i in self.client.get("/api/oprec").json if i["provider"]["name"] == "Tutup hari ini")
        self.assertEqual(item["oprec_until"], day(0) + "T16:59:59Z")
        self.assertEqual(set(item), {"provider", "category", "join_url", "oprec_until"})

    def test_nothing_open_gives_an_empty_list(self):
        with app.app_context(), db() as conn:
            conn.execute("update provider_profile set oprec_until=null")
        self.assertEqual(self.client.get("/api/oprec").json, [])


if __name__ == "__main__":
    unittest.main()
