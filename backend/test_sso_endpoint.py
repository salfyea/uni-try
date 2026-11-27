import tempfile
import unittest
from pathlib import Path
from urllib.parse import parse_qs, urlsplit
from unittest.mock import patch

from app import app


class TestSsoEndpoints(unittest.TestCase):
    def test_sso_init_redirects_to_itb_microsoft(self):
        client = app.test_client()
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory) / "test.sqlite")):
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)
            res = client.get("/api/auth/sso/itb?next=/dashboard")
            self.assertEqual(res.status_code, 302)
            location = res.headers["Location"]
            self.assertTrue(location.startswith("https://login.microsoftonline.com/db6e1183-4c65-405c-82ce-7cd53fa6e9dc/oauth2/v2.0/authorize"))
            self.assertIn("code_challenge", location)
            self.assertIn("342255f4-de01-47f5-bddc-b9e5fa9790d6", location)

    def test_sso_init_supports_cas_mode(self):
        client = app.test_client()
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory) / "test.sqlite")):
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)
            res = client.get("/api/auth/sso/itb?mode=cas&next=/dashboard")
            self.assertEqual(res.status_code, 302)
            location = res.headers["Location"]
            self.assertTrue(location.startswith("https://login.itb.ac.id/cas/login?service="))

    def test_sso_callback_creates_user_and_token(self):
        client = app.test_client()
        fake_identity = {
            "email": "13521099@mahasiswa.itb.ac.id",
            "name": "Budi Santoso",
            "nim": "13521099",
            "prodi": "Teknik Informatika",
            "is_student": True,
            "is_staff": False,
            "is_itb": True,
        }

        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory) / "test.sqlite")), patch("app.exchange_itb_microsoft_code", return_value=fake_identity):
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)

            for media_type in ("application/json", "text/html"):
                destination = "/app/" if media_type == "text/html" else "/dashboard"
                start = client.get("/api/auth/sso/itb", query_string={"next": destination})
                state = parse_qs(urlsplit(start.location).query)["state"][0]
                callback = "/api/auth/sso/itb/callback"
                self.assertEqual(client.get(callback, query_string={"code": "test-code", "state": "wrong"}).status_code, 400)
                result = client.get(callback, query_string={"code": "test-code", "state": state},
                                    headers={"Accept": media_type})
                self.assertEqual(result.status_code, 200)
                self.assertEqual(result.headers["Cache-Control"], "no-store")
                if media_type == "application/json":
                    self.assertEqual(result.json["user"]["email"], fake_identity["email"])
                    auth_header = {"Authorization": "Bearer " + result.json["token"]}
                    self.assertEqual(client.get("/api/me/orgs", headers=auth_header).status_code, 200)
                else:
                    self.assertIn("Budi Santoso", result.text)
                    self.assertIn('#/home?token=', result.text)
                self.assertEqual(client.get(callback, query_string={"code":"test-code","state":state}).status_code, 400)

    def test_sso_verify_endpoint(self):
        client = app.test_client()
        fake_identity = {
            "email": "18221050@mahasiswa.itb.ac.id",
            "name": "Aisyah Putri",
            "nim": "18221050",
            "prodi": "Sistem dan Teknologi Informasi",
            "is_student": True,
            "is_staff": False,
            "is_itb": True,
        }

        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory) / "test.sqlite")), patch("app.validate_itb_cas_ticket", return_value=fake_identity):
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)

            res = client.post(
                "/api/auth/sso/itb/verify",
                json={"ticket": "ST-99999", "service": "http://localhost/api/auth/sso/itb/callback"},
            )
            self.assertEqual(res.status_code, 200)
            self.assertIn("token", res.json)
            self.assertEqual(res.json["user"]["email"], "18221050@mahasiswa.itb.ac.id")

    def test_demo_login_is_unavailable(self):
        client = app.test_client()
        self.assertEqual(client.post("/api/auth/sso/itb/mock",json={}).status_code, 405)
        self.assertEqual(client.get("/api/auth/sso/itb/callback?code=DEMO").status_code, 400)

    def test_init_rejects_external_redirect(self):
        client = app.test_client()
        self.assertEqual(client.get("/api/auth/sso/itb",query_string={"next":"//other.example"}).status_code, 400)
