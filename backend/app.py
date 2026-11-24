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


@app.route("/api/me/preferences", methods=["GET","PUT"])
@authenticated
def preferences():
    if request.method == "GET":
        result = rows("select interest,goal,available_from,available_until from preferences where user_id=?", (g.uid,))
        return jsonify(result[0] if result else None)
    data = body()
    start, end = number(data,"available_from"), number(data,"available_until")
    if start >= end:
        abort(400, "invalid availability window")
    with db():
        db().execute("insert or replace into preferences values (?,?,?,?,?)", (g.uid,string(data,"interest"),string(data,"goal"),start,end))
    return "", 204


@app.get("/api/me/recommendations")
@authenticated
def matches():
    prefs = rows("select * from preferences where user_id=?", (g.uid,))
    if not prefs:
        return jsonify([])
    pref = prefs[0]
    candidates = rows(CATALOG + """ where s.published=1 and s.starts>? and s.starts>=? and s.ends<=?
        and remaining>0 and not exists(select 1 from bookings where session_id=s.id and user_id=?) order by s.starts,s.id""",
        (time.time(),pref["available_from"],pref["available_until"],g.uid))
    for item in candidates:
        reasons = ["fits your availability"]
        if pref["interest"].casefold() in item["topic"].casefold():
            reasons.append("matches your interest")
        if pref["goal"].casefold() in (item["title"]+" "+item["activity"]).casefold():
            reasons.append("matches your goal")
        item["reasons"] = reasons
    return jsonify(sorted(candidates, key=lambda item: -len(item["reasons"])))


@app.put("/api/sessions/<int:sid>/reflection")
@authenticated
def reflect(sid):
    session = session_row(sid)
    data = body()
    note, step = string(data,"note",2000), string(data,"next_step")
    if step not in ("join","another_session","explore","undecided"):
        abort(400, "invalid next step")
    if session["ends"] > time.time() or not rows("select 1 from bookings where session_id=? and user_id=? and attended=1", (sid,g.uid)):
        abort(403, "reflection requires confirmed attendance and a finished session")
    with db():
        db().execute("insert or replace into reflections values (?,?,?,?)", (sid,g.uid,note,step))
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


def rows(query, args=()):
    return [dict(row) for row in db().execute(query, args)]


def owned(org):
    if not db().execute("select 1 from orgs where id=? and owner=?", (org, g.uid)).fetchone():
        abort(403, "club access required")


def number(data, key):
    value = data.get(key)
    if type(value) is not int or not 0 < value < 2**53:
        abort(400, f"invalid {key}")
    return value


def sprint_fields(data):
    return [string(data, k, 2000 if k == "activity" else 200) for k in ("title", "activity", "topic", "level")]


@app.route("/api/orgs/<int:org>/sprints", methods=["GET", "POST"])
@authenticated
def club_sprints(org):
    owned(org)
    if request.method == "GET":
        return jsonify(rows("select * from sprints where org_id=?", (org,)))
    data = body()
    fields = sprint_fields(data)
    with db():
        result = db().execute("insert into sprints(org_id,title,activity,topic,level) values (?,?,?,?,?)", [org,*fields])
    return {"id": result.lastrowid}, 201


def owner_of_sprint(sprint):
    row = db().execute("select org_id from sprints where id=?", (sprint,)).fetchone()
    if not row:
        abort(404)
    owned(row["org_id"])


@app.put("/api/sprints/<int:sprint>")
@authenticated
def edit_sprint(sprint):
    owner_of_sprint(sprint)
    with db():
        db().execute("update sprints set title=?, activity=?, topic=?, level=? where id=?", [*sprint_fields(body()), sprint])
    return "", 204


def session_fields(data):
    starts, ends, capacity = [number(data, k) for k in ("starts", "ends", "capacity")]
    if not time.time() < starts < ends:
        abort(400, "choose a future start and a later end")
    return starts, ends, string(data, "location"), string(data, "facilitator"), capacity


@app.put("/api/sessions/<int:sid>")
@authenticated
def edit_session(sid):
    owned(session_row(sid)["org_id"])
    with db():
        updated = db().execute("update sessions set starts=?, ends=?, location=?, facilitator=?, capacity=? where id=? and published=0",
                               (*session_fields(body()), sid))
        if not updated.rowcount:
            abort(409, "only draft sessions can be edited")
    return "", 204


@app.route("/api/sprints/<int:sprint>/sessions", methods=["GET","POST"])
@authenticated
def club_sessions(sprint):
    owner_of_sprint(sprint)
    if request.method == "GET":
        return jsonify(rows("select * from sessions where sprint_id=? order by starts", (sprint,)))
    with db():
        result = db().execute("insert into sessions(sprint_id,starts,ends,location,facilitator,capacity) values (?,?,?,?,?,?)",
                              (sprint, *session_fields(body())))
    return {"id": result.lastrowid}, 201


def session_row(sid):
    row = db().execute("select sessions.*,sprints.org_id from sessions join sprints on sprints.id=sessions.sprint_id where sessions.id=?", (sid,)).fetchone()
    if not row:
        abort(404)
    return row


@app.post("/api/sessions/<int:sid>/publish")
@authenticated
def publish(sid):
    session = session_row(sid)
    owned(session["org_id"])
    if session["starts"] <= time.time():
        abort(409, "session already started")
    with db():
        db().execute("update sessions set published=1 where id=?", (sid,))
    return "", 204


CATALOG = """select s.*, p.title,p.activity,p.topic,p.level,p.org_id,o.name as organization,
s.capacity-(select count(*) from bookings b where b.session_id=s.id) as remaining
from sessions s join sprints p on p.id=s.sprint_id join orgs o on o.id=p.org_id"""


@app.get("/api/sessions")
def discovery():
    filters = ["s.published=1", "s.starts>?"]
    args = [time.time()]
    for key in ("topic","level"):
        if request.args.get(key):
            filters.append(f"p.{key}=? collate nocase")
            args.append(request.args[key])
    if request.args.get("q"):
        filters.append("instr(lower(p.title || ' ' || p.activity), lower(?))>0")
        args.append(request.args["q"])
    return jsonify(rows(CATALOG + " where " + " and ".join(filters) + " order by s.starts,s.id", args))


@app.get("/api/sessions/<int:sid>")
def detail(sid):
    result = rows(CATALOG + " where s.published=1 and s.id=?", (sid,))
    if not result:
        abort(404)
    return result[0]


@app.route("/api/sessions/<int:sid>/booking", methods=["PUT","DELETE"])
@authenticated
def book(sid):
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        if not session["published"]:
            abort(404)
        if session["starts"] <= time.time():
            abort(409, "booking closed")
        args = (sid, g.uid)
        if request.method == "DELETE":
            db().execute("delete from bookings where session_id=? and user_id=?", args)
        elif not db().execute("select 1 from bookings where session_id=? and user_id=?", args).fetchone():
            used = db().execute("select count(*) from bookings where session_id=?", (sid,)).fetchone()[0]
            if used >= session["capacity"]:
                abort(409, "session full")
            db().execute("insert into bookings(session_id,user_id) values (?,?)", args)
    return "", 204


@app.get("/api/me/bookings")
@authenticated
def my_bookings():
    return jsonify(rows(CATALOG + " join bookings mine on mine.session_id=s.id where mine.user_id=? order by s.starts", (g.uid,)))


@app.get("/api/sessions/<int:sid>/participants")
@authenticated
def participants(sid):
    owned(session_row(sid)["org_id"])
    return jsonify(rows("select user_id,email,attended from bookings join users on users.id=user_id where session_id=?", (sid,)))


@app.put("/api/sessions/<int:sid>/participants/<int:uid>/attendance")
@authenticated
def attendance(sid, uid):
    session = session_row(sid)
    owned(session["org_id"])
    if session["starts"] > time.time():
        abort(409, "session has not started")
    with db():
        result = db().execute("update bookings set attended=1 where session_id=? and user_id=?", (sid,uid))
        if not result.rowcount:
            abort(404, "participant not registered")
    return "", 204



