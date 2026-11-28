"""Modul Single Sign-On (SSO) ITB untuk UniTRY.

Mendukung mode integrasi resmi ITB:
1. Microsoft Entra ID / Azure AD ITB (Tenant ID: db6e1183-4c65-405c-82ce-7cd53fa6e9dc)
   Menggunakan standar OAuth 2.0 PKCE (RFC 7636) - langsung jalan di localhost/web tanpa perlu client secret!
2. CAS ITB (login.itb.ac.id/cas) sebagai opsi alternatif.
"""

import base64
import hashlib
import json
import os
import re
import secrets
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET

ITB_CAS_BASE_URL = "https://login.itb.ac.id/cas"
ITB_CAS_LOGIN_URL = f"{ITB_CAS_BASE_URL}/login"
ITB_CAS_VALIDATE_URL = f"{ITB_CAS_BASE_URL}/p3/serviceValidate"

ITB_TENANT_ID = os.getenv("ITB_SSO_TENANT_ID", "db6e1183-4c65-405c-82ce-7cd53fa6e9dc")
ITB_CLIENT_ID = os.getenv("ITB_SSO_CLIENT_ID", "342255f4-de01-47f5-bddc-b9e5fa9790d6")
ITB_CLIENT_SECRET = os.getenv("ITB_SSO_CLIENT_SECRET", "")

# Pemetaan kode program studi 3 digit pertama NIM mahasiswa ITB
ITB_PRODI_MAP = {
    "101": "Matematika",
    "102": "Fisika",
    "103": "Astronomi",
    "105": "Kimia",
    "106": "Biologi",
    "107": "Sains dan Teknologi Farmasi",
    "116": "Farmasi Klinik dan Komunitas",
    "121": "Teknik Pertambangan",
    "122": "Teknik Perminyakan",
    "123": "Teknik Geofisika",
    "128": "Meteorologi",
    "129": "Oseanografi",
    "130": "Teknik Kimia",
    "131": "Teknik Mesin",
    "132": "Teknik Elektro",
    "133": "Teknik Fisika",
    "134": "Teknik Industri",
    "135": "Teknik Informatika",
    "136": "Teknik Dirgantara",
    "137": "Teknik Material",
    "144": "Manajemen Rekayasa Industri",
    "150": "Teknik Sipil",
    "151": "Teknik Geodesi dan Geomatika",
    "152": "Arsitektur",
    "153": "Teknik Lingkungan",
    "154": "Perencanaan Wilayah dan Kota",
    "170": "Seni Rupa",
    "172": "Kriya",
    "173": "Desain Interior",
    "174": "Desain Komunikasi Visual",
    "175": "Desain Produk",
    "180": "Teknik Tenaga Listrik",
    "181": "Teknik Telekomunikasi",
    "182": "Sistem dan Teknologi Informasi",
    "183": "Teknik Biomedis",
    "190": "Manajemen (SBM)",
    "192": "Kewirausahaan",
}


def is_itb_email(email: str) -> bool:
    """Memeriksa apakah email berasal dari civitas ITB."""
    e = email.strip().lower()
    return bool(re.fullmatch(r"[a-z0-9._%+-]+@(mahasiswa\.)?([a-z0-9-]+\.)?itb\.ac\.id", e))


def extract_itb_identity(raw_user_or_email: str, display_name: str = "") -> dict:
    """Mengurai identitas civitas ITB (NIM, prodi, status mahasiswa/staf)."""
    raw = raw_user_or_email.strip()
    email = raw.lower()
    nim = None
    is_student = False
    is_staff = False
    prodi = None

    if re.fullmatch(r"[0-9]{8}", raw):
        nim = raw
        email = f"{nim}@mahasiswa.itb.ac.id"
        is_student = True
        prodi = ITB_PRODI_MAP.get(nim[:3], f"Prodi {nim[:3]}")
    else:
        student_match = re.search(r"^([0-9]{8})@mahasiswa\.itb\.ac\.id$", email)
        if student_match:
            nim = student_match.group(1)
            is_student = True
            prodi = ITB_PRODI_MAP.get(nim[:3], f"Prodi {nim[:3]}")
        elif is_itb_email(email):
            is_staff = True
            user_part = email.split("@")[0]
            if re.fullmatch(r"[0-9]{8}", user_part):
                nim = user_part
                is_student = True
                is_staff = False
                prodi = ITB_PRODI_MAP.get(nim[:3], f"Prodi {nim[:3]}")
        elif "@" not in email:
            email = f"{email}@itb.ac.id"
            is_staff = True

    name = display_name.strip() if display_name else (f"Mahasiswa ITB ({nim})" if nim else email)

    return {
        "email": email,
        "name": name,
        "nim": nim,
        "prodi": prodi,
        "is_student": is_student,
        "is_staff": is_staff,
        "is_itb": is_itb_email(email),
    }


def generate_pkce() -> tuple[str, str]:
    """Menghasilkan pasangan PKCE verifier dan S256 challenge (RFC 7636)."""
    verifier = secrets.token_urlsafe(64)
    digest = hashlib.sha256(verifier.encode("ascii")).digest()
    challenge = base64.urlsafe_b64encode(digest).decode("ascii").rstrip("=")
    return verifier, challenge


def decode_jwt_unverified(token: str) -> dict:
    """Membaca payload JWT tanpa verifikasi kripto lokal."""
    try:
        parts = token.split(".")
        if len(parts) < 2:
            return {}
        payload = parts[1]
        rem = len(payload) % 4
        if rem > 0:
            payload += "=" * (4 - rem)
        return json.loads(base64.urlsafe_b64decode(payload.encode("ascii")).decode("utf-8"))
    except Exception:
        return {}


# ==========================================
# 1. MICROSOFT ENTRA ID ITB (OAUTH 2.0 PKCE)
# ==========================================


def build_itb_microsoft_auth_url(redirect_uri: str, state: str, code_challenge: str = "") -> str:
    """Membangun URL otorisasi Microsoft OAuth2 v2.0 untuk tenant ITB."""
    params = {
        "client_id": ITB_CLIENT_ID,
        "response_type": "code",
        "redirect_uri": redirect_uri,
        "response_mode": "query",
        "scope": "User.Read openid profile email offline_access",
        "state": state,
    }
    if code_challenge:
        params["code_challenge"] = code_challenge
        params["code_challenge_method"] = "S256"

    return f"https://login.microsoftonline.com/{ITB_TENANT_ID}/oauth2/v2.0/authorize?{urllib.parse.urlencode(params)}"


def exchange_itb_microsoft_code(code: str, redirect_uri: str, code_verifier: str = "") -> dict:
    """Menukar authorization code Microsoft OAuth dengan access token / id_token."""
    token_url = f"https://login.microsoftonline.com/{ITB_TENANT_ID}/oauth2/v2.0/token"
    params = {
        "client_id": ITB_CLIENT_ID,
        "grant_type": "authorization_code",
        "code": code,
        "redirect_uri": redirect_uri,
        "scope": "User.Read openid profile email offline_access",
    }
    if code_verifier:
        params["code_verifier"] = code_verifier
    if ITB_CLIENT_SECRET:
        params["client_secret"] = ITB_CLIENT_SECRET

    body_data = urllib.parse.urlencode(params).encode("utf-8")
    req = urllib.request.Request(
        token_url,
        data=body_data,
        headers={"Content-Type": "application/x-www-form-urlencoded", "User-Agent": "UniTRY-App/1.0"},
    )
    with urllib.request.urlopen(req, timeout=10) as resp:
        token_data = json.loads(resp.read().decode("utf-8"))
        access_token = token_data.get("access_token")
        id_token = token_data.get("id_token")

    email = ""
    display_name = ""

    # 1. Ekstrak dari id_token jika tersedia
    if id_token:
        claims = decode_jwt_unverified(id_token)
        # The token came straight from Microsoft's token endpoint over TLS, so its signature is
        # not re-checked. Still make sure it was issued by the ITB tenant for this application.
        if claims.get("tid") not in (None, ITB_TENANT_ID) or claims.get("aud") not in (None, ITB_CLIENT_ID):
            raise ValueError("Token Microsoft bukan untuk tenant ITB atau aplikasi ini.")
        email = claims.get("email") or claims.get("preferred_username") or claims.get("upn") or ""
        display_name = claims.get("name") or ""

    # 2. Ambil dari Microsoft Graph API jika email belum didapat
    if access_token and not email:
        graph_req = urllib.request.Request(
            "https://graph.microsoft.com/v1.0/me",
            headers={"Authorization": f"Bearer {access_token}", "Accept": "application/json"},
        )
        with urllib.request.urlopen(graph_req, timeout=10) as resp:
            profile = json.loads(resp.read().decode("utf-8"))
            email = profile.get("mail") or profile.get("userPrincipalName") or ""
            display_name = profile.get("displayName") or display_name

    if not email:
        raise ValueError("Gagal membaca email civitas ITB dari akun Microsoft.")

    return extract_itb_identity(email, display_name)


# ==========================================
# 2. CAS ITB PROTOCOL (login.itb.ac.id/cas)
# ==========================================


def build_itb_cas_login_url(service_url: str) -> str:
    """Membuat URL redirect ke CAS ITB."""
    params = urllib.parse.urlencode({"service": service_url})
    return f"{ITB_CAS_LOGIN_URL}?{params}"


def parse_itb_cas_xml(xml_text: str) -> dict | None:
    """Mem-parse XML respons validasi tiket dari CAS ITB."""
    if "authenticationSuccess" not in xml_text:
        return None
    try:
        root = ET.fromstring(xml_text)
        ns = {"cas": "http://www.yale.edu/tp/cas"}
        user_elem = root.find(".//cas:user", ns)
        if user_elem is None or not user_elem.text:
            return None
        user = user_elem.text.strip()

        mail_elem = root.find(".//cas:mail", ns)
        if mail_elem is None:
            mail_elem = root.find(".//cas:email", ns)
        mail = mail_elem.text.strip() if (mail_elem is not None and mail_elem.text) else None

        name_elem = root.find(".//cas:cn", ns)
        if name_elem is None:
            name_elem = root.find(".//cas:displayName", ns)
        if name_elem is None:
            name_elem = root.find(".//cas:nama", ns)
        name = name_elem.text.strip() if (name_elem is not None and name_elem.text) else None

        effective_user = mail or user
        return extract_itb_identity(effective_user, name or "")
    except Exception:
        return None


def validate_itb_cas_ticket(service_url: str, ticket: str) -> dict:
    """Menghubungi server CAS ITB untuk memvalidasi tiket servis."""
    query = urllib.parse.urlencode({"service": service_url, "ticket": ticket})
    endpoint = f"{ITB_CAS_VALIDATE_URL}?{query}"

    req = urllib.request.Request(
        endpoint,
        headers={"Accept": "application/xml, text/xml", "User-Agent": "UniTRY-App/1.0"},
    )
    with urllib.request.urlopen(req, timeout=10) as response:
        content = response.read().decode("utf-8")
        parsed = parse_itb_cas_xml(content)
        if not parsed:
            raise ValueError("Tiket autentikasi CAS ITB tidak valid atau sudah kedaluwarsa.")
        return parsed
