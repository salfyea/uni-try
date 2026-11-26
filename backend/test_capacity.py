import tempfile
import time
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from threading import Barrier
from unittest.mock import patch

from app import app, db, digest


class CapacityTest(unittest.TestCase):
    def test_twenty_students_compete_for_five_places(self):
        with tempfile.TemporaryDirectory() as directory, patch.dict(app.config, DATABASE=str(Path(directory)/"capacity.sqlite")):
            self.check_capacity()

    def check_capacity(self):
        migration = app.test_cli_runner().invoke(args=["init-db"])
        self.assertEqual(migration.exit_code,0,migration.exception)
        with app.app_context(), db():
            for uid in range(1,21):
                db().execute("insert into users values (?,?,?)",(uid,str(uid),"unused"))
                db().execute("insert into tokens values (?,?,?)",(digest(str(uid)),uid,int(time.time())+3600))
            db().execute("insert into orgs values (1,'test',1)")
            db().execute("insert into sprints values (1,1,'demo','try','design','all')")
            db().execute("insert into sessions values (1,1,?,?,?,?,5,1)",(int(time.time())+3600,int(time.time())+7200,"hall","host"))
        barrier = Barrier(20)
        def book(uid):
            barrier.wait(timeout=10)
            return app.test_client().put("/api/sessions/1/booking",headers={"Authorization":"Bearer "+str(uid)}).status_code
        with ThreadPoolExecutor(20) as pool:
            statuses = list(pool.map(book,range(1,21)))
        self.assertEqual(sorted(statuses),[204]*5+[409]*15)
