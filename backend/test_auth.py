import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app


class VerificationFlow(unittest.TestCase):
    def test_api_responses_allow_cross_origin_calls(self):
        client = app.test_client()
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory)/"test.sqlite")):
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code,0)
            response = client.get("/api/sessions")
            self.assertEqual(response.headers["Access-Control-Allow-Origin"],"*")
            self.assertIn("Authorization",response.headers["Access-Control-Allow-Headers"])
            self.assertNotIn("Access-Control-Allow-Origin",client.get("/dashboard").headers)

    def test_accepted_email_domains(self):
        client = app.test_client()
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory)/"test.sqlite")), patch("app.send_otp"):
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code,0)
            def register(email):
                return client.post("/api/auth/register",json={"email":email,"password":"student-password","consent_version":"v1"}).status_code
            self.assertEqual(register("Student@UI.ac.id"),201)
            self.assertEqual(register("student@mahasiswa.itb.ac.id"),201)
            for email in ("student@gmail.com","student@ui.ac.id.example.com","student@notui.ac.id"):
                self.assertEqual(register(email),400,email)

    def test_resend_expiry_and_token_revocation(self):
        client = app.test_client()
        credentials = {"email":"student@mahasiswa.itb.ac.id","password":"student-password"}
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory)/"test.sqlite")), patch("app.send_otp") as mail, patch("app.time.time",return_value=1000) as clock:
            self.assertEqual(app.test_cli_runner().invoke(args=["init-db"]).exit_code,0)
            self.assertEqual(client.post("/api/auth/register",json={**credentials,"consent_version":"v1"}).status_code,201)
            first = mail.call_args.args[1]
            self.assertEqual(client.post("/api/auth/login",json=credentials).status_code,403)
            email = {"email":credentials["email"]}
            self.assertEqual(client.post("/api/auth/resend-otp",json=email).status_code,429)
            clock.return_value = 1061
            client.post("/api/auth/resend-otp",json=email)
            second = mail.call_args.args[1]
            if first != second:
                self.assertEqual(client.post("/api/auth/verify",json={**email,"code":first}).status_code,400)
            clock.return_value = 1662
            self.assertEqual(client.post("/api/auth/verify",json={**email,"code":second}).status_code,400)
            client.post("/api/auth/resend-otp",json=email)
            code = mail.call_args.args[1]
            result = client.post("/api/auth/verify",json={**email,"code":code})
            token = {"Authorization":"Bearer "+result.json["token"]}
            self.assertIsNone(client.get("/api/me/profile",headers=token).json)
            self.assertEqual(client.post("/api/auth/verify",json={**email,"code":code}).status_code,400)
            self.assertEqual(client.post("/api/auth/logout",headers=token).status_code,204)
            self.assertEqual(client.get("/api/me/profile",headers=token).status_code,401)
