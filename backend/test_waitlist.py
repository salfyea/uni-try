import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from app import DEMO_BOOKING_LIMIT, DEMO_EMAIL, app, db, digest


class Waitlist(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.patcher = patch.dict(app.config, DATABASE=str(Path(self.directory.name) / "waitlist.sqlite"))
        self.patcher.start()
        assert app.test_cli_runner().invoke(args=["init-db"]).exit_code == 0
        self.client = app.test_client()
        now = int(time.time())
        with app.app_context(), db() as conn:
            conn.execute("insert into users values (1,'owner@mahasiswa.itb.ac.id',''),(2,'a@mahasiswa.itb.ac.id',''),(3,'b@mahasiswa.itb.ac.id',''),(4,'c@mahasiswa.itb.ac.id',''),(5,'d@mahasiswa.itb.ac.id','')")
            conn.execute("insert into orgs values(1,'club',1)")
            conn.execute("insert into sprints values(1,1,'Robot','Rakit robot','robotika','all')")
            # Sesi 1 berkuota 2, sesi 2 tanpa batas, sesi 3 sudah lewat, sesi 4 masih draf.
            conn.execute("insert into sessions values(1,1,?,?,'lab','kai',2,1)", (now + 86400, now + 90000))
            conn.execute("insert into sessions values(2,1,?,?,'lab','kai',null,1)", (now + 86400, now + 90000))
            conn.execute("insert into sessions values(3,1,?,?,'lab','kai',1,1)", (now - 7200, now - 3600))
            conn.execute("insert into sessions values(4,1,?,?,'lab','kai',1,0)", (now + 86400, now + 90000))
            for uid in range(1, 6):
                conn.execute("insert into tokens values(?,?,?)", (digest(f"u{uid}"), uid, now + 3600))
        self.owner, self.a, self.b, self.c, self.d = ({"Authorization": f"Bearer u{i}"} for i in range(1, 6))
        # A dan B mengisi dua kursi sesi 1.
        for headers in (self.a, self.b):
            assert self.client.put("/api/sessions/1/booking", headers=headers).status_code == 204

    def tearDown(self):
        self.patcher.stop()
        self.directory.cleanup()

    def join(self, headers, sid=1):
        return self.client.put(f"/api/sessions/{sid}/waitlist", headers=headers)

    def count(self, sql, *args):
        with app.app_context():
            return db().execute(sql, args).fetchone()[0]

    def booked(self, sid=1):
        with app.app_context():
            return sorted(r[0] for r in db().execute("select user_id from bookings where session_id=?", (sid,)))

    def queue(self, sid=1):
        with app.app_context():
            return [r[0] for r in db().execute("select user_id from waitlist where session_id=? order by joined,user_id", (sid,))]

    def session(self, headers, sid=1):
        sessions = self.client.get("/api/activities/1", headers=headers).json["sessions"]
        return next(item for item in sessions if item["id"] == sid)

    def notes(self, uid, kind):
        return self.count("select count(*) from notifications where user_id=? and kind=?", uid, kind)

    def test_joining_returns_the_position_and_the_session_reports_the_queue(self):
        first, second = self.join(self.c), self.join(self.d)
        self.assertEqual((first.status_code, first.json), (200, {"position": 1}))
        self.assertEqual((second.status_code, second.json), (200, {"position": 2}))
        # Mendaftar dua kali tidak menggandakan atau menggeser posisi.
        self.assertEqual(self.join(self.c).json, {"position": 1})
        session = self.session(self.d)
        self.assertEqual((session["waitlist_count"], session["waitlist_position"], session["remaining"]), (2, 2, 0))
        other = self.session(self.a)
        self.assertIsNone(other["waitlist_position"])

    def test_only_a_full_session_in_the_future_that_you_are_not_already_in_has_a_queue(self):
        self.assertEqual(self.join(self.a).status_code, 409)  # sudah terdaftar
        self.assertEqual(self.join(self.c, 2).status_code, 409)  # tanpa batas kuota, tidak mungkin penuh
        self.assertEqual(self.join(self.c, 3).status_code, 409)  # sudah lewat
        self.assertEqual(self.join(self.c, 4).status_code, 404)  # belum terbit
        self.assertEqual(self.join(self.c, 99).status_code, 404)
        self.assertEqual(self.client.put("/api/sessions/1/waitlist").status_code, 401)
        with app.app_context(), db() as conn:
            conn.execute("delete from bookings where user_id=2")
        message = self.join(self.c)
        self.assertEqual(message.status_code, 409)
        self.assertIn("langsung daftar", message.json["error"])

    def test_cancelling_a_booking_gives_the_seat_to_the_first_in_line(self):
        self.join(self.c)
        self.join(self.d)
        self.assertEqual(self.client.delete("/api/sessions/1/booking", headers=self.a).status_code, 204)
        self.assertEqual(self.booked(), [3, 4])
        self.assertEqual(self.queue(), [5])
        self.assertEqual(self.notes(4, "promoted"), 1)
        self.assertEqual(self.notes(5, "promoted"), 0)
        note = self.client.get("/api/me/notifications", headers=self.c).json[0]
        self.assertEqual((note["kind"], note["session_id"]), ("promoted", 1))
        self.assertIn("naik dari daftar tunggu", note["message"])
        # Sesi tetap penuh dan yang berikutnya kini terdepan.
        self.assertEqual(self.session(self.d)["waitlist_position"], 1)
        self.assertEqual(self.client.get("/api/me/bookings", headers=self.c).json[0]["session"]["id"], 1)

    def test_queue_order_is_first_come_even_within_the_same_second(self):
        with app.app_context(), db() as conn:
            now = int(time.time())
            conn.execute("insert into waitlist values (1,5,?)", (now,))
            conn.execute("insert into waitlist values (1,4,?)", (now,))
        self.assertEqual(self.queue(), [4, 5])
        self.client.delete("/api/sessions/1/booking", headers=self.a)
        self.assertEqual(self.booked(), [3, 4])

    def test_leaving_the_queue_moves_everyone_up(self):
        self.join(self.c)
        self.join(self.d)
        self.assertEqual(self.client.delete("/api/sessions/1/waitlist", headers=self.c).status_code, 204)
        self.assertEqual(self.client.delete("/api/sessions/1/waitlist", headers=self.c).status_code, 204)  # aman diulang
        self.assertEqual(self.queue(), [5])
        self.assertEqual(self.session(self.d)["waitlist_position"], 1)

    def test_a_cancelled_session_tells_the_queue_and_clears_it(self):
        self.join(self.c)
        self.assertEqual(self.client.post("/api/sessions/1/cancel", headers=self.owner, json={"reason": "hujan"}).status_code, 204)
        self.assertEqual(self.notes(4, "cancelled"), 1)
        self.assertEqual(self.queue(), [])
        # Tidak ada yang dipromosikan ke sesi yang batal.
        self.assertEqual(self.booked(), [2, 3])
        self.assertEqual(self.notes(4, "promoted"), 0)

    def test_erasing_an_account_frees_its_seat_and_its_place_in_line(self):
        self.join(self.c)
        self.join(self.d)
        reply = self.client.delete("/api/me/account", headers=self.c, json={"password": "x"})
        self.assertEqual(reply.status_code, 401)  # kata sandi salah: tidak ada yang berubah
        self.assertEqual(self.queue(), [4, 5])
        with app.app_context(), db() as conn:
            from werkzeug.security import generate_password_hash
            conn.execute("update users set password=? where id=2", (generate_password_hash("secret-password"),))
            conn.execute("insert into consent values (2,'v1',1,1)")
        self.assertEqual(self.client.delete("/api/me/account", headers=self.a, json={"password": "secret-password"}).status_code, 204)
        self.assertEqual(self.booked(), [3, 4])
        self.assertEqual(self.queue(), [5])
        # Antrean orang yang menghapus akun ikut hilang.
        self.assertEqual(self.count("select count(*) from waitlist where user_id=2"), 0)

    def test_booking_directly_when_a_seat_is_free_leaves_the_queue(self):
        self.join(self.c)
        with app.app_context(), db() as conn:
            conn.execute("delete from bookings where user_id=2")
            conn.execute("update waitlist set joined=joined")  # kursi kosong tanpa promosi, misalnya data lama
        self.assertEqual(self.client.put("/api/sessions/1/booking", headers=self.c).status_code, 204)
        self.assertEqual(self.queue(), [])

    def test_the_seat_count_is_never_exceeded_by_back_to_back_cancellations(self):
        for headers in (self.c, self.d):
            self.join(headers)
        self.client.delete("/api/sessions/1/booking", headers=self.a)
        self.client.delete("/api/sessions/1/booking", headers=self.b)
        self.assertEqual(self.booked(), [4, 5])
        self.assertEqual(self.queue(), [])
        self.assertLessEqual(len(self.booked()), 2)

    def test_the_public_demo_account_cannot_use_the_queue_to_exceed_its_booking_limit(self):
        with app.app_context(), db() as conn:
            conn.execute("update users set email=? where id=4", (DEMO_EMAIL,))
            conn.execute("insert into consent values (4,'v1',1,1)")
            now = int(time.time())
            for i in range(10, 10 + DEMO_BOOKING_LIMIT):
                conn.execute("insert into sessions values(?,1,?,?,'lab','kai',5,1)", (i, now + 86400 * (i - 8), now + 86400 * (i - 8) + 3600))
                conn.execute("insert into bookings(session_id,user_id) values (?,4)", (i,))
        self.join(self.c)  # c = demo
        self.join(self.d)
        self.client.delete("/api/sessions/1/booking", headers=self.a)
        self.assertEqual(self.booked(), [3, 5])  # demo dilewati, d naik
        self.assertEqual(self.queue(), [])

    def test_the_queue_has_a_size_limit(self):
        with patch("app.WAITLIST_LIMIT", 1):
            self.assertEqual(self.join(self.c).status_code, 200)
            full = self.join(self.d)
            self.assertEqual(full.status_code, 409)
            self.assertIn("penuh", full.json["error"])
            # Yang sudah mengantre tetap bisa memeriksa posisinya.
            self.assertEqual(self.join(self.c).status_code, 200)

    def test_my_waitlist_lists_future_sessions_with_position(self):
        self.join(self.c)
        self.join(self.d)
        mine = self.client.get("/api/me/waitlist", headers=self.d).json
        self.assertEqual(len(mine), 1)
        self.assertEqual((mine[0]["position"], mine[0]["session"]["id"], mine[0]["activity"]["title"]), (2, 1, "Robot"))
        self.assertNotIn("sessions", mine[0]["activity"])
        self.assertEqual(self.client.get("/api/me/waitlist", headers=self.a).json, [])
        self.assertEqual(self.client.get("/api/me/waitlist").status_code, 401)


if __name__ == "__main__":
    unittest.main()
