import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app, db, digest


class Dashboard(unittest.TestCase):
    def test_cancel_and_permissions(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(app.config,DATABASE=str(Path(tmp)/"dash.db")):
            cli=app.test_cli_runner()
            self.assertEqual(cli.invoke(args=["init-db"]).exit_code,0)
            with app.app_context(), db() as conn:
                conn.execute("insert into users values (1,'owner',''),(2,'student',''),(3,'facilitator','')")
                conn.execute("insert into orgs values(1,'club',1)")
                conn.execute("insert into provider_members values(1,3,'facilitator')")
                conn.execute("insert into sprints values(1,1,'title','activity','topic','all')")
                now=int(time.time())
                conn.execute("insert into sessions values(1,1,?,?,'lab','kai',2,1)",(now+300,now+600))
                conn.execute("insert into bookings values(1,2,0)")
                for uid in range(1,4):
                    conn.execute("insert into tokens values(?,?,?)",(digest(str(uid)),uid,now+3600))
            client=app.test_client()
            owner,student,facilitator=({"Authorization":"Bearer "+str(i)} for i in range(1,4))
            url="/api/sessions/1"
            self.assertEqual(client.get("/api/health").json,{"status":"ok"})
            self.assertEqual(client.get("/dashboard").status_code,200)
            with client.get("/assets/dashboard.js") as asset:
                self.assertEqual(asset.status_code,200)
            self.assertEqual(client.get(url+"/participants",headers=facilitator).status_code,200)
            self.assertEqual(client.get("/api/sprints/1/results",headers=owner).json["booked"],1)
            self.assertEqual(client.post(url+"/cancel",headers=facilitator,json={"reason":"rain"}).status_code,403)
            self.assertEqual(client.post(url+"/cancel",headers=owner,json={"reason":"rain"}).status_code,204)
            self.assertEqual(client.post(url+"/publish",headers=owner).status_code,409)
            self.assertEqual(client.get("/api/me/bookings",headers=student).json[0]["session"]["cancel_reason"],"rain")
            self.assertEqual(len(client.get("/api/me/notifications",headers=student).json),1)
            self.assertEqual(client.get("/api/activities",headers=student).json,[])
            route = "/api/internal/cancellation-mail"
            headers = {"Authorization": "Bearer scheduler-secret"}
            with patch.dict("os.environ", CRON_SECRET="scheduler-secret"), patch("app.send_email") as send:
                self.assertEqual(client.get(route).status_code,401)
                self.assertEqual(client.get(route,headers=headers).json,{"sent":1})
                self.assertEqual(client.get(route,headers=headers).json,{"sent":0})
                self.assertEqual(cli.invoke(args=["send-pending-mail"]).exit_code,0)
                self.assertEqual(send.call_count,1)
