import os
import unittest
from contextlib import contextmanager
from unittest.mock import patch
from uuid import uuid4

from app import app
import test_capacity
import test_dashboard
import test_flow
import test_trial_production


@contextmanager
def postgres_test_database(url):
    from psycopg import connect
    from psycopg.conninfo import make_conninfo
    from psycopg.sql import Identifier, SQL

    schema = uuid4().hex
    with connect(url, autocommit=True) as conn:
        conn.execute(SQL("create schema {}").format(Identifier(schema)))
        try:
            yield make_conninfo(url, options=f"-c search_path={schema}")
        finally:
            conn.execute(SQL("drop schema {} cascade").format(Identifier(schema)))


@unittest.skipUnless(os.getenv("UNITRY_TEST_POSTGRES_URL"), "set UNITRY_TEST_POSTGRES_URL for PostgreSQL")
class PostgresIntegration(unittest.TestCase):
    def setUp(self):
        url = self.enterContext(postgres_test_database(os.environ["UNITRY_TEST_POSTGRES_URL"]))
        self.enterContext(patch.dict(app.config, DATABASE_URL=url, TESTING=True))

    def test_trial_seed_attempt_privacy_and_passport(self):
        test_trial_production.TrialProduction("test_trial_lifecycle").debug()

    def test_concurrent_persona_quota(self):
        test_trial_production.TrialProduction("test_concurrent_persona_quota").debug()

    def test_booking_capacity(self):
        test_capacity.CapacityTest("test_twenty_students_compete_for_five_places").debug()

    def test_campus_flow(self):
        test_flow.CampusFlow("test_from_publication_to_reflection").debug()

    def test_dashboard_and_cancellation_mail(self):
        test_dashboard.Dashboard("test_cancel_and_permissions").debug()
