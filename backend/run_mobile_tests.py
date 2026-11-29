"""Run Flutter tests with a seeded, disposable Flask server on loopback."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from threading import Thread
from unittest.mock import patch

from werkzeug.serving import make_server

from app import app, db, digest


def main():
    with TemporaryDirectory() as directory, patch.dict(os.environ, VERCEL="", LLM_API_KEY="", GEMINI_API_KEY=""), patch.dict(
        app.config, DATABASE_URL=None, DATABASE=str(Path(directory) / "trial.db")
    ):
        cli = app.test_cli_runner()
        for command in ("init-db", "seed-trial-lessons"):
            result = cli.invoke(args=[command])
            if result.exit_code:
                raise RuntimeError(result.output) from result.exception
        with app.app_context(), db() as conn:
            conn.execute("insert into users(id,email,password) values (1,'trial@example.org','x')")
            conn.execute("insert into tokens values (?,?,?)", (digest("student"), 1, 9999999999))
        with make_server("127.0.0.1", 0, app, threaded=True) as server:
            thread = Thread(target=server.serve_forever)
            thread.start()
            try:
                return subprocess.run(
                    [shutil.which("flutter") or "flutter", "test", "--no-pub", *sys.argv[1:]],
                    cwd=Path(__file__).resolve().parents[1] / "mobile",
                    env=dict(os.environ, UNITRY_TRIAL_TEST_PORT=str(server.server_port)),
                ).returncode
            finally:
                server.shutdown()
                thread.join()


if __name__ == "__main__":
    sys.exit(main())
