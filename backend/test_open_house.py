import tempfile
import unittest
from datetime import datetime, timezone
from pathlib import Path
from unittest.mock import patch

from flask import g

from app import app, booth_code, db, digest, erase_account

NOW = 1_000_000


class OpenHouse(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.patches = [
            patch.dict(app.config, DATABASE=str(Path(self.tmp.name) / "ohu.db")),
            patch("app.time.time", return_value=NOW),
        ]
        for p in self.patches:
            p.start()
        self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)
        with app.app_context(), db() as conn:
            conn.executescript(
                f"""insert into users values(1,'ketua@mahasiswa.itb.ac.id',''),(2,'mhs@mahasiswa.itb.ac.id',''),
                    (3,'lain@mahasiswa.itb.ac.id',''),(4,'panitia@mahasiswa.itb.ac.id','');
                insert into orgs values(1,'UKM Robotika',1),(2,'UKM Musik',4);
                insert into open_houses values(1,'Open House Unit',{NOW - 3600},{NOW + 3600},'Plaza','ganesha',1);
                insert into open_houses values(2,'Sudah lama',{NOW - 300000},{NOW - 200000},'Plaza','ganesha',1);
                insert into open_houses values(3,'Draf',{NOW - 3600},{NOW + 3600},'Plaza','ganesha',0);
                insert into booths values(1,1,1,x'0102030405060708091011121314151617181920212223242526272829303132');
                insert into booths values(2,1,2,x'3231302928272625242322212019181716151413121110090807060504030201');
                insert into booths values(3,2,1,x'aa');
                insert into booths values(4,3,1,x'bb');"""
            )
            conn.executemany(
                "insert into tokens values(?,?,?)",
                [(digest(k), uid, NOW + 5000) for k, uid in (("ketua", 1), ("mhs", 2), ("lain", 3), ("panitia", 4))],
            )
        self.client = app.test_client()
        self.h = {k: {"Authorization": "Bearer " + k} for k in ("ketua", "mhs", "lain", "panitia")}

    def tearDown(self):
        for p in self.patches:
            p.stop()
        self.tmp.cleanup()

    def secret(self, bid):
        with app.app_context():
            return db().execute("select secret from booths where id=?", (bid,)).fetchone()[0]

    def scan(self, who, bid, tick=None):
        code = booth_code(self.secret(bid), NOW // 20 if tick is None else tick)
        return self.client.post(f"/api/booths/{bid}/visit", headers=self.h[who], json={"code": code})

    def test_lists_running_and_upcoming_open_houses_only(self):
        found = self.client.get("/api/open-houses", headers=self.h["mhs"]).json
        self.assertEqual([h["title"] for h in found], ["Open House Unit"])
        self.assertEqual((found[0]["booths"], found[0]["visited"]), (2, 0))
        self.assertEqual(self.client.get("/api/open-houses").status_code, 401)

    def test_unpublished_open_house_is_not_found(self):
        self.assertEqual(self.client.get("/api/open-houses/3", headers=self.h["mhs"]).status_code, 404)
        self.assertEqual(self.client.get("/api/open-houses/1", headers=self.h["mhs"]).status_code, 200)

    def test_scanning_a_booth_records_one_visit_and_repeating_is_harmless(self):
        first = self.scan("mhs", 1)
        self.assertEqual(first.status_code, 200)
        self.assertEqual(first.json["booth"]["name"], "UKM Robotika")
        again = self.scan("mhs", 1)
        self.assertEqual(again.json["visited_at"], first.json["visited_at"])
        visits = self.client.get("/api/me/booth-visits", headers=self.h["mhs"]).json
        self.assertEqual([(v["provider"]["name"], v["interested"]) for v in visits], [("UKM Robotika", False)])
        detail = self.client.get("/api/open-houses/1", headers=self.h["mhs"]).json
        self.assertEqual(detail["visited"], 1)
        self.assertEqual({b["provider"]["name"]: b["visited"] for b in detail["booth_list"]}, {"UKM Robotika": True, "UKM Musik": False})

    def test_previous_code_is_accepted_but_older_or_wrong_ones_are_not(self):
        self.assertEqual(self.scan("mhs", 1, NOW // 20 - 1).status_code, 200)
        self.assertEqual(self.scan("lain", 1, NOW // 20 - 2).status_code, 400)
        self.assertEqual(self.scan("lain", 1, NOW // 20 + 1).status_code, 400)

    def test_a_code_from_another_booth_or_session_qr_does_not_work(self):
        other = booth_code(self.secret(2), NOW // 20)
        self.assertEqual(self.client.post("/api/booths/1/visit", headers=self.h["mhs"], json={"code": other}).status_code, 400)

    def test_repeated_wrong_codes_are_throttled(self):
        statuses = [self.client.post("/api/booths/1/visit", headers=self.h["mhs"], json={"code": "x" * 20}).status_code for _ in range(7)]
        self.assertEqual(statuses[:6], [400] * 6)
        self.assertEqual(statuses[6], 429)
        # Even the right code is refused while throttled, as with the session QR.
        self.assertEqual(self.scan("mhs", 1).status_code, 429)

    def test_outside_the_event_window_scanning_is_closed(self):
        self.assertEqual(self.scan("mhs", 3).status_code, 409)  # sudah lama berakhir
        self.assertEqual(self.scan("mhs", 4).status_code, 409)  # belum dipublikasikan
        self.assertEqual(self.client.post("/api/booths/99/visit", headers=self.h["mhs"], json={"code": "x"}).status_code, 404)

    def test_only_the_unit_team_can_display_its_qr(self):
        self.assertTrue(self.client.get("/api/booths/1/qr", headers=self.h["ketua"]).json["image"].startswith("data:image/png"))
        for who in ("mhs", "panitia"):
            self.assertEqual(self.client.get("/api/booths/1/qr", headers=self.h[who]).status_code, 403, who)
        self.assertEqual(self.client.get("/api/booths/3/qr", headers=self.h["ketua"]).status_code, 409)

    def test_interest_needs_a_visit_and_is_the_only_way_a_lead_appears(self):
        self.assertEqual(self.client.put("/api/booths/1/interest", headers=self.h["mhs"]).status_code, 409)
        self.scan("mhs", 1)
        self.scan("lain", 1)
        leads = lambda: self.client.get("/api/booths/1/leads", headers=self.h["ketua"]).json
        self.assertEqual((leads()["visits"], leads()["interested"], leads()["leads"]), (2, 0, []))
        self.assertEqual(self.client.put("/api/booths/1/interest", headers=self.h["mhs"]).status_code, 204)
        self.assertEqual([l["email"] for l in leads()["leads"]], ["mhs@mahasiswa.itb.ac.id"])
        self.assertEqual(self.client.delete("/api/booths/1/interest", headers=self.h["mhs"]).status_code, 204)
        self.assertEqual(leads()["leads"], [])
        self.assertEqual(leads()["visits"], 2)

    def test_leads_are_private_to_the_units_owner_and_staff_not_other_units_or_students(self):
        self.scan("mhs", 1)
        self.client.put("/api/booths/1/interest", headers=self.h["mhs"])
        for who in ("mhs", "lain", "panitia"):
            self.assertEqual(self.client.get("/api/booths/1/leads", headers=self.h[who]).status_code, 403, who)
        # Interest in one unit reveals nothing to another.
        self.assertEqual(self.client.get("/api/booths/2/leads", headers=self.h["panitia"]).json["leads"], [])

    def test_a_leads_response_is_never_cached(self):
        self.assertEqual(self.client.get("/api/booths/1/leads", headers=self.h["ketua"]).headers["Cache-Control"], "no-store")

    def test_my_booths_lists_only_the_units_i_run(self):
        mine = self.client.get("/api/me/booths", headers=self.h["ketua"]).json
        self.assertEqual([(b["id"], b["org"]["name"]) for b in mine], [(1, "UKM Robotika")])
        self.assertEqual(self.client.get("/api/me/booths", headers=self.h["mhs"]).json, [])

    def test_a_hidden_provider_does_not_appear_in_the_booth_list(self):
        with app.app_context(), db() as conn:
            conn.execute("insert into provider_moderation(org_id,status) values (2,'hidden')")
        names = [b["provider"]["name"] for b in self.client.get("/api/open-houses/1", headers=self.h["mhs"]).json["booth_list"]]
        self.assertEqual(names, ["UKM Robotika"])

    def test_erasing_an_account_removes_its_visits(self):
        self.scan("mhs", 1)
        with app.test_request_context():
            g.throttle_off = True
            with app.app_context(), db() as conn:
                erase_account(2)
                self.assertEqual(conn.execute("select count(*) from booth_visits").fetchone()[0], 0)


class OpenHouseCli(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.p = patch.dict(app.config, DATABASE=str(Path(self.tmp.name) / "cli.db"))
        self.p.start()
        self.run_cli = lambda *args: app.test_cli_runner().invoke(args=list(args))
        self.assertEqual(self.run_cli("init-db").exit_code, 0)
        with app.app_context(), db() as conn:
            conn.executescript("insert into users values(1,'a@mahasiswa.itb.ac.id',''); insert into orgs values(1,'UKM',1);")

    def tearDown(self):
        self.p.stop()
        self.tmp.cleanup()

    def test_create_and_add_booth_are_idempotent_and_validate(self):
        made = self.run_cli("create-open-house", "OHU", "--starts", "2027-08-10T09:00", "--ends", "2027-08-10T15:00", "--location", "Plaza")
        self.assertEqual(made.exit_code, 0, made.output)
        with app.app_context():
            row = db().execute("select starts,ends from open_houses where id=1").fetchone()
        # 09.00 WIB = 02.00 UTC
        self.assertEqual(row["starts"], int(datetime(2027, 8, 10, 2, tzinfo=timezone.utc).timestamp()))
        self.assertIn("dibuat", self.run_cli("add-booth", "1", "1").output)
        self.assertIn("sudah ada", self.run_cli("add-booth", "1", "1").output)
        self.assertNotEqual(self.run_cli("add-booth", "9", "1").exit_code, 0)
        self.assertNotEqual(self.run_cli("add-booth", "1", "9").exit_code, 0)
        reversed_ = self.run_cli("create-open-house", "X", "--starts", "2027-08-10T15:00", "--ends", "2027-08-10T09:00", "--location", "P")
        self.assertNotEqual(reversed_.exit_code, 0)
        self.assertNotEqual(self.run_cli("create-open-house", "X", "--starts", "kemarin", "--ends", "besok", "--location", "P").exit_code, 0)
        with app.app_context():
            self.assertEqual(db().execute("select count(*) from booths").fetchone()[0], 1)


if __name__ == "__main__":
    unittest.main()


class OpenHouseSeed(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.p = patch.dict(app.config, DATABASE=str(Path(self.tmp.name) / "seed.db"))
        self.p.start()
        self.run_cli = lambda *args: app.test_cli_runner().invoke(args=list(args))
        self.assertEqual(self.run_cli("init-db").exit_code, 0)

    def tearDown(self):
        self.p.stop()
        self.tmp.cleanup()

    def count(self, sql):
        with app.app_context():
            return db().execute(sql).fetchone()[0]

    def test_sample_open_house_has_one_booth_per_sample_unit_and_is_repeatable(self):
        self.assertEqual(self.run_cli("seed-itb-demo").exit_code, 0)
        first = self.run_cli("seed-ohu-demo")
        self.assertEqual(first.exit_code, 0, first.output)
        units = self.count("select count(*) from orgs where name like '%(contoh)'")
        self.assertEqual(self.count("select count(*) from booths"), units)
        secrets_before = self.count("select count(distinct secret) from booths")
        self.assertEqual(secrets_before, units)
        self.assertIn("0 booth ditambahkan", self.run_cli("seed-ohu-demo").output)
        self.assertEqual(self.count("select count(*) from open_houses"), 1)
        self.assertEqual(self.count("select count(*) from booths"), units)

    def test_the_sample_event_is_always_running_after_a_refresh(self):
        from demo_seed import seed_open_house

        self.run_cli("seed-itb-demo")
        with app.app_context(), db() as conn:
            seed_open_house(conn)
            conn.execute("update open_houses set starts=1, ends=2")
            seed_open_house(conn, refresh_only=True)
            row = conn.execute("select starts,ends from open_houses").fetchone()
        now = datetime.now(timezone.utc).timestamp()
        self.assertTrue(row["starts"] < now < row["ends"])

    def test_refresh_only_never_creates_an_event_from_nothing(self):
        from demo_seed import seed_open_house

        with app.app_context(), db() as conn:
            self.assertIsNone(seed_open_house(conn, refresh_only=True))
        self.assertEqual(self.count("select count(*) from open_houses"), 0)
