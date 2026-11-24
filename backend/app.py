import hashlib
import os
import secrets
import sqlite3
import time
from functools import wraps
from pathlib import Path

import click
from flask import Flask, abort, g, jsonify, request
from werkzeug.exceptions import HTTPException
from werkzeug.security import check_password_hash, generate_password_hash

app = Flask(__name__)
app.config.update(DATABASE=os.getenv("CLUBSPRINT_DB", str(Path(__file__).with_name("club.sqlite"))), MAX_CONTENT_LENGTH=32768)


def db():
    if "db" not in g:
        g.db = sqlite3.connect(app.config["DATABASE"], timeout=10)
        g.db.row_factory = sqlite3.Row
        g.db.execute("pragma foreign_keys=on")
    return g.db


@app.teardown_appcontext
def close_db(error):
    if "db" in g:
        g.db.close()


@app.cli.command("init-db")
def init_db():
    db().executescript(Path(__file__).with_name("schema.sql").read_text())


@app.errorhandler(HTTPException)
def error_response(error):
    return jsonify(error=error.description), error.code


def body():
    data = request.get_json()
    if not isinstance(data, dict):
        abort(400, "expected a json object")
    return data


def string(data, key, limit=200):
    value = data.get(key)
    if not isinstance(value, str) or not value.strip() or len(value) > limit:
        abort(400, f"invalid {key}")
    return value.strip()


def digest(token):
    return hashlib.sha256(token.encode()).hexdigest()


def authenticated(fn):
    @wraps(fn)
    def wrapped(*args, **kwargs):
        token = request.headers.get("Authorization", "").removeprefix("Bearer ")
        user = db().execute("select user_id from tokens where hash=? and expires>?", (digest(token), time.time())).fetchone()
        if not user:
            abort(401, "sign in first")
        g.uid = user["user_id"]
        return fn(*args, **kwargs)
    return wrapped


@app.get("/api/health")
def health():
    return {"status": "ok"}


@app.post("/api/register")
def register():
    data = body()
    email = string(data, "email").lower()
    password = data.get("password")
    if "@" not in email or not isinstance(password, str) or not 10 <= len(password) <= 256:
        abort(400, "provide an email and a password of 10 to 256 characters")
    try:
        with db():
            cursor = db().execute("insert into users(email,password) values (?,?)", (email, generate_password_hash(password)))
    except sqlite3.IntegrityError:
        abort(409, "email already registered")
    return {"id": cursor.lastrowid}, 201


@app.post("/api/login")
def login():
    data = body()
    user = db().execute("select * from users where email=?", (string(data, "email").lower(),)).fetchone()
    password = data.get("password")
    if not user or not isinstance(password, str) or not check_password_hash(user["password"], password):
        abort(401, "invalid credentials")
    token = secrets.token_urlsafe(32)
    with db():
        db().execute("insert into tokens values (?,?,?)", (digest(token), user["id"], int(time.time()) + 604800))
    return {"token": token, "user_id": user["id"]}


@app.post("/api/logout")
@authenticated
def logout():
    with db():
        db().execute("delete from tokens where hash=?", (digest(request.headers["Authorization"].removeprefix("Bearer ")),))
    return "", 204


@app.cli.command("add-org")
@click.argument("name")
@click.argument("organizer_email")
def add_org(name, organizer_email):
    user = db().execute("select id from users where email=?", (organizer_email.strip().lower(),)).fetchone()
    if not user:
        raise click.ClickException("register this user first")
    with db():
        org = db().execute("insert into orgs(name,owner) values (?,?)", (name, user["id"]))
    click.echo(org.lastrowid)


@app.get("/api/me/orgs")
@authenticated
def my_orgs():
    return jsonify([dict(r) for r in db().execute("select id,name from orgs where owner=?", (g.uid,))])

