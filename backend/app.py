import hashlib
import hmac
import segno
import json
import os
import secrets
import re
import smtplib
import ssl
from email.message import EmailMessage
import sqlite3
import time
from datetime import datetime, timezone
from functools import wraps
from pathlib import Path

import click
from flask import Flask, abort, g, jsonify, request, render_template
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
    conn = db()
    if any(row["name"] == "capacity" and row["notnull"] for row in conn.execute("pragma table_info(sessions)")):
        conn.execute("pragma foreign_keys=off")
        try:
            with conn:
                conn.execute("begin immediate")
                schema = conn.execute("select sql from sqlite_master where name='sessions'").fetchone()[0]
                conn.execute(schema.replace("sessions(", "sessions_new(", 1).replace("capacity integer not null", "capacity integer"))
                conn.execute("insert into sessions_new select * from sessions")
                conn.execute("drop table sessions")
                conn.execute("alter table sessions_new rename to sessions")
                if conn.execute("pragma foreign_key_check").fetchone():
                    raise ValueError("invalid session references")
        finally:
            conn.execute("pragma foreign_keys=on")
    db().executescript(Path(__file__).with_name("schema.sql").read_text())
    if "fit_clarity" not in {row["name"] for row in db().execute("pragma table_info(reflections)")}:
        db().execute("alter table reflections add column fit_clarity integer")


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


def send_otp(email, code):
    message = EmailMessage()
    message["To"] = email
    message["Subject"] = "Kode verifikasi UniTRY"
    message.set_content(f"Kode verifikasi kamu {code}. Berlaku 10 menit.")
    try:
        message["From"] = os.environ["SMTP_FROM"]
        with smtplib.SMTP(os.environ["SMTP_HOST"], int(os.getenv("SMTP_PORT", "587")), timeout=8) as smtp:
            smtp.starttls(context=ssl.create_default_context())
            smtp.login(os.environ["SMTP_USER"], os.environ["SMTP_PASSWORD"])
            smtp.send_message(message)
    except (KeyError, ValueError, OSError, smtplib.SMTPException):
        abort(503, "Email belum bisa dikirim. Coba lagi nanti.")


def issue_code(uid, email):
    now = int(time.time())
    previous = db().execute("select sent from verification where user_id=?", (uid,)).fetchone()
    if previous and now - previous["sent"] < 60:
        response = jsonify(error="Tunggu sebelum meminta kode berikutnya.")
        response.status_code = 429
        response.headers["Retry-After"] = str(60 - (now - previous["sent"]))
        abort(response)
    code = f"{secrets.randbelow(1000000):06d}"
    db().execute("insert or replace into verification values (?,?,?,0)", (uid,generate_password_hash(code),now))
    send_otp(email, code)


def student_email(data):
    email = string(data, "email").lower()
    if not re.fullmatch(r"[a-z0-9._%+-]+@mahasiswa[.]itb[.]ac[.]id", email):
        abort(400, "Gunakan email mahasiswa ITB.")
    return email


@app.post("/api/auth/register")
@app.post("/api/register")
def register():
    data = body()
    email = student_email(data)
    password = data.get("password")
    version = string(data, "consent_version")
    if not isinstance(password, str) or not 8 <= len(password) <= 256:
        abort(400, "Kata sandi harus 8 sampai 256 karakter.")
    with db():
        try:
            uid = db().execute("insert into users(email,password) values (?,?)", (email,generate_password_hash(password))).lastrowid
        except sqlite3.IntegrityError:
            abort(409, "Email sudah terdaftar.")
        db().execute("insert into consent values (?,?,?,0)", (uid,version,int(time.time())))
        issue_code(uid,email)
    return {"id":uid,"email":email}, 201


@app.post("/api/auth/resend-otp")
def resend():
    email = student_email(body())
    with db():
        db().execute("begin immediate")
        row = db().execute("select users.id from users join consent on consent.user_id=users.id where email=? and verified=0", (email,)).fetchone()
        if row:
            issue_code(row["id"],email)
    return "", 202


def signed_in(uid, email):
    if db().execute("select 1 from withdrawals where user_id=?", (uid,)).fetchone():
        abort(403, "Persetujuan akun sudah ditarik.")
    token = secrets.token_urlsafe(32)
    db().execute("insert into tokens values (?,?,?)", (digest(token),uid,int(time.time())+604800))
    return {"token":token,"user":{"id":uid,"email":email},"user_id":uid}


@app.post("/api/auth/verify")
def verify():
    data = body()
    email = student_email(data)
    code = string(data,"code",6)
    with db():
        db().execute("begin immediate")
        row = db().execute("select v.* from verification v join users u on u.id=v.user_id where u.email=?", (email,)).fetchone()
        if row and time.time() < row["sent"]+600 and row["attempts"] < 5:
            uid = row["user_id"]
            if check_password_hash(row["hash"],code):
                db().execute("delete from verification where user_id=?", (uid,))
                db().execute("update consent set verified=1 where user_id=?", (uid,))
                return signed_in(uid,email)
            db().execute("update verification set attempts=attempts+1 where user_id=?", (uid,))
    abort(400,"Kode salah atau kedaluwarsa.")


@app.post("/api/auth/login")
@app.post("/api/login")
def login():
    data = body()
    email = student_email(data)
    user = db().execute("select u.*, c.verified from users u left join consent c on c.user_id=u.id where email=?", (email,)).fetchone()
    password = data.get("password")
    if not user or not isinstance(password,str) or not check_password_hash(user["password"],password):
        abort(400,"Email atau kata sandi salah.")
    if not user["verified"]:
        abort(403,"Akun belum terverifikasi.")
    with db():
        db().execute("begin immediate")
        return signed_in(user["id"],email)


@app.post("/api/auth/logout")
@app.post("/api/logout")
@authenticated
def logout():
    with db():
        db().execute("delete from tokens where hash=?", (digest(request.headers["Authorization"].removeprefix("Bearer ")),))
    return "", 204


@app.delete("/api/me/consent")
@authenticated
def withdraw():
    with db():
        db().execute("insert or replace into withdrawals values (?,?)",(g.uid,int(time.time())))
        db().execute("delete from tokens where user_id=?",(g.uid,))
    return "", 204


def erase_account(uid):
    conn = db()
    conn.execute("""insert into anonymous_attendance(session_id,total)
        select session_id,1 from bookings where user_id=? and attended=1
        on conflict(session_id) do update set total=total+1""",(uid,))
    if conn.execute("select 1 from orgs where owner=?", (uid,)).fetchone():
        # Keep the provider and its sessions accessible to its students.
        placeholder = conn.execute("insert into users(email,password) values (?, '')",
                                   (secrets.token_hex(24)+"@deleted.invalid",)).lastrowid
        conn.execute("update orgs set owner=? where owner=?",(placeholder,uid))
    for table in ("reflections","attendance_times","bookings","preferences","profiles","activity_events",
                  "reports","notifications","verification","deletion_codes","withdrawals","tokens","consent"):
        conn.execute(f"delete from {table} where user_id=?", (uid,))
    if conn.execute("select 1 from sqlite_master where type='table' and name='qr_attempts'").fetchone():
        conn.execute("delete from qr_attempts where user_id=?", (uid,))
    conn.execute("delete from users where id=?", (uid,))


@app.delete("/api/me/account")
@authenticated
def delete_account():
    password = body().get("password")
    with db():
        db().execute("begin immediate")
        row = db().execute("select password from users where id=?", (g.uid,)).fetchone()
        if not row or not isinstance(password,str) or not check_password_hash(row["password"],password):
            abort(401, "Kata sandi salah.")
        erase_account(g.uid)
    return "", 204


@app.post("/api/auth/deletion-otp")
@app.post("/api/auth/delete-account")
def recover_deletion():
    data = body()
    email = student_email(data)
    password = data.get("password")
    with db():
        db().execute("begin immediate")
        user = db().execute("select * from users where email=?", (email,)).fetchone()
        if not user or not isinstance(password,str) or not check_password_hash(user["password"],password):
            abort(400, "Kredensial salah.")
        uid, now = user["id"], int(time.time())
        saved = db().execute("select * from deletion_codes where user_id=?", (uid,)).fetchone()
        if request.path.endswith("/deletion-otp"):
            if saved and now-saved["sent"] < 60:
                return {"error":"Tunggu sebelum meminta kode berikutnya."},429,{"Retry-After":str(60-now+saved["sent"])}
            code = f"{secrets.randbelow(1000000):06d}"
            db().execute("insert or replace into deletion_codes values (?,?,?,0)",(uid,generate_password_hash(code),now))
            send_otp(email,code)
            return "",202
        if saved and now < saved["sent"]+600:
            if saved["attempts"] >= 5:
                abort(429, "Minta kode penghapusan baru.")
            if check_password_hash(saved["hash"],string(data,"code",6)):
                erase_account(uid)
                return "",204
            db().execute("update deletion_codes set attempts=attempts+1 where user_id=?",(uid,))
    abort(400, "Kode penghapusan salah atau kedaluwarsa.")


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
    stored = rows("select payload from profiles where user_id=?", (g.uid,))
    if stored:
        return jsonify(profile_matches(json.loads(stored[0]["payload"])))
    prefs = rows("select * from preferences where user_id=?", (g.uid,))
    if not prefs:
        return jsonify([])
    pref = prefs[0]
    candidates = rows(CATALOG + """ where s.published=1 and s.starts>? and s.starts>=? and s.ends<=?
        and (remaining is null or remaining>0) and not exists(select 1 from bookings where session_id=s.id and user_id=?) order by s.starts,s.id""",
        (time.time(),pref["available_from"],pref["available_until"],g.uid))
    for item in candidates:
        reasons = ["fits your availability"]
        if pref["interest"].casefold() in item["topic"].casefold():
            reasons.append("matches your interest")
        if pref["goal"].casefold() in (item["title"]+" "+item["activity"]).casefold():
            reasons.append("matches your goal")
        item["reasons"] = reasons
    return jsonify(sorted(candidates, key=lambda item: -len(item["reasons"])))


@app.route("/api/sessions/<int:sid>/reflection", methods=["GET", "PUT"])
@authenticated
def reflect(sid):
    session = session_row(sid)
    booking = (sid, g.uid)
    if session["ends"] > time.time() or not rows("select 1 from bookings where session_id=? and user_id=? and attended=1", booking):
        abort(403, "Refleksi tersedia setelah hadir dan sesi selesai.")
    if request.method == "GET":
        saved = rows("select fit_clarity,note,next_step from reflections where session_id=? and user_id=?", booking)
        return jsonify(saved[0] if saved else None)
    data = body()
    note, step, clarity = data.get("note", ""), data.get("next_step"), data.get("fit_clarity")
    meetup = rows("select 1 from activity_details where activity_id=? and kind='meetup'", (session["sprint_id"],))
    if meetup and clarity is not None or not meetup and (type(clarity) is not int or not 1 <= clarity <= 5):
        abort(400, "Nilai kecocokan tidak sesuai jenis kegiatan.")
    steps = ("join","another_session","explore","undecided")
    if meetup:
        steps += ("come_again",)
    if not isinstance(note, str) or len(note)>2000 or step not in steps:
        abort(400, "Isi refleksi tidak valid.")
    with db():
        db().execute("insert or replace into reflections(session_id,user_id,note,next_step,fit_clarity) values (?,?,?,?,?)",
                     (*booking,note.strip(),step,clarity))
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


def session_fields(data, sprint):
    starts, ends = number(data, "starts"), number(data, "ends")
    unlimited = "capacity" in data and data["capacity"] is None and rows(
        "select 1 from activity_details where activity_id=? and kind='meetup'", (sprint,))
    capacity = None if unlimited else number(data, "capacity")
    if not time.time() < starts < ends:
        abort(400, "choose a future start and a later end")
    return starts, ends, string(data, "location"), string(data, "facilitator"), capacity


@app.put("/api/sessions/<int:sid>")
@authenticated
def edit_session(sid):
    owned(session_row(sid)["org_id"])
    with db():
        updated = db().execute("update sessions set starts=?, ends=?, location=?, facilitator=?, capacity=? where id=? and published=0",
                               (*session_fields(body(), session_row(sid)["sprint_id"]), sid))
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
                              (sprint, *session_fields(body(), sprint)))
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
            abort(409, "booking ditutup")
        args = (sid, g.uid)
        if request.method == "DELETE":
            if rows("select 1 from bookings where session_id=? and user_id=? and attended=1",args):
                abort(409,"Kehadiran sudah tercatat.")
            db().execute("delete from bookings where session_id=? and user_id=?", args)
        elif not db().execute("select 1 from bookings where session_id=? and user_id=?", args).fetchone():
            used = db().execute("select count(*) from bookings where session_id=?", (sid,)).fetchone()[0]
            if session["capacity"] is not None and used >= session["capacity"]:
                abort(409, "sesi penuh")
            db().execute("insert into bookings(session_id,user_id) values (?,?)", args)
    return "", 204


@app.get("/api/me/bookings")
@authenticated
def my_bookings():
    booked = rows(CATALOG + " join bookings mine on mine.session_id=s.id where mine.user_id=? order by s.starts", (g.uid,))
    result = []
    for item in booked:
        activity = activity_json(item["sprint_id"])
        activity.pop("sessions")
        at = rows("select at from attendance_times where session_id=? and user_id=?", (item["id"],g.uid))
        reflected = rows("select 1 from reflections where session_id=? and user_id=?", (item["id"],g.uid))
        result.append(dict(session=session_json(item),activity=activity,status="booked",attended_at=iso(at[0]["at"]) if at else None,reflection_done=bool(reflected),
                           no_show=not at and bool(item["published"]) and time.time()>item["ends"]+1800))
    return jsonify(result)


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
        db().execute("insert or ignore into attendance_times values (?,?,?)",(sid,uid,int(time.time())))
    return "", 204




@app.route("/api/me/profile", methods=["GET","PUT"])
@authenticated
def profile():
    if request.method == "GET":
        row = db().execute("select payload from profiles where user_id=?", (g.uid,)).fetchone()
        return jsonify(json.loads(row["payload"]) if row else None)
    data = body()
    result = {}
    for key in ("goals","interests","format_prefs"):
        items = data.get(key)
        if not isinstance(items,list) or any(not isinstance(x,str) or not x.strip() for x in items):
            abort(400,"Daftar preferensi tidak valid.")
        result[key] = list(dict.fromkeys(items))
    if set(result["format_prefs"]) - {"small_group","large_group","online","offline"}:
        abort(400,"Format kegiatan tidak valid.")
    for key, options in (("campus",("ganesha","jatinangor","cirebon")),("experience_level",("beginner","intermediate","advanced"))):
        if data.get(key) not in options:
            abort(400,"Pilihan profil tidak valid.")
        result[key] = data[key]
    result["max_duration_min"] = number(data,"max_duration_min")
    slots = data.get("slots")
    if not isinstance(slots,list) or any(not isinstance(x,dict) or type(x.get("weekday")) is not int or x["weekday"] not in range(7) or x.get("part") not in ("pagi","siang","sore","malam") for x in slots):
        abort(400,"Slot mingguan tidak valid.")
    result["slots"] = [{"weekday":x["weekday"],"part":x["part"]} for x in slots]
    with db():
        db().execute("insert or replace into profiles values (?,?)",(g.uid,json.dumps(result)))
    return "",204

def iso(seconds):
    return datetime.fromtimestamp(seconds,timezone.utc).isoformat().replace("+00:00","Z")


def session_json(item):
    campus = rows("select campus from session_campus where session_id=?", (item["id"],))
    return dict(id=item["id"],activity_id=item["sprint_id"],starts_at=iso(item["starts"]),ends_at=iso(item["ends"]),
                campus=campus[0]["campus"] if campus else "ganesha",location=item["location"],capacity=item["capacity"],
                remaining=item["remaining"],facilitator=item["facilitator"],status="published",cancel_reason=None)


def activity_json(aid):
    found = rows("select p.*,o.name from sprints p join orgs o on o.id=p.org_id where p.id=?", (aid,))
    sessions = rows(CATALOG+" where s.sprint_id=? and s.published=1 order by s.starts,s.id",(aid,))
    if not found or not sessions:
        abort(404,"Kegiatan tidak ditemukan.")
    p = found[0]
    extra = rows("select kind,expectations,requirements,cost,bring_items,dress_code from activity_details where activity_id=?", (aid,))
    details = extra[0] if extra else dict(kind="sprint",expectations="",requirements="",cost=0,bring_items="",dress_code="")
    first = sessions[0]
    return dict(id=aid,provider=dict(id=p["org_id"],name=p["name"],type="ukm"), title=p["title"],description=p["activity"],
                level=p["level"],tags=[p["topic"]], duration_min=max(1,(first["ends"]-first["starts"])//60),
                sessions=[session_json(item) for item in sessions],**details)


@app.get("/api/activities/<int:aid>")
@authenticated
def activity_detail(aid):
    return activity_json(aid)


@app.get("/api/activities")
@authenticated
def activities():
    result = []
    for row in rows("select distinct sprint_id from sessions where published=1 and starts>? order by sprint_id",(time.time(),)):
        activity = activity_json(row["sprint_id"])
        if any(request.args.get(k) and request.args[k]!=activity[k] for k in ("level","kind")):
            continue
        if request.args.get("tag") and request.args["tag"] not in activity["tags"]:
            continue
        if request.args.get("campus") and not any(s["campus"]==request.args["campus"] for s in activity["sessions"]):
            continue
        if request.args.get("q","").casefold() in (activity["title"]+" "+activity["description"]).casefold():
            result.append(activity)
    return jsonify(result)


@app.get("/api/providers/<int:pid>")
@authenticated
def provider_detail(pid):
    org = rows("select id,name from orgs where id=?",(pid,))
    if not org:
        abort(404)
    active = rows("select distinct sprint_id from sessions s join sprints p on p.id=s.sprint_id where p.org_id=? and s.published=1 and s.starts>?",(pid,time.time()))
    return dict(**org[0],type="ukm",description="",category="",cover_url=None,join_url=None,oprec_until=None,activities=[activity_json(x["sprint_id"]) for x in active])


@app.get("/api/tags")
@authenticated
def tags():
    return jsonify([dict(slug=r["topic"],label=r["topic"],kind="interest") for r in rows("select distinct topic from sprints order by topic")])


@app.post("/api/events")
@authenticated
def track_view():
    data = body()
    aid = number(data,"activity_id")
    activity_json(aid)
    if data.get("type")!="view_activity":
        abort(400,"Jenis event tidak valid.")
    with db():
        db().execute("insert into activity_events values (?,?,?,?)",(g.uid,aid,"view_activity",int(time.time())))
    return "",204


@app.post("/api/reports")
@authenticated
def report():
    data = body()
    aid = number(data,"activity_id")
    activity_json(aid)
    with db():
        db().execute("insert into reports values (?,?,?)",(g.uid,aid,string(data,"reason",2000)))
    return {},201

def profile_matches(pref):
    candidates = rows(CATALOG + """ where s.published=1 and s.starts>? and (remaining is null or remaining>0)
        and not exists(select 1 from bookings b where b.user_id=? and b.session_id=s.id) order by s.starts,s.id""",(time.time(),g.uid))
    result = []
    for row in candidates:
        local = datetime.fromtimestamp(row["starts"]+7*3600,timezone.utc)
        part = "pagi" if local.hour<11 else "siang" if local.hour<15 else "sore" if local.hour<18 else "malam"
        if {"weekday":local.weekday(),"part":part} not in pref["slots"]:
            continue
        if pref["experience_level"]=="beginner" and row["level"] not in ("beginner","all"):
            continue
        activity = activity_json(row["sprint_id"])
        activity.pop("sessions")
        session = session_json(row)
        reasons = ["Cocok dengan jadwalmu"]
        if row["topic"] in pref["interests"]:
            reasons.append("Sesuai minatmu: "+row["topic"])
        if session["campus"]==pref["campus"]:
            reasons.append("Di kampus pilihanmu")
        if activity["duration_min"]<=pref["max_duration_min"]:
            reasons.append("Sesuai durasi pilihanmu")
        result.append(dict(activity=activity,session=session,score=len(reasons)/4,reasons=reasons))
    return sorted(result,key=lambda r:-r["score"])


def checkin_code(secret, tick):
    return hmac.digest(secret, str(tick).encode(), "sha256").hex()[:20]


def checkin_window(session, now):
    if not session["published"] or not session["starts"]-900 <= now <= session["ends"]+1800:
        abort(409, "Check-in sesi ini ditutup.")


@app.get("/api/sessions/<int:sid>/qr")
@authenticated
def session_qr(sid):
    session = session_row(sid)
    owned(session["org_id"])
    now = int(time.time())
    checkin_window(session,now)
    with db():
        db().execute("insert or ignore into qr_keys values (?,?)",(sid,secrets.token_bytes(32)))
        secret = db().execute("select secret from qr_keys where session_id=?",(sid,)).fetchone()[0]
    code = checkin_code(secret,now//20)
    image = segno.make_qr(f"unitry:checkin:{sid}:{code}").png_data_uri(scale=5)
    return {"image":image},200,{"Cache-Control":"no-store"}


@app.post("/api/sessions/<int:sid>/checkin")
@authenticated
def checkin(sid):
    code = string(body(),"code",64)
    now = int(time.time())
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        checkin_window(session,now)
        booking = rows("select attended from bookings where session_id=? and user_id=?",(sid,g.uid))
        unlimited = rows("select 1 from activity_details where activity_id=? and kind='meetup'",(session["sprint_id"],)) and session["capacity"] is None
        if not booking and not unlimited:
            abort(403,"Daftar ke sesi ini dahulu.")
        key = rows("select secret from qr_keys where session_id=?",(sid,))
        attempts = rows("select attempts from qr_attempts where user_id=? and bucket=?",(g.uid,now//60))
        if attempts and attempts[0]["attempts"]>=6:
            abort(429,"Terlalu banyak percobaan.")
        if key and any(hmac.compare_digest(code.encode(),checkin_code(key[0]["secret"],tick).encode()) for tick in (now//20,now//20-1)):
            db().execute("insert or ignore into bookings(session_id,user_id) values (?,?)",(sid,g.uid))
            db().execute("update bookings set attended=1 where session_id=? and user_id=?",(sid,g.uid))
            db().execute("insert or ignore into attendance_times values (?,?,?)",(sid,g.uid,now))
            at = rows("select at from attendance_times where session_id=? and user_id=?",(sid,g.uid))[0]["at"]
            return {"attended_at":iso(at)}
        db().execute("insert or replace into qr_attempts values (?,?,?)",(g.uid,now//60,1+(attempts[0]["attempts"] if attempts else 0)))
    abort(400,"Kode QR tidak valid.")


@app.get("/api/me/passport")
@authenticated
def passport():
    data = rows("""select s.id as session_id,p.title as activity_title,o.name as provider_name,p.topic as category,t.at
        from attendance_times t join sessions s on s.id=t.session_id join sprints p on p.id=s.sprint_id
        join orgs o on o.id=p.org_id where t.user_id=? order by t.at desc""",(g.uid,))
    for item in data:
        item["attended_at"] = iso(item.pop("at"))
    return jsonify(data)


@app.get("/api/me/notifications")
@authenticated
def notifications():
    data = rows("select id,kind,session_id,message,created,read from notifications where user_id=? order by created desc,id desc",(g.uid,))
    for item in data:
        item["created_at"] = iso(item.pop("created"))
        item["read"] = bool(item["read"])
    return jsonify(data)


@app.put("/api/me/notifications/<int:nid>/read")
@authenticated
def read_notification(nid):
    with db():
        if not db().execute("update notifications set read=1 where id=? and user_id=?",(nid,g.uid)).rowcount:
            abort(404,"Notifikasi tidak ditemukan.")
    return "",204

@app.get("/dashboard/roster")
def roster_page():
    return render_template("roster.html")


@app.cli.command("seed-demo")
@click.argument("owner_email")
def seed_demo(owner_email):
    """Create one upcoming pilot session for an already verified organizer."""
    with db():
        db().execute("begin immediate")
        owner = db().execute("select id from users join consent on user_id=id where email=? and verified=1",(owner_email.lower(),)).fetchone()
        if not owner:
            raise click.ClickException("Register and verify the organizer first.")
        org = db().execute("select id from orgs where owner=? and name='UKM Desain (contoh)'",(owner["id"],)).fetchone()
        oid = org["id"] if org else db().execute("insert into orgs(name,owner) values ('UKM Desain (contoh)',?)",(owner["id"],)).lastrowid
        sprint = db().execute("select id from sprints where org_id=? and title='Coba desain antarmuka'",(oid,)).fetchone()
        aid = sprint["id"] if sprint else db().execute("insert into sprints(org_id,title,activity,topic,level) values (?,'Coba desain antarmuka','Latihan desain bersama mentor','desain','beginner')",(oid,)).lastrowid
        now = int(time.time())
        existing = db().execute("select id from sessions where sprint_id=? and published=1 and starts>? limit 1",(aid,now)).fetchone()
        sid = existing["id"] if existing else db().execute("insert into sessions(sprint_id,starts,ends,location,facilitator,capacity,published) values (?,?,?,'Ganesha','Tim demo',5,1)",(aid,now+86400,now+89100)).lastrowid
    click.echo(f"Demo session {sid}")
