import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app


class StagingDemo(unittest.TestCase):
    def test_demo_seed_and_roster(self):
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory)/"demo.sqlite")), patch("app.send_otp") as mail:
            cli = app.test_cli_runner()
            client = app.test_client()
            self.assertEqual(cli.invoke(args=["init-db"]).exit_code,0)
            headers = []
            for name in ("owner","visitor"):
                email = name+"@mahasiswa.itb.ac.id"
                data = {"email":email,"password":"demo-password","consent_version":"v1"}
                self.assertEqual(client.post("/api/auth/register",json=data).status_code,201)
                code = mail.call_args.args[1]
                self.assertEqual(client.post("/api/auth/verify",json={"email":email,"code":code}).status_code,200)
                token = client.post("/api/auth/login",json=data).json["token"]
                headers.append({"Authorization":"Bearer "+token})
            for _ in range(2):
                self.assertEqual(cli.invoke(args=["seed-demo","owner@mahasiswa.itb.ac.id"]).exit_code,0)
            activities = client.get("/api/activities",headers=headers[1]).json
            self.assertEqual(len(activities),1)
            self.assertEqual(len(activities[0]["sessions"]),1)
            sid = activities[0]["sessions"][0]["id"]
            url = f"/api/sessions/{sid}"
            self.assertEqual(client.put(url+"/booking",headers=headers[1]).status_code,204)
            self.assertEqual(client.get("/api/me/bookings",headers=headers[1]).json[0]["session"]["remaining"],4)
            self.assertEqual(client.get(url+"/participants",headers=headers[0]).json[0]["email"],"visitor@mahasiswa.itb.ac.id")
            self.assertEqual(client.get(url+"/participants",headers=headers[1]).status_code,403)
            self.assertEqual(client.get("/dashboard/roster").status_code,200)
