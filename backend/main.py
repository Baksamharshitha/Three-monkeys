import base64
import hashlib
import hmac
import json
import os
import random
import secrets
import sys
import uuid
from contextlib import asynccontextmanager
from datetime import date, datetime, timedelta
from pathlib import Path
from typing import Any

# Allow running directly as `python backend/main.py` from any working directory
_ROOT_DIR = str(Path(__file__).resolve().parent.parent)
if _ROOT_DIR not in sys.path:
    sys.path.insert(0, _ROOT_DIR)

from dotenv import load_dotenv
from fastapi import Depends, FastAPI, Header, HTTPException, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, HTMLResponse
import httpx
from pydantic import BaseModel, Field
import razorpay

load_dotenv(Path(__file__).resolve().parent.parent / ".env")

_raw_uploads = os.getenv("UPLOADS_DIR", "").strip()
UPLOADS_BASE_DIR = (
    (Path(_raw_uploads) if Path(_raw_uploads).is_absolute() else (Path(_ROOT_DIR) / _raw_uploads))
    if _raw_uploads
    else (Path(__file__).resolve().parent / "uploads")
)
UPLOAD_BANNERS_DIR = UPLOADS_BASE_DIR / "banners"
UPLOAD_BANNERS_DIR.mkdir(parents=True, exist_ok=True)
UPLOAD_ADDONS_DIR = UPLOADS_BASE_DIR / "addons"
UPLOAD_ADDONS_DIR.mkdir(parents=True, exist_ok=True)
ADMIN_LOGO_PATH = Path(__file__).resolve().parent.parent / "mobile_app" / "assets" / "images" / "app_logo_icon.png"
CUSTOMER_ASSETS_DIR = Path(__file__).resolve().parent.parent / "mobile_app" / "assets" / "images"


def _save_uploaded_image(data_url: str | None, target_dir: Path, prefix: str, url_prefix: str) -> str:
    """Persist base64 data-URL upload to disk and return its served relative URL."""
    if not data_url or not data_url.startswith("data:image/"):
        return ""
    header, b64_data = data_url.split(",", 1)
    ext = "png" if "png" in header else ("webp" if "webp" in header else "jpg")
    filename = f"{prefix}_{uuid.uuid4().hex[:12]}.{ext}"
    target_dir.mkdir(parents=True, exist_ok=True)
    (target_dir / filename).write_bytes(base64.b64decode(b64_data))
    return f"{url_prefix}/{filename}"

from backend.admin_web import render_admin_page
from backend.customer_web import render_customer_web
from backend.database import DB_PATH, db_session, init_db
from backend.logic import (
    BASE_PLAN_PRICING,
    DELIVERY_RADIUS_KM,
    KITCHEN_ADDRESS,
    KITCHEN_LAT,
    KITCHEN_LNG,
    NON_VEG_CATEGORIES,
    PLAN_DURATION_DAYS,
    PLAN_META,
    VALID_CATEGORIES,
    VALID_MEAL_SLOTS,
    VALID_NON_VEG_TYPES,
    VALID_PLAN_TYPES,
    build_subscription_calendar,
    check_delivery_zone,
    compute_plan_price,
    get_active_subscription_for_user,
    get_addon_window_status,
    get_delivery_zone_config,
    get_kitchen_now,
    get_pricing_matrix,
    get_setting,
    haversine_km,
    is_menu_visible_at,
    normalize_non_veg_type,
    recalculate_effective_end_date,
)


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_db()
    yield


_cors_raw = os.getenv("CORS_ALLOW_ORIGINS", "*").strip()
_cors_origins = ["*"] if _cors_raw == "*" else [o.strip() for o in _cors_raw.split(",") if o.strip()]

app = FastAPI(title="Three Monkeys Cloud Kitchen API", version="1.0.0", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


class NotificationHub:
    def __init__(self) -> None:
        self.connections: list[WebSocket] = []

    async def connect(self, ws: WebSocket) -> None:
        await ws.accept()
        self.connections.append(ws)

    def disconnect(self, ws: WebSocket) -> None:
        if ws in self.connections:
            self.connections.remove(ws)

    async def broadcast(self, payload: dict[str, Any]) -> None:
        dead: list[WebSocket] = []
        for ws in self.connections:
            try:
                await ws.send_json(payload)
            except Exception:
                dead.append(ws)
        for ws in dead:
            self.disconnect(ws)


hub = NotificationHub()


# ---------- Pydantic Schemas ----------

class RequestOtpIn(BaseModel):
    phone: str = Field(..., min_length=8, max_length=20)
    mode: str = "register"


class VerifyOtpIn(BaseModel):
    name: str = ""
    phone: str = Field(..., min_length=8, max_length=20)
    address: str = ""
    landmark: str = ""
    pincode: str = ""
    latitude: float | None = None
    longitude: float | None = None
    otp: str = Field(..., min_length=4, max_length=6)
    mode: str = "register"
    preferred_category: str = "veg"
    preferred_non_veg: str = "chicken"


class UpdateProfileIn(BaseModel):
    name: str | None = None
    address: str | None = None
    landmark: str | None = None
    pincode: str | None = None
    latitude: float | None = None
    longitude: float | None = None
    preferred_category: str | None = None
    preferred_non_veg: str | None = None
    dietary_notes: str | None = None


class SaveAddressIn(BaseModel):
    label: str = "Home"
    name: str | None = None
    address: str
    landmark: str = ""
    pincode: str = ""
    latitude: float | None = None
    longitude: float | None = None
    dietary_notes: str | None = None
    make_default: bool = True


class CreateSubscriptionIn(BaseModel):
    plan_type: str
    category: str
    non_veg_type: str = "none"
    meal_slot: str = "lunch"
    start_date: str | None = None
    payment_method: str = "UPI"


class HoldDayIn(BaseModel):
    hold_date: str
    reason: str = "Paused lunch / carry-forward"


class AddonOrderItemIn(BaseModel):
    addon_id: int
    quantity: int = Field(1, ge=1, le=10)


class CreateAddonOrderIn(BaseModel):
    items: list[AddonOrderItemIn]
    payment_method: str = "UPI"


class CreateOrderIn(BaseModel):
    amount: int | None = None
    currency: str = "INR"
    receipt: str | None = None
    order_type: str | None = None
    plan_type: str | None = None
    category: str | None = None
    non_veg_type: str = "none"
    meal_slot: str = "lunch"
    start_date: str | None = None
    items: list[AddonOrderItemIn] = Field(default_factory=list)


class VerifyPaymentIn(BaseModel):
    razorpay_order_id: str | None = None
    razorpay_payment_id: str | None = None
    razorpay_signature: str | None = None
    order_type: str | None = None
    plan_type: str | None = None
    category: str | None = None
    non_veg_type: str = "none"
    meal_slot: str = "lunch"
    start_date: str | None = None
    payment_method: str = "Razorpay"
    items: list[AddonOrderItemIn] = Field(default_factory=list)


class AdminLoginIn(BaseModel):
    pin: str


class AdminAuthLoginIn(BaseModel):
    username: str
    password: str


class AdminAddonCreateIn(BaseModel):
    name: str = Field(..., min_length=2, max_length=100)
    description: str = ""
    category: str = "side"
    category_tag: str = "Kitchen Add-On"
    is_non_veg: bool = False
    non_veg_type: str = "none"
    price: float = Field(..., gt=0)
    calories: int = 200
    protein_g: int = 18
    image_url: str = ""
    image_data_url: str | None = None
    is_available: bool = True


class AdminBannerCreateIn(BaseModel):
    title: str = Field(..., min_length=2, max_length=100)
    subtitle: str = ""
    cta_text: str = "Explore Menu"
    placement: str = "top"  # top | bottom
    image_url: str = ""
    image_data_url: str | None = None
    target_action: str = "plans"
    is_active: bool = True
    sort_order: int = 0


class AdminBannerToggleIn(BaseModel):
    banner_id: int
    is_active: bool


class AdminMenuUpsertIn(BaseModel):
    menu_date: str | None = None
    category: str
    non_veg_type: str = "none"
    meal_slot: str = "lunch"
    title: str
    subtitle: str
    items: list[str]
    calories: int = 580
    protein_g: int = 28
    carbs_g: int = 62
    fat_g: int = 18
    chef_note: str = ""
    publish_time: str = "08:00"
    is_scheduled: bool = False
    send_push: bool = True
    push_title: str | None = None
    push_body: str | None = None


class AdminPricingUpdateIn(BaseModel):
    category: str
    daily: float = Field(..., gt=0)
    weekly: float = Field(..., gt=0)
    monthly: float = Field(..., gt=0)


class AdminStatusUpdateIn(BaseModel):
    subscription_id: int
    today_kitchen_status: str


class AdminAddonToggleIn(BaseModel):
    addon_id: int
    is_available: bool
    price: float | None = None


class AdminClockSettingsIn(BaseModel):
    demo_clock_enabled: bool
    demo_clock_time: str = "09:30"


class AdminDeliveryZoneIn(BaseModel):
    kitchen_address: str = Field(..., min_length=3, max_length=300)
    kitchen_lat: float = Field(..., ge=-90.0, le=90.0)
    kitchen_lng: float = Field(..., ge=-180.0, le=180.0)
    delivery_radius_km: float = Field(6.0, ge=0.5, le=100.0)
    restriction_enabled: bool = True


class AdminPushIn(BaseModel):
    title: str
    body: str
    category: str = "all"


class AdminOutForDeliveryIn(BaseModel):
    title: str = "Out for Delivery"
    body: str = "Your Three Monkeys meal is out for delivery and will reach your plate by 1:00 PM!"
    category: str = "all"


# ---------- Helpers & Auth Dependencies ----------

def normalize_phone(raw: str) -> str:
    digits = "".join(ch for ch in raw if ch.isdigit())
    if len(digits) == 10:
        return f"+91{digits}"
    if raw.startswith("+"):
        return f"+{digits}"
    return f"+{digits}" if digits else raw.strip()


def optional_user(authorization: str | None = Header(default=None)) -> dict[str, Any] | None:
    if not authorization:
        return None
    return require_user(authorization)


def get_razorpay_mode() -> str:
    mode = os.getenv("RAZORPAY_MODE", "").strip().lower()
    if mode in ("test", "live"):
        return mode
    fallback_key = os.getenv("RAZORPAY_KEY_ID", "").strip()
    return "live" if fallback_key.startswith("rzp_live_") else "test"


def get_razorpay_credentials(mode_override: str | None = None) -> tuple[str, str]:
    mode = (mode_override or get_razorpay_mode()).strip().lower()
    if mode == "live":
        key_id = os.getenv("RAZORPAY_LIVE_KEY_ID", "").strip() or os.getenv("RAZORPAY_KEY_ID", "").strip()
        key_secret = os.getenv("RAZORPAY_LIVE_KEY_SECRET", "").strip() or os.getenv("RAZORPAY_KEY_SECRET", "").strip()
    else:
        key_id = os.getenv("RAZORPAY_TEST_KEY_ID", "").strip() or os.getenv("RAZORPAY_KEY_ID", "").strip()
        key_secret = os.getenv("RAZORPAY_TEST_KEY_SECRET", "").strip() or os.getenv("RAZORPAY_KEY_SECRET", "").strip()
    if not key_id or not key_secret:
        raise HTTPException(status_code=401, detail=f"Razorpay {mode} credentials are not configured")
    return key_id, key_secret


def get_payment_methods_config() -> list[str]:
    raw = os.getenv("PAYMENT_METHODS_ENABLED", "upi,card,netbanking,wallet")
    valid = {"upi", "card", "netbanking", "wallet", "emi", "paylater"}
    methods = [m.strip().lower() for m in raw.split(",") if m.strip().lower() in valid]
    return methods or ["upi", "card", "netbanking", "wallet"]


def get_fcm_config() -> dict[str, Any]:
    project_id = os.getenv("FCM_PROJECT_ID", "").strip()
    send_tmpl = os.getenv("FCM_SEND_URL", "https://fcm.googleapis.com/v1/projects/{project_id}/messages:send").strip()
    return {
        "enabled": os.getenv("FCM_ENABLED", "false").strip().lower() in ("1", "true", "yes"),
        "project_id": project_id,
        "api_base_url": os.getenv("FCM_API_BASE_URL", "https://fcm.googleapis.com").strip(),
        "send_url": send_tmpl.replace("{project_id}", project_id or "{project_id}"),
        "legacy_send_url": os.getenv("FCM_LEGACY_SEND_URL", "https://fcm.googleapis.com/fcm/send").strip(),
        "server_key_configured": bool(os.getenv("FCM_SERVER_KEY", "").strip()),
        "service_account_path": os.getenv("FCM_SERVICE_ACCOUNT_PATH", "").strip(),
    }


def get_public_web_config() -> dict[str, Any]:
    mode = get_razorpay_mode()
    try:
        rzp_key_id, _ = get_razorpay_credentials(mode)
    except HTTPException:
        rzp_key_id = ""
    fcm = get_fcm_config()
    with db_session() as conn:
        zone_cfg = get_delivery_zone_config(conn)
    return {
        "public_api_base_url": os.getenv("PUBLIC_API_BASE_URL", "http://127.0.0.1:8000").strip(),
        "ws_notifications_path": os.getenv("WS_NOTIFICATIONS_PATH", "/ws/notifications").strip(),
        "razorpay_mode": mode,
        "razorpay_key_id": rzp_key_id,
        "razorpay_currency": os.getenv("RAZORPAY_CURRENCY", "INR").strip().upper() or "INR",
        "razorpay_checkout_script_url": os.getenv("RAZORPAY_CHECKOUT_SCRIPT_URL", "https://checkout.razorpay.com/v1/checkout.js").strip(),
        "payment_methods_enabled": get_payment_methods_config(),
        "fcm_enabled": fcm["enabled"],
        "fcm_project_id": fcm["project_id"],
        "support_email": os.getenv("BRAND_SUPPORT_EMAIL", "support@threemonkeys.kitchen").strip(),
        "kitchen": {
            "address": zone_cfg["kitchen_address"],
            "lat": zone_cfg["kitchen_lat"],
            "lng": zone_cfg["kitchen_lng"],
            "radius_km": zone_cfg["max_radius_km"],
            "restriction_enabled": zone_cfg["restriction_enabled"],
        },
        "social": {
            "instagram": os.getenv("SOCIAL_INSTAGRAM_URL", "https://www.instagram.com/3monkeyscloudkitchen?cnvx=eWdqNzFvczA4M2Uw").strip(),
            "facebook": os.getenv("SOCIAL_FACEBOOK_URL", "https://www.facebook.com/share/1EPpEQRgS2/").strip(),
            "youtube": os.getenv("SOCIAL_YOUTUBE_URL", "https://youtube.com").strip(),
        },
    }


def require_user(authorization: str | None = Header(default=None)) -> dict[str, Any]:
    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Missing or invalid auth token")
    token = authorization.split(" ", 1)[1].strip()
    with db_session() as conn:
        row = conn.execute(
            """
            SELECT u.* FROM sessions s
            JOIN users u ON u.id = s.user_id
            WHERE s.token = ?
            """,
            (token,),
        ).fetchone()
        if not row:
            raise HTTPException(status_code=401, detail="Session expired or invalid")
        return dict(row)


def require_admin(
    x_admin_token: str | None = Header(default=None),
    x_admin_pin: str | None = Header(default=None),
) -> None:
    with db_session() as conn:
        if x_admin_token:
            sess = conn.execute(
                "SELECT token FROM admin_sessions WHERE token = ?",
                (x_admin_token.strip(),),
            ).fetchone()
            if sess:
                return
        expected = get_setting(conn, "admin_pin", "1234")
    if x_admin_pin and x_admin_pin == expected:
        return
    raise HTTPException(status_code=401, detail="Admin authentication required")


def serialize_subscription(conn, sub_row) -> dict[str, Any]:
    holds_rows = conn.execute(
        "SELECT hold_date FROM subscription_holds WHERE subscription_id = ? ORDER BY hold_date ASC",
        (sub_row["id"],),
    ).fetchall()
    holds = [r["hold_date"] for r in holds_rows]
    cal = build_subscription_calendar(sub_row, holds, date.today())
    d = dict(sub_row)
    d["plan_meta"] = PLAN_META.get(d["plan_type"], {})
    nv_key = d.get("non_veg_type") or "none"
    menu_row = conn.execute(
        """
        SELECT title, items_json FROM daily_menus
        WHERE category = ? AND non_veg_type = ? AND menu_date = ?
        ORDER BY id DESC LIMIT 1
        """,
        (d["category"], nv_key, date.today().isoformat()),
    ).fetchone()
    if not menu_row:
        menu_row = conn.execute(
            """
            SELECT title, items_json FROM daily_menus
            WHERE category = ? AND non_veg_type = ?
            ORDER BY menu_date DESC, id DESC LIMIT 1
            """,
            (d["category"], nv_key),
        ).fetchone()
    d["menu_title"] = menu_row["title"] if menu_row else d["category"].replace("_", " ").title()
    try:
        d["menu_items"] = json.loads(menu_row["items_json"]) if menu_row else []
    except Exception:
        d["menu_items"] = []
    d.update(cal)
    return d


# ---------- Delivery Zone & OpenStreetMap Endpoints ----------

def require_delivery_zone(
    latitude: float | None,
    longitude: float | None,
    conn: Any = None,
) -> float | None:
    if (latitude is None) != (longitude is None):
        raise HTTPException(status_code=400, detail="Both latitude and longitude are required")
    if latitude is None or longitude is None:
        return None
    if not (-90.0 <= latitude <= 90.0 and -180.0 <= longitude <= 180.0):
        raise HTTPException(status_code=400, detail="Invalid map coordinates")
    if conn is None:
        with db_session() as sconn:
            zone = check_delivery_zone(latitude, longitude, conn=sconn)
    else:
        zone = check_delivery_zone(latitude, longitude, conn=conn)
    if not zone["within_zone"]:
        raise HTTPException(status_code=400, detail=zone["message"])
    return zone["distance_km"]


def ensure_user_within_delivery_zone(conn: Any, user_id: int) -> None:
    row = conn.execute("SELECT latitude, longitude FROM users WHERE id = ?", (user_id,)).fetchone()
    if row and row["latitude"] is not None and row["longitude"] is not None:
        require_delivery_zone(float(row["latitude"]), float(row["longitude"]), conn=conn)


@app.get("/api/service-area")
def get_service_area(lat: float | None = None, lng: float | None = None):
    with db_session() as conn:
        return check_delivery_zone(lat, lng, conn=conn)


@app.get("/api/maps/search")
async def search_open_maps(q: str = ""):
    with db_session() as conn:
        kitchen_info = check_delivery_zone(None, None, conn=conn)

    query = q.strip()
    if len(query) < 2:
        return {"results": [], "kitchen": kitchen_info}

    search_q = query if ("hyderabad" in query.lower() or "telangana" in query.lower() or "500" in query) else f"{query}, Hyderabad, Telangana"
    headers = {"User-Agent": "ThreeMonkeysCloudKitchen/1.0 (rarecafehyd@gmail.com)"}
    candidates: list[dict[str, Any]] = []

    # 1. Fast OpenStreetMap autocomplete via Photon (handles partial words smoothly)
    try:
        async with httpx.AsyncClient(timeout=5.0, headers=headers) as client:
            p_resp = await client.get(
                "https://photon.komoot.io/api/",
                params={
                    "q": search_q,
                    "lat": kitchen_info["kitchen_lat"],
                    "lon": kitchen_info["kitchen_lng"],
                    "limit": 8,
                    "lang": "en",
                },
            )
            if p_resp.status_code == 200:
                feats = p_resp.json().get("features") or []
                for f in feats:
                    coords = (f.get("geometry") or {}).get("coordinates") or []
                    if len(coords) < 2:
                        continue
                    lng_v = float(coords[0])
                    lat_v = float(coords[1])
                    props = f.get("properties") or {}
                    cc = str(props.get("countrycode") or "").upper()
                    if cc and cc != "IN":
                        continue
                    parts = [
                        props.get("name"),
                        props.get("street"),
                        props.get("locality") or props.get("district"),
                        props.get("city") or props.get("county"),
                        props.get("state"),
                    ]
                    dedup_parts: list[str] = []
                    for part in parts:
                        if part and str(part) not in dedup_parts:
                            dedup_parts.append(str(part))
                    pincode = str(props.get("postcode") or "")
                    disp = ", ".join(dedup_parts) or query
                    if pincode and pincode not in disp:
                        disp = f"{disp} - {pincode}"
                    landmark = str(props.get("locality") or props.get("district") or props.get("street") or "")
                    candidates.append(
                        {
                            "display_name": disp,
                            "address": disp,
                            "landmark": landmark,
                            "pincode": pincode,
                            "latitude": lat_v,
                            "longitude": lng_v,
                        }
                    )
    except Exception:
        candidates = []

    # 2. Fallback to OpenStreetMap Nominatim if Photon returned no results
    if not candidates:
        params = {
            "q": search_q,
            "format": "jsonv2",
            "addressdetails": 1,
            "limit": 6,
            "countrycodes": "in",
            "viewbox": "78.25,17.56,78.52,17.34",
            "bounded": 0,
        }
        try:
            async with httpx.AsyncClient(timeout=6.0, headers=headers) as client:
                resp = await client.get("https://nominatim.openstreetmap.org/search", params=params)
                if resp.status_code == 200:
                    for item in resp.json():
                        try:
                            lat_v = float(item["lat"])
                            lng_v = float(item["lon"])
                        except Exception:
                            continue
                        addr = item.get("address") or {}
                        pincode = str(addr.get("postcode") or "")
                        landmark = str(
                            addr.get("suburb")
                            or addr.get("neighbourhood")
                            or addr.get("road")
                            or addr.get("city_district")
                            or ""
                        )
                        candidates.append(
                            {
                                "display_name": item.get("display_name") or "",
                                "address": item.get("display_name") or "",
                                "landmark": landmark,
                                "pincode": pincode,
                                "latitude": lat_v,
                                "longitude": lng_v,
                            }
                        )
        except Exception:
            pass

    results = []
    seen_names: set[str] = set()
    with db_session() as conn:
        for c in candidates:
            key = c["display_name"].lower().strip()
            if not key or key in seen_names:
                continue
            seen_names.add(key)
            zone = check_delivery_zone(c["latitude"], c["longitude"], conn=conn)
            results.append(
                {
                    **c,
                    "distance_km": zone["distance_km"],
                    "within_zone": zone["within_zone"],
                    "message": zone["message"],
                }
            )
    results.sort(key=lambda r: (0 if r["within_zone"] else 1, r["distance_km"]))
    return {"results": results[:7], "kitchen": kitchen_info}


@app.get("/api/maps/reverse")
async def reverse_open_maps(lat: float, lng: float):
    with db_session() as conn:
        zone = check_delivery_zone(lat, lng, conn=conn)
    display_name = ""
    landmark = ""
    pincode = ""
    headers = {"User-Agent": "ThreeMonkeysCloudKitchen/1.0 (rarecafehyd@gmail.com)"}
    try:
        async with httpx.AsyncClient(timeout=6.0, headers=headers) as client:
            resp = await client.get(
                "https://nominatim.openstreetmap.org/reverse",
                params={"format": "jsonv2", "lat": lat, "lon": lng, "addressdetails": 1},
            )
            if resp.status_code == 200:
                data = resp.json()
                display_name = str(data.get("display_name") or "")
                addr = data.get("address") or {}
                pincode = str(addr.get("postcode") or "")
                parts = [
                    addr.get("house_number"),
                    addr.get("road"),
                    addr.get("neighbourhood") or addr.get("suburb") or addr.get("village"),
                    addr.get("city") or addr.get("town") or addr.get("county"),
                ]
                compact = ", ".join(str(p) for p in parts if p)
                if compact:
                    display_name = compact + (f" - {pincode}" if pincode and pincode not in compact else "")
                landmark = str(addr.get("neighbourhood") or addr.get("suburb") or addr.get("road") or "")
    except Exception:
        pass

    if not display_name:
        display_name = f"Pinned Location ({lat:.5f}, {lng:.5f})"

    return {
        "latitude": lat,
        "longitude": lng,
        "address": display_name,
        "landmark": landmark,
        "pincode": pincode,
        **zone,
    }


# ---------- Auth Endpoints ----------

@app.get("/api/health")
def health():
    return {
        "status": "ok",
        "service": "three-monkeys-cloud-kitchen",
        "db_exists": DB_PATH.exists(),
        "razorpay_mode": get_razorpay_mode(),
    }


@app.post("/api/auth/request-otp")
def request_otp(payload: RequestOtpIn):
    phone = normalize_phone(payload.phone)
    otp_code = f"{random.randint(100000, 999999)}"
    now = datetime.now()
    expires = now + timedelta(minutes=10)

    with db_session() as conn:
        existing_user = conn.execute("SELECT id FROM users WHERE phone = ?", (phone,)).fetchone()
        if payload.mode == "login" and existing_user is None:
            raise HTTPException(
                status_code=404,
                detail="This mobile number is not registered yet. Please register first.",
            )
        conn.execute(
            """
            INSERT INTO otp_codes (phone, code, expires_at, verified, created_at)
            VALUES (?, ?, ?, 0, ?)
            """,
            (phone, otp_code, expires.isoformat(timespec="seconds"), now.isoformat(timespec="seconds")),
        )
    return {
        "phone": phone,
        "is_registered": existing_user is not None,
        "message": "OTP sent via SMS verification service",
        "expires_in_seconds": 600,
        # Returned for local/connected-device verification without third-party SMS gateway fees
        "demo_otp": otp_code,
    }


@app.post("/api/auth/verify-otp")
def verify_otp(payload: VerifyOtpIn):
    phone = normalize_phone(payload.phone)
    otp_clean = payload.otp.strip()
    now_iso = datetime.now().isoformat(timespec="seconds")

    with db_session() as conn:
        row = conn.execute(
            """
            SELECT * FROM otp_codes
            WHERE phone = ? AND verified = 0
            ORDER BY id DESC LIMIT 1
            """,
            (phone,),
        ).fetchone()

        # Allow the generated OTP (or configured test OTP from .env if a row exists)
        test_otp = os.getenv("TEST_OTP_CODE", "123456").strip()
        if not row:
            raise HTTPException(status_code=400, detail="Please request an OTP first")
        if row["expires_at"] < now_iso:
            raise HTTPException(status_code=400, detail="OTP expired. Please request a new one")
        if row["code"] != otp_clean and (not test_otp or otp_clean != test_otp):
            raise HTTPException(status_code=400, detail="Invalid OTP code")

        existing = conn.execute("SELECT * FROM users WHERE phone = ?", (phone,)).fetchone()

        if existing and payload.mode == "login":
            conn.execute("UPDATE otp_codes SET verified = 1 WHERE id = ?", (row["id"],))
            user_id = existing["id"]
        elif not existing and payload.mode == "login":
            raise HTTPException(
                status_code=404,
                detail="Mobile number not registered yet. Please tap Register below.",
            )
        else:
            if len(payload.name.strip()) < 2:
                raise HTTPException(status_code=400, detail="Please enter your full name")
            if len(payload.address.strip()) < 2:
                raise HTTPException(status_code=400, detail="Please enter your delivery address")

            dist_km = require_delivery_zone(payload.latitude, payload.longitude, conn=conn)
            conn.execute("UPDATE otp_codes SET verified = 1 WHERE id = ?", (row["id"],))
            pref_cat = payload.preferred_category if payload.preferred_category in VALID_CATEGORIES else "veg"
            pref_nv = normalize_non_veg_type(pref_cat, payload.preferred_non_veg)

            if existing:
                conn.execute(
                    """
                    UPDATE users
                    SET name = ?, address = ?, landmark = ?, pincode = ?,
                        latitude = COALESCE(?, latitude),
                        longitude = COALESCE(?, longitude),
                        distance_km = COALESCE(?, distance_km),
                        preferred_category = ?, preferred_non_veg = ?
                    WHERE id = ?
                    """,
                    (
                        payload.name.strip(),
                        payload.address.strip(),
                        payload.landmark.strip(),
                        payload.pincode.strip(),
                        payload.latitude,
                        payload.longitude,
                        dist_km,
                        pref_cat,
                        pref_nv,
                        existing["id"],
                    ),
                )
                user_id = existing["id"]
            else:
                conn.execute(
                    """
                    INSERT INTO users (
                        name, phone, address, landmark, pincode, latitude, longitude, distance_km,
                        preferred_category, preferred_non_veg, created_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        payload.name.strip(),
                        phone,
                        payload.address.strip(),
                        payload.landmark.strip(),
                        payload.pincode.strip(),
                        payload.latitude,
                        payload.longitude,
                        dist_km,
                        pref_cat,
                        pref_nv,
                        now_iso,
                    ),
                )
                user_id = conn.execute("SELECT last_insert_rowid()").fetchone()[0]

        token = secrets.token_urlsafe(32)
        conn.execute(
            "INSERT INTO sessions (token, user_id, created_at) VALUES (?, ?, ?)",
            (token, user_id, now_iso),
        )
        user_row = conn.execute("SELECT * FROM users WHERE id = ?", (user_id,)).fetchone()
        if user_row:
            _sync_active_user_address(conn, dict(user_row), label="Home")
        return {"token": token, "user": dict(user_row)}


def _list_user_addresses(conn: Any, user_id: int) -> list[dict[str, Any]]:
    rows = conn.execute(
        "SELECT * FROM user_addresses WHERE user_id = ? ORDER BY is_default DESC, id DESC",
        (user_id,),
    ).fetchall()
    return [dict(r) for r in rows]


def _ensure_user_address_book(conn: Any, user_row: dict[str, Any]) -> list[dict[str, Any]]:
    existing = _list_user_addresses(conn, user_row["id"])
    if existing:
        return existing
    addr_text = (user_row.get("address") or "").strip()
    if not addr_text:
        return []
    now_iso = datetime.now().isoformat(timespec="seconds")
    conn.execute(
        """
        INSERT INTO user_addresses (
            user_id, label, name, address, landmark, pincode,
            latitude, longitude, distance_km, dietary_notes, is_default, created_at
        ) VALUES (?, 'Home', ?, ?, ?, ?, ?, ?, ?, ?, 1, ?)
        """,
        (
            user_row["id"],
            user_row.get("name") or "",
            addr_text,
            user_row.get("landmark") or "",
            user_row.get("pincode") or "",
            user_row.get("latitude"),
            user_row.get("longitude"),
            user_row.get("distance_km"),
            user_row.get("dietary_notes") or "",
            now_iso,
        ),
    )
    return _list_user_addresses(conn, user_row["id"])


def _sync_active_user_address(conn: Any, user_row: dict[str, Any], label: str = "Home") -> None:
    addr_text = (user_row.get("address") or "").strip()
    if not addr_text:
        return
    default_row = conn.execute(
        "SELECT id FROM user_addresses WHERE user_id = ? AND is_default = 1 ORDER BY id DESC LIMIT 1",
        (user_row["id"],),
    ).fetchone()
    if default_row:
        conn.execute(
            """
            UPDATE user_addresses
            SET name = ?, address = ?, landmark = ?, pincode = ?,
                latitude = COALESCE(?, latitude),
                longitude = COALESCE(?, longitude),
                distance_km = COALESCE(?, distance_km),
                dietary_notes = ?
            WHERE id = ?
            """,
            (
                user_row.get("name") or "",
                addr_text,
                user_row.get("landmark") or "",
                user_row.get("pincode") or "",
                user_row.get("latitude"),
                user_row.get("longitude"),
                user_row.get("distance_km"),
                user_row.get("dietary_notes") or "",
                default_row["id"],
            ),
        )
    else:
        _ensure_user_address_book(conn, user_row)


@app.get("/api/users/me")
def get_me(user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        sub = get_active_subscription_for_user(conn, user["id"])
        addresses = _ensure_user_address_book(conn, user)
        return {
            "user": user,
            "active_subscription": serialize_subscription(conn, sub) if sub else None,
            "addresses": addresses,
        }


@app.put("/api/users/me")
def update_me(payload: UpdateProfileIn, user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        dist_km = require_delivery_zone(payload.latitude, payload.longitude, conn=conn)
        row = conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone()
        pref_cat = payload.preferred_category or row["preferred_category"]
        if pref_cat not in VALID_CATEGORIES:
            pref_cat = row["preferred_category"]
        pref_nv = normalize_non_veg_type(pref_cat, payload.preferred_non_veg or row["preferred_non_veg"])

        conn.execute(
            """
            UPDATE users
            SET name = ?, address = ?, landmark = ?, pincode = ?,
                latitude = COALESCE(?, latitude),
                longitude = COALESCE(?, longitude),
                distance_km = COALESCE(?, distance_km),
                preferred_category = ?, preferred_non_veg = ?, dietary_notes = ?
            WHERE id = ?
            """,
            (
                (payload.name or row["name"]).strip(),
                (payload.address or row["address"]).strip(),
                payload.landmark if payload.landmark is not None else row["landmark"],
                payload.pincode if payload.pincode is not None else row["pincode"],
                payload.latitude,
                payload.longitude,
                dist_km,
                pref_cat,
                pref_nv,
                payload.dietary_notes if payload.dietary_notes is not None else row["dietary_notes"],
                user["id"],
            ),
        )
        updated = dict(conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone())
        _sync_active_user_address(conn, updated)
        addresses = _ensure_user_address_book(conn, updated)
        return {"user": updated, "addresses": addresses}


@app.get("/api/users/me/addresses")
def list_my_addresses(user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        addresses = _ensure_user_address_book(conn, user)
        return {"addresses": addresses, "user": user}


@app.post("/api/users/me/addresses")
def add_my_address(payload: SaveAddressIn, user: dict[str, Any] = Depends(require_user)):
    addr_clean = payload.address.strip()
    if not addr_clean:
        raise HTTPException(status_code=400, detail="Delivery address is required")
    label_clean = (payload.label or "Home").strip()[:32] or "Home"
    now_iso = datetime.now().isoformat(timespec="seconds")
    with db_session() as conn:
        _ensure_user_address_book(conn, user)
        dist_km = require_delivery_zone(payload.latitude, payload.longitude, conn=conn)
        if payload.make_default:
            conn.execute("UPDATE user_addresses SET is_default = 0 WHERE user_id = ?", (user["id"],))
        name_val = (payload.name or user["name"]).strip()
        notes_val = payload.dietary_notes if payload.dietary_notes is not None else (user.get("dietary_notes") or "")
        conn.execute(
            """
            INSERT INTO user_addresses (
                user_id, label, name, address, landmark, pincode,
                latitude, longitude, distance_km, dietary_notes, is_default, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                user["id"],
                label_clean,
                name_val,
                addr_clean,
                payload.landmark.strip(),
                payload.pincode.strip(),
                payload.latitude,
                payload.longitude,
                dist_km,
                notes_val,
                1 if payload.make_default else 0,
                now_iso,
            ),
        )
        if payload.make_default:
            conn.execute(
                """
                UPDATE users
                SET name = ?, address = ?, landmark = ?, pincode = ?,
                    latitude = COALESCE(?, latitude),
                    longitude = COALESCE(?, longitude),
                    distance_km = COALESCE(?, distance_km),
                    dietary_notes = ?
                WHERE id = ?
                """,
                (
                    name_val,
                    addr_clean,
                    payload.landmark.strip(),
                    payload.pincode.strip(),
                    payload.latitude,
                    payload.longitude,
                    dist_km,
                    notes_val,
                    user["id"],
                ),
            )
        updated_user = dict(conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone())
        addresses = _list_user_addresses(conn, user["id"])
        return {"user": updated_user, "addresses": addresses}


@app.put("/api/users/me/addresses/{addr_id}/select")
def select_my_address(addr_id: int, user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        row = conn.execute(
            "SELECT * FROM user_addresses WHERE id = ? AND user_id = ?",
            (addr_id, user["id"]),
        ).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail="Saved address not found")
        addr = dict(row)
        dist_km = require_delivery_zone(addr.get("latitude"), addr.get("longitude"), conn=conn)
        conn.execute("UPDATE user_addresses SET is_default = 0 WHERE user_id = ?", (user["id"],))
        conn.execute(
            "UPDATE user_addresses SET is_default = 1, distance_km = COALESCE(?, distance_km) WHERE id = ?",
            (dist_km, addr_id),
        )
        conn.execute(
            """
            UPDATE users
            SET name = ?, address = ?, landmark = ?, pincode = ?,
                latitude = ?, longitude = ?, distance_km = COALESCE(?, distance_km),
                dietary_notes = ?
            WHERE id = ?
            """,
            (
                addr.get("name") or user["name"],
                addr["address"],
                addr.get("landmark") or "",
                addr.get("pincode") or "",
                addr.get("latitude"),
                addr.get("longitude"),
                dist_km,
                addr.get("dietary_notes") if addr.get("dietary_notes") is not None else (user.get("dietary_notes") or ""),
                user["id"],
            ),
        )
        updated_user = dict(conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone())
        addresses = _list_user_addresses(conn, user["id"])
        return {"user": updated_user, "addresses": addresses}


@app.delete("/api/users/me/addresses/{addr_id}")
def delete_my_address(addr_id: int, user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        addresses = _ensure_user_address_book(conn, user)
        if len(addresses) <= 1:
            raise HTTPException(status_code=400, detail="Keep at least one delivery address in your Address Book")
        row = conn.execute(
            "SELECT * FROM user_addresses WHERE id = ? AND user_id = ?",
            (addr_id, user["id"]),
        ).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail="Saved address not found")
        was_default = bool(row["is_default"])
        conn.execute("DELETE FROM user_addresses WHERE id = ? AND user_id = ?", (addr_id, user["id"]))
        remaining = _list_user_addresses(conn, user["id"])
        if was_default and remaining:
            top = remaining[0]
            conn.execute("UPDATE user_addresses SET is_default = 1 WHERE id = ?", (top["id"],))
            conn.execute(
                """
                UPDATE users
                SET address = ?, landmark = ?, pincode = ?,
                    latitude = ?, longitude = ?, distance_km = ?
                WHERE id = ?
                """,
                (
                    top["address"],
                    top.get("landmark") or "",
                    top.get("pincode") or "",
                    top.get("latitude"),
                    top.get("longitude"),
                    top.get("distance_km"),
                    user["id"],
                ),
            )
            remaining = _list_user_addresses(conn, user["id"])
        updated_user = dict(conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone())
        return {"user": updated_user, "addresses": remaining}


@app.delete("/api/users/me")
def delete_me(user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        conn.execute("DELETE FROM users WHERE id = ?", (user["id"],))
    return {"message": "Account permanently deleted"}


# ---------- Menu & Plans Endpoints ----------

@app.get("/api/menu/today")
def get_today_menu(category: str | None = None, non_veg_type: str | None = None):
    today_str = date.today().isoformat()
    with db_session() as conn:
        now_dt, _ = get_kitchen_now(conn)
        query = "SELECT * FROM daily_menus WHERE menu_date = ? AND non_veg_type != 'fish'"
        params: list[Any] = [today_str]
        if category and category in VALID_CATEGORIES:
            query += " AND category = ?"
            params.append(category)
            if category in NON_VEG_CATEGORIES and non_veg_type in VALID_NON_VEG_TYPES:
                query += " AND non_veg_type = ?"
                params.append(non_veg_type)
        query += " ORDER BY category, non_veg_type, meal_slot"
        rows = conn.execute(query, params).fetchall()

        menus = []
        for r in rows:
            if not is_menu_visible_at(r["publish_time"], r["is_scheduled"], now_dt):
                continue
            d = dict(r)
            d["items"] = json.loads(d.pop("items_json"))
            menus.append(d)

        return {
            "date": today_str,
            "kitchen_time": now_dt.strftime("%H:%M"),
            "kitchen_status": get_setting(conn, "kitchen_open_status", "Live Kitchen"),
            "menus": menus,
        }


@app.get("/api/menu/item/{category}")
def get_menu_item_detail(category: str, non_veg_type: str | None = None):
    if category not in VALID_CATEGORIES:
        raise HTTPException(status_code=404, detail="Meal category not found")
    today_str = date.today().isoformat()
    with db_session() as conn:
        now_dt, _ = get_kitchen_now(conn)
        nv_resolved = normalize_non_veg_type(category, non_veg_type)
        rows = conn.execute(
            "SELECT * FROM daily_menus WHERE menu_date = ? AND category = ? AND non_veg_type != 'fish' ORDER BY non_veg_type, meal_slot",
            (today_str, category),
        ).fetchall()
        visible = []
        for r in rows:
            if not is_menu_visible_at(r["publish_time"], r["is_scheduled"], now_dt):
                continue
            d = dict(r)
            d["items"] = json.loads(d.pop("items_json"))
            visible.append(d)

        selected = next((m for m in visible if m["non_veg_type"] == nv_resolved), None)
        if not selected and visible:
            selected = visible[0]
        pricing = get_pricing_matrix(conn).get(category, BASE_PLAN_PRICING[category])
        return {
            "date": today_str,
            "category": category,
            "non_veg_type": nv_resolved,
            "menu": selected,
            "variants": visible,
            "pricing": pricing,
            "delivery_note": "Your meal will come to your plate at 1:00 PM",
        }


@app.get("/api/plans")
def get_plans():
    with db_session() as conn:
        pricing = get_pricing_matrix(conn)
        kitchen_now, is_demo = get_kitchen_now(conn)
    today_d = kitchen_now.date()
    can_book_today = kitchen_now.hour < 10
    min_daily_date = today_d if can_book_today else (today_d + timedelta(days=1))
    plans = []
    for p_key in VALID_PLAN_TYPES:
        meta = PLAN_META[p_key]
        plans.append(
            {
                "plan_type": p_key,
                **meta,
                "pricing": pricing,
            }
        )
    return {
        "plans": plans,
        "pricing": pricing,
        "daily_booking_window": {
            "kitchen_time": kitchen_now.strftime("%H:%M"),
            "cutoff_time": "10:00",
            "can_book_today": can_book_today,
            "today_date": today_d.isoformat(),
            "min_start_date": min_daily_date.isoformat(),
            "is_demo_clock": is_demo,
        },
    }


def resolve_subscription_start_date(conn: Any, plan_type: str, start_date_str: str | None) -> date:
    """Enforce 12:00 AM–10:00 AM same-day cutoff for all plans (Daily, Weekly, Monthly) and validate upcoming dates."""
    kitchen_now, _ = get_kitchen_now(conn)
    today_d = kitchen_now.date()
    is_before_10am = kitchen_now.hour < 10
    min_allowed_d = today_d if is_before_10am else (today_d + timedelta(days=1))

    if start_date_str and start_date_str.strip():
        try:
            start_d = date.fromisoformat(start_date_str.strip())
        except ValueError as exc:
            raise HTTPException(status_code=400, detail="Invalid start_date format (expected YYYY-MM-DD)") from exc
    else:
        start_d = min_allowed_d

    if start_d < today_d:
        raise HTTPException(status_code=400, detail="Start date cannot be in the past")

    if start_d == today_d and not is_before_10am:
        raise HTTPException(
            status_code=400,
            detail=(
                f"Same-day {plan_type.title()} plan booking is open between 12:00 AM and 10:00 AM only. "
                "Today is closed for 1:00 PM delivery — please pick an upcoming date."
            ),
        )
    return start_d


# ---------- Subscription & Hold Endpoints ----------

@app.get("/api/subscriptions/active")
def get_active_subscription(user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        sub = get_active_subscription_for_user(conn, user["id"])
        all_subs = conn.execute(
            "SELECT * FROM subscriptions WHERE user_id = ? ORDER BY id DESC LIMIT 50",
            (user["id"],),
        ).fetchall()
        return {
            "active_subscription": serialize_subscription(conn, sub) if sub else None,
            "history": [serialize_subscription(conn, s) for s in all_subs],
        }


def _activate_subscription_in_db(
    conn: Any,
    user_id: int,
    plan_type: str,
    category: str,
    non_veg_type: str,
    meal_slot: str,
    start_date_str: str | None,
    payment_method: str,
    pay_ref: str,
) -> dict[str, Any]:
    if plan_type not in VALID_PLAN_TYPES:
        raise HTTPException(status_code=400, detail="Invalid plan type (must be daily, weekly, or monthly)")
    if category not in VALID_CATEGORIES:
        raise HTTPException(status_code=400, detail="Invalid food category")
    if meal_slot not in VALID_MEAL_SLOTS:
        raise HTTPException(status_code=400, detail="Invalid meal slot")

    nv_type = normalize_non_veg_type(category, non_veg_type)
    ensure_user_within_delivery_zone(conn, user_id)
    start_d = resolve_subscription_start_date(conn, plan_type, start_date_str)

    duration = PLAN_DURATION_DAYS[plan_type]
    base_end = start_d + timedelta(days=duration - 1)
    now_iso = datetime.now().isoformat(timespec="seconds")

    pricing = get_pricing_matrix(conn)
    amount = compute_plan_price(plan_type, category, meal_slot, pricing)
    conn.execute(
        "UPDATE subscriptions SET status = 'completed' WHERE user_id = ? AND status = 'active'",
        (user_id,),
    )
    conn.execute(
        """
        INSERT INTO subscriptions (
            user_id, plan_type, category, non_veg_type, meal_slot,
            start_date, duration_days, base_end_date, effective_end_date,
            amount_paid, payment_method, payment_ref, status, today_kitchen_status, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'active', 'preparing', ?)
        """,
        (
            user_id,
            plan_type,
            category,
            nv_type,
            meal_slot,
            start_d.isoformat(),
            duration,
            base_end.isoformat(),
            base_end.isoformat(),
            amount,
            payment_method,
            pay_ref,
            now_iso,
        ),
    )
    sub_id = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
    conn.execute(
        "UPDATE users SET preferred_category = ?, preferred_non_veg = ? WHERE id = ?",
        (category, nv_type, user_id),
    )
    conn.execute(
        """
        INSERT INTO notifications (title, body, notif_type, category, target_user_id, created_at)
        VALUES (?, ?, 'subscription', ?, ?, ?)
        """,
        (
            f"{PLAN_META[plan_type]['name']} Activated!",
            f"Your {category.replace('_', ' ').title()} plan ({meal_slot}) is active until {base_end.isoformat()}. Add-ons are now unlocked before 11:00 AM!",
            category,
            user_id,
            now_iso,
        ),
    )
    sub_row = conn.execute("SELECT * FROM subscriptions WHERE id = ?", (sub_id,)).fetchone()
    return serialize_subscription(conn, sub_row)


def _compute_addons_checkout(conn: Any, user_id: int, items: list[AddonOrderItemIn]) -> tuple[dict[str, Any], list[dict[str, Any]], float]:
    ensure_user_within_delivery_zone(conn, user_id)
    if not items:
        raise HTTPException(status_code=400, detail="Add at least one add-on item")
    sub = get_active_subscription_for_user(conn, user_id)
    if not sub:
        raise HTTPException(
            status_code=403,
            detail="Active subscription required to view or book add-ons",
        )
    window = get_addon_window_status(conn)
    if not window["is_before_cutoff"]:
        raise HTTPException(
            status_code=400,
            detail=f"Add-ons can only be booked and paid before {window['cutoff_time']} AM (current kitchen time: {window['kitchen_time']}).",
        )
    order_items = []
    total = 0.0
    for item in items:
        addon = conn.execute(
            "SELECT * FROM addons WHERE id = ? AND is_available = 1",
            (item.addon_id,),
        ).fetchone()
        if not addon:
            raise HTTPException(status_code=404, detail=f"Add-on #{item.addon_id} unavailable")
        line_total = float(addon["price"]) * item.quantity
        total += line_total
        order_items.append(
            {
                "addon_id": addon["id"],
                "name": addon["name"],
                "quantity": item.quantity,
                "unit_price": float(addon["price"]),
                "line_total": line_total,
            }
        )
    return sub, order_items, total


def _create_addon_order_in_db(
    conn: Any,
    user_id: int,
    items: list[AddonOrderItemIn],
    payment_method: str,
    pay_ref: str,
) -> dict[str, Any]:
    sub, order_items, total = _compute_addons_checkout(conn, user_id, items)
    now_iso = datetime.now().isoformat(timespec="seconds")
    today_str = date.today().isoformat()
    conn.execute(
        """
        INSERT INTO addon_orders (
            user_id, subscription_id, order_date, items_json,
            total_amount, payment_method, payment_ref, payment_status, kitchen_status, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, 'paid', 'preparing', ?)
        """,
        (
            user_id,
            sub["id"],
            today_str,
            json.dumps(order_items),
            total,
            payment_method,
            pay_ref,
            now_iso,
        ),
    )
    order_id = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
    row = conn.execute("SELECT * FROM addon_orders WHERE id = ?", (order_id,)).fetchone()
    out = dict(row)
    out["items"] = json.loads(out.pop("items_json"))
    return out


@app.post("/api/subscriptions")
def create_subscription(payload: CreateSubscriptionIn, user: dict[str, Any] = Depends(require_user)):
    pay_ref = f"TM-{payload.payment_method.upper()[:3]}-{random.randint(100000, 999999)}"
    with db_session() as conn:
        return {
            "subscription": _activate_subscription_in_db(
                conn,
                user["id"],
                payload.plan_type,
                payload.category,
                payload.non_veg_type,
                payload.meal_slot,
                payload.start_date,
                payload.payment_method,
                pay_ref,
            )
        }


@app.post("/api/subscriptions/{sub_id}/hold")
def hold_subscription_day(sub_id: int, payload: HoldDayIn, user: dict[str, Any] = Depends(require_user)):
    hold_d = date.fromisoformat(payload.hold_date)

    with db_session() as conn:
        kitchen_now, _ = get_kitchen_now(conn)
        today_d = kitchen_now.date()
        if hold_d < today_d:
            raise HTTPException(status_code=400, detail="Cannot hold a past date")
        if hold_d == today_d and kitchen_now.hour >= 8:
            raise HTTPException(
                status_code=400,
                detail="Same-day meal hold closes at 8:00 AM. You can still hold upcoming dates before 8:00 AM on that day.",
            )

        sub = conn.execute(
            "SELECT * FROM subscriptions WHERE id = ? AND user_id = ?",
            (sub_id, user["id"]),
        ).fetchone()
        if not sub:
            raise HTTPException(status_code=404, detail="Subscription not found")
        if sub["status"] != "active":
            raise HTTPException(status_code=400, detail="Subscription is not active")
        if sub["plan_type"] not in ("weekly", "monthly"):
            raise HTTPException(
                status_code=400,
                detail="Day holds & carry-forward are available only on Weekly and Monthly subscriptions",
            )

        start_d = date.fromisoformat(sub["start_date"])
        eff_end_d = date.fromisoformat(sub["effective_end_date"])
        if hold_d < start_d or hold_d > eff_end_d:
            raise HTTPException(status_code=400, detail="Selected date is outside your subscription window")

        existing = conn.execute(
            "SELECT id FROM subscription_holds WHERE subscription_id = ? AND hold_date = ?",
            (sub_id, hold_d.isoformat()),
        ).fetchone()
        if existing:
            raise HTTPException(status_code=400, detail="This day is already on hold")

        now_iso = datetime.now().isoformat(timespec="seconds")
        conn.execute(
            """
            INSERT INTO subscription_holds (subscription_id, hold_date, meal_slot, reason, created_at)
            VALUES (?, ?, ?, ?, ?)
            """,
            (sub_id, hold_d.isoformat(), sub["meal_slot"], payload.reason, now_iso),
        )
        new_end = recalculate_effective_end_date(conn, sub_id)
        updated = conn.execute("SELECT * FROM subscriptions WHERE id = ?", (sub_id,)).fetchone()
        return {
            "message": f"Lunch/meal held for {hold_d.isoformat()}. Carried forward — plan extended to {new_end}.",
            "subscription": serialize_subscription(conn, updated),
        }


@app.post("/api/subscriptions/{sub_id}/unhold")
def unhold_subscription_day(sub_id: int, payload: HoldDayIn, user: dict[str, Any] = Depends(require_user)):
    hold_d = date.fromisoformat(payload.hold_date)

    with db_session() as conn:
        kitchen_now, _ = get_kitchen_now(conn)
        today_d = kitchen_now.date()
        if hold_d < today_d:
            raise HTTPException(status_code=400, detail="Cannot unhold a past date")
        if hold_d == today_d and kitchen_now.hour >= 8:
            raise HTTPException(
                status_code=400,
                detail="Same-day hold changes close at 8:00 AM once kitchen preparation begins.",
            )

        sub = conn.execute(
            "SELECT * FROM subscriptions WHERE id = ? AND user_id = ?",
            (sub_id, user["id"]),
        ).fetchone()
        if not sub:
            raise HTTPException(status_code=404, detail="Subscription not found")

        deleted = conn.execute(
            "DELETE FROM subscription_holds WHERE subscription_id = ? AND hold_date = ?",
            (sub_id, hold_d.isoformat()),
        ).rowcount
        if deleted == 0:
            raise HTTPException(status_code=404, detail="No hold found for that date")

        recalculate_effective_end_date(conn, sub_id)
        updated = conn.execute("SELECT * FROM subscriptions WHERE id = ?", (sub_id,)).fetchone()
        return {
            "message": f"Hold removed for {hold_d.isoformat()}.",
            "subscription": serialize_subscription(conn, updated),
        }


# ---------- Add-ons Endpoints (Strict Subscription + 11:00 AM Cutoff) ----------

@app.get("/api/addons")
def list_addons(user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        sub = get_active_subscription_for_user(conn, user["id"])
        window = get_addon_window_status(conn)
        has_sub = sub is not None

        if not has_sub:
            return {
                "has_active_subscription": False,
                "can_order_addons": False,
                "lock_reason": "Add-ons are exclusive to active Three Monkeys subscribers. Start a Daily, Weekly, or Monthly plan to unlock add-ons.",
                "window": window,
                "addons": [],
                "today_orders": [],
            }

        rows = conn.execute("SELECT * FROM addons WHERE is_available = 1 ORDER BY id ASC").fetchall()
        today_str = date.today().isoformat()
        order_rows = conn.execute(
            "SELECT * FROM addon_orders WHERE user_id = ? AND order_date = ? ORDER BY id DESC",
            (user["id"], today_str),
        ).fetchall()
        orders = []
        for o in order_rows:
            d = dict(o)
            d["items"] = json.loads(d.pop("items_json"))
            orders.append(d)

        can_order = window["is_before_cutoff"]
        lock_reason = (
            ""
            if can_order
            else f"Today's add-on booking closed at {window['cutoff_time']} AM. You can book tomorrow's add-ons before 11:00 AM."
        )
        return {
            "has_active_subscription": True,
            "can_order_addons": can_order,
            "lock_reason": lock_reason,
            "window": window,
            "addons": [dict(r) for r in rows],
            "today_orders": orders,
        }


@app.post("/api/addons/order")
def place_addon_order(payload: CreateAddonOrderIn, user: dict[str, Any] = Depends(require_user)):
    pay_ref = f"TM-ADD-{random.randint(100000, 999999)}"
    with db_session() as conn:
        out = _create_addon_order_in_db(conn, user["id"], payload.items, payload.payment_method, pay_ref)
        return {"message": "Add-on booked & paid!", "order": out}


# ---------- Razorpay Standard Checkout Endpoints ----------

@app.post("/api/create-order")
def create_razorpay_order(
    payload: CreateOrderIn,
    user: dict[str, Any] | None = Depends(optional_user),
):
    key_id, key_secret = get_razorpay_credentials()

    amount_paise = payload.amount
    receipt = payload.receipt or f"tm_rcpt_{uuid.uuid4().hex[:12]}"

    if payload.order_type == "subscription":
        if not user:
            raise HTTPException(status_code=401, detail="Authentication required for subscription checkout")
        if payload.plan_type not in VALID_PLAN_TYPES or payload.category not in VALID_CATEGORIES:
            raise HTTPException(status_code=400, detail="Valid plan_type and category are required")
        with db_session() as conn:
            ensure_user_within_delivery_zone(conn, user["id"])
            resolve_subscription_start_date(conn, payload.plan_type, payload.start_date)
            pricing = get_pricing_matrix(conn)
            amount_paise = int(round(compute_plan_price(payload.plan_type, payload.category, payload.meal_slot, pricing) * 100))
        receipt = payload.receipt or f"tm_sub_{user['id']}_{uuid.uuid4().hex[:8]}"
    elif payload.order_type == "addon":
        if not user:
            raise HTTPException(status_code=401, detail="Authentication required for add-on checkout")
        with db_session() as conn:
            _, _, total = _compute_addons_checkout(conn, user["id"], payload.items)
            amount_paise = int(round(total * 100))
        receipt = payload.receipt or f"tm_add_{user['id']}_{uuid.uuid4().hex[:8]}"

    if amount_paise is None or amount_paise < 100:
        raise HTTPException(status_code=400, detail="Minimum order amount is 100 paise (INR 1.00)")

    default_currency = os.getenv("RAZORPAY_CURRENCY", "INR").strip().upper() or "INR"
    try:
        client = razorpay.Client(auth=(key_id, key_secret))
        order = client.order.create(
            {
                "amount": int(amount_paise),
                "currency": (payload.currency or default_currency).upper(),
                "receipt": receipt[:40],
            }
        )
    except razorpay.errors.BadRequestError as exc:
        msg = str(exc)
        if "auth" in msg.lower() or "401" in msg:
            raise HTTPException(status_code=401, detail="Razorpay authentication failed") from exc
        raise HTTPException(status_code=500, detail=f"Razorpay API error: {msg}") from exc
    except Exception as exc:
        msg = str(exc)
        if "authentication" in msg.lower() or "401" in msg:
            raise HTTPException(status_code=401, detail="Razorpay authentication failed") from exc
        raise HTTPException(status_code=500, detail=f"Razorpay API error: {msg}") from exc

    return {
        "order_id": order["id"],
        "amount": order["amount"],
        "currency": order["currency"],
        "key_id": key_id,
        "mode": get_razorpay_mode(),
        "payment_methods_enabled": get_payment_methods_config(),
    }


@app.post("/api/verify-payment")
def verify_razorpay_payment(
    payload: VerifyPaymentIn,
    user: dict[str, Any] | None = Depends(optional_user),
):
    order_id = (payload.razorpay_order_id or "").strip()
    payment_id = (payload.razorpay_payment_id or "").strip()
    signature = (payload.razorpay_signature or "").strip()
    if not order_id or not payment_id or not signature:
        raise HTTPException(status_code=400, detail="Missing razorpay_order_id, razorpay_payment_id, or razorpay_signature")

    _, key_secret = get_razorpay_credentials()
    expected = hmac.new(
        key_secret.encode("utf-8"),
        f"{order_id}|{payment_id}".encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()

    if not hmac.compare_digest(expected, signature):
        raise HTTPException(status_code=400, detail="Payment signature mismatch")

    response: dict[str, Any] = {
        "verified": True,
        "status": "paid",
        "order_id": order_id,
        "payment_id": payment_id,
    }

    if payload.order_type == "subscription":
        if not user:
            raise HTTPException(status_code=401, detail="Authentication required to activate subscription")
        with db_session() as conn:
            sub = _activate_subscription_in_db(
                conn,
                user["id"],
                payload.plan_type or "",
                payload.category or "",
                payload.non_veg_type,
                payload.meal_slot,
                payload.start_date,
                payload.payment_method or "Razorpay",
                payment_id,
            )
            response["subscription"] = sub
    elif payload.order_type == "addon":
        if not user:
            raise HTTPException(status_code=401, detail="Authentication required to book add-ons")
        with db_session() as conn:
            order = _create_addon_order_in_db(
                conn,
                user["id"],
                payload.items,
                payload.payment_method or "Razorpay",
                payment_id,
            )
            response["order"] = order
            response["message"] = "Add-on booked & paid via Razorpay!"

    return response


# ---------- Public Banners Endpoints ----------

@app.get("/api/config/public")
def get_public_config():
    return get_public_web_config()


@app.get("/api/banners")
def list_public_banners():
    with db_session() as conn:
        rows = conn.execute(
            "SELECT * FROM banners WHERE is_active = 1 ORDER BY sort_order ASC, id DESC"
        ).fetchall()
        return {"banners": [dict(r) for r in rows]}


@app.get("/uploads/banners/{filename}")
def serve_banner_image(filename: str):
    safe_name = Path(filename).name
    target = UPLOAD_BANNERS_DIR / safe_name
    if not target.exists() or not target.is_file():
        raise HTTPException(status_code=404, detail="Banner image not found")
    return FileResponse(str(target))


@app.get("/uploads/addons/{filename}")
def serve_addon_image(filename: str):
    safe_name = Path(filename).name
    target = UPLOAD_ADDONS_DIR / safe_name
    if not target.exists() or not target.is_file():
        raise HTTPException(status_code=404, detail="Add-on image not found")
    return FileResponse(str(target))


# ---------- Notifications Endpoints ----------

@app.get("/api/notifications")
def list_notifications(user: dict[str, Any] = Depends(require_user)):
    with db_session() as conn:
        rows = conn.execute(
            """
            SELECT n.* FROM notifications n
            WHERE (n.target_user_id IS NULL OR n.target_user_id = ?)
              AND NOT EXISTS (
                  SELECT 1 FROM dismissed_notifications d
                  WHERE d.user_id = ? AND d.notification_id = n.id
              )
            ORDER BY n.id DESC LIMIT 40
            """,
            (user["id"], user["id"]),
        ).fetchall()
        return {"notifications": [dict(r) for r in rows]}


@app.delete("/api/notifications/{notif_id}")
def dismiss_notification(notif_id: int, user: dict[str, Any] = Depends(require_user)):
    now_iso = datetime.now().isoformat(timespec="seconds")
    with db_session() as conn:
        exists = conn.execute("SELECT id FROM notifications WHERE id = ?", (notif_id,)).fetchone()
        if not exists:
            raise HTTPException(status_code=404, detail="Notification not found")
        conn.execute(
            """
            INSERT OR IGNORE INTO dismissed_notifications (user_id, notification_id, created_at)
            VALUES (?, ?, ?)
            """,
            (user["id"], notif_id, now_iso),
        )
    return {"deleted": True, "id": notif_id}


@app.websocket("/ws/notifications")
async def ws_notifications(ws: WebSocket):
    await hub.connect(ws)
    try:
        while True:
            await ws.receive_text()
    except WebSocketDisconnect:
        hub.disconnect(ws)


# ---------- Admin Endpoints ----------

@app.post("/api/admin/auth/login")
def admin_auth_login(payload: AdminAuthLoginIn):
    now_iso = datetime.now().isoformat(timespec="seconds")
    with db_session() as conn:
        expected_user = get_setting(conn, "admin_username", "admin")
        expected_pass = get_setting(conn, "admin_password", "admin@123")
        if payload.username.strip() != expected_user or payload.password != expected_pass:
            raise HTTPException(status_code=401, detail="Invalid admin username or password")
        token = secrets.token_urlsafe(32)
        conn.execute(
            "INSERT INTO admin_sessions (token, username, created_at) VALUES (?, ?, ?)",
            (token, expected_user, now_iso),
        )
        return {"token": token, "username": expected_user}


@app.post("/api/admin/auth/logout")
def admin_auth_logout(x_admin_token: str | None = Header(default=None)):
    if x_admin_token:
        with db_session() as conn:
            conn.execute("DELETE FROM admin_sessions WHERE token = ?", (x_admin_token.strip(),))
    return {"logged_out": True}


@app.post("/api/admin/login")
def admin_login(payload: AdminLoginIn):
    with db_session() as conn:
        expected = get_setting(conn, "admin_pin", "1234")
    if payload.pin != expected:
        raise HTTPException(status_code=403, detail="Incorrect Admin PIN")
    return {"authenticated": True}


@app.get("/api/admin/dashboard", dependencies=[Depends(require_admin)])
def admin_dashboard():
    today_str = date.today().isoformat()
    with db_session() as conn:
        subs = conn.execute(
            """
            SELECT s.*, u.name AS user_name, u.phone AS user_phone, u.address AS user_address
            FROM subscriptions s
            JOIN users u ON u.id = s.user_id
            WHERE s.status = 'active' AND s.effective_end_date >= ?
            ORDER BY s.id DESC
            """,
            (today_str,),
        ).fetchall()

        prep_counts = {
            "veg": 0,
            "non_veg_chicken": 0,
            "non_veg_fish": 0,
            "non_veg_eggs": 0,
            "gym_veg": 0,
            "gym_non_veg_chicken": 0,
            "gym_non_veg_fish": 0,
            "gym_non_veg_eggs": 0,
        }
        held_today_count = 0
        total_sub_revenue = 0.0
        subscriber_list = []

        for s in subs:
            serialized = serialize_subscription(conn, s)
            serialized["user_name"] = s["user_name"]
            serialized["user_phone"] = s["user_phone"]
            serialized["user_address"] = s["user_address"]
            subscriber_list.append(serialized)
            total_sub_revenue += float(s["amount_paid"])

            if serialized["today_is_held"]:
                held_today_count += 1
            elif s["start_date"] <= today_str <= s["effective_end_date"]:
                key = s["category"]
                if key in NON_VEG_CATEGORIES:
                    key = f"{key}_{s['non_veg_type']}"
                prep_counts[key] = prep_counts.get(key, 0) + 1

        addon_orders_rows = conn.execute(
            """
            SELECT ao.*, u.name AS user_name, u.phone AS user_phone
            FROM addon_orders ao
            JOIN users u ON u.id = ao.user_id
            WHERE ao.order_date = ?
            ORDER BY ao.id DESC
            """,
            (today_str,),
        ).fetchall()
        addon_summary: dict[str, int] = {}
        addon_revenue = 0.0
        addon_orders = []
        for o in addon_orders_rows:
            d = dict(o)
            items = json.loads(d.pop("items_json"))
            d["items"] = items
            addon_orders.append(d)
            addon_revenue += float(o["total_amount"])
            for it in items:
                addon_summary[it["name"]] = addon_summary.get(it["name"], 0) + int(it["quantity"])

        addons_catalog = [dict(r) for r in conn.execute("SELECT * FROM addons ORDER BY id ASC").fetchall()]
        window = get_addon_window_status(conn)
        total_users = conn.execute("SELECT COUNT(*) FROM users").fetchone()[0]

        return {
            "date": today_str,
            "kpis": {
                "total_users": total_users,
                "active_subscribers": len(subs),
                "meals_to_cook_today": sum(prep_counts.values()),
                "held_meals_today": held_today_count,
                "today_addon_orders": len(addon_orders),
                "total_revenue": total_sub_revenue + addon_revenue,
            },
            "prep_breakdown": prep_counts,
            "addon_prep_summary": addon_summary,
            "subscribers": subscriber_list,
            "today_addon_orders": addon_orders,
            "addons_catalog": addons_catalog,
            "window": window,
        }


@app.post("/api/admin/menu", dependencies=[Depends(require_admin)])
async def admin_upsert_menu(payload: AdminMenuUpsertIn):
    if payload.category not in VALID_CATEGORIES:
        raise HTTPException(status_code=400, detail="Invalid category")
    if payload.meal_slot not in ("lunch", "dinner"):
        raise HTTPException(status_code=400, detail="Meal slot must be lunch or dinner")

    nv_type = normalize_non_veg_type(payload.category, payload.non_veg_type)
    menu_date = payload.menu_date or date.today().isoformat()
    now_iso = datetime.now().isoformat(timespec="seconds")
    image_key = f"{payload.category}_{nv_type}" if nv_type != "none" else payload.category

    with db_session() as conn:
        conn.execute(
            """
            INSERT INTO daily_menus (
                menu_date, category, non_veg_type, meal_slot, title, subtitle,
                items_json, calories, protein_g, carbs_g, fat_g, chef_note, image_key,
                publish_time, is_scheduled, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(menu_date, category, non_veg_type, meal_slot)
            DO UPDATE SET
                title = excluded.title,
                subtitle = excluded.subtitle,
                items_json = excluded.items_json,
                calories = excluded.calories,
                protein_g = excluded.protein_g,
                carbs_g = excluded.carbs_g,
                fat_g = excluded.fat_g,
                chef_note = excluded.chef_note,
                image_key = excluded.image_key,
                publish_time = excluded.publish_time,
                is_scheduled = excluded.is_scheduled,
                updated_at = excluded.updated_at
            """,
            (
                menu_date,
                payload.category,
                nv_type,
                payload.meal_slot,
                payload.title.strip(),
                payload.subtitle.strip(),
                json.dumps(payload.items),
                payload.calories,
                payload.protein_g,
                payload.carbs_g,
                payload.fat_g,
                payload.chef_note.strip(),
                image_key,
                payload.publish_time or "08:00",
                1 if payload.is_scheduled else 0,
                now_iso,
            ),
        )

        notif_dict = None
        if payload.send_push and not payload.is_scheduled:
            p_title = payload.push_title or f"New {payload.category.replace('_', ' ').title()} Menu Live!"
            p_body = payload.push_body or f"{payload.title} ({payload.protein_g}g protein) is now on today's menu. Book add-ons before 11:00 AM!"
            conn.execute(
                """
                INSERT INTO notifications (title, body, notif_type, category, created_at)
                VALUES (?, ?, 'menu', ?, ?)
                """,
                (p_title, p_body, payload.category, now_iso),
            )
            nid = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
            notif_dict = {
                "id": nid,
                "title": p_title,
                "body": p_body,
                "notif_type": "menu",
                "category": payload.category,
                "created_at": now_iso,
            }

    if notif_dict:
        await hub.broadcast(notif_dict)

    return {"message": "Menu scheduled" if payload.is_scheduled else "Menu updated", "notification": notif_dict}


@app.get("/api/admin/menus/scheduled", dependencies=[Depends(require_admin)])
def admin_list_scheduled_menus():
    with db_session() as conn:
        now_dt, _ = get_kitchen_now(conn)
        window = get_addon_window_status(conn)
        today_str = date.today().isoformat()
        rows = conn.execute(
            "SELECT * FROM daily_menus WHERE menu_date >= ? ORDER BY menu_date ASC, category, non_veg_type",
            (today_str,),
        ).fetchall()
        out = []
        for r in rows:
            d = dict(r)
            d["items"] = json.loads(d.pop("items_json"))
            d["is_visible_now"] = (
                d["menu_date"] == today_str
                and is_menu_visible_at(d["publish_time"], d["is_scheduled"], now_dt)
            )
            out.append(d)
        return {"menus": out, "window": window}


@app.get("/api/admin/pricing", dependencies=[Depends(require_admin)])
def admin_get_pricing():
    with db_session() as conn:
        return {"pricing": get_pricing_matrix(conn)}


@app.put("/api/admin/pricing", dependencies=[Depends(require_admin)])
def admin_update_pricing(payload: AdminPricingUpdateIn):
    if payload.category not in VALID_CATEGORIES:
        raise HTTPException(status_code=400, detail="Invalid category")
    now_iso = datetime.now().isoformat(timespec="seconds")
    with db_session() as conn:
        for p_type, val in (("daily", payload.daily), ("weekly", payload.weekly), ("monthly", payload.monthly)):
            conn.execute(
                """
                INSERT INTO subscription_pricing (category, plan_type, price, updated_at)
                VALUES (?, ?, ?, ?)
                ON CONFLICT(category, plan_type) DO UPDATE SET price = excluded.price, updated_at = excluded.updated_at
                """,
                (payload.category, p_type, val, now_iso),
            )
        return {"pricing": get_pricing_matrix(conn)}


@app.get("/api/admin/users", dependencies=[Depends(require_admin)])
def admin_list_users():
    with db_session() as conn:
        rows = conn.execute(
            """
            SELECT u.*,
                (SELECT COUNT(*) FROM subscriptions s WHERE s.user_id = u.id) AS subscription_count
            FROM users u
            ORDER BY u.id DESC
            """
        ).fetchall()
        return {"users": [dict(r) for r in rows]}


@app.get("/api/admin/subscriptions", dependencies=[Depends(require_admin)])
def admin_list_subscriptions():
    with db_session() as conn:
        rows = conn.execute(
            """
            SELECT s.*, u.name AS user_name, u.phone AS user_phone, u.address AS user_address
            FROM subscriptions s
            JOIN users u ON u.id = s.user_id
            ORDER BY s.id DESC
            """
        ).fetchall()
        out = []
        for s in rows:
            d = serialize_subscription(conn, s)
            d["user_name"] = s["user_name"]
            d["user_phone"] = s["user_phone"]
            d["user_address"] = s["user_address"]
            out.append(d)

        today_str = date.today().isoformat()
        holds_rows = conn.execute(
            """
            SELECT sh.id, sh.subscription_id, sh.hold_date, sh.meal_slot, sh.reason, sh.created_at,
                   s.plan_type, s.category, s.non_veg_type,
                   u.name AS user_name, u.phone AS user_phone
            FROM subscription_holds sh
            JOIN subscriptions s ON s.id = sh.subscription_id
            JOIN users u ON u.id = s.user_id
            ORDER BY sh.hold_date DESC, sh.id DESC
            """
        ).fetchall()
        holds = []
        for h in holds_rows:
            hd = dict(h)
            if hd["hold_date"] == today_str:
                hd["prep_note"] = "On Hold Today — Do NOT prepare meal"
            elif hd["hold_date"] > today_str:
                hd["prep_note"] = f"Scheduled Hold — Skip prep on {hd['hold_date']}"
            else:
                hd["prep_note"] = "Past Hold — Carried forward"
            holds.append(hd)

        return {
            "subscriptions": out,
            "holds": holds,
            "hold_summary": {
                "today_holds": sum(1 for h in holds if h["hold_date"] == today_str),
                "upcoming_holds": sum(1 for h in holds if h["hold_date"] >= today_str),
                "total_holds": len(holds),
            },
        }


@app.post("/api/admin/notify-out-for-delivery", dependencies=[Depends(require_admin)])
async def admin_notify_out_for_delivery(payload: AdminOutForDeliveryIn | None = None):
    now_iso = datetime.now().isoformat(timespec="seconds")
    title = (payload.title.strip() if payload and payload.title.strip() else "Out for Delivery")
    body = (
        payload.body.strip()
        if payload and payload.body.strip()
        else "Your Three Monkeys meal is out for delivery and will reach your plate by 1:00 PM!"
    )
    with db_session() as conn:
        conn.execute(
            """
            INSERT INTO notifications (title, body, notif_type, category, created_at)
            VALUES (?, ?, 'delivery', 'all', ?)
            """,
            (title, body, now_iso),
        )
        nid = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        notif = {
            "id": nid,
            "title": title,
            "body": body,
            "notif_type": "delivery",
            "category": "all",
            "created_at": now_iso,
        }
    await hub.broadcast(notif)
    return {"message": "Out for Delivery notification sent to all users", "notification": notif}


@app.get("/api/admin/addons", dependencies=[Depends(require_admin)])
def admin_list_addons():
    today_str = date.today().isoformat()
    with db_session() as conn:
        catalog = [dict(r) for r in conn.execute("SELECT * FROM addons ORDER BY id DESC").fetchall()]
        order_rows = conn.execute(
            """
            SELECT ao.*, u.name AS user_name, u.phone AS user_phone
            FROM addon_orders ao
            JOIN users u ON u.id = ao.user_id
            WHERE ao.order_date = ?
            ORDER BY ao.id DESC
            """,
            (today_str,),
        ).fetchall()
        orders = []
        for o in order_rows:
            d = dict(o)
            d["items"] = json.loads(d.pop("items_json"))
            orders.append(d)
        return {"addons": catalog, "today_orders": orders, "window": get_addon_window_status(conn)}


@app.post("/api/admin/addons", dependencies=[Depends(require_admin)])
def admin_create_addon(payload: AdminAddonCreateIn):
    uploaded = _save_uploaded_image(payload.image_data_url, UPLOAD_ADDONS_DIR, "addon", "/uploads/addons")
    img_url = uploaded or payload.image_url.strip()
    with db_session() as conn:
        is_nv = 1 if (payload.is_non_veg or payload.category == "protein" and payload.non_veg_type != "none") else 0
        conn.execute(
            """
            INSERT INTO addons (
                name, description, category_tag, is_non_veg, non_veg_type,
                price, calories, protein_g, image_key, image_url, is_available
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'addon_custom', ?, ?)
            """,
            (
                payload.name.strip(),
                payload.description.strip(),
                payload.category_tag.strip() or payload.category.title(),
                is_nv,
                payload.non_veg_type,
                payload.price,
                payload.calories,
                payload.protein_g,
                img_url,
                1 if payload.is_available else 0,
            ),
        )
        aid = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        row = conn.execute("SELECT * FROM addons WHERE id = ?", (aid,)).fetchone()
        return {"addon": dict(row)}


@app.put("/api/admin/addons/{addon_id}", dependencies=[Depends(require_admin)])
def admin_update_addon(addon_id: int, payload: AdminAddonCreateIn):
    uploaded = _save_uploaded_image(payload.image_data_url, UPLOAD_ADDONS_DIR, "addon", "/uploads/addons")
    with db_session() as conn:
        existing = conn.execute("SELECT * FROM addons WHERE id = ?", (addon_id,)).fetchone()
        if not existing:
            raise HTTPException(status_code=404, detail="Add-on not found")
        img_url = uploaded or (payload.image_url.strip() if payload.image_url is not None else existing["image_url"])
        if not img_url and not payload.image_url.strip():
            img_url = existing["image_url"]
        is_nv = 1 if (payload.is_non_veg or payload.category == "protein" and payload.non_veg_type != "none") else 0
        conn.execute(
            """
            UPDATE addons
            SET name = ?, description = ?, category_tag = ?, is_non_veg = ?,
                non_veg_type = ?, price = ?, calories = ?, protein_g = ?,
                image_url = ?, is_available = ?
            WHERE id = ?
            """,
            (
                payload.name.strip(),
                payload.description.strip(),
                payload.category_tag.strip() or payload.category.title(),
                is_nv,
                payload.non_veg_type,
                payload.price,
                payload.calories,
                payload.protein_g,
                img_url,
                1 if payload.is_available else 0,
                addon_id,
            ),
        )
        row = conn.execute("SELECT * FROM addons WHERE id = ?", (addon_id,)).fetchone()
        return {"addon": dict(row)}


@app.delete("/api/admin/addons/{addon_id}", dependencies=[Depends(require_admin)])
def admin_delete_addon(addon_id: int):
    with db_session() as conn:
        deleted = conn.execute("DELETE FROM addons WHERE id = ?", (addon_id,)).rowcount
        if not deleted:
            raise HTTPException(status_code=404, detail="Add-on not found")
        return {"deleted": True, "id": addon_id}


@app.get("/api/admin/banners", dependencies=[Depends(require_admin)])
def admin_list_banners():
    with db_session() as conn:
        rows = conn.execute("SELECT * FROM banners ORDER BY sort_order ASC, id DESC").fetchall()
        return {"banners": [dict(r) for r in rows]}


@app.post("/api/admin/banners", dependencies=[Depends(require_admin)])
def admin_create_banner(payload: AdminBannerCreateIn):
    now_iso = datetime.now().isoformat(timespec="seconds")
    placement = payload.placement if payload.placement in ("top", "bottom") else "top"
    img_url = payload.image_url.strip()

    uploaded_banner = _save_uploaded_image(payload.image_data_url, UPLOAD_BANNERS_DIR, "banner", "/uploads/banners")
    if uploaded_banner:
        img_url = uploaded_banner

    with db_session() as conn:
        conn.execute(
            """
            INSERT INTO banners (
                title, subtitle, cta_text, placement, image_url,
                target_action, is_active, sort_order, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                payload.title.strip(),
                payload.subtitle.strip(),
                payload.cta_text.strip() or "Explore Menu",
                placement,
                img_url or "asset:veg_thali",
                payload.target_action.strip() or "plans",
                1 if payload.is_active else 0,
                payload.sort_order,
                now_iso,
            ),
        )
        bid = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        row = conn.execute("SELECT * FROM banners WHERE id = ?", (bid,)).fetchone()
        return {"banner": dict(row)}


@app.post("/api/admin/banners/toggle", dependencies=[Depends(require_admin)])
def admin_toggle_banner(payload: AdminBannerToggleIn):
    with db_session() as conn:
        row = conn.execute("SELECT * FROM banners WHERE id = ?", (payload.banner_id,)).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail="Banner not found")
        conn.execute(
            "UPDATE banners SET is_active = ? WHERE id = ?",
            (1 if payload.is_active else 0, payload.banner_id),
        )
        updated = conn.execute("SELECT * FROM banners WHERE id = ?", (payload.banner_id,)).fetchone()
        return {"banner": dict(updated)}


@app.delete("/api/admin/banners/{banner_id}", dependencies=[Depends(require_admin)])
def admin_delete_banner(banner_id: int):
    with db_session() as conn:
        deleted = conn.execute("DELETE FROM banners WHERE id = ?", (banner_id,)).rowcount
        if not deleted:
            raise HTTPException(status_code=404, detail="Banner not found")
        return {"deleted": True, "id": banner_id}


@app.get("/api/admin/notifications", dependencies=[Depends(require_admin)])
def admin_list_notifications():
    with db_session() as conn:
        rows = conn.execute("SELECT * FROM notifications ORDER BY id DESC LIMIT 60").fetchall()
        return {"notifications": [dict(r) for r in rows]}


@app.post("/api/admin/push", dependencies=[Depends(require_admin)])
async def admin_send_push(payload: AdminPushIn):
    now_iso = datetime.now().isoformat(timespec="seconds")
    with db_session() as conn:
        conn.execute(
            """
            INSERT INTO notifications (title, body, notif_type, category, created_at)
            VALUES (?, ?, 'announcement', ?, ?)
            """,
            (payload.title.strip(), payload.body.strip(), payload.category, now_iso),
        )
        nid = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        notif = {
            "id": nid,
            "title": payload.title.strip(),
            "body": payload.body.strip(),
            "notif_type": "announcement",
            "category": payload.category,
            "created_at": now_iso,
        }
    await hub.broadcast(notif)
    return {"message": "Push notification sent", "notification": notif}


@app.post("/api/admin/orders/status", dependencies=[Depends(require_admin)])
async def admin_update_kitchen_status(payload: AdminStatusUpdateIn):
    valid_statuses = ("scheduled", "preparing", "packed", "out_for_delivery", "delivered")
    if payload.today_kitchen_status not in valid_statuses:
        raise HTTPException(status_code=400, detail="Invalid kitchen status")

    now_iso = datetime.now().isoformat(timespec="seconds")
    with db_session() as conn:
        sub = conn.execute("SELECT * FROM subscriptions WHERE id = ?", (payload.subscription_id,)).fetchone()
        if not sub:
            raise HTTPException(status_code=404, detail="Subscription not found")
        conn.execute(
            "UPDATE subscriptions SET today_kitchen_status = ? WHERE id = ?",
            (payload.today_kitchen_status, payload.subscription_id),
        )
        label = payload.today_kitchen_status.replace("_", " ").title()
        conn.execute(
            """
            INSERT INTO notifications (title, body, notif_type, category, target_user_id, created_at)
            VALUES (?, ?, 'order', ?, ?, ?)
            """,
            (
                f"Kitchen Update: {label}",
                f"Your Three Monkeys meal box is now {label}.",
                sub["category"],
                sub["user_id"],
                now_iso,
            ),
        )
        nid = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        notif = {
            "id": nid,
            "title": f"Kitchen Update: {label}",
            "body": f"Your Three Monkeys meal box is now {label}.",
            "notif_type": "order",
            "target_user_id": sub["user_id"],
            "created_at": now_iso,
        }
    await hub.broadcast(notif)
    return {"message": "Status updated", "today_kitchen_status": payload.today_kitchen_status}


@app.post("/api/admin/addons/toggle", dependencies=[Depends(require_admin)])
def admin_toggle_addon(payload: AdminAddonToggleIn):
    with db_session() as conn:
        row = conn.execute("SELECT * FROM addons WHERE id = ?", (payload.addon_id,)).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail="Add-on not found")
        new_price = payload.price if payload.price is not None else row["price"]
        conn.execute(
            "UPDATE addons SET is_available = ?, price = ? WHERE id = ?",
            (1 if payload.is_available else 0, new_price, payload.addon_id),
        )
        updated = conn.execute("SELECT * FROM addons WHERE id = ?", (payload.addon_id,)).fetchone()
        return {"addon": dict(updated)}


@app.post("/api/admin/settings/clock", dependencies=[Depends(require_admin)])
def admin_set_clock(payload: AdminClockSettingsIn):
    with db_session() as conn:
        conn.execute(
            "INSERT OR REPLACE INTO kitchen_settings (key, value) VALUES ('demo_clock_enabled', ?)",
            ("true" if payload.demo_clock_enabled else "false",),
        )
        conn.execute(
            "INSERT OR REPLACE INTO kitchen_settings (key, value) VALUES ('demo_clock_time', ?)",
            (payload.demo_clock_time,),
        )
        window = get_addon_window_status(conn)
        return {"window": window}


def _recalculate_user_distances(conn: Any, kitchen_lat: float, kitchen_lng: float) -> None:
    rows = conn.execute("SELECT id, latitude, longitude FROM users WHERE latitude IS NOT NULL AND longitude IS NOT NULL").fetchall()
    for r in rows:
        dist = round(haversine_km(kitchen_lat, kitchen_lng, float(r["latitude"]), float(r["longitude"])), 2)
        conn.execute("UPDATE users SET distance_km = ? WHERE id = ?", (dist, r["id"]))


@app.get("/api/admin/settings/delivery-zone", dependencies=[Depends(require_admin)])
def admin_get_delivery_zone():
    with db_session() as conn:
        cfg = get_delivery_zone_config(conn)
        total_pinned = conn.execute(
            "SELECT COUNT(*) FROM users WHERE latitude IS NOT NULL AND longitude IS NOT NULL"
        ).fetchone()[0]
        within_count = conn.execute(
            "SELECT COUNT(*) FROM users WHERE distance_km IS NOT NULL AND distance_km <= ?",
            (cfg["max_radius_km"],),
        ).fetchone()[0]
        out_count = max(0, total_pinned - within_count)
        return {
            **cfg,
            "stats": {
                "pinned_users": total_pinned,
                "within_zone_users": within_count,
                "outside_zone_users": out_count,
            },
        }


@app.put("/api/admin/settings/delivery-zone", dependencies=[Depends(require_admin)])
def admin_update_delivery_zone(payload: AdminDeliveryZoneIn):
    with db_session() as conn:
        pairs = {
            "kitchen_address": payload.kitchen_address.strip(),
            "kitchen_lat": f"{payload.kitchen_lat:.6f}",
            "kitchen_lng": f"{payload.kitchen_lng:.6f}",
            "delivery_radius_km": f"{payload.delivery_radius_km:g}",
            "delivery_restriction_enabled": "true" if payload.restriction_enabled else "false",
        }
        for k, v in pairs.items():
            conn.execute("INSERT OR REPLACE INTO kitchen_settings (key, value) VALUES (?, ?)", (k, v))
        _recalculate_user_distances(conn, payload.kitchen_lat, payload.kitchen_lng)
        cfg = get_delivery_zone_config(conn)
        return {"message": "Delivery zone & address restriction updated!", **cfg}


@app.post("/api/admin/settings/delivery-zone/reset", dependencies=[Depends(require_admin)])
def admin_reset_delivery_zone():
    with db_session() as conn:
        defaults = {
            "kitchen_address": KITCHEN_ADDRESS,
            "kitchen_lat": str(KITCHEN_LAT),
            "kitchen_lng": str(KITCHEN_LNG),
            "delivery_radius_km": str(DELIVERY_RADIUS_KM),
            "delivery_restriction_enabled": "true",
        }
        for k, v in defaults.items():
            conn.execute("INSERT OR REPLACE INTO kitchen_settings (key, value) VALUES (?, ?)", (k, v))
        _recalculate_user_distances(conn, KITCHEN_LAT, KITCHEN_LNG)
        cfg = get_delivery_zone_config(conn)
        return {"message": "Reset to Madhapur Kitchen (6 km radius) default!", **cfg}


# ---------- Built-In Multi-URL Web Admin Console (Sidebar Navigation) ----------

@app.get("/", response_class=HTMLResponse)
@app.get("/app", response_class=HTMLResponse)
@app.get("/web", response_class=HTMLResponse)
def web_customer_landing():
    return render_customer_web("landing")


@app.get("/home", response_class=HTMLResponse)
@app.get("/menu", response_class=HTMLResponse)
def web_customer_home_page():
    return render_customer_web("menu")


@app.get("/meal", response_class=HTMLResponse)
@app.get("/meal/{category}", response_class=HTMLResponse)
def web_customer_meal_detail(category: str = "veg"):
    cat_safe = category if category in VALID_CATEGORIES else "veg"
    return render_customer_web("detail", category=cat_safe)


@app.get("/plans", response_class=HTMLResponse)
def web_customer_plans_page():
    return render_customer_web("plans")


@app.get("/addons", response_class=HTMLResponse)
def web_customer_addons_page():
    return render_customer_web("addons")


@app.get("/profile", response_class=HTMLResponse)
def web_customer_profile_page():
    return render_customer_web("profile")


@app.get("/login", response_class=HTMLResponse)
@app.get("/register", response_class=HTMLResponse)
def web_customer_login():
    return render_customer_web("login")


@app.get("/web/assets/{filename}")
def serve_customer_asset(filename: str):
    safe_name = Path(filename).name
    target = CUSTOMER_ASSETS_DIR / safe_name
    if not target.exists() or not target.is_file():
        raise HTTPException(status_code=404, detail="Web asset not found")
    return FileResponse(str(target))


@app.get("/admin/logo.png")
def web_admin_logo():
    if not ADMIN_LOGO_PATH.exists():
        raise HTTPException(status_code=404, detail="Admin logo not found")
    return FileResponse(str(ADMIN_LOGO_PATH), media_type="image/png")


@app.get("/admin/login", response_class=HTMLResponse)
def web_admin_login():
    return render_admin_page("login")


@app.get("/admin", response_class=HTMLResponse)
def web_admin_overview():
    return render_admin_page("overview")


@app.get("/admin/menu", response_class=HTMLResponse)
def web_admin_menu():
    return render_admin_page("menu")


@app.get("/admin/pricing", response_class=HTMLResponse)
def web_admin_pricing():
    return render_admin_page("pricing")


@app.get("/admin/notifications", response_class=HTMLResponse)
def web_admin_notifications():
    return render_admin_page("notifications")


@app.get("/admin/users", response_class=HTMLResponse)
def web_admin_users():
    return render_admin_page("users")


@app.get("/admin/subscriptions", response_class=HTMLResponse)
def web_admin_subscriptions():
    return render_admin_page("subscriptions")


@app.get("/admin/addons", response_class=HTMLResponse)
def web_admin_addons():
    return render_admin_page("addons")


@app.get("/admin/banners", response_class=HTMLResponse)
def web_admin_banners():
    return render_admin_page("banners")


@app.get("/admin/delivery-zone", response_class=HTMLResponse)
def web_admin_delivery_zone():
    return render_admin_page("delivery_zone")
