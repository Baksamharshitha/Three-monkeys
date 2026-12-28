from datetime import date, datetime, time, timedelta
import math
import sqlite3
from typing import Any

KITCHEN_ADDRESS = "C9XQ+M89, Jai Hind Gandhi Rd, VIP Hills, Jaihind Enclave, Madhapur, Hyderabad, Telangana 500081"
KITCHEN_LAT = 17.454162
KITCHEN_LNG = 78.388359
DELIVERY_RADIUS_KM = 6.0

VALID_CATEGORIES = ("veg", "non_veg", "gym_veg", "gym_non_veg")
NON_VEG_CATEGORIES = ("non_veg", "gym_non_veg")
VALID_NON_VEG_TYPES = ("chicken", "fish", "eggs")
VALID_PLAN_TYPES = ("daily", "weekly", "monthly")
VALID_MEAL_SLOTS = ("lunch", "dinner", "both")

PLAN_DURATION_DAYS = {
    "daily": 1,
    "weekly": 7,
    "monthly": 30,
}

# Realistic INR pricing per category & plan (Lunch or Dinner; 'both' = 1.85x)
BASE_PLAN_PRICING = {
    "veg": {"daily": 149.0, "weekly": 949.0, "monthly": 3499.0},
    "non_veg": {"daily": 189.0, "weekly": 1199.0, "monthly": 4499.0},
    "gym_veg": {"daily": 199.0, "weekly": 1249.0, "monthly": 4699.0},
    "gym_non_veg": {"daily": 239.0, "weekly": 1499.0, "monthly": 5499.0},
}

PLAN_META = {
    "daily": {
        "name": "Daily Trial",
        "tagline": "Single-day fresh kitchen box",
        "days": 1,
        "hold_allowed": False,
        "badge": "1 Day",
    },
    "weekly": {
        "name": "Weekly Flex",
        "tagline": "7 days • Hold & carry forward any missed days",
        "days": 7,
        "hold_allowed": True,
        "badge": "Save 10%",
    },
    "monthly": {
        "name": "Monthly Pro",
        "tagline": "30 days • Full calendar holds + priority delivery",
        "days": 30,
        "hold_allowed": True,
        "badge": "Best Value",
    },
}


def compute_plan_price(plan_type: str, category: str, meal_slot: str, pricing_matrix: dict | None = None) -> float:
    matrix = pricing_matrix or BASE_PLAN_PRICING
    base = float(matrix.get(category, BASE_PLAN_PRICING[category])[plan_type])
    if meal_slot == "both":
        return float(round(base * 1.85, 0))
    return base


def get_pricing_matrix(conn: sqlite3.Connection) -> dict[str, dict[str, float]]:
    matrix: dict[str, dict[str, float]] = {
        cat: dict(plans) for cat, plans in BASE_PLAN_PRICING.items()
    }
    rows = conn.execute("SELECT category, plan_type, price FROM subscription_pricing").fetchall()
    for r in rows:
        if r["category"] in matrix and r["plan_type"] in matrix[r["category"]]:
            matrix[r["category"]][r["plan_type"]] = float(r["price"])
    return matrix


def is_menu_visible_at(publish_time: str, is_scheduled: int, now_dt: datetime) -> bool:
    """Scheduled menus remain hidden until their publish_time (default 08:00 AM)."""
    if not is_scheduled:
        return True
    return now_dt.strftime("%H:%M") >= (publish_time or "08:00")


def normalize_non_veg_type(category: str, non_veg_type: str | None) -> str:
    if category in NON_VEG_CATEGORIES:
        if non_veg_type in VALID_NON_VEG_TYPES:
            return non_veg_type
        return "chicken"
    return "none"


def get_setting(conn: sqlite3.Connection, key: str, default: str = "") -> str:
    row = conn.execute("SELECT value FROM kitchen_settings WHERE key = ?", (key,)).fetchone()
    return row["value"] if row else default


def get_kitchen_now(conn: sqlite3.Connection) -> tuple[datetime, bool]:
    """Returns (current_kitchen_datetime, is_demo_clock_override)."""
    demo_enabled = get_setting(conn, "demo_clock_enabled", "false").lower() == "true"
    now = datetime.now()
    if demo_enabled:
        demo_time_str = get_setting(conn, "demo_clock_time", "09:30")
        try:
            hh, mm = map(int, demo_time_str.split(":"))
            return datetime.combine(now.date(), time(hour=hh, minute=mm)), True
        except ValueError:
            pass
    return now, False


def get_addon_window_status(conn: sqlite3.Connection) -> dict[str, Any]:
    now_dt, is_demo = get_kitchen_now(conn)
    cutoff_hour = int(get_setting(conn, "addon_cutoff_hour", "11"))
    cutoff_minute = int(get_setting(conn, "addon_cutoff_minute", "0"))
    cutoff_dt = datetime.combine(now_dt.date(), time(hour=cutoff_hour, minute=cutoff_minute))

    is_open = now_dt < cutoff_dt
    seconds_remaining = max(0, int((cutoff_dt - now_dt).total_seconds())) if is_open else 0
    return {
        "kitchen_time": now_dt.strftime("%H:%M"),
        "cutoff_time": f"{cutoff_hour:02d}:{cutoff_minute:02d}",
        "is_before_cutoff": is_open,
        "seconds_remaining": seconds_remaining,
        "is_demo_clock": is_demo,
    }


def recalculate_effective_end_date(conn: sqlite3.Connection, subscription_id: int) -> str:
    sub = conn.execute(
        "SELECT start_date, duration_days FROM subscriptions WHERE id = ?",
        (subscription_id,),
    ).fetchone()
    if not sub:
        raise ValueError("Subscription not found")
    start_d = date.fromisoformat(sub["start_date"])
    base_end = start_d + timedelta(days=int(sub["duration_days"]) - 1)
    hold_count = conn.execute(
        "SELECT COUNT(*) FROM subscription_holds WHERE subscription_id = ?",
        (subscription_id,),
    ).fetchone()[0]
    effective_end = base_end + timedelta(days=int(hold_count))
    conn.execute(
        "UPDATE subscriptions SET base_end_date = ?, effective_end_date = ? WHERE id = ?",
        (base_end.isoformat(), effective_end.isoformat(), subscription_id),
    )
    return effective_end.isoformat()


def build_subscription_calendar(sub: sqlite3.Row, holds: list[str], today_d: date) -> dict[str, Any]:
    start_d = date.fromisoformat(sub["start_date"])
    base_end_d = date.fromisoformat(sub["base_end_date"])
    eff_end_d = date.fromisoformat(sub["effective_end_date"])
    hold_set = set(holds)

    days_list = []
    cursor = start_d
    delivered_count = 0
    while cursor <= eff_end_d:
        iso = cursor.isoformat()
        is_held = iso in hold_set
        is_bonus = cursor > base_end_d
        if is_held:
            day_state = "held"
        elif cursor < today_d:
            day_state = "delivered"
            delivered_count += 1
        elif cursor == today_d:
            day_state = "today"
        elif is_bonus:
            day_state = "carried_forward"
        else:
            day_state = "scheduled"

        days_list.append(
            {
                "date": iso,
                "weekday": cursor.strftime("%a"),
                "day_num": cursor.day,
                "state": day_state,
                "is_held": is_held,
                "is_carried_forward": is_bonus,
                "can_toggle_hold": sub["plan_type"] in ("weekly", "monthly") and cursor >= today_d,
            }
        )
        cursor += timedelta(days=1)

    return {
        "held_dates": sorted(holds),
        "held_count": len(holds),
        "delivered_count": delivered_count,
        "remaining_meals": max(0, int(sub["duration_days"]) - delivered_count),
        "today_is_held": today_d.isoformat() in hold_set,
        "calendar_days": days_list,
    }


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Great-circle distance in kilometers between two WGS84 coordinates."""
    r = 6371.0
    p1 = math.radians(lat1)
    p2 = math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def get_delivery_zone_config(conn: sqlite3.Connection | None = None) -> dict[str, Any]:
    """Load delivery hub coordinates and radius from kitchen_settings with Madhapur defaults."""
    if conn is None:
        return {
            "kitchen_address": KITCHEN_ADDRESS,
            "kitchen_lat": KITCHEN_LAT,
            "kitchen_lng": KITCHEN_LNG,
            "max_radius_km": DELIVERY_RADIUS_KM,
            "restriction_enabled": True,
        }
    addr = get_setting(conn, "kitchen_address", KITCHEN_ADDRESS).strip() or KITCHEN_ADDRESS
    try:
        k_lat = float(get_setting(conn, "kitchen_lat", str(KITCHEN_LAT)))
    except ValueError:
        k_lat = KITCHEN_LAT
    try:
        k_lng = float(get_setting(conn, "kitchen_lng", str(KITCHEN_LNG)))
    except ValueError:
        k_lng = KITCHEN_LNG
    try:
        radius_km = max(0.5, float(get_setting(conn, "delivery_radius_km", str(DELIVERY_RADIUS_KM))))
    except ValueError:
        radius_km = DELIVERY_RADIUS_KM
    enabled = get_setting(conn, "delivery_restriction_enabled", "true").strip().lower() == "true"
    return {
        "kitchen_address": addr,
        "kitchen_lat": k_lat,
        "kitchen_lng": k_lng,
        "max_radius_km": radius_km,
        "restriction_enabled": enabled,
    }


def check_delivery_zone(
    latitude: float | None,
    longitude: float | None,
    conn: sqlite3.Connection | None = None,
) -> dict[str, Any]:
    """Validate whether coordinates fall within the configured delivery radius."""
    cfg = get_delivery_zone_config(conn)
    radius_km = cfg["max_radius_km"]
    enabled = cfg["restriction_enabled"]

    if latitude is None or longitude is None:
        return {
            **cfg,
            "has_coordinates": False,
            "distance_km": None,
            "within_zone": True,
            "message": f"Delivering within {radius_km:g} km of {cfg['kitchen_address']}.",
        }
    dist = round(haversine_km(cfg["kitchen_lat"], cfg["kitchen_lng"], float(latitude), float(longitude)), 2)
    within = (not enabled) or (dist <= radius_km)
    if not enabled:
        msg = f"Distance restriction paused ({dist:.2f} km from kitchen)."
    elif within:
        msg = f"Within {radius_km:g} km delivery zone ({dist:.2f} km from Three Monkeys kitchen)."
    else:
        msg = (
            f"We're coming soon to your place! Currently we deliver only within "
            f"{radius_km:g} km of our kitchen (selected location is {dist:.2f} km away)."
        )
    return {
        **cfg,
        "has_coordinates": True,
        "distance_km": dist,
        "within_zone": within,
        "message": msg,
    }


def get_active_subscription_for_user(conn: sqlite3.Connection, user_id: int, on_date: date | None = None) -> sqlite3.Row | None:
    target_d = (on_date or date.today()).isoformat()
    return conn.execute(
        """
        SELECT * FROM subscriptions
        WHERE user_id = ? AND status = 'active' AND effective_end_date >= ?
        ORDER BY id DESC LIMIT 1
        """,
        (user_id, target_d),
    ).fetchone()
