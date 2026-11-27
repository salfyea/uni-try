import tempfile
import unittest
from pathlib import Path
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

            # Test JSON callback
            res = client.get(
                "/api/auth/sso/itb/callback?code=MOCK_CODE&next=/dashboard",
                headers={"Accept": "application/json"},
            )
            self.assertEqual(res.status_code, 200)
            self.assertIn("token", res.json)
            self.assertEqual(res.json["user"]["email"], "13521099@mahasiswa.itb.ac.id")

            token = res.json["token"]
            auth_header = {"Authorization": f"Bearer {token}"}

            # Periksa apakah token dapat mengakses endpoint terproteksi
            me_res = client.get("/api/me/orgs", headers=auth_header)
            self.assertEqual(me_res.status_code, 200)

            # Test HTML callback (browser login)
            html_res = client.get(
                "/api/auth/sso/itb/callback?code=MOCK_CODE&next=/dashboard",
                headers={"Accept": "text/html"},
            )
            self.assertEqual(html_res.status_code, 200)
            self.assertIn("SSO ITB", html_res.text)
            self.assertIn("Budi Santoso", html_res.text)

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
                json={"ticket": "ST-99999", "service": "http://localhost:8000/api/auth/sso/itb/callback"},
            )
            self.assertEqual(res.status_code, 200)
            self.assertIn("token", res.json)
            self.assertEqual(res.json["user"]["email"], "18221050@mahasiswa.itb.ac.id")

    def test_sso_mock_endpoint(self):
        client = app.test_client()
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory) / "test.sqlite")):
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code, 0)

            res = client.post(
                "/api/auth/sso/itb/mock",
                json={"email": "13521000@mahasiswa.itb.ac.id", "name": "Test Student"},
            )
            self.assertEqual(res.status_code, 200)
            self.assertIn("token", res.json)
            self.assertEqual(res.json["user"]["email"], "13521000@mahasiswa.itb.ac.id")


if __name__ == "__main__":
    unittest.main()
