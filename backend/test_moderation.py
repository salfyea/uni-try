import json
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app, db, digest


class ProviderModeration(unittest.TestCase):
    def test_hidden_provider_blocks_new_booking_but_keeps_existing_ticket(self):
        with tempfile.TemporaryDirectory() as directory, patch.dict(
            app.config, DATABASE=str(Path(directory) / "moderation.sqlite"), DATABASE_URL=None,
        ):
            cli = app.test_cli_runner()
            self.assertEqual(cli.invoke(args=["init-db"]).exit_code, 0)
            now = int(time.time())
            with app.app_context(), db() as conn:
                conn.execute("insert into users values (1,'owner@mahasiswa.itb.ac.id',''),(2,'student','')")
                conn.execute("insert into tokens values (?,?,?)", (digest("student"), 2, now+3600))
            self.assertEqual(cli.invoke(args=["add-org","--pending","Club","owner@mahasiswa.itb.ac.id"]).exit_code, 0)
            with app.app_context(), db() as conn:
                conn.execute("insert into sprints values (1,1,'Studio','Latihan','desain','all')")
                conn.execute("insert into sessions values (1,1,?,?,'Lab','Tim',2,1)", (now+600, now+1800))
                conn.execute("insert into preferences values (2,'desain','studio',?,?)", (now, now+3600))
            client = app.test_client()
            headers = {"Authorization":"Bearer student"}
            booking = "/api/sessions/1/booking"
            for path in ("/api/sessions","/api/activities","/api/me/recommendations"):
                self.assertEqual(client.get(path, headers=headers).json, [])
            for path in ("/api/providers/1","/api/activities/1","/api/sessions/1"):
                self.assertEqual(client.get(path, headers=headers).status_code, 404)
            self.assertEqual(client.put(booking, headers=headers).status_code, 404)
            self.assertEqual(cli.invoke(args=["moderate-provider","1","verified"]).exit_code, 0)
            self.assertEqual(len(client.get("/api/me/recommendations",headers=headers).json), 1)
            self.assertEqual(client.put(booking,headers=headers).status_code, 204)
            report = client.post("/api/reports",headers=headers,json={"activity_id":1,"reason":"Confirm the schedule"})
            self.assertEqual(report.status_code, 201)
            self.assertEqual(len(json.loads(cli.invoke(args=["list-activity-reports"]).output)), 1)
            self.assertEqual(cli.invoke(args=["review-activity-reports","1"]).exit_code, 0)
            self.assertEqual(json.loads(cli.invoke(args=["list-activity-reports"]).output), [])
            self.assertEqual(cli.invoke(args=["moderate-provider","1","hidden"]).exit_code, 0)
            self.assertEqual(client.get("/api/activities",headers=headers).json, [])
            self.assertEqual(len(client.get("/api/me/bookings",headers=headers).json), 1)
            self.assertEqual(client.delete(booking,headers=headers).status_code, 204)
            self.assertEqual(client.put(booking,headers=headers).status_code, 404)
