import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from flask import g

from app import DEMO_EMAIL, app, db, digest, erase_account

NOW = 1_000_000
NAMES = {"a": 1, "b": 2, "c": 3, "d": 4, "out": 5, "demo": 6}


class Buddy(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.patches = [
            patch.dict(app.config, DATABASE=str(Path(self.tmp.name) / "buddy.db")),
            patch("app.time.time", return_value=NOW),
        ]
        for p in self.patches:
            p.start()
        self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)
        with app.app_context(), db() as conn:
            conn.executescript(
                f"""insert into users values(1,'a@mahasiswa.itb.ac.id',''),(2,'b@mahasiswa.itb.ac.id',''),(3,'c@mahasiswa.itb.ac.id',''),
                    (4,'d@mahasiswa.itb.ac.id',''),(5,'out@mahasiswa.itb.ac.id',''),(6,'{DEMO_EMAIL}','');
                insert into orgs values(1,'UKM',1);
                insert into sprints values(1,1,'Workshop','x','teknologi','all');
                insert into sessions values(1,1,{NOW + 3600},{NOW + 7200},'Lab','kai',null,1);
                insert into sessions values(2,1,{NOW - 7200},{NOW - 3600},'Lab','kai',null,1);
                insert into bookings(session_id,user_id) values (1,1),(1,2),(1,3),(1,4),(1,6),(2,1);"""
            )
            conn.executemany("insert into tokens values(?,?,?)", [(digest(k), uid, NOW + 5000) for k, uid in NAMES.items()])
        self.client = app.test_client()
        self.h = {k: {"Authorization": "Bearer " + k} for k in NAMES}

    def tearDown(self):
        for p in self.patches:
            p.stop()
        self.tmp.cleanup()

    def opt_in(self, who, alias=None, **extra):
        return self.client.put("/api/sessions/1/buddy", headers=self.h[who], json={"alias": alias or who.upper() + "-kucing", **extra})

    def view(self, who):
        return self.client.get("/api/sessions/1/buddies", headers=self.h[who]).json

    def post_id(self, who):
        return self.view(who)["mine"]["id"]

    def ask(self, frm, to):
        return self.client.post(f"/api/buddy/posts/{self.post_id(to)}/request", headers=self.h[frm])

    def answer(self, who, rid, accept):
        return self.client.put(f"/api/buddy/requests/{rid}", headers=self.h[who], json={"accept": accept})

    # --- who may take part ---

    def test_only_booked_students_can_opt_in_or_look(self):
        self.assertEqual(self.opt_in("out").status_code, 403)
        self.assertEqual(self.client.get("/api/sessions/1/buddies", headers=self.h["out"]).status_code, 403)
        self.assertEqual(self.client.get("/api/sessions/1/buddies").status_code, 401)

    def test_the_shared_demo_account_cannot_use_it(self):
        self.assertEqual(self.opt_in("demo").status_code, 403)
        self.assertEqual(self.client.get("/api/sessions/1/buddies", headers=self.h["demo"]).status_code, 403)

    def test_finished_sessions_are_closed(self):
        self.assertEqual(self.client.put("/api/sessions/2/buddy", headers=self.h["a"], json={"alias": "Kucing"}).status_code, 409)

    def test_you_see_others_only_after_you_opt_in_yourself(self):
        self.opt_in("b")
        before = self.view("a")
        self.assertEqual((before["mine"], before["others"], before["others_count"]), (None, [], 1))
        self.opt_in("a")
        self.assertEqual([o["alias"] for o in self.view("a")["others"]], ["B-kucing"])

    # --- what can be written on a card ---

    def test_alias_and_note_cannot_carry_contact_details(self):
        for bad in ("a@b.id", "https://wa.me/x", "WWW.insta.com", "08123456789", "0812-3456-7890", "wa me 0812 3456 789"):
            self.assertEqual(self.opt_in("a", alias=bad).status_code, 400, bad)
            self.assertEqual(self.opt_in("a", note=bad).status_code, 400, bad)
        self.assertEqual(self.opt_in("a", alias="Kucing Oren", note="Suka robot, baru semester 3").status_code, 204)

    def test_length_and_type_limits(self):
        self.assertEqual(self.opt_in("a", alias="x" * 25).status_code, 400)
        self.assertEqual(self.opt_in("a", note="x" * 81).status_code, 400)
        self.assertEqual(self.opt_in("a", contact="x" * 41).status_code, 400)
        self.assertEqual(self.client.put("/api/sessions/1/buddy", headers=self.h["a"], json={"alias": 5}).status_code, 400)
        self.assertEqual(self.client.put("/api/sessions/1/buddy", headers=self.h["a"], json={"alias": "   "}).status_code, 400)

    def test_editing_the_card_keeps_one_per_session(self):
        self.opt_in("a", alias="Pertama")
        self.opt_in("a", alias="Kedua", note="baru")
        mine = self.view("a")["mine"]
        self.assertEqual((mine["alias"], mine["note"]), ("Kedua", "baru"))
        with app.app_context():
            self.assertEqual(db().execute("select count(*) from buddy_posts where user_id=1").fetchone()[0], 1)

    # --- asking, answering, revealing ---

    def test_contact_is_hidden_until_both_agree_and_then_goes_both_ways(self):
        self.opt_in("a", contact="@kucing_a")
        self.opt_in("b", contact="@kucing_b")
        seen = self.view("a")["others"][0]
        self.assertEqual((seen["state"], seen["contact"]), ("none", ""))
        rid = self.ask("a", "b").json["id"]
        self.assertEqual(self.view("a")["others"][0]["contact"], "")
        incoming = self.view("b")["others"][0]
        self.assertEqual((incoming["state"], incoming["request_id"], incoming["contact"]), ("received", rid, ""))
        self.assertEqual(self.answer("b", rid, True).status_code, 204)
        self.assertEqual(self.view("a")["others"][0]["contact"], "@kucing_b")
        self.assertEqual(self.view("b")["others"][0]["contact"], "@kucing_a")
        mine = self.client.get("/api/me/buddy", headers=self.h["a"]).json
        self.assertEqual([(m["alias"], m["contact"]) for m in mine["matches"]], [("B-kucing", "@kucing_b")])

    def test_a_third_person_never_sees_the_contact(self):
        for who in ("a", "b", "c"):
            self.opt_in(who, contact="@" + who)
        self.answer("b", self.ask("a", "b").json["id"], True)
        view_c = self.view("c")["others"]
        self.assertEqual({o["alias"]: (o["state"], o["contact"]) for o in view_c}, {"A-kucing": ("none", ""), "B-kucing": ("none", "")})
        self.assertEqual(self.client.get("/api/me/buddy", headers=self.h["c"]).json["matches"], [])

    def test_declining_is_silent_and_final(self):
        self.opt_in("a")
        self.opt_in("b")
        rid = self.ask("a", "b").json["id"]
        self.assertEqual(self.answer("b", rid, False).status_code, 204)
        self.assertEqual(self.view("b")["others"], [])  # b tidak ditawari lagi
        self.assertEqual(self.view("a")["others"][0]["state"], "sent")  # a tidak diberi tahu
        self.assertEqual(self.ask("a", "b").status_code, 409)
        self.assertEqual(self.ask("b", "a").status_code, 409)
        self.assertEqual(self.answer("b", rid, True).status_code, 409)

    def test_only_the_invited_person_can_answer(self):
        for who in ("a", "b", "c"):
            self.opt_in(who)
        rid = self.ask("a", "b").json["id"]
        self.assertEqual(self.answer("c", rid, True).status_code, 404)
        self.assertEqual(self.answer("a", rid, True).status_code, 404)
        self.assertEqual(self.client.put(f"/api/buddy/requests/{rid}", headers=self.h["b"], json={"accept": "ya"}).status_code, 400)

    def test_you_need_your_own_card_and_cannot_invite_yourself_or_twice(self):
        self.opt_in("b")
        self.assertEqual(self.client.post(f"/api/buddy/posts/{self.post_id('b')}/request", headers=self.h["a"]).status_code, 409)
        self.opt_in("a")
        self.assertEqual(self.client.post(f"/api/buddy/posts/{self.post_id('a')}/request", headers=self.h["a"]).status_code, 400)
        self.assertEqual(self.ask("a", "b").status_code, 201)
        self.assertEqual(self.ask("a", "b").status_code, 409)
        self.assertEqual(self.ask("b", "a").status_code, 409)

    def test_pending_invitations_are_capped(self):
        with app.app_context(), db() as conn:
            for uid in range(10, 17):
                conn.execute("insert into users values(?,?,'')", (uid, f"u{uid}@mahasiswa.itb.ac.id"))
                conn.execute("insert into bookings(session_id,user_id) values (1,?)", (uid,))
                conn.execute("insert into buddy_posts(session_id,user_id,alias,created) values (1,?,?,?)", (uid, f"Alias{uid}", NOW))
        self.opt_in("a")
        with app.app_context():
            ids = [r[0] for r in db().execute("select id from buddy_posts where user_id>=10 order by id").fetchall()]
        codes = [self.client.post(f"/api/buddy/posts/{pid}/request", headers=self.h["a"]).status_code for pid in ids]
        self.assertEqual(codes, [201] * 5 + [429] * 2)

    def test_incoming_requests_are_listed_for_the_invited_person(self):
        self.opt_in("a", note="cari teman")
        self.opt_in("b")
        self.ask("a", "b")
        incoming = self.client.get("/api/me/buddy", headers=self.h["b"]).json["incoming"]
        self.assertEqual([(i["alias"], i["note"], i["activity_title"]) for i in incoming], [("A-kucing", "cari teman", "Workshop")])
        self.assertEqual(self.client.get("/api/me/buddy", headers=self.h["a"]).json["incoming"], [])

    # --- leaving, reporting, erasing ---

    def test_cancelling_the_booking_withdraws_the_card_and_the_match(self):
        self.opt_in("a", contact="@a")
        self.opt_in("b", contact="@b")
        self.answer("b", self.ask("a", "b").json["id"], True)
        self.assertEqual(self.client.delete("/api/sessions/1/booking", headers=self.h["a"]).status_code, 204)
        self.assertEqual(self.client.get("/api/me/buddy", headers=self.h["b"]).json["matches"], [])
        self.assertEqual(self.view("b")["others"], [])

    def test_removing_my_card_removes_my_requests_and_matches(self):
        self.opt_in("a")
        self.opt_in("b")
        self.answer("b", self.ask("a", "b").json["id"], True)
        self.assertEqual(self.client.delete("/api/sessions/1/buddy", headers=self.h["b"]).status_code, 204)
        self.assertEqual(self.client.get("/api/me/buddy", headers=self.h["a"]).json["matches"], [])
        self.assertIsNone(self.view("b")["mine"])
        self.assertEqual(self.client.delete("/api/sessions/1/buddy", headers=self.h["b"]).status_code, 204)  # idempoten

    def test_reports_hide_a_card_for_the_reporter_and_after_three_for_everyone(self):
        for who in ("a", "b", "c", "d"):
            self.opt_in(who)
        pid = self.post_id("d")
        self.assertEqual(self.client.post(f"/api/buddy/posts/{pid}/report", headers=self.h["a"]).status_code, 204)
        self.assertNotIn("D-kucing", [o["alias"] for o in self.view("a")["others"]])
        self.assertIn("D-kucing", [o["alias"] for o in self.view("b")["others"]])
        self.client.post(f"/api/buddy/posts/{pid}/report", headers=self.h["a"])  # mengulang tidak menambah hitungan
        self.client.post(f"/api/buddy/posts/{pid}/report", headers=self.h["b"])
        self.assertIn("D-kucing", [o["alias"] for o in self.view("c")["others"]])
        self.client.post(f"/api/buddy/posts/{pid}/report", headers=self.h["c"])
        with app.app_context():
            self.assertEqual(db().execute("select count(*) from buddy_reports").fetchone()[0], 3)
        self.assertNotIn("D-kucing", [o["alias"] for o in self.view("b")["others"]])
        self.assertEqual(self.client.post(f"/api/buddy/posts/{pid}/request", headers=self.h["b"]).status_code, 404)
        self.assertEqual(self.client.post(f"/api/buddy/posts/{self.post_id('a')}/report", headers=self.h["a"]).status_code, 400)

    def test_erasing_an_account_removes_everything_it_shared(self):
        self.opt_in("a")
        self.opt_in("b")
        self.answer("b", self.ask("a", "b").json["id"], True)
        self.client.post(f"/api/buddy/posts/{self.post_id('b')}/report", headers=self.h["c"])
        with app.test_request_context():
            g.throttle_off = True
            with app.app_context(), db() as conn:
                erase_account(1)
                for table in ("buddy_posts", "buddy_requests"):
                    self.assertEqual(conn.execute(f"select count(*) from {table} where session_id=1").fetchone()[0], 1 if table == "buddy_posts" else 0)
        self.assertEqual(self.client.get("/api/me/buddy", headers=self.h["b"]).json["matches"], [])

    def test_responses_are_never_cached_and_contain_no_email(self):
        self.opt_in("a", contact="@a")
        self.opt_in("b")
        self.ask("a", "b")
        for who, path in (("a", "/api/sessions/1/buddies"), ("b", "/api/me/buddy")):
            response = self.client.get(path, headers=self.h[who])
            self.assertEqual(response.headers["Cache-Control"], "no-store")
            self.assertNotIn("mahasiswa.itb.ac.id", response.get_data(as_text=True))


if __name__ == "__main__":
    unittest.main()
