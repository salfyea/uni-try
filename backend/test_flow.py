import tempfile
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from threading import Barrier
from unittest.mock import patch

from app import app


class CampusFlow(unittest.TestCase):
    def test_from_publication_to_reflection(self):
        client = app.test_client()
        cli = app.test_cli_runner()
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory)/"test.sqlite"), TESTING=True):
            self.assertEqual(cli.invoke(args=["init-db"]).exit_code, 0)
            accounts = []
            for name in ("owner","first","second"):
                creds = {"email":name+"@mahasiswa.itb.ac.id","password":"example-password"}
                with patch("app.send_otp") as mail:
                    uid = client.post("/api/auth/register", json={**creds,"consent_version":"v1"}).json["id"]
                code = mail.call_args.args[1]
                self.assertEqual(client.post("/api/auth/verify",json={"email":creds["email"],"code":code}).status_code,200)
                token = client.post("/api/login", json=creds).json["token"]
                accounts.append((uid, {"Authorization":"Bearer "+token}))
            owner = accounts[0][1]
            self.assertEqual(cli.invoke(args=["add-org","Design","owner@mahasiswa.itb.ac.id"]).exit_code, 0)
            sprint = {"title":"Design lab","activity":"build a portfolio","topic":"design","level":"beginner"}
            self.assertEqual(client.post("/api/orgs/1/sprints",headers=accounts[1][1],json=sprint).status_code,403)
            self.assertEqual(client.post("/api/orgs/1/sprints",headers=owner,json=sprint).status_code,201)
            now = int(time.time())
            session = {"starts":now+300,"ends":now+600,"capacity":1,"location":"lab","facilitator":"Kai"}
            self.assertEqual(client.post("/api/sprints/1/sessions",headers=owner,json=session).status_code,201)
            path = "/api/sessions/1"
            self.assertEqual(client.put("/api/sprints/1",headers=owner,json=sprint).status_code,204)
            self.assertEqual(client.put(path,headers=owner,json=session).status_code,204)
            self.assertEqual(client.get(path).status_code,404)
            self.assertEqual(client.post(path+"/publish",headers=owner).status_code,204)
            self.assertEqual(client.put(path,headers=owner,json=session).status_code,409)
            self.assertEqual(client.get("/api/sessions?q=design").json[0]["remaining"],1)
            prefs = {"interest":"design","goal":"portfolio","available_from":now,"available_until":now+900}
            self.assertEqual(client.put("/api/me/preferences",headers=accounts[1][1],json=prefs).status_code,204)
            self.assertEqual(len(client.get("/api/me/recommendations",headers=accounts[1][1]).json[0]["reasons"]),3)
            mobile_list = client.get("/api/activities", headers=accounts[1][1]).json
            self.assertEqual(mobile_list[0]["sessions"][0]["activity_id"],1)
            self.assertTrue(mobile_list[0]["sessions"][0]["starts_at"].endswith("Z"))
            barrier = Barrier(2)
            def reserve(account):
                barrier.wait()
                return app.test_client().put(path+"/booking",headers=account[1]).status_code
            with ThreadPoolExecutor(2) as pool:
                results = list(pool.map(reserve, accounts[1:]))
            self.assertEqual(sorted(results),[204,409])
            uid, student = accounts[1+results.index(204)]
            self.assertEqual(client.put(path+"/booking",headers=student).status_code,204)
            self.assertEqual(client.delete(path+"/booking",headers=student).status_code,204)
            self.assertEqual(client.get(path).json["remaining"],1)
            self.assertEqual(client.put(path+"/booking",headers=student).status_code,204)
            check = path+f"/participants/{uid}/attendance"
            reflection = {"fit_clarity":4,"note":"enjoyed it","next_step":"join"}
            self.assertEqual(client.put(check,headers=owner).status_code,409)
            with patch("app.time.time", return_value=now+2400):
                self.assertFalse(client.get("/api/me/bookings",headers=student).json[0]["no_show"])
            with patch("app.time.time", return_value=now+2401):
                self.assertTrue(client.get("/api/me/bookings",headers=student).json[0]["no_show"])
                self.assertEqual(client.put(path+"/reflection",headers=student,json=reflection).status_code,403)
                self.assertEqual(client.put(check,headers=student).status_code,403)
                self.assertEqual(client.put(check,headers=owner).status_code,204)
                self.assertFalse(client.get("/api/me/bookings",headers=student).json[0]["no_show"])
                self.assertIsNone(client.get(path+"/reflection",headers=student).json)
                self.assertEqual(client.put(path+"/reflection",headers=student,json={**reflection,"fit_clarity":True}).status_code,400)
                self.assertEqual(client.put(path+"/reflection",headers=student,json=reflection).status_code,204)
                self.assertEqual(client.get(path+"/reflection",headers=student).json,reflection)
                revised = {**reflection,"fit_clarity":5}
                self.assertEqual(client.put(path+"/reflection",headers=student,json=revised).status_code,204)
                self.assertEqual(client.get(path+"/reflection",headers=student).json,revised)
                self.assertEqual(len(client.get("/api/me/passport",headers=student).json),1)
                self.assertEqual(client.get(path+"/participants",headers=owner).json[0]["attended"],1)
            self.assertEqual(client.post("/api/logout",headers=student).status_code,204)
            self.assertEqual(client.get("/api/me/bookings",headers=student).status_code,401)

