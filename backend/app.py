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
from datetime import date, datetime, timedelta, timezone
from functools import wraps
import urllib.parse
from urllib.parse import urlsplit
from pathlib import Path

import click
from flask import Flask, abort, g, jsonify, make_response, redirect, render_template, request
from database import PostgresConnection, init_postgres
from caption_parser import MAX_CAPTION, parse_caption
from itb_catalog import catalog_results, https_links
from topics import choices as topic_list, normalize_topic
from sso_itb import (
    build_itb_cas_login_url,
    build_itb_microsoft_auth_url,
    exchange_itb_microsoft_code,
    generate_pkce,
    is_itb_email,
    validate_itb_cas_ticket,
)
from werkzeug.exceptions import HTTPException
from werkzeug.security import check_password_hash, generate_password_hash

app = Flask(__name__, static_folder="public", static_url_path="")
app.config.update(DATABASE_URL=os.getenv("DATABASE_URL"), DATABASE=os.getenv("CLUBSPRINT_DB", str(Path(__file__).with_name("club.sqlite"))), MAX_CONTENT_LENGTH=32768)


def db():
    if "db" not in g:
        if app.config["DATABASE_URL"]:
            g.db = PostgresConnection(app.config["DATABASE_URL"])
            return g.db
        if os.getenv("VERCEL"):
            raise RuntimeError("Configure DATABASE_URL for Vercel.")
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
    if isinstance(conn, PostgresConnection):
        init_postgres(conn)
        return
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


@app.errorhandler(Exception)
def unexpected_error(error):
    # Clients always expect a JSON body, never a stack trace or an HTML error page.
    app.logger.exception("unhandled error")
    if type(error).__module__.startswith("psycopg") and type(error).__name__ == "OperationalError":
        return jsonify(error="Database sedang sibuk. Coba lagi sebentar lagi."), 503, {"Retry-After": "5"}
    return jsonify(error="Terjadi kesalahan di server. Coba lagi nanti."), 500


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
        user = db().execute("select user_id from tokens where hash=? and expires>?", (digest(token), int(time.time()))).fetchone()
        if not user:
            abort(401, "sign in first")
        g.uid = user["user_id"]
        return fn(*args, **kwargs)
    return wrapped


@app.after_request
def cors(response):
    # JSON API only, no cookie session: a permissive origin carries no CSRF risk.
    if request.path.startswith("/api/"):
        response.headers["Access-Control-Allow-Origin"] = "*"
        response.headers["Access-Control-Allow-Methods"] = "GET, POST, PUT, DELETE, OPTIONS"
        response.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
        response.headers["Access-Control-Max-Age"] = "600"
        # Responses carry personal data and tokens, so shared caches must not keep them.
        response.headers.setdefault("Cache-Control", "no-store")
    return response


# Pages that handle sign-in tokens get a strict policy. The student web app and the landing
# page load fonts, CanvasKit and inline bootstrap code, so they only get the basic headers.
STRICT_PAGES = {"dashboard", "roster_page", "itb_sso_callback"}


@app.after_request
def security_headers(response):
    headers = response.headers
    headers.setdefault("X-Content-Type-Options", "nosniff")
    headers.setdefault("X-Frame-Options", "DENY")
    headers.setdefault("Referrer-Policy", "no-referrer")
    headers.setdefault("Permissions-Policy", "camera=(self), microphone=(), geolocation=()")
    if request.is_secure or os.getenv("VERCEL"):
        headers.setdefault("Strict-Transport-Security", "max-age=31536000")
    if request.endpoint in STRICT_PAGES:
        script = f"'self' 'nonce-{g.csp_nonce}'" if "csp_nonce" in g else "'self'"
        headers.setdefault("Content-Security-Policy",
                           f"default-src 'self'; script-src {script}; style-src 'self' 'unsafe-inline'; "
                           "img-src 'self' data:; connect-src 'self'; base-uri 'none'; "
                           "form-action 'self'; frame-ancestors 'none'")
    return response


@app.get("/api/health")
def health():
    if app.config["DATABASE_URL"] or os.getenv("VERCEL"):
        db().execute("select id from sessions limit 1")
    return {"status": "ok"}


def send_otp(email, code):
    message = EmailMessage()
    message["To"] = email
    message["Subject"] = "Kode verifikasi UniTRY"
    message.set_content(f"Kode verifikasi kamu {code}. Berlaku 10 menit.")
    send_email(message)


def smtp_send(message):
    message["From"] = os.environ["SMTP_FROM"]
    with smtplib.SMTP(os.environ["SMTP_HOST"], int(os.getenv("SMTP_PORT", "587")), timeout=8) as smtp:
        smtp.starttls(context=ssl.create_default_context())
        smtp.login(os.environ["SMTP_USER"], os.environ["SMTP_PASSWORD"])
        smtp.send_message(message)


def send_email(message, drop_refused=False):
    try:
        smtp_send(message)
    except smtplib.SMTPRecipientsRefused:
        if not drop_refused:
            abort(503, "Email belum bisa dikirim. Coba lagi nanti.")
        # The mailbox will never accept this message. Keeping it queued would block every later
        # cancellation behind it, and the in-app notification already exists.
        app.logger.warning("dropping mail to a refused recipient")
    except (KeyError, ValueError, OSError, smtplib.SMTPException):
        abort(503, "Email belum bisa dikirim. Coba lagi nanti.")


# Wrong-password guesses are counted per account in the database, because serverless
# instances share no memory. Eight misses lock that account's password checks for 15 minutes.
THROTTLE_LIMIT, THROTTLE_WINDOW = 8, 900
# A public demo account: its credentials ship inside the app, so it must not be able to hurt anyone else.
DEMO_EMAIL = os.getenv("DEMO_EMAIL", "demo@mahasiswa.itb.ac.id").strip().lower()
DEMO_BOOKING_LIMIT = 3
WAITLIST_LIMIT = 50
DEMO_ORGANIZER = os.getenv("DEMO_ORGANIZER_EMAIL", "pengurus-demo@mahasiswa.itb.ac.id").strip().lower()
PROTECTED_DEMO = {DEMO_EMAIL, DEMO_ORGANIZER}
# Checked when an account does not exist so that both cases cost the same time.
DUMMY_HASH = generate_password_hash("unitry-dummy-password")


def check_throttle(key):
    try:
        row = db().execute("select window_start,failures from auth_throttle where key=?", (key,)).fetchone()
    except Exception:
        # Code can go live before `init-db` has created the table. Sign-in must keep working
        # until then, so the limit is skipped for this request and the problem is logged.
        app.logger.warning("auth_throttle is unavailable; run init-db", exc_info=True)
        g.throttle_off = True
        return
    now = int(time.time())
    if row and row["failures"] >= THROTTLE_LIMIT and now - row["window_start"] < THROTTLE_WINDOW:
        response = jsonify(error="Terlalu banyak percobaan. Coba lagi beberapa menit lagi.")
        response.status_code = 429
        response.headers["Retry-After"] = str(THROTTLE_WINDOW - (now - row["window_start"]))
        abort(response)


def record_failure(key):
    if g.get("throttle_off"):
        return
    with db():
        db().execute(f"""insert into auth_throttle(key,window_start,failures) values (?,?,1)
            on conflict(key) do update set
            failures=case when excluded.window_start-auth_throttle.window_start>={THROTTLE_WINDOW} then 1 else auth_throttle.failures+1 end,
            window_start=case when excluded.window_start-auth_throttle.window_start>={THROTTLE_WINDOW} then excluded.window_start else auth_throttle.window_start end""",
                     (key, int(time.time())))


def clear_failures(key):
    if g.get("throttle_off"):
        return
    db().execute("delete from auth_throttle where key=?", (key,))


def issue_code(uid, email):
    now = int(time.time())
    previous = db().execute("select sent from verification where user_id=?", (uid,)).fetchone()
    if previous and now - previous["sent"] < 60:
        response = jsonify(error="Tunggu sebelum meminta kode berikutnya.")
        response.status_code = 429
        response.headers["Retry-After"] = str(60 - (now - previous["sent"]))
        abort(response)
    code = f"{secrets.randbelow(1000000):06d}"
    db().execute("insert into verification values (?,?,?,0) on conflict(user_id) do update set hash=excluded.hash,sent=excluded.sent,attempts=excluded.attempts", (uid,generate_password_hash(code),now))
    send_otp(email, code)


def student_email(data):
    email = string(data, "email").lower()
    if not re.fullmatch(r"[a-z0-9._%+-]+@(mahasiswa[.]itb|ui)[.]ac[.]id", email):
        abort(400, "Gunakan email mahasiswa ITB atau email UI.")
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
        db().execute("begin immediate")
        hashed = generate_password_hash(password)
        user = db().execute("insert into users(email,password) values (?,?) on conflict(email) do nothing returning id",
                            (email,hashed)).fetchone()
        if user:
            uid = user["id"]
        else:
            # An account nobody has verified yet belongs to whoever proves they own the inbox.
            # Letting a stranger's earlier sign-up block it, or keep its password, would let them
            # take over the account once the real owner verifies the code.
            existing = db().execute("select u.id,c.verified from users u left join consent c on c.user_id=u.id where u.email=?", (email,)).fetchone()
            if not existing or existing["verified"]:
                abort(409, "Email sudah terdaftar.")
            uid = existing["id"]
            db().execute("update users set password=? where id=?", (hashed,uid))
        db().execute("""insert into consent values (?,?,?,0) on conflict(user_id) do update set
                        version=excluded.version,accepted=excluded.accepted,verified=0""", (uid,version,int(time.time())))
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


def is_demo(uid):
    row = db().execute("select email from users where id=?", (uid,)).fetchone()
    return bool(row) and row["email"] in PROTECTED_DEMO


def signed_in(uid, email):
    if db().execute("select 1 from withdrawals where user_id=?", (uid,)).fetchone():
        abort(403, "Persetujuan akun sudah ditarik.")
    token = secrets.token_urlsafe(32)
    now = int(time.time())
    db().execute("delete from tokens where expires<=?", (now,))
    db().execute("insert into tokens values (?,?,?)", (digest(token),uid,now+604800))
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
    key = "login:" + email
    check_throttle(key)
    user = db().execute("select u.*, c.verified from users u left join consent c on c.user_id=u.id where email=?", (email,)).fetchone()
    password = data.get("password")
    valid = isinstance(password,str) and len(password) <= 256 and check_password_hash(user["password"] if user else DUMMY_HASH, password)
    if not user or not valid:
        record_failure(key)
        abort(400,"Email atau kata sandi salah.")
    if not user["verified"]:
        abort(403,"Akun belum terverifikasi.")
    with db():
        db().execute("begin immediate")
        clear_failures(key)
        return signed_in(user["id"],email)


DEMO_TOKEN_CAP = 50


@app.post("/api/auth/demo")
def demo_login():
    """One-tap sign-in for the shared demo accounts. No password is published anywhere: the
    accounts only exist when an administrator ran ensure-demo-user or ensure-demo-organizer."""
    role = body().get("role")
    email = {"student": DEMO_EMAIL, "organizer": DEMO_ORGANIZER}.get(role)
    if not email:
        abort(400, "Peran demo tidak dikenal.")
    user = db().execute("select u.id,c.verified from users u left join consent c on c.user_id=u.id where u.email=?", (email,)).fetchone()
    if not user or not user["verified"]:
        abort(404, "Akun demo belum disiapkan.")
    with db():
        db().execute("begin immediate")
        result = signed_in(user["id"], email)
        # Anyone can press the button, so the table must not grow without bound.
        db().execute("delete from tokens where user_id=? and hash not in (select hash from tokens where user_id=? order by expires desc limit ?)",
                     (user["id"], user["id"], DEMO_TOKEN_CAP))
        return result


def demo_guard(what="Akun demo"):
    """The demo organizer is shared by everyone, so it may look around and prepare drafts but
    must not change what real students see or touch their data."""
    if is_demo(g.uid):
        abort(403, f"{what} hanya bisa melihat dan menyiapkan draf. Tindakan ini dinonaktifkan.")


def mask_email(email):
    name, _, host = email.partition("@")
    return (name[:1] + "***@" + host) if host else "***"


SSO_CONSENT = "sso-itb-v1"


def public_origin():
    # Set PUBLIC_BASE_URL in production so SSO redirect addresses never depend on the Host header.
    return os.getenv("PUBLIC_BASE_URL", "").rstrip("/") or request.host_url.rstrip("/")


def sso_sign_in(email, display_name=""):
    email = email.strip().lower()
    if not is_itb_email(email):
        abort(400, "Hanya akun resmi ITB (@mahasiswa.itb.ac.id atau @itb.ac.id) yang diizinkan.")
    with db():
        db().execute("begin immediate")
        user = db().execute("select u.id,c.verified from users u left join consent c on c.user_id=u.id where u.email=?", (email,)).fetchone()
        if not user:
            dummy_pass = secrets.token_hex(32)
            user = db().execute(
                "insert into users(email,password) values (?,?) returning id",
                (email, generate_password_hash(dummy_pass)),
            ).fetchone()
            uid = user["id"]
            db().execute(
                "insert into consent values (?,?,?,1)",
                (uid, SSO_CONSENT, int(time.time())),
            )
        else:
            uid = user["id"]
            if not user["verified"]:
                # Someone may have signed up with this address and a password they chose before the
                # real owner ever proved the inbox. Marking the account verified would hand that
                # stranger a working login, so the account becomes SSO-only.
                db().execute("update users set password=? where id=?", (generate_password_hash(secrets.token_hex(32)), uid))
                db().execute("delete from verification where user_id=?", (uid,))
                db().execute("delete from tokens where user_id=?", (uid,))
            db().execute(
                """insert into consent values (?,?,?,1) on conflict(user_id) do update set verified=1,
                   version=case when consent.verified=1 then consent.version else excluded.version end""",
                (uid, SSO_CONSENT, int(time.time())),
            )
        return signed_in(uid, email)


SSO_DESTINATIONS = {"/dashboard", "/app/"}


def sso_destination(value):
    destination = "/app/" if value == "/app" else value
    if destination not in SSO_DESTINATIONS:
        abort(400, "Tujuan login SSO tidak valid.")
    return destination


def sso_cookie_options():
    return dict(max_age=900, httponly=True, samesite="Lax",
                secure=request.is_secure or bool(os.getenv("VERCEL")),
                path="/api/auth/sso/itb/callback")


@app.get("/api/auth/sso/itb")
def itb_sso_init():
    next_url = sso_destination(request.args.get("next", "/dashboard"))
    mode = request.args.get("mode", os.getenv("ITB_SSO_PROVIDER", "microsoft")).lower()
    clean_host = public_origin()
    callback_url = f"{clean_host}/api/auth/sso/itb/callback"
    if next_url:
        callback_url += f"?next={urllib.parse.quote(next_url)}"

    if mode == "cas":
        resp = redirect(build_itb_cas_login_url(callback_url))
        resp.set_cookie("sso_cas_service", callback_url, **sso_cookie_options())
        return resp

    # Default: Microsoft Entra ID ITB (login.microsoftonline.com)
    state = secrets.token_urlsafe(16)
    verifier, challenge = generate_pkce()
    auth_url = build_itb_microsoft_auth_url(f"{clean_host}/api/auth/sso/itb/callback", state, challenge)
    resp = redirect(auth_url)
    resp.set_cookie("sso_pkce", verifier, **sso_cookie_options())
    resp.set_cookie("sso_state", state, **sso_cookie_options())
    resp.set_cookie("sso_next", next_url, **sso_cookie_options())
    return resp


@app.get("/api/auth/sso/itb/callback")
def itb_sso_callback():
    ticket = request.args.get("ticket")
    code = request.args.get("code")
    clean_host = public_origin()
    callback_url = f"{clean_host}/api/auth/sso/itb/callback"
    if code and not ticket:
        state = request.args.get("state", "")
        expected = request.cookies.get("sso_state", "")
        verifier = request.cookies.get("sso_pkce", "")
        if not state or not expected or not verifier or not hmac.compare_digest(state.encode(), expected.encode()):
            abort(400, "Sesi login Microsoft tidak valid. Mulai ulang login.")
        next_url = sso_destination(request.cookies.get("sso_next", "/dashboard"))
        try:
            identity = exchange_itb_microsoft_code(code, callback_url, verifier)
        except (ValueError, OSError):
            abort(400, "Validasi akun Microsoft ITB gagal.")
    elif ticket and not code:
        next_url = sso_destination(request.args.get("next", "/dashboard"))
        service_url = f"{callback_url}?next={urllib.parse.quote(next_url)}"
        if request.cookies.get("sso_cas_service") != service_url:
            abort(400, "Sesi login CAS tidak valid. Mulai ulang login.")
        try:
            identity = validate_itb_cas_ticket(service_url, ticket)
        except (ValueError, OSError):
            abort(400, "Validasi tiket CAS ITB gagal.")
    else:
        abort(400, "Parameter tiket atau kode otorisasi tidak valid.")

    session_data = sso_sign_in(identity["email"], identity.get("name", ""))
    token = session_data["token"]

    if request.accept_mimetypes.best == "application/json" and not request.accept_mimetypes.accept_html:
        resp = jsonify({**session_data, "identity": identity})

    else:
        g.csp_nonce = secrets.token_urlsafe(16)
        resp = make_response(render_template(
            "sso_callback.html", token=token, next_url=next_url, identity=identity, nonce=g.csp_nonce,
        ))
    for cookie in ("sso_pkce", "sso_state", "sso_next", "sso_cas_service"):
        resp.delete_cookie(cookie, path="/api/auth/sso/itb/callback")
    resp.headers["Cache-Control"] = "no-store"
    return resp


@app.post("/api/auth/sso/itb/verify")
def itb_sso_verify():
    data = body()
    ticket = string(data, "ticket")
    service = string(data, "service")
    callback = public_origin() + "/api/auth/sso/itb/callback"
    if service != callback:
        abort(400, "Layanan CAS tidak valid.")
    try:
        identity = validate_itb_cas_ticket(service, ticket)
    except (ValueError, OSError):
        abort(400, "Validasi SSO ITB gagal.")

    session_data = sso_sign_in(identity["email"], identity.get("name", ""))
    return jsonify({**session_data, "identity": identity})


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
    if is_demo(g.uid):
        abort(403, "Akun demo tidak bisa ditarik persetujuannya.")
    with db():
        db().execute("begin immediate")
        db().execute("insert into withdrawals values (?,?) on conflict(user_id) do update set withdrawn_at=excluded.withdrawn_at",(g.uid,int(time.time())))
        db().execute("delete from tokens where user_id=?",(g.uid,))
    return "", 204


def erase_account(uid):
    if is_demo(uid):
        abort(403, "Akun demo tidak bisa dihapus.")
    conn = db()
    conn.execute("""insert into anonymous_attendance(session_id,total)
        select session_id,1 from bookings where user_id=? and attended=1
        on conflict(session_id) do update set total=anonymous_attendance.total+1""",(uid,))
    if conn.execute("select 1 from orgs where owner=?", (uid,)).fetchone():
        # Keep the provider and its sessions accessible to its students.
        placeholder = conn.execute("insert into users(email,password) values (?, '') returning id",
                                   (secrets.token_hex(24)+"@deleted.invalid",)).fetchone()["id"]
        conn.execute("update orgs set owner=? where owner=?",(placeholder,uid))
    freed = [r["session_id"] for r in conn.execute("select session_id from bookings where user_id=?", (uid,)).fetchall()]
    for table in ("reflections","attendance_times","bookings","waitlist","preferences","profiles","activity_events",
                  "reports","notifications","booth_visits","verification","withdrawals","tokens","consent"):
        conn.execute(f"delete from {table} where user_id=?", (uid,))
    conn.execute("delete from buddy_requests where from_user=? or to_user=?", (uid, uid))
    conn.execute("delete from buddy_reports where user_id=?", (uid,))
    conn.execute("delete from buddy_posts where user_id=?", (uid,))
    conn.execute("delete from qr_attempts where user_id=?", (uid,))
    account = conn.execute("select email from users where id=?", (uid,)).fetchone()
    if account and not g.get("throttle_off"):
        conn.execute("delete from auth_throttle where key in (?,?)",
                     ("login:"+account["email"], f"erase:{uid}"))
    conn.execute("delete from users where id=?", (uid,))
    # Seats this account held go to the next people in line.
    for sid in freed:
        promote_waitlist(sid)


@app.delete("/api/me/account")
@authenticated
def delete_account():
    if is_demo(g.uid):
        abort(403, "Akun demo tidak bisa dihapus.")
    data = body()
    key = f"erase:{g.uid}"
    check_throttle(key)
    row = db().execute("""select u.email,u.password,c.version from users u left join consent c on c.user_id=u.id
                          where u.id=?""", (g.uid,)).fetchone()
    if row and row["version"] == SSO_CONSENT:
        # Accounts created through ITB SSO have no password anyone knows, so the owner confirms
        # by typing the account's email address instead.
        confirm = data.get("confirm_email")
        proven = isinstance(confirm,str) and hmac.compare_digest(confirm.strip().lower().encode(), row["email"].encode())
        message = "Email konfirmasi salah."
    else:
        password = data.get("password")
        proven = bool(row) and isinstance(password,str) and len(password) <= 256 and check_password_hash(row["password"],password)
        message = "Kata sandi salah."
    if not proven:
        record_failure(key)
        abort(401, message)
    with db():
        db().execute("begin immediate")
        clear_failures(key)
        erase_account(g.uid)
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
        db().execute("insert into preferences values (?,?,?,?,?) on conflict(user_id) do update set interest=excluded.interest,goal=excluded.goal,available_from=excluded.available_from,available_until=excluded.available_until", (g.uid,string(data,"interest"),string(data,"goal"),start,end))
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
    candidates = rows(f"""select * from ({CATALOG} where {VISIBLE_PROVIDER}) s where s.published=1 and s.starts>? and s.starts>=? and s.ends<=?
        and (remaining is null or remaining>0) and not exists(select 1 from bookings where session_id=s.id and user_id=?) order by s.starts,s.id""",
        (time.time(),pref["available_from"],pref["available_until"],g.uid))
    for item in candidates:
        reasons = ["fits your availability"]
        if pref["interest"].casefold() in item["topic"].casefold() or normalize_topic(pref["interest"]).casefold() in item["topic"].casefold():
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
        db().execute("insert into reflections(session_id,user_id,note,next_step,fit_clarity) values (?,?,?,?,?) on conflict(session_id,user_id) do update set note=excluded.note,next_step=excluded.next_step,fit_clarity=excluded.fit_clarity",
                     (*booking,note.strip(),step,clarity))
    return "", 204


@app.cli.command("add-org")
@click.argument("name")
@click.argument("organizer_email")
@click.option("--pending", is_flag=True, help="Hide this provider until verified.")
def add_org(name, organizer_email, pending):
    user = db().execute("select id from users where email=?", (organizer_email.strip().lower(),)).fetchone()
    if not user:
        raise click.ClickException("register this user first")
    with db():
        org = db().execute("insert into orgs(name,owner) values (?,?) returning id", (name, user["id"])).fetchone()["id"]
        if pending:
            db().execute("insert into provider_moderation values (?, 'pending')", (org,))
    click.echo(org)


@app.cli.command("moderate-provider")
@click.argument("org", type=int)
@click.argument("status", type=click.Choice(["pending","verified","hidden"]))
def moderate_provider(org, status):
    """Change whether students can discover and book a provider."""
    with db():
        db().execute("begin immediate")
        if not rows("select id from orgs where id=?", (org,)):
            raise click.ClickException("provider not found")
        db().execute("""insert into provider_moderation values (?,?)
                     on conflict(org_id) do update set status=excluded.status""", (org,status))


@app.cli.command("list-activity-reports")
def list_activity_reports():
    """Print open activity reports without reporter identity."""
    reports = rows("""select r.activity_id,p.title,r.reason from reports r
                      join sprints p on p.id=r.activity_id
                      left join activity_report_reviews v on v.activity_id=r.activity_id
                      where v.activity_id is null order by r.activity_id""")
    click.echo(json.dumps(reports, ensure_ascii=False))


@app.cli.command("review-activity-reports")
@click.argument("aid", type=int)
def review_activity_reports(aid):
    """Mark the activity's current reports as reviewed."""
    with db():
        db().execute("begin immediate")
        if not rows("select 1 from reports where activity_id=?", (aid,)):
            raise click.ClickException("no reports for that activity")
        db().execute("""insert into activity_report_reviews values (?,?)
                     on conflict(activity_id) do update set reviewed_at=excluded.reviewed_at""",
                     (aid,int(time.time())))


@app.get("/api/me/orgs")
@authenticated
def my_orgs():
    return jsonify(rows("""select o.id,o.name,case when o.owner=? then 'owner' else m.role end as role
        from orgs o left join provider_members m on m.org_id=o.id and m.user_id=? where o.owner=? or m.user_id=?""",(g.uid,)*4))


def rows(query, args=()):
    return [dict(row) for row in db().execute(query, args)]


def owned(org, roles=("owner","staff")):
    access = rows("""select case when owner=? then 'owner' else m.role end as role
        from orgs left join provider_members m on m.org_id=orgs.id and m.user_id=? where orgs.id=?""",(g.uid,g.uid,org))
    if request.endpoint in ("session_qr", "booth_qr"):
        roles = TEAM
    if not access or access[0]["role"] not in roles:
        abort(403, "Akses pengurus diperlukan.")


TEAM = ("owner","staff","facilitator")
GOALS = {"teman-proyek":"Cari teman proyek", "coba-skill":"Coba skill baru",
         "cari-teman":"Perluas pertemanan", "kontribusi":"Kontribusi sosial"}
FORMATS = {"small_group":"Kelompok kecil", "large_group":"Kelompok besar",
           "online":"Daring", "offline":"Tatap muka"}


def number(data, key):
    value = data.get(key)
    if type(value) is not int or not 0 < value < 2**53:
        abort(400, f"invalid {key}")
    return value


def sprint_fields(data):
    title, activity, topic, level = [string(data, k, 2000 if k == "activity" else 200) for k in ("title", "activity", "topic", "level")]
    # One canonical name per topic, so "Robot" and "robotika" are the same interest for matching.
    return [title, activity, normalize_topic(topic), level]


@app.route("/api/orgs/<int:org>/sprints", methods=["GET", "POST"])
@authenticated
def club_sprints(org):
    owned(org, TEAM if request.method == "GET" else ("owner","staff"))
    if request.method == "GET":
        activities = rows("""select p.*, d.kind,d.expectations,d.requirements,d.cost,d.bring_items,d.dress_code,
                             m.goals,m.formats from sprints p left join activity_details d on d.activity_id=p.id
                             left join activity_preferences m on m.activity_id=p.id where p.org_id=?""",(org,))
        for activity in activities:
            for key in ("goals","formats"):
                activity[key] = json.loads(activity[key] or "[]")
        return jsonify(activities)
    data = body()
    fields = sprint_fields(data)
    with db():
        result = db().execute("insert into sprints(org_id,title,activity,topic,level) values (?,?,?,?,?) returning id", [org,*fields]).fetchone()["id"]
        save_details(result,data)
    return {"id": result}, 201


def owner_of_sprint(sprint, roles=("owner","staff")):
    row = db().execute("select org_id from sprints where id=?", (sprint,)).fetchone()
    if not row:
        abort(404)
    owned(row["org_id"], roles)


@app.put("/api/sprints/<int:sprint>")
@authenticated
def edit_sprint(sprint):
    owner_of_sprint(sprint)
    if is_demo(g.uid) and rows("select 1 from sessions where sprint_id=? and published=1", (sprint,)):
        demo_guard("Kegiatan yang sudah terbit")
    with db():
        data = body()
        save_details(sprint,data)
        db().execute("update sprints set title=?, activity=?, topic=?, level=? where id=?", [*sprint_fields(data), sprint])
    return "", 204


def save_details(aid, data):
    for key, choices in (("goals",GOALS),("formats",FORMATS)):
        if key in data:
            selected = data[key]
            if not isinstance(selected,list) or any(not isinstance(v,str) or v not in choices for v in selected):
                abort(400,"Pilihan tujuan atau format tidak valid.")
            db().execute(f"""insert into activity_preferences(activity_id,{key}) values (?,?)
                          on conflict(activity_id) do update set {key}=excluded.{key}""",
                         (aid,json.dumps(list(dict.fromkeys(selected)))))
    current = rows("select * from activity_details where activity_id=?",(aid,))
    values = {**(current[0] if current else {}), **data}
    kind = values.get("kind","sprint")
    cost = values.get("cost",0)
    if kind not in ("meetup","sprint") or type(cost) is not int or not 0<=cost<=10**12:
        abort(400,"Jenis atau biaya kegiatan tidak valid.")
    if current and current[0]["kind"] != kind and rows("select 1 from sessions where sprint_id=?",(aid,)):
        abort(409,"Jenis kegiatan sudah dipakai oleh sesi.")
    details = [values.get(k,"") for k in ("expectations","requirements","bring_items","dress_code")]
    if any(not isinstance(v,str) or len(v)>2000 for v in details):
        abort(400,"Info kegiatan terlalu panjang.")
    db().execute("insert into activity_details values (?,?,?,?,?,?,?) on conflict(activity_id) do update set kind=excluded.kind,expectations=excluded.expectations,requirements=excluded.requirements,cost=excluded.cost,bring_items=excluded.bring_items,dress_code=excluded.dress_code",
                 (aid,kind,*details[:2],cost,*details[2:]))


def save_campus(sid, data):
    if "campus" in data:
        if data["campus"] not in ("ganesha","jatinangor","cirebon"):
            abort(400,"Kampus tidak valid.")
        db().execute("insert into session_campus values (?,?) on conflict(session_id) do update set campus=excluded.campus",(sid,data["campus"]))


MAX_SESSION_SECONDS = 3 * 86400
LAST_SESSION_START = 4102444800  # 2100-01-01. Later values break ISO formatting in every list.


def session_fields(data, sprint):
    starts, ends = number(data, "starts"), number(data, "ends")
    unlimited = "capacity" in data and data["capacity"] is None and rows(
        "select 1 from activity_details where activity_id=? and kind='meetup'", (sprint,))
    capacity = None if unlimited else number(data, "capacity")
    if not time.time() < starts < ends:
        abort(400, "choose a future start and a later end")
    if starts > LAST_SESSION_START or ends - starts > MAX_SESSION_SECONDS:
        abort(400, "Jadwal sesi tidak masuk akal. Maksimal 3 hari dan sebelum tahun 2100.")
    if capacity is not None and capacity > 100000:
        abort(400, "Kuota terlalu besar.")
    return starts, ends, string(data, "location"), string(data, "facilitator"), capacity


@app.put("/api/sessions/<int:sid>")
@authenticated
def edit_session(sid):
    with db():
        db().execute("begin immediate")
        owned(session_row(sid)["org_id"])
        updated = db().execute("update sessions set starts=?, ends=?, location=?, facilitator=?, capacity=? where id=? and published=0 and id not in (select session_id from cancellations)",
                               (*session_fields(body(), session_row(sid)["sprint_id"]), sid))
        save_campus(sid,body())
        if not updated.rowcount:
            abort(409, "only draft sessions can be edited")
    return "", 204


@app.route("/api/sprints/<int:sprint>/sessions", methods=["GET","POST"])
@authenticated
def club_sessions(sprint):
    owner_of_sprint(sprint, TEAM if request.method == "GET" else ("owner","staff"))
    if request.method == "GET":
        return jsonify(rows("select s.*,c.reason as cancel_reason,coalesce(k.campus,'ganesha') as campus from sessions s left join cancellations c on c.session_id=s.id left join session_campus k on k.session_id=s.id where sprint_id=? order by starts", (sprint,)))
    with db():
        result = db().execute("insert into sessions(sprint_id,starts,ends,location,facilitator,capacity) values (?,?,?,?,?,?) returning id",
                              (sprint, *session_fields(body(), sprint))).fetchone()["id"]
        save_campus(result,body())
    return {"id": result}, 201


def session_row(sid):
    row = db().execute("select sessions.*,sprints.org_id from sessions join sprints on sprints.id=sessions.sprint_id where sessions.id=?", (sid,)).fetchone()
    if not row:
        abort(404)
    return row


@app.post("/api/sessions/<int:sid>/publish")
@authenticated
def publish(sid):
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        owned(session["org_id"])
        demo_guard()
        if session["starts"] <= time.time():
            abort(409, "session already started")
        if not db().execute("update sessions set published=1 where id=? and id not in (select session_id from cancellations)",(sid,)).rowcount:
            abort(409,"Sesi sudah dibatalkan.")
    return "", 204


def provider_visible(org):
    return not rows("select 1 from provider_moderation where org_id=? and status!='verified'", (org,))


VISIBLE_PROVIDER = "not exists(select 1 from provider_moderation m where m.org_id=p.org_id and m.status!='verified')"


CATALOG = """select s.*, p.title,p.activity,p.topic,p.level,p.org_id,o.name as organization,
s.capacity-(select count(*) from bookings b where b.session_id=s.id) as remaining
from sessions s join sprints p on p.id=s.sprint_id join orgs o on o.id=p.org_id"""


@app.get("/api/sessions")
def discovery():
    filters = ["s.published=1", "s.starts>?", VISIBLE_PROVIDER]
    args = [time.time()]
    for key in ("topic","level"):
        if request.args.get(key):
            filters.append(f"lower(p.{key})=lower(?)")
            args.append(normalize_topic(request.args[key]) if key == "topic" else request.args[key])
    if request.args.get("q"):
        filters.append("lower(p.title || ' ' || p.activity) like lower(?) escape '!'")
        args.append("%" + request.args["q"].replace("!", "!!").replace("%", "!%").replace("_", "!_") + "%")
    return jsonify(rows(CATALOG + " where " + " and ".join(filters) + " order by s.starts,s.id", args))


@app.get("/api/sessions/<int:sid>")
def detail(sid):
    result = rows(CATALOG + f" where s.published=1 and s.id=? and {VISIBLE_PROVIDER}", (sid,))
    if not result:
        abort(404)
    return result[0]


def waitlist_position(sid, uid):
    """1 untuk antrean terdepan; None bila tidak mengantre."""
    mine = db().execute("select joined from waitlist where session_id=? and user_id=?", (sid, uid)).fetchone()
    if not mine:
        return None
    return db().execute("""select count(*) as n from waitlist where session_id=? and
                           (joined<? or (joined=? and user_id<=?))""", (sid, mine["joined"], mine["joined"], uid)).fetchone()["n"]


def promote_waitlist(sid):
    """Memindahkan antrean terdepan ke booking selama masih ada kursi. Dipanggil di dalam transaksi
    yang membebaskan kursi, jadi dua pembatalan bersamaan tidak bisa memberi kursi yang sama dua kali."""
    session = db().execute("select * from sessions where id=?", (sid,)).fetchone()
    if not session or not session["published"] or session["starts"] <= time.time():
        return []
    title = db().execute("select title from sprints where id=?", (session["sprint_id"],)).fetchone()["title"]
    promoted = []
    while True:
        used = db().execute("select count(*) as used from bookings where session_id=?", (sid,)).fetchone()["used"]
        if session["capacity"] is not None and used >= session["capacity"]:
            break
        head = db().execute("select user_id from waitlist where session_id=? order by joined, user_id limit 1", (sid,)).fetchone()
        if not head:
            break
        uid = head["user_id"]
        db().execute("delete from waitlist where session_id=? and user_id=?", (sid, uid))
        if db().execute("select 1 from bookings where session_id=? and user_id=?", (sid, uid)).fetchone():
            continue
        if is_demo(uid):
            active = db().execute("select count(*) as n from bookings b join sessions s on s.id=b.session_id where b.user_id=? and s.starts>?", (uid, int(time.time()))).fetchone()["n"]
            if active >= DEMO_BOOKING_LIMIT:
                continue
        db().execute("insert into bookings(session_id,user_id) values (?,?)", (sid, uid))
        db().execute("insert into notifications(user_id,kind,session_id,message,created) values (?,?,?,?,?)",
                     (uid, "promoted", sid, f"Kursi kosong! Kamu naik dari daftar tunggu untuk {title}. Pendaftaranmu sudah tercatat.", int(time.time())))
        promoted.append(uid)
    return promoted


@app.route("/api/sessions/<int:sid>/waitlist", methods=["PUT","DELETE"])
@authenticated
def waitlist(sid):
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        if request.method == "DELETE":
            db().execute("delete from waitlist where session_id=? and user_id=?", (sid, g.uid))
            return "", 204
        if not session["published"] or not provider_visible(session["org_id"]):
            abort(404)
        if session["starts"] <= time.time():
            abort(409, "booking ditutup")
        if db().execute("select 1 from bookings where session_id=? and user_id=?", (sid, g.uid)).fetchone():
            abort(409, "Kamu sudah terdaftar di sesi ini.")
        used = db().execute("select count(*) as used from bookings where session_id=?", (sid,)).fetchone()["used"]
        if session["capacity"] is None or used < session["capacity"]:
            abort(409, "Masih ada kursi, langsung daftar saja.")
        queued = db().execute("select count(*) as n from waitlist where session_id=?", (sid,)).fetchone()["n"]
        if queued >= WAITLIST_LIMIT and not waitlist_position(sid, g.uid):
            abort(409, "Daftar tunggu sesi ini sudah penuh.")
        db().execute("insert into waitlist values (?,?,?) on conflict do nothing", (sid, g.uid, int(time.time())))
        return {"position": waitlist_position(sid, g.uid)}, 200


@app.get("/api/me/waitlist")
@authenticated
def my_waitlist():
    waiting = rows(CATALOG + " join waitlist w on w.session_id=s.id where w.user_id=? and s.published=1 and s.starts>? order by s.starts", (g.uid, time.time()))
    result = []
    for item in waiting:
        activity = activity_json(item["sprint_id"])
        activity.pop("sessions")
        result.append(dict(session=session_json(item), activity=activity, position=waitlist_position(item["id"], g.uid)))
    return jsonify(result)


@app.route("/api/sessions/<int:sid>/booking", methods=["PUT","DELETE"])
@authenticated
def book(sid):
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        if not session["published"] or (
            request.method == "PUT" and not provider_visible(session["org_id"])
        ):
            abort(404)
        if session["starts"] <= time.time():
            abort(409, "booking ditutup")
        args = (sid, g.uid)
        if request.method == "DELETE":
            if rows("select 1 from bookings where session_id=? and user_id=? and attended=1",args):
                abort(409,"Kehadiran sudah tercatat.")
            db().execute("delete from bookings where session_id=? and user_id=?", args)
            clear_buddy(sid, g.uid)
            promote_waitlist(sid)
        elif not db().execute("select 1 from bookings where session_id=? and user_id=?", args).fetchone():
            used = db().execute("select count(*) as used from bookings where session_id=?", (sid,)).fetchone()["used"]
            if session["capacity"] is not None and used >= session["capacity"]:
                abort(409, "sesi penuh")
            if is_demo(g.uid):
                # Anyone can sign in as the demo account, so it must not be able to hog seats.
                active = db().execute("select count(*) as n from bookings b join sessions s on s.id=b.session_id where b.user_id=? and s.starts>?", (g.uid,int(time.time()))).fetchone()["n"]
                if active >= DEMO_BOOKING_LIMIT:
                    abort(409, f"Akun demo dibatasi {DEMO_BOOKING_LIMIT} pendaftaran aktif.")
            db().execute("insert into bookings(session_id,user_id) values (?,?)", args)
            db().execute("delete from waitlist where session_id=? and user_id=?", args)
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
    owned(session_row(sid)["org_id"], TEAM)
    people = rows("select user_id,email,attended from bookings join users on users.id=user_id where session_id=?", (sid,))
    if is_demo(g.uid):
        for person in people:
            person["email"] = mask_email(person["email"])
    return jsonify(people)


@app.put("/api/sessions/<int:sid>/participants/<int:uid>/attendance")
@authenticated
def attendance(sid, uid):
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        owned(session["org_id"], TEAM)
        demo_guard()
        if not session["published"]:
            abort(409,"Sesi tidak aktif.")
        if session["starts"] > time.time():
            abort(409, "session has not started")
        result = db().execute("update bookings set attended=1 where session_id=? and user_id=?", (sid,uid))
        if not result.rowcount:
            abort(404, "participant not registered")
        db().execute("insert into attendance_times values (?,?,?) on conflict do nothing",(sid,uid,int(time.time())))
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
        db().execute("insert into profiles values (?,?) on conflict(user_id) do update set payload=excluded.payload",(g.uid,json.dumps(result)))
    return "",204

def iso(seconds):
    return datetime.fromtimestamp(seconds,timezone.utc).isoformat().replace("+00:00","Z")


def session_json(item):
    campus = rows("select campus from session_campus where session_id=?", (item["id"],))
    cancelled = rows("select reason from cancellations where session_id=?", (item["id"],))
    return dict(id=item["id"],activity_id=item["sprint_id"],starts_at=iso(item["starts"]),ends_at=iso(item["ends"]),
                campus=campus[0]["campus"] if campus else "ganesha",location=item["location"],capacity=item["capacity"],
                remaining=item["remaining"],facilitator=item["facilitator"],status="cancelled" if cancelled else "published",cancel_reason=cancelled[0]["reason"] if cancelled else None,
                waitlist_count=db().execute("select count(*) as n from waitlist where session_id=?", (item["id"],)).fetchone()["n"],
                waitlist_position=waitlist_position(item["id"], g.uid) if g.get("uid") else None)


def activity_json(aid):
    found = rows("select p.*,o.name from sprints p join orgs o on o.id=p.org_id where p.id=?", (aid,))
    sessions = rows(CATALOG+" where s.sprint_id=? and (s.published=1 or s.id in (select session_id from cancellations)) order by s.starts,s.id",(aid,))
    if not found or not sessions:
        abort(404,"Kegiatan tidak ditemukan.")
    p = found[0]
    extra = rows("select kind,expectations,requirements,cost,bring_items,dress_code from activity_details where activity_id=?", (aid,))
    details = extra[0] if extra else dict(kind="sprint",expectations="",requirements="",cost=0,bring_items="",dress_code="")
    first = sessions[0]
    return dict(id=aid,provider=dict(id=p["org_id"],name=p["name"],type=provider_type(p["org_id"])), title=p["title"],description=p["activity"],
                level=p["level"],tags=[p["topic"]], duration_min=max(1,(first["ends"]-first["starts"])//60),
                sessions=[session_json(item) for item in sessions],**details)


@app.get("/api/activities/<int:aid>")
@authenticated
def activity_detail(aid):
    activity = activity_json(aid)
    if not provider_visible(activity["provider"]["id"]):
        abort(404,"Kegiatan tidak ditemukan.")
    return activity


@app.get("/api/activities")
@authenticated
def activities():
    result = []
    for row in rows(f"""select distinct s.sprint_id from sessions s join sprints p on p.id=s.sprint_id
                         where s.published=1 and s.starts>? and {VISIBLE_PROVIDER} order by s.sprint_id""",
                    (time.time(),)):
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
    if not org or not provider_visible(pid):
        abort(404)
    active = rows("select distinct sprint_id from sessions s join sprints p on p.id=s.sprint_id where p.org_id=? and s.published=1 and s.starts>?",(pid,time.time()))
    profile = provider_fields(pid)
    if profile["oprec_until"]:
        # The provider selects the last open day in WIB.
        profile["oprec_until"] = profile["oprec_until"]+"T16:59:59Z"
    return dict(**org[0],cover_url=None,**profile,activities=[activity_json(x["sprint_id"]) for x in active])


@app.get("/api/oprec")
def open_recruitments():
    """Providers whose recruitment is still open, soonest deadline first. Public: it is the same
    information the provider already publishes on its profile."""
    today = datetime.now(timezone(timedelta(hours=7))).date().isoformat()
    found = rows(f"""select o.id, o.name, p.category, p.join_url, p.oprec_until from orgs o
                     join provider_profile p on p.org_id=o.id
                     where p.oprec_until is not null and p.oprec_until>=?
                     and not exists(select 1 from provider_moderation m where m.org_id=o.id and m.status!='verified')
                     order by p.oprec_until, o.name""", (today,))
    return jsonify([dict(provider=dict(id=r["id"], name=r["name"], type=provider_type(r["id"])), category=r["category"],
                         join_url=(https_links([r["join_url"]]) or [None])[0] if r["join_url"] else None,
                         # The provider chooses the last open day in WIB, so it closes at 23.59 WIB.
                         oprec_until=r["oprec_until"] + "T16:59:59Z") for r in found])


@app.get("/api/topics")
def topic_choices():
    return jsonify(topic_list())


@app.get("/api/tags")
@authenticated
def tags():
    interests = [dict(slug=r["topic"],label=r["topic"],kind="interest") for r in rows(f"select distinct topic from sprints p where {VISIBLE_PROVIDER} order by topic")]
    return jsonify(interests + [dict(slug=slug,label=label,kind="goal") for slug,label in GOALS.items()])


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
    reason = string(data,"reason",2000)
    with db():
        db().execute("begin immediate")
        # An identical repeat only reopens the moderation queue, so it is ignored.
        if not db().execute("select 1 from reports where user_id=? and activity_id=? and reason=?",(g.uid,aid,reason)).fetchone():
            db().execute("insert into reports values (?,?,?)",(g.uid,aid,reason))
            db().execute("delete from activity_report_reviews where activity_id=?",(aid,))
    return {},201

app.config["MATCH_WEIGHTS"] = {"interest":0.35, "goal":0.25, "duration":0.20, "format":0.10, "campus":0.10}
DAY_PARTS = {"pagi":(0,11), "siang":(11,15), "sore":(15,18), "malam":(18,24)}
WEEKDAYS = ("Senin","Selasa","Rabu","Kamis","Jumat","Sabtu","Minggu")
WIB = timezone(timedelta(hours=7))


def matching_slot(starts, ends, slots):
    local = datetime.fromtimestamp(starts,WIB)
    midnight = local.replace(hour=0,minute=0,second=0,microsecond=0)
    for slot in slots:
        first,last = DAY_PARTS[slot["part"]]
        day = midnight + timedelta(days=(slot["weekday"]-local.weekday()) % 7)
        if (day+timedelta(hours=last)).timestamp() <= starts:
            day += timedelta(days=7)
        if (day+timedelta(hours=first)).timestamp() < ends:
            return f'Cocok dengan jadwal {WEEKDAYS[slot["weekday"]]} {slot["part"]}'


def profile_matches(pref):
    candidates = rows(f"""select s.*,m.goals as match_goals,m.formats as match_formats from ({CATALOG} where {VISIBLE_PROVIDER}) s
        left join activity_preferences m on m.activity_id=s.sprint_id
        where s.published=1 and s.starts>? and (remaining is null or remaining>0)
        and not exists(select 1 from bookings b where b.user_id=? and b.session_id=s.id)
        order by s.starts,s.id""",(time.time(),g.uid))
    result = []
    weights = app.config["MATCH_WEIGHTS"]
    # Compare canonical names, so a profile written as "design" still matches the topic "desain".
    interests = {normalize_topic(item).casefold() for item in pref["interests"]}
    goals, formats = set(pref["goals"]), set(pref["format_prefs"])
    for row in candidates:
        schedule = matching_slot(row["starts"],row["ends"],pref["slots"])
        if not schedule or (pref["experience_level"]=="beginner" and row["level"] not in ("beginner","all")):
            continue
        activity = activity_json(row["sprint_id"])
        activity.pop("sessions")
        session = session_json(row)
        duration = (row["ends"]-row["starts"]+59)//60
        activity["duration_min"] = duration
        topics = {normalize_topic(tag).casefold() for tag in activity["tags"]}
        goal_hits = sorted(goals.intersection(json.loads(row["match_goals"] or "[]")))
        format_hits = sorted(formats.intersection(json.loads(row["match_formats"] or "[]")))
        limit = pref["max_duration_min"]
        contributions = []
        if topics & interests:
            contributions.append((weights["interest"]*len(topics & interests)/len(topics | interests),
                                  "Sesuai minatmu di "+row["topic"]))
        if goal_hits:
            contributions.append((weights["goal"]*len(goal_hits)/len(goals),
                                  "Pas untuk tujuanmu ("+", ".join(GOALS[key] for key in goal_hits)+")"))
        duration_fit = max(0, 1-max(0,duration-limit)/limit)
        if duration_fit:
            contributions.append((weights["duration"]*duration_fit, f"Durasi {duration} menit"))
        if format_hits:
            contributions.append((weights["format"]*len(format_hits)/len(formats),
                                  "Sesuai format pilihanmu ("+", ".join(FORMATS[key] for key in format_hits)+")"))
        if session["campus"] == pref["campus"]:
            contributions.append((weights["campus"],"Di kampus pilihanmu"))
        contributions.sort(key=lambda pair:-pair[0])
        reasons = [reason for _,reason in contributions[:2]] + [schedule]
        score = round(sum(value for value,_ in contributions),6)
        result.append(dict(activity=activity,session=session,score=score,reasons=reasons))
    return sorted(result,key=lambda r:-r["score"])


def checkin_code(secret, tick):
    return hmac.digest(secret, str(tick).encode(), "sha256").hex()[:20]


def checkin_window(session, now):
    if not session["published"] or not session["starts"]-900 <= now <= session["ends"]+1800:
        abort(409, "Check-in sesi ini ditutup.")


@app.get("/api/sessions/<int:sid>/qr")
@authenticated
def session_qr(sid):
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        owned(session["org_id"])
        now = int(time.time())
        checkin_window(session,now)
        db().execute("insert into qr_keys values (?,?) on conflict do nothing",(sid,secrets.token_bytes(32)))
        secret = db().execute("select secret from qr_keys where session_id=?",(sid,)).fetchone()["secret"]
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
        if not booking and (not unlimited or not provider_visible(session["org_id"])):
            abort(403,"Daftar ke sesi ini dahulu.")
        key = rows("select secret from qr_keys where session_id=?",(sid,))
        attempts = rows("select attempts from qr_attempts where user_id=? and bucket=?",(g.uid,now//60))
        if attempts and attempts[0]["attempts"]>=6:
            abort(429,"Terlalu banyak percobaan.")
        if key and any(hmac.compare_digest(code.encode(),checkin_code(key[0]["secret"],tick).encode()) for tick in (now//20,now//20-1)):
            db().execute("insert into bookings(session_id,user_id) values (?,?) on conflict do nothing",(sid,g.uid))
            db().execute("update bookings set attended=1 where session_id=? and user_id=?",(sid,g.uid))
            db().execute("insert into attendance_times values (?,?,?) on conflict do nothing",(sid,g.uid,now))
            at = rows("select at from attendance_times where session_id=? and user_id=?",(sid,g.uid))[0]["at"]
            return {"attended_at":iso(at)}
        db().execute("insert into qr_attempts values (?,?,?) on conflict(user_id) do update set bucket=excluded.bucket,attempts=excluded.attempts",(g.uid,now//60,1+(attempts[0]["attempts"] if attempts else 0)))
    abort(400,"Kode QR tidak valid.")


def booth_row(bid):
    row = db().execute("""select b.id,b.open_house_id,b.org_id,b.secret,o.name as org_name,h.title,h.starts,h.ends,h.published
                          from booths b join open_houses h on h.id=b.open_house_id join orgs o on o.id=b.org_id where b.id=?""", (bid,)).fetchone()
    if not row:
        abort(404, "Booth tidak ditemukan.")
    return row


def booth_window(booth, now):
    if not booth["published"] or not booth["starts"]-900 <= now <= booth["ends"]+1800:
        abort(409, "Open House ini sedang tidak berlangsung.")


def booth_code(secret, tick):
    return hmac.digest(secret, b"booth:"+str(tick).encode(), "sha256").hex()[:20]


def create_booth(open_house_id, org_id):
    """Idempotent: a provider has at most one booth per open house."""
    existing = db().execute("select id from booths where open_house_id=? and org_id=?", (open_house_id, org_id)).fetchone()
    if existing:
        return existing["id"], False
    return db().execute("insert into booths(open_house_id,org_id,secret) values (?,?,?) returning id",
                        (open_house_id, org_id, secrets.token_bytes(32))).fetchone()["id"], True


def open_house_json(row, uid):
    booths = db().execute("select count(*) as n from booths where open_house_id=?", (row["id"],)).fetchone()["n"]
    visited = db().execute("""select count(*) as n from booth_visits v join booths b on b.id=v.booth_id
                              where b.open_house_id=? and v.user_id=?""", (row["id"], uid)).fetchone()["n"]
    return dict(id=row["id"], title=row["title"], starts_at=iso(row["starts"]), ends_at=iso(row["ends"]),
                location=row["location"], campus=row["campus"], booths=booths, visited=visited)


@app.get("/api/open-houses")
@authenticated
def open_houses():
    """Open houses that are running or coming up (finished ones disappear a day after they end)."""
    found = db().execute("select * from open_houses where published=1 and ends>? order by starts, id", (int(time.time())-86400,)).fetchall()
    return jsonify([open_house_json(row, g.uid) for row in found])


@app.get("/api/open-houses/<int:oid>")
@authenticated
def open_house_detail(oid):
    row = db().execute("select * from open_houses where id=? and published=1", (oid,)).fetchone()
    if not row:
        abort(404, "Open House tidak ditemukan.")
    booths = rows("""select b.id,o.id as org_id,o.name,v.at,v.interested from booths b join orgs o on o.id=b.org_id
                     left join booth_visits v on v.booth_id=b.id and v.user_id=?
                     where b.open_house_id=? and not exists(select 1 from provider_moderation m where m.org_id=o.id and m.status!='verified')
                     order by o.name""", (g.uid, oid))
    return jsonify(dict(open_house_json(row, g.uid), booth_list=[dict(
        id=b["id"], provider=dict(id=b["org_id"], name=b["name"], type=provider_type(b["org_id"])),
        category=provider_category(b["org_id"]), visited=b["at"] is not None, interested=bool(b["interested"])) for b in booths]))


def provider_category(org):
    found = rows("select category from provider_profile where org_id=?", (org,))
    return found[0]["category"] if found else ""


@app.get("/api/booths/<int:bid>/qr")
@authenticated
def booth_qr(bid):
    booth = booth_row(bid)
    owned(booth["org_id"])
    now = int(time.time())
    booth_window(booth, now)
    image = segno.make_qr(f"unitry:booth:{bid}:{booth_code(booth['secret'], now//20)}").png_data_uri(scale=5)
    return {"image": image}, 200, {"Cache-Control": "no-store"}


@app.post("/api/booths/<int:bid>/visit")
@authenticated
def booth_visit(bid):
    code = string(body(), "code", 64)
    now = int(time.time())
    with db():
        db().execute("begin immediate")
        booth = booth_row(bid)
        booth_window(booth, now)
        attempts = rows("select attempts from qr_attempts where user_id=? and bucket=?", (g.uid, now//60))
        if attempts and attempts[0]["attempts"] >= 6:
            abort(429, "Terlalu banyak percobaan.")
        if any(hmac.compare_digest(code.encode(), booth_code(booth["secret"], tick).encode()) for tick in (now//20, now//20-1)):
            db().execute("insert into booth_visits(booth_id,user_id,at) values (?,?,?) on conflict do nothing", (bid, g.uid, now))
            at = db().execute("select at from booth_visits where booth_id=? and user_id=?", (bid, g.uid)).fetchone()["at"]
            return {"visited_at": iso(at), "booth": {"id": bid, "name": booth["org_name"], "open_house": booth["title"]}}
        db().execute("insert into qr_attempts values (?,?,?) on conflict(user_id) do update set bucket=excluded.bucket,attempts=excluded.attempts",
                     (g.uid, now//60, 1+(attempts[0]["attempts"] if attempts else 0)))
    abort(400, "Kode QR tidak valid.")


@app.route("/api/booths/<int:bid>/interest", methods=["PUT","DELETE"])
@authenticated
def booth_interest(bid):
    # "Tertarik" means the student chooses to share their email with this unit.
    with db():
        db().execute("begin immediate")
        booth_row(bid)
        if not db().execute("select 1 from booth_visits where booth_id=? and user_id=?", (bid, g.uid)).fetchone():
            abort(409, "Pindai QR booth dulu sebelum menyatakan tertarik.")
        db().execute("update booth_visits set interested=? where booth_id=? and user_id=?", (1 if request.method == "PUT" else 0, bid, g.uid))
    return "", 204


@app.get("/api/booths/<int:bid>/leads")
@authenticated
def booth_leads(bid):
    booth = booth_row(bid)
    owned(booth["org_id"], ("owner","staff"))
    visits = db().execute("select count(*) as n from booth_visits where booth_id=?", (bid,)).fetchone()["n"]
    leads = rows("""select u.email,v.at from booth_visits v join users u on u.id=v.user_id
                    where v.booth_id=? and v.interested=1 order by v.at desc""", (bid,))
    return {"visits": visits, "interested": len(leads), "leads": [dict(email=mask_email(l["email"]) if is_demo(g.uid) else l["email"], at=iso(l["at"])) for l in leads]}, 200, {"Cache-Control": "no-store"}


@app.get("/api/me/booths")
@authenticated
def my_booths():
    found = rows("""select b.id,o.id as org_id,o.name as org_name,h.id as oid,h.title,h.starts,h.ends
                    from booths b join open_houses h on h.id=b.open_house_id join orgs o on o.id=b.org_id
                    left join provider_members m on m.org_id=o.id and m.user_id=?
                    where (o.owner=? or m.user_id=?) and h.published=1 and h.ends>? order by h.starts, o.name""",
                 (g.uid, g.uid, g.uid, int(time.time())-86400))
    return jsonify([dict(id=b["id"], org=dict(id=b["org_id"], name=b["org_name"]),
                         open_house=dict(id=b["oid"], title=b["title"], starts_at=iso(b["starts"]), ends_at=iso(b["ends"]))) for b in found])


@app.get("/api/me/booth-visits")
@authenticated
def my_booth_visits():
    found = rows("""select v.booth_id,v.at,v.interested,h.id as oid,h.title,o.id as org_id,o.name from booth_visits v
                    join booths b on b.id=v.booth_id join open_houses h on h.id=b.open_house_id join orgs o on o.id=b.org_id
                    where v.user_id=? order by v.at desc""", (g.uid,))
    return jsonify([dict(booth_id=v["booth_id"], open_house_id=v["oid"], open_house=v["title"], provider=dict(id=v["org_id"], name=v["name"]),
                         category=provider_category(v["org_id"]), visited_at=iso(v["at"]), interested=bool(v["interested"])) for v in found])


BUDDY_PENDING_LIMIT = 5   # ajakan yang menunggu jawaban sekaligus, per orang
BUDDY_HIDE_AT = 3         # laporan dari tiga orang berbeda menyembunyikan kartu


def buddy_text(data, key, limit, required=True):
    """Alias dan catatan tampil ke orang lain sebelum mereka saling setuju, jadi tidak boleh memuat
    tautan, email, atau nomor telepon. Kontak dititipkan terpisah dan baru terbuka setelah saling setuju."""
    value = data.get(key)
    if value is None or value == "":
        if required:
            abort(400, f"invalid {key}")
        return ""
    if not isinstance(value, str):
        abort(400, f"invalid {key}")
    value = " ".join("".join(ch for ch in value if ch.isprintable() or ch.isspace()).split())
    if len(value) > limit or (required and not value):
        abort(400, f"invalid {key}")
    squeezed = re.sub(r"[\s.\-]", "", value.lower())
    if "@" in value or "http" in squeezed or "www" in squeezed or re.search(r"\d{7,}", squeezed):
        abort(400, "Jangan menulis tautan, email, atau nomor telepon di sini. Kontak dititipkan di kolom kontak.")
    return value


def buddy_gate(sid):
    """Hanya yang terdaftar di sesi yang belum selesai, dan bukan akun demo yang dipakai bersama."""
    if is_demo(g.uid):
        abort(403, "Akun demo tidak bisa memakai fitur teman kegiatan.")
    session = session_row(sid)
    cancelled = db().execute("select 1 from cancellations where session_id=?", (sid,)).fetchone()
    if not session["published"] or cancelled or session["ends"] <= time.time():
        abort(409, "Sesi ini sudah tidak membuka pencarian teman.")
    if not db().execute("select 1 from bookings where session_id=? and user_id=?", (sid, g.uid)).fetchone():
        abort(403, "Daftar ke sesi ini dahulu.")
    return session


def buddy_post(pid):
    post = db().execute("select * from buddy_posts where id=?", (pid,)).fetchone()
    if not post:
        abort(404, "Kartu tidak ditemukan.")
    return post


def buddy_hidden(pid):
    return db().execute("select count(*) as n from buddy_reports where post_id=?", (pid,)).fetchone()["n"] >= BUDDY_HIDE_AT


def clear_buddy(sid, uid):
    db().execute("delete from buddy_requests where session_id=? and (from_user=? or to_user=?)", (sid, uid, uid))
    db().execute("delete from buddy_posts where session_id=? and user_id=?", (sid, uid))


@app.get("/api/sessions/<int:sid>/buddies")
@authenticated
def buddies(sid):
    buddy_gate(sid)
    mine = db().execute("select * from buddy_posts where session_id=? and user_id=?", (sid, g.uid)).fetchone()
    candidates = db().execute("""select p.* from buddy_posts p join bookings b on b.session_id=p.session_id and b.user_id=p.user_id
                                 where p.session_id=? and p.user_id!=? order by p.created, p.id""", (sid, g.uid)).fetchall()
    candidates = [p for p in candidates if not buddy_hidden(p["id"])
                  and not db().execute("select 1 from buddy_reports where post_id=? and user_id=?", (p["id"], g.uid)).fetchone()]
    result = dict(mine=None, others=[], others_count=len(candidates))
    if not mine:
        return result, 200, {"Cache-Control": "no-store"}
    result["mine"] = dict(id=mine["id"], alias=mine["alias"], note=mine["note"], contact=mine["contact"])
    for post in candidates:
        theirs = db().execute("select * from buddy_requests where session_id=? and from_user=? and to_user=?", (sid, post["user_id"], g.uid)).fetchone()
        sent = db().execute("select * from buddy_requests where session_id=? and from_user=? and to_user=?", (sid, g.uid, post["user_id"])).fetchone()
        state, request_id = "none", None
        if (theirs and theirs["status"] == "accepted") or (sent and sent["status"] == "accepted"):
            state = "matched"
        elif theirs and theirs["status"] == "declined":
            continue  # kamu sudah menolaknya; tidak ditawarkan lagi
        elif theirs:
            state, request_id = "received", theirs["id"]
        elif sent:
            state = "sent"  # termasuk yang ditolak: penolakan tidak diberitahukan
        result["others"].append(dict(id=post["id"], alias=post["alias"], note=post["note"], state=state, request_id=request_id,
                                     contact=post["contact"] if state == "matched" else ""))
    return result, 200, {"Cache-Control": "no-store"}


@app.route("/api/sessions/<int:sid>/buddy", methods=["PUT", "DELETE"])
@authenticated
def buddy_opt(sid):
    with db():
        db().execute("begin immediate")
        if request.method == "DELETE":
            session_row(sid)
            clear_buddy(sid, g.uid)
            return "", 204
        buddy_gate(sid)
        data = body()
        alias = buddy_text(data, "alias", 24)
        note = buddy_text(data, "note", 80, required=False)
        contact = data.get("contact")
        if contact in (None, ""):
            contact = ""
        elif not isinstance(contact, str) or len(contact.strip()) > 40 or not contact.strip().isprintable():
            abort(400, "invalid contact")
        else:
            contact = contact.strip()
        db().execute("""insert into buddy_posts(session_id,user_id,alias,note,contact,created) values (?,?,?,?,?,?)
                        on conflict(session_id,user_id) do update set alias=excluded.alias,note=excluded.note,contact=excluded.contact""",
                     (sid, g.uid, alias, note, contact, int(time.time())))
    return "", 204


@app.post("/api/buddy/posts/<int:pid>/request")
@authenticated
def buddy_request(pid):
    with db():
        db().execute("begin immediate")
        post = buddy_post(pid)
        sid = post["session_id"]
        buddy_gate(sid)
        if post["user_id"] == g.uid:
            abort(400, "Tidak bisa mengajak diri sendiri.")
        if not db().execute("select 1 from buddy_posts where session_id=? and user_id=?", (sid, g.uid)).fetchone():
            abort(409, "Buat kartumu dulu sebelum mengajak orang lain.")
        if not db().execute("select 1 from bookings where session_id=? and user_id=?", (sid, post["user_id"])).fetchone() or buddy_hidden(pid):
            abort(404, "Kartu tidak ditemukan.")
        if db().execute("""select 1 from buddy_requests where session_id=? and
                           ((from_user=? and to_user=?) or (from_user=? and to_user=?))""", (sid, g.uid, post["user_id"], post["user_id"], g.uid)).fetchone():
            abort(409, "Sudah ada ajakan antara kalian berdua.")
        pending = db().execute("select count(*) as n from buddy_requests where from_user=? and status='pending'", (g.uid,)).fetchone()["n"]
        if pending >= BUDDY_PENDING_LIMIT:
            abort(429, f"Tunggu jawaban dulu, maksimal {BUDDY_PENDING_LIMIT} ajakan menunggu.")
        rid = db().execute("insert into buddy_requests(session_id,from_user,to_user,status,created) values (?,?,?,'pending',?) returning id",
                           (sid, g.uid, post["user_id"], int(time.time()))).fetchone()["id"]
    return {"id": rid}, 201


@app.put("/api/buddy/requests/<int:rid>")
@authenticated
def buddy_answer(rid):
    accept = body().get("accept")
    if not isinstance(accept, bool):
        abort(400, "invalid accept")
    with db():
        db().execute("begin immediate")
        found = db().execute("select * from buddy_requests where id=? and to_user=?", (rid, g.uid)).fetchone()
        if not found:
            abort(404, "Ajakan tidak ditemukan.")
        buddy_gate(found["session_id"])
        if found["status"] != "pending":
            abort(409, "Ajakan ini sudah dijawab.")
        db().execute("update buddy_requests set status=? where id=?", ("accepted" if accept else "declined", rid))
    return "", 204


@app.post("/api/buddy/posts/<int:pid>/report")
@authenticated
def buddy_report(pid):
    with db():
        db().execute("begin immediate")
        post = buddy_post(pid)
        buddy_gate(post["session_id"])
        if post["user_id"] == g.uid:
            abort(400, "Tidak bisa melaporkan kartu sendiri.")
        db().execute("insert into buddy_reports(post_id,user_id,created) values (?,?,?) on conflict do nothing", (pid, g.uid, int(time.time())))
    return "", 204


@app.get("/api/me/buddy")
@authenticated
def my_buddy():
    now = int(time.time())
    base = """select r.id,r.session_id,r.from_user,r.to_user,s.starts,s.ends,p.title from buddy_requests r
              join sessions s on s.id=r.session_id join sprints p on p.id=s.sprint_id
              where (r.from_user=? or r.to_user=?) and s.ends>? """
    matches, incoming = [], []
    for item in db().execute(base + "and r.status='accepted' order by s.starts", (g.uid, g.uid, now - 86400)).fetchall():
        other = item["to_user"] if item["from_user"] == g.uid else item["from_user"]
        post = db().execute("select alias,contact from buddy_posts where session_id=? and user_id=?", (item["session_id"], other)).fetchone()
        if post:
            matches.append(dict(session_id=item["session_id"], activity_title=item["title"], starts_at=iso(item["starts"]),
                                alias=post["alias"], contact=post["contact"]))
    for item in db().execute(base + "and r.status='pending' and r.to_user=? order by r.created", (g.uid, g.uid, now, g.uid)).fetchall():
        post = db().execute("select alias,note from buddy_posts where session_id=? and user_id=?", (item["session_id"], item["from_user"])).fetchone()
        if post:
            incoming.append(dict(id=item["id"], session_id=item["session_id"], activity_title=item["title"], alias=post["alias"], note=post["note"]))
    return {"matches": matches, "incoming": incoming}, 200, {"Cache-Control": "no-store"}


@app.get("/api/me/passport")
@authenticated
def passport():
    data = rows("""select s.id as session_id,p.title as activity_title,o.name as provider_name,p.topic as category,t.at
        from attendance_times t join sessions s on s.id=t.session_id join sprints p on p.id=s.sprint_id
        join orgs o on o.id=p.org_id where t.user_id=? order by t.at desc""",(g.uid,))
    for item in data:
        item["attended_at"] = iso(item.pop("at"))
        item["kind"] = "stamp"
    # Older clients parse every row as a physical session and award attendance XP.
    if request.args.get("include") == "trial":
        for row in rows("""select l.id,l.content,a.finished_at from trial_attempts a join trial_lessons l
                           on l.id=a.lesson_id where a.user_id=? order by l.id""", (g.uid,)):
            lesson = json.loads(row["content"])
            data.append(dict(kind="trial", lesson_id=row["id"], activity_title=lesson["title"],
                             provider_name="UniTRY", category=lesson["tags"][0], attended_at=iso(row["finished_at"])))
        data.sort(key=lambda stamp: stamp["attended_at"], reverse=True)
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

def provider_type(org):
    return "community" if rows("select 1 from community_providers where org_id=?",(org,)) else "ukm"


def provider_fields(org):
    record = rows("select description,category,join_url,oprec_until from provider_profile where org_id=?", (org,))
    profile = record[0] if record else dict(description="",category="",join_url=None,oprec_until=None)
    return dict(type=provider_type(org),**profile)


@app.route("/api/orgs/<int:org>/profile", methods=["GET","PUT"])
@authenticated
def manage_provider(org):
    owned(org, ("owner",))
    if request.method == "GET":
        return provider_fields(org)
    demo_guard()
    data = body()
    name = string(data,"name")
    description, category = data.get("description",""), data.get("category","")
    link, until = data.get("join_url") or None, data.get("oprec_until") or None
    if any(not isinstance(v,str) or len(v)>2000 for v in (description,category)):
        abort(400,"Profil tidak valid.")
    try:
        if until:
            until = date.fromisoformat(until).isoformat()
        if link and (len(link) > 2000 or urlsplit(link).scheme != "https" or not urlsplit(link).hostname):
            raise ValueError
    except (AttributeError,TypeError,ValueError):
        abort(400,"Tanggal atau tautan rekrutmen tidak valid.")
    with db():
        kind = data.get("type",provider_type(org))
        if kind not in ("ukm","community"):
            abort(400,"Jenis provider tidak valid.")
        if kind == "community":
            db().execute("insert into community_providers values (?) on conflict do nothing",(org,))
        else:
            db().execute("delete from community_providers where org_id=?",(org,))
        db().execute("update orgs set name=? where id=?",(name,org))
        db().execute("insert into provider_profile values (?,?,?,?,?) on conflict(org_id) do update set description=excluded.description,category=excluded.category,join_url=excluded.join_url,oprec_until=excluded.oprec_until",(org,description,category,link,until))
    return "",204


@app.route("/api/orgs/<int:org>/team", methods=["GET","PUT","DELETE"])
@authenticated
def team(org):
    owned(org, ("owner",))
    if request.method == "GET":
        members = rows("select u.email,m.role from provider_members m join users u on m.user_id=u.id where org_id=?",(org,))
        if is_demo(g.uid):
            for member in members:
                member["email"] = mask_email(member["email"])
        return jsonify(members)
    demo_guard()
    data = body()
    email = student_email(data)
    with db():
        found = rows("select u.id from users u join consent c on c.user_id=u.id where u.email=? and c.verified=1",(email,))
        if not found:
            abort(404,"Akun pengurus tidak ditemukan.")
        uid = found[0]["id"]
        if uid == g.uid:
            abort(409,"Pemilik tetap menjadi pengurus.")
        if request.method == "DELETE":
            db().execute("delete from provider_members where org_id=? and user_id=?",(org,uid))
        else:
            role = data.get("role")
            if role not in ("staff","facilitator"):
                abort(400,"Peran tidak valid.")
            db().execute("insert into provider_members values (?,?,?) on conflict(org_id,user_id) do update set role=excluded.role",(org,uid,role))
    return "",204


@app.post("/api/sessions/<int:sid>/cancel")
@authenticated
def cancel_session(sid):
    reason = string(body(),"reason",500)
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        owned(session["org_id"])
        demo_guard()
        if not session["published"] or session["starts"]<=time.time():
            abort(409,"Hanya sesi terbit yang belum mulai bisa dibatalkan.")
        db().execute("insert into cancellations values (?,?)",(sid,reason))
        db().execute("update sessions set published=0 where id=?",(sid,))
        title = rows("select title from sprints where id=?",(session["sprint_id"],))[0]["title"]
        message = f"{title} dibatalkan. {reason}"
        db().execute("""insert into notifications(user_id,kind,session_id,message,created)
                        select user_id,'cancelled',session_id,?,? from bookings where session_id=?""",(message,int(time.time()),sid))
        db().execute("""insert into notifications(user_id,kind,session_id,message,created)
                        select user_id,'cancelled',session_id,?,? from waitlist where session_id=?""",(message,int(time.time()),sid))
        db().execute("delete from waitlist where session_id=?",(sid,))
        db().execute("insert into cancellation_mail select id from notifications where kind='cancelled' and session_id=?",(sid,))
    return "",204


def deliver_cancellation():
    with db() as conn:
        query = """select n.id,u.email,n.message from cancellation_mail q
                   join notifications n on n.id=q.notification_id
                   join users u on u.id=n.user_id order by n.id limit 1"""
        if isinstance(conn, PostgresConnection):
            query += " for update of q skip locked"
        else:
            conn.execute("begin immediate")
        item = conn.execute(query).fetchone()
        if not item:
            return False
        message = EmailMessage()
        message["To"] = item["email"]
        message["Subject"] = "Pembatalan sesi UniTRY"
        message.set_content(item["message"])
        send_email(message, drop_refused=True)
        conn.execute("delete from cancellation_mail where notification_id=?", (item["id"],))
        return True


@app.cli.command("send-pending-mail")
def pending_mail():
    """Deliver queued cancellations using the configured SMTP service."""
    while deliver_cancellation():
        pass


@app.post("/api/orgs/<int:org>/caption-draft")
@authenticated
def caption_draft(org):
    """Reads an event caption into form values. Nothing is saved: the organizer reviews the form first."""
    owned(org, ("owner","staff"))
    caption = body().get("caption")
    if not isinstance(caption, str) or not caption.strip():
        abort(400, "Tempel caption acaranya dulu.")
    if len(caption) > MAX_CAPTION:
        abort(400, f"Caption terlalu panjang (maksimal {MAX_CAPTION} karakter).")
    return jsonify(parse_caption(caption)), 200, {"Cache-Control": "no-store"}


@app.get("/api/internal/cancellation-mail")
def trigger_cancellation_mail():
    secret = os.getenv("CRON_SECRET")
    if not secret or not hmac.compare_digest(request.headers.get("Authorization", "").encode(),
                                             f"Bearer {secret}".encode()):
        abort(401, "Akses penjadwal diperlukan.")
    sent = 0
    for _ in range(5):
        if not deliver_cancellation():
            break
        sent += 1
    return {"sent": sent}, 200, {"Cache-Control": "no-store"}


@app.get("/api/internal/refresh-demo-data")
def trigger_demo_refresh():
    secret = os.getenv("CRON_SECRET")
    if not secret or not hmac.compare_digest(request.headers.get("Authorization", "").encode(),
                                             f"Bearer {secret}".encode()):
        abort(401, "Akses penjadwal diperlukan.")
    from demo_seed import seed_catalog, seed_open_house
    with db():
        db().execute("begin immediate")
        created = seed_catalog(db(), refresh_only=True)
        house = seed_open_house(db(), refresh_only=True) if created is not None else None
    # Only refreshes sample data that was created on purpose earlier; never creates it from nothing.
    return {"refreshed": created is not None, **(created or {}), **({"open_house": house["open_house"]} if house else {})}, 200, {"Cache-Control": "no-store"}


@app.delete("/api/sessions/<int:sid>")
@authenticated
def remove_draft(sid):
    with db():
        db().execute("begin immediate")
        session = session_row(sid)
        owned(session["org_id"])
        if session["published"] or rows("select 1 from cancellations where session_id=?",(sid,)):
            abort(409,"Hanya draf bisa dihapus.")
        db().execute("delete from session_campus where session_id=?",(sid,))
        db().execute("delete from sessions where id=?",(sid,))
    return "",204


@app.delete("/api/sprints/<int:aid>")
@authenticated
def remove_activity(aid):
    with db():
        db().execute("begin immediate")
        owner_of_sprint(aid)
        if rows("select 1 from sessions where sprint_id=?",(aid,)):
            abort(409,"Hapus sesi draf terlebih dahulu.")
        # Views and reports point at the activity; leaving them would make the delete fail with a 500.
        for table in ("activity_events","reports","activity_report_reviews","activity_preferences","activity_details"):
            db().execute(f"delete from {table} where activity_id=?",(aid,))
        db().execute("delete from sprints where id=?",(aid,))
    return "",204


@app.get("/api/sprints/<int:aid>/results")
@authenticated
def activity_results(aid):
    owner_of_sprint(aid)
    return funnel(aid)


def funnel(aid):
    views = rows("select count(distinct user_id) as n from activity_events where activity_id=? and kind='view_activity'",(aid,))[0]["n"]
    counts = rows("""select count(*) as booked,coalesce(sum(attended),0) as attended from bookings b
                     join sessions s on s.id=b.session_id where sprint_id=?""",(aid,))[0]
    anonymous = rows("select coalesce(sum(total),0) as n from anonymous_attendance a join sessions s on s.id=a.session_id where sprint_id=?",(aid,))[0]["n"]
    counts["booked"] += int(anonymous)
    counts["attended"] = int(counts["attended"]) + int(anonymous)
    steps = rows("""select next_step,count(*) as total from reflections r join sessions s on s.id=r.session_id
                    where sprint_id=? group by next_step""",(aid,))
    return dict(views=views,**counts,next_steps=steps,reflections=sum(r["total"] for r in steps),
                continuing=sum(r["total"] for r in steps if r["next_step"] in ("join","another_session","come_again")))


@app.get("/api/orgs/<int:org>/overview")
@authenticated
def overview(org):
    owned(org, TEAM)
    base = " from sessions s join sprints p on p.id=s.sprint_id where p.org_id=?"
    drafts = rows("select count(*) as n"+base+" and s.published=0 and s.id not in (select session_id from cancellations)",(org,))[0]["n"]
    upcoming = rows("select p.title,s.starts"+base+" and s.published=1 and s.starts>? order by s.starts limit 1",(org,time.time()))
    summary = dict(drafts=drafts,next=upcoming[0] if upcoming else None)
    if rows("select 1 from orgs where id=? and owner=?",(org,g.uid)) or rows(
            "select 1 from provider_members where org_id=? and user_id=? and role='staff'",(org,g.uid)):
        totals = dict(views=0, booked=0, attended=0, continuing=0)
        for activity in rows("select id from sprints where org_id=?",(org,)):
            stats = funnel(activity["id"])
            for key in totals:
                totals[key] += stats[key]
        summary["funnel"] = totals
        summary["saved_path_count"] = rows("select count(*) as n from path_steps where step_key=? and state='saved'",
                                           (f"u-org-{org}",))[0]["n"]
        summary["trial_lessons"] = [
            dict(title=json.loads(row["content"])["title"], completed=row["completed"],
                 average_rating=float(row["rating"]) if row["rating"] is not None else None)
            for row in rows("""select l.id,l.content,count(a.lesson_id) as completed,avg(a.rating) as rating
                from trial_lessons l left join trial_attempts a on a.lesson_id=l.id
                where l.provider_id=? group by l.id,l.content order by l.id""", (org,))]
    return summary


@app.get("/")
def landing():
    return render_template("landing.html")


@app.get("/app")
@app.get("/app/")
def student_app():
    # Prebuilt Flutter web release in public/app/, committed as a snapshot: rebuild
    # with `flutter build web --release --base-href=/app/` after mobile/ changes.
    return app.send_static_file("app/index.html")


@app.get("/api/itb-catalog")
def itb_catalog_api():
    return catalog_results(request.args.get("q", ""))


@app.get("/direktori")
def itb_catalog_page():
    query = request.args.get("q", "").strip()
    return render_template("itb_catalog.html", query=query,
                           https_links=https_links, **catalog_results(query))


@app.get("/dashboard")
def dashboard():
    return render_template("dashboard.html", goals=GOALS, formats=FORMATS, topics=topic_list())


@app.get("/dashboard/roster")
def roster_page():
    return render_template("roster.html")


DEMO_PROFILE = {
    "goals": ["coba-skill"], "interests": ["desain"], "format_prefs": ["offline", "small_group"],
    "campus": "ganesha", "experience_level": "beginner", "max_duration_min": 90,
    "slots": [{"weekday": day, "part": part} for day in range(7) for part in ("siang", "sore", "malam")],
}


@app.cli.command("ensure-demo-user")
@click.option("--password", envvar="DEMO_PASSWORD", required=True, help="Demo account password (or set DEMO_PASSWORD).")
def ensure_demo_user(password):
    """Create or reset the public demo account: verified, with a profile, safe to share."""
    if not 8 <= len(password) <= 256:
        raise click.ClickException("Password must be 8 to 256 characters.")
    with db():
        db().execute("begin immediate")
        uid = db().execute("""insert into users(email,password) values (?,?)
                              on conflict(email) do update set password=excluded.password returning id""",
                           (DEMO_EMAIL, generate_password_hash(password))).fetchone()["id"]
        db().execute("""insert into consent values (?,?,?,1) on conflict(user_id) do update set
                        version=excluded.version,verified=1""", (uid,"v1",int(time.time())))
        for table in ("withdrawals","verification"):
            db().execute(f"delete from {table} where user_id=?", (uid,))
        db().execute("insert into profiles values (?,?) on conflict(user_id) do nothing", (uid,json.dumps(DEMO_PROFILE)))
        db().execute("delete from auth_throttle where key=?", ("login:"+DEMO_EMAIL,))
    click.echo(f"Demo account ready: {DEMO_EMAIL}")


@app.cli.command("ensure-demo-organizer")
@click.option("--password", envvar="DEMO_ORGANIZER_PASSWORD", default=None, help="Organizer demo password (or set DEMO_ORGANIZER_PASSWORD). Leave it out to use a random one nobody knows: the dashboard's demo button needs no password.")
def ensure_demo_organizer(password):
    """Create or reset the demo organizer and make it the owner of every sample provider."""
    from demo_seed import SEED_OWNER
    password = password or secrets.token_urlsafe(24)
    if not 8 <= len(password) <= 256:
        raise click.ClickException("Password must be 8 to 256 characters.")
    with db():
        db().execute("begin immediate")
        seed_owner = db().execute("select id from users where email=?", (SEED_OWNER,)).fetchone()
        if not seed_owner:
            raise click.ClickException("Run seed-itb-demo first: there are no sample providers yet.")
        uid = db().execute("""insert into users(email,password) values (?,?)
                              on conflict(email) do update set password=excluded.password returning id""",
                           (DEMO_ORGANIZER, generate_password_hash(password))).fetchone()["id"]
        db().execute("""insert into consent values (?,?,?,1) on conflict(user_id) do update set
                        version=excluded.version,verified=1""", (uid,"v1",int(time.time())))
        for table in ("withdrawals","verification"):
            db().execute(f"delete from {table} where user_id=?", (uid,))
        db().execute("update orgs set owner=? where owner=?", (uid, seed_owner["id"]))
        db().execute("delete from auth_throttle where key=?", ("login:"+DEMO_ORGANIZER,))
        owned = db().execute("select count(*) as n from orgs where owner=?", (uid,)).fetchone()["n"]
    click.echo(f"Demo organizer ready: {DEMO_ORGANIZER} owns {owned} providers")


@app.cli.command("create-open-house")
@click.argument("title")
@click.option("--starts", required=True, help="Waktu mulai, ISO; tanpa zona dibaca sebagai WIB, mis. 2027-08-10T09:00.")
@click.option("--ends", required=True, help="Waktu selesai, format sama.")
@click.option("--location", required=True)
@click.option("--campus", default="ganesha", type=click.Choice(["ganesha", "jatinangor", "cirebon"]))
def create_open_house(title, starts, ends, location, campus):
    """Create an Open House Unit event; add units with add-booth."""
    def parse(value):
        moment = datetime.fromisoformat(value)
        return int((moment if moment.tzinfo else moment.replace(tzinfo=timezone(timedelta(hours=7)))).timestamp())
    try:
        start, end = parse(starts), parse(ends)
    except ValueError as error:
        raise click.ClickException(f"Waktu tidak valid: {error}")
    if end <= start:
        raise click.ClickException("Waktu selesai harus setelah waktu mulai.")
    with db():
        db().execute("begin immediate")
        oid = db().execute("insert into open_houses(title,starts,ends,location,campus,published) values (?,?,?,?,?,1) returning id",
                           (title.strip(), start, end, location.strip(), campus)).fetchone()["id"]
    click.echo(f"Open House {oid} dibuat.")


@app.cli.command("add-booth")
@click.argument("open_house_id", type=int)
@click.argument("org_id", type=int)
def add_booth(open_house_id, org_id):
    """Give a provider a booth (a rotating check-in QR) at an open house. Safe to repeat."""
    with db():
        db().execute("begin immediate")
        if not db().execute("select 1 from open_houses where id=?", (open_house_id,)).fetchone():
            raise click.ClickException("Open House tidak ditemukan.")
        if not db().execute("select 1 from orgs where id=?", (org_id,)).fetchone():
            raise click.ClickException("Provider tidak ditemukan.")
        bid, created = create_booth(open_house_id, org_id)
    click.echo(f"Booth {bid} {'dibuat' if created else 'sudah ada'}.")


@app.cli.command("seed-ohu-demo")
def seed_ohu_demo():
    """Create or extend a running sample Open House with a booth for every sample unit."""
    from demo_seed import seed_open_house
    with db():
        db().execute("begin immediate")
        result = seed_open_house(db())
    click.echo(f"Open House contoh {result['open_house']} siap; {result['booths_added']} booth ditambahkan.")


@app.cli.command("seed-itb-demo")
def seed_itb_demo():
    """Create or refresh sample organizers, activities and sessions based on the ITB catalog."""
    from demo_seed import seed_catalog
    with db():
        db().execute("begin immediate")
        created = seed_catalog(db())
    click.echo(f"Sample data ready: {created['orgs']} organizers, {created['activities']} activities, {created['sessions']} sessions added.")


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
        oid = org["id"] if org else db().execute("insert into orgs(name,owner) values ('UKM Desain (contoh)',?) returning id",(owner["id"],)).fetchone()["id"]
        sprint = db().execute("select id from sprints where org_id=? and title='Coba desain antarmuka'",(oid,)).fetchone()
        aid = sprint["id"] if sprint else db().execute("insert into sprints(org_id,title,activity,topic,level) values (?,'Coba desain antarmuka','Latihan desain bersama mentor','desain','beginner') returning id",(oid,)).fetchone()["id"]
        now = int(time.time())
        existing = db().execute("select id from sessions where sprint_id=? and published=1 and starts>? limit 1",(aid,now)).fetchone()
        sid = existing["id"] if existing else db().execute("insert into sessions(sprint_id,starts,ends,location,facilitator,capacity,published) values (?,?,?,'Ganesha','Tim demo',5,1) returning id",(aid,now+86400,now+89100)).fetchone()["id"]
    click.echo(f"Demo session {sid}")


import trial
trial.register(app, db, authenticated, iso)

import ai_routes  # noqa: E402

ai_routes.core = ai_routes.Core(globals())
app.register_blueprint(ai_routes.ai)
