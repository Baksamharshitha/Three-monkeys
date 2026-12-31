import os
import shutil
import sqlite3
from contextlib import contextmanager
from datetime import date, datetime, timedelta
from pathlib import Path

from dotenv import load_dotenv

ROOT_DIR = Path(__file__).resolve().parent.parent
load_dotenv(ROOT_DIR / ".env")

LEGACY_DB_PATH = Path(__file__).resolve().parent / "three_monkeys.db"
_raw_db = os.environ.get("THREE_MONKEYS_DB", str(ROOT_DIR / "three_monkeys.db"))
DB_PATH = Path(_raw_db) if Path(_raw_db).is_absolute() else (ROOT_DIR / _raw_db)


def get_connection() -> sqlite3.Connection:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(DB_PATH), timeout=30.0, check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    conn.execute("PRAGMA busy_timeout = 5000;")
    return conn


@contextmanager
def db_session():
    conn = get_connection()
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def init_db() -> None:
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    if DB_PATH == (ROOT_DIR / "three_monkeys.db") and not DB_PATH.exists() and LEGACY_DB_PATH.exists():
        shutil.copy2(LEGACY_DB_PATH, DB_PATH)

    with db_session() as conn:
        conn.executescript(
            """
            CREATE TABLE IF NOT EXISTS users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                phone TEXT NOT NULL UNIQUE,
                address TEXT NOT NULL,
                landmark TEXT DEFAULT '',
                pincode TEXT DEFAULT '',
                latitude REAL DEFAULT NULL,
                longitude REAL DEFAULT NULL,
                distance_km REAL DEFAULT NULL,
                preferred_category TEXT DEFAULT 'veg',
                preferred_non_veg TEXT DEFAULT 'chicken',
                dietary_notes TEXT DEFAULT '',
                created_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS user_addresses (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL,
                label TEXT DEFAULT 'Home',
                name TEXT NOT NULL,
                address TEXT NOT NULL,
                landmark TEXT DEFAULT '',
                pincode TEXT DEFAULT '',
                latitude REAL DEFAULT NULL,
                longitude REAL DEFAULT NULL,
                distance_km REAL DEFAULT NULL,
                dietary_notes TEXT DEFAULT '',
                is_default INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL,
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
            );

            CREATE TABLE IF NOT EXISTS otp_codes (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                phone TEXT NOT NULL,
                code TEXT NOT NULL,
                expires_at TEXT NOT NULL,
                verified INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS sessions (
                token TEXT PRIMARY KEY,
                user_id INTEGER NOT NULL,
                created_at TEXT NOT NULL,
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
            );

            CREATE TABLE IF NOT EXISTS daily_menus (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                menu_date TEXT NOT NULL,
                category TEXT NOT NULL,
                non_veg_type TEXT NOT NULL DEFAULT 'none',
                meal_slot TEXT NOT NULL DEFAULT 'lunch',
                title TEXT NOT NULL,
                subtitle TEXT NOT NULL,
                items_json TEXT NOT NULL,
                calories INTEGER NOT NULL DEFAULT 550,
                protein_g INTEGER NOT NULL DEFAULT 22,
                carbs_g INTEGER NOT NULL DEFAULT 58,
                fat_g INTEGER NOT NULL DEFAULT 16,
                chef_note TEXT DEFAULT '',
                image_key TEXT NOT NULL DEFAULT 'veg',
                publish_time TEXT NOT NULL DEFAULT '08:00',
                is_scheduled INTEGER NOT NULL DEFAULT 0,
                updated_at TEXT NOT NULL,
                UNIQUE(menu_date, category, non_veg_type, meal_slot)
            );

            CREATE TABLE IF NOT EXISTS subscription_pricing (
                category TEXT NOT NULL,
                plan_type TEXT NOT NULL,
                price REAL NOT NULL,
                updated_at TEXT NOT NULL,
                PRIMARY KEY (category, plan_type)
            );

            CREATE TABLE IF NOT EXISTS subscriptions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL,
                plan_type TEXT NOT NULL,
                category TEXT NOT NULL,
                non_veg_type TEXT NOT NULL DEFAULT 'none',
                meal_slot TEXT NOT NULL DEFAULT 'lunch',
                start_date TEXT NOT NULL,
                duration_days INTEGER NOT NULL,
                base_end_date TEXT NOT NULL,
                effective_end_date TEXT NOT NULL,
                amount_paid REAL NOT NULL,
                payment_method TEXT NOT NULL,
                payment_ref TEXT NOT NULL,
                status TEXT NOT NULL DEFAULT 'active',
                today_kitchen_status TEXT NOT NULL DEFAULT 'preparing',
                created_at TEXT NOT NULL,
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
            );

            CREATE TABLE IF NOT EXISTS subscription_holds (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                subscription_id INTEGER NOT NULL,
                hold_date TEXT NOT NULL,
                meal_slot TEXT NOT NULL DEFAULT 'lunch',
                reason TEXT DEFAULT 'User requested hold',
                created_at TEXT NOT NULL,
                UNIQUE(subscription_id, hold_date),
                FOREIGN KEY (subscription_id) REFERENCES subscriptions(id) ON DELETE CASCADE
            );

            CREATE TABLE IF NOT EXISTS addons (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL UNIQUE,
                description TEXT NOT NULL,
                category_tag TEXT NOT NULL,
                is_non_veg INTEGER NOT NULL DEFAULT 0,
                non_veg_type TEXT NOT NULL DEFAULT 'none',
                price REAL NOT NULL,
                calories INTEGER NOT NULL DEFAULT 180,
                protein_g INTEGER NOT NULL DEFAULT 14,
                image_key TEXT NOT NULL DEFAULT 'addon_protein',
                image_url TEXT NOT NULL DEFAULT '',
                is_available INTEGER NOT NULL DEFAULT 1
            );

            CREATE TABLE IF NOT EXISTS addon_orders (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER NOT NULL,
                subscription_id INTEGER NOT NULL,
                order_date TEXT NOT NULL,
                items_json TEXT NOT NULL,
                total_amount REAL NOT NULL,
                payment_method TEXT NOT NULL,
                payment_ref TEXT NOT NULL,
                payment_status TEXT NOT NULL DEFAULT 'paid',
                kitchen_status TEXT NOT NULL DEFAULT 'preparing',
                created_at TEXT NOT NULL,
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
                FOREIGN KEY (subscription_id) REFERENCES subscriptions(id) ON DELETE CASCADE
            );

            CREATE TABLE IF NOT EXISTS notifications (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                body TEXT NOT NULL,
                notif_type TEXT NOT NULL DEFAULT 'menu',
                category TEXT DEFAULT 'all',
                target_user_id INTEGER DEFAULT NULL,
                created_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS dismissed_notifications (
                user_id INTEGER NOT NULL,
                notification_id INTEGER NOT NULL,
                created_at TEXT NOT NULL,
                PRIMARY KEY (user_id, notification_id),
                FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
                FOREIGN KEY (notification_id) REFERENCES notifications(id) ON DELETE CASCADE
            );

            CREATE TABLE IF NOT EXISTS admin_sessions (
                token TEXT PRIMARY KEY,
                username TEXT NOT NULL,
                created_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS banners (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT NOT NULL,
                subtitle TEXT NOT NULL DEFAULT '',
                cta_text TEXT NOT NULL DEFAULT 'Explore Menu',
                placement TEXT NOT NULL DEFAULT 'top',
                image_url TEXT NOT NULL DEFAULT '',
                target_action TEXT NOT NULL DEFAULT 'plans',
                is_active INTEGER NOT NULL DEFAULT 1,
                sort_order INTEGER NOT NULL DEFAULT 0,
                created_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS kitchen_settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );
            """
        )

        # Graceful schema migration for existing DBs
        cols = [r["name"] for r in conn.execute("PRAGMA table_info(daily_menus)").fetchall()]
        if "publish_time" not in cols:
            conn.execute("ALTER TABLE daily_menus ADD COLUMN publish_time TEXT NOT NULL DEFAULT '08:00'")
        if "is_scheduled" not in cols:
            conn.execute("ALTER TABLE daily_menus ADD COLUMN is_scheduled INTEGER NOT NULL DEFAULT 0")

        addon_cols = [r["name"] for r in conn.execute("PRAGMA table_info(addons)").fetchall()]
        if "image_url" not in addon_cols:
            conn.execute("ALTER TABLE addons ADD COLUMN image_url TEXT NOT NULL DEFAULT ''")

        user_cols = [r["name"] for r in conn.execute("PRAGMA table_info(users)").fetchall()]
        if "latitude" not in user_cols:
            conn.execute("ALTER TABLE users ADD COLUMN latitude REAL DEFAULT NULL")
        if "longitude" not in user_cols:
            conn.execute("ALTER TABLE users ADD COLUMN longitude REAL DEFAULT NULL")
        if "distance_km" not in user_cols:
            conn.execute("ALTER TABLE users ADD COLUMN distance_km REAL DEFAULT NULL")

        # Seed default subscription pricing if empty
        from backend.logic import BASE_PLAN_PRICING
        now_iso = datetime.now().isoformat(timespec="seconds")
        for cat, plans in BASE_PLAN_PRICING.items():
            for ptype, price in plans.items():
                conn.execute(
                    "INSERT OR IGNORE INTO subscription_pricing (category, plan_type, price, updated_at) VALUES (?, ?, ?, ?)",
                    (cat, ptype, price, now_iso),
                )

        # Default kitchen settings
        defaults = {
            "addon_open_hour": "8",
            "addon_open_minute": "0",
            "addon_cutoff_hour": "11",
            "addon_cutoff_minute": "0",
            "demo_clock_enabled": "false",
            "demo_clock_time": "09:30",
            "admin_pin": os.getenv("ADMIN_PIN", "1234"),
            "admin_username": os.getenv("ADMIN_USERNAME", "admin"),
            "admin_password": os.getenv("ADMIN_PASSWORD", "admin@123"),
            "kitchen_open_status": "Live Kitchen • Accepting Orders",
            "kitchen_address": "C9XQ+M89, Jai Hind Gandhi Rd, VIP Hills, Jaihind Enclave, Madhapur, Hyderabad, Telangana 500081",
            "kitchen_lat": "17.454162",
            "kitchen_lng": "78.388359",
            "delivery_radius_km": "6.0",
            "delivery_restriction_enabled": "true",
        }
        for k, v in defaults.items():
            conn.execute(
                "INSERT OR IGNORE INTO kitchen_settings (key, value) VALUES (?, ?)",
                (k, v),
            )

        seed_initial_data(conn)


def seed_initial_data(conn: sqlite3.Connection) -> None:
    today_str = date.today().isoformat()
    now_str = datetime.now().isoformat(timespec="seconds")

    # Seed menus if none exist for today
    existing_menus = conn.execute(
        "SELECT COUNT(*) FROM daily_menus WHERE menu_date = ?", (today_str,)
    ).fetchone()[0]
    if existing_menus == 0:
        import json

        seed_menus = [
            # VEG
            (
                today_str, "veg", "none", "lunch",
                "Royal Homestyle Veg Thali",
                "Slow-simmered Dal Makhani, Paneer Lababdar, 3 Ghee Phulkas & Jeera Rice",
                json.dumps([
                    "Paneer Lababdar (180g)",
                    "24-Hr Slow Dal Makhani",
                    "3 Whole-Wheat Ghee Phulkas",
                    "Fragrant Jeera Basmati Rice",
                    "Kachumber Salad & Mint Raita",
                ]),
                640, 24, 78, 22,
                "Cold-pressed groundnut oil • Zero artificial colours",
                "veg", now_str,
            ),
            (
                today_str, "veg", "none", "dinner",
                "Comfort Millet & Palak Paneer Bowl",
                "Creamy Spinach Paneer, Yellow Tadka Dal, 3 Phulkas & Roasted Papad",
                json.dumps([
                    "Homestyle Palak Paneer (170g)",
                    "Garlic Tadka Moong Dal",
                    "3 Soft Phulkas",
                    "Steamed Sonamasuri Rice",
                    "Beetroot Carrot Slaw",
                ]),
                580, 22, 70, 19,
                "Light dinner digestives with roasted cumin",
                "veg", now_str,
            ),
            # NON-VEG: CHICKEN, FISH, EGGS
            (
                today_str, "non_veg", "chicken", "lunch",
                "Pepper-Roast Chicken & Malabar Curry Meal",
                "Tender boneless chicken curry, spiced roast chicken & flaky parotta/rice",
                json.dumps([
                    "Signature Pepper Chicken Curry (200g)",
                    "2 Whole-Wheat Parottas / 3 Phulkas",
                    "Steamed Basmati Herb Rice",
                    "Onion Lime Pickled Salad",
                    "Roasted Garlic Curd Dip",
                ]),
                720, 42, 68, 24,
                "Farm-fresh antibiotic-free chicken breast & thigh cuts",
                "non_veg_chicken", now_str,
            ),
            (
                today_str, "non_veg", "fish", "lunch",
                "Coastal Fresh Catch Fish Curry Thali",
                "Fresh sear fish simmered in roasted coconut & kokum masala with rice",
                json.dumps([
                    "Fresh Catch Seer Fish Curry (190g)",
                    "Tawa Crispy Fish Fillet Bite",
                    "Steamed Red Matta / Basmati Rice",
                    "2 Soft Phulkas",
                    "Kokum Rasam & Raw Mango Slaw",
                ]),
                670, 38, 64, 22,
                "Morning dock catch • Cleaned & marinated with turmeric-lime",
                "non_veg_fish", now_str,
            ),
            (
                today_str, "non_veg", "eggs", "lunch",
                "Chettinad Double-Egg Masala Box",
                "Roasted farm eggs in caramelized onion gravy with dal, rice & phulkas",
                json.dumps([
                    "2 Roasted Chettinad Egg Masala",
                    "1 Pepper Boiled Egg Half",
                    "3 Ghee Phulkas",
                    "Jeera Basmati Rice & Dal Fry",
                    "Cucumber Mint Salad",
                ]),
                630, 28, 66, 23,
                "Free-range golden-yolk eggs cooked fresh to order",
                "non_veg_eggs", now_str,
            ),
            # GYM VEG
            (
                today_str, "gym_veg", "none", "lunch",
                "Hypertrophy Paneer & Quinoa Power Bowl",
                "52g Complete Plant+Dairy Protein • Zero Refined Sugar • Olive Oil",
                json.dumps([
                    "200g Grilled Herb Tofu & Low-Fat Paneer",
                    "120g High-Fiber Quinoa & Brown Rice",
                    "Edamame, Chickpea & Soya Chunk Stir-Fry",
                    "Steamed Broccoli & Bell Peppers",
                    "Greek Yogurt Mint Dressing",
                ]),
                590, 52, 54, 15,
                "Macro-weighed to ±5g accuracy • Low-sodium pink salt",
                "gym_veg", now_str,
            ),
            # GYM NON-VEG: CHICKEN, FISH, EGGS
            (
                today_str, "gym_non_veg", "chicken", "lunch",
                "Lean Shred Grilled Chicken Macro Box",
                "62g Lean Protein • Sous-vide chicken breast, sweet potato & greens",
                json.dumps([
                    "240g Char-Grilled Peri-Peri Chicken Breast",
                    "150g Herb-Roasted Sweet Potato & Quinoa",
                    "Sautéed Asparagus, Broccoli & Zucchini",
                    "Zero-Mayo Chimichurri Dip",
                ]),
                540, 62, 44, 11,
                "Zero seed oils • Air-roasted for clean lean gains",
                "gym_non_veg_chicken", now_str,
            ),
            (
                today_str, "gym_non_veg", "fish", "lunch",
                "Omega-3 Fresh Grilled Fish Macro Plate",
                "54g Clean Protein • Herb-crusted fresh fillet with garlic greens & rice",
                json.dumps([
                    "220g Lemon-Herb Seared Fresh Fish Fillet",
                    "140g Steamed Jasmine Brown Rice",
                    "Steamed Green Beans, Broccoli & Cherry Tomatoes",
                    "Caper-Dill Yogurt Sauce",
                ]),
                510, 54, 42, 13,
                "Rich in EPA/DHA Omega-3s • Fresh morning catch",
                "gym_non_veg_fish", now_str,
            ),
            (
                today_str, "gym_non_veg", "eggs", "lunch",
                "Athlete Egg-White & Avocado Power Platter",
                "48g Bioavailable Protein • 6 egg whites, 2 whole eggs & multi-grain",
                json.dumps([
                    "6 Pepper-Seared Egg Whites + 2 Soft Eggs",
                    "100g Spiced Black Bean & Quinoa Hash",
                    "Avocado Salsa & Sautéed Spinach",
                    "2 Multigrain Protein Toast / Rotis",
                ]),
                495, 48, 38, 16,
                "Rapid-absorption post-workout amino profile",
                "gym_non_veg_eggs", now_str,
            ),
        ]
        conn.executemany(
            """
            INSERT OR IGNORE INTO daily_menus (
                menu_date, category, non_veg_type, meal_slot, title, subtitle,
                items_json, calories, protein_g, carbs_g, fat_g, chef_note, image_key, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            seed_menus,
        )

    # Seed Add-ons
    existing_addons = conn.execute("SELECT COUNT(*) FROM addons").fetchone()[0]
    if existing_addons == 0:
        seed_addons = [
            ("Grilled Chicken Boost (150g)", "Char-grilled peri-peri chicken breast extra portion", "High Protein", 1, "chicken", 119.0, 240, 38, "addon_chicken", 1),
            ("Farm Boiled Eggs (4 pcs)", "Cracked black pepper & pink salt free-range eggs", "Protein Add-on", 1, "eggs", 59.0, 280, 24, "addon_eggs", 1),
            ("Fresh Fish Cutlet (120g)", "Pan-seared fresh catch fillet spiced with coastal herbs", "Fresh Catch", 1, "fish", 139.0, 210, 26, "addon_fish", 1),
            ("Tandoori Paneer Cubes (120g)", "Low-fat malai paneer grilled with bell peppers", "Veg Protein", 0, "none", 99.0, 220, 21, "addon_paneer", 1),
            ("Whey & Almond Cocoa Shake", "24g protein chilled almond milk recovery shake", "Gym Recovery", 0, "none", 129.0, 190, 24, "addon_shake", 1),
            ("Extra 2 Ghee Phulkas + Dal", "Warm whole-wheat phulkas brushed with A2 cow ghee", "Homestyle Extra", 0, "none", 49.0, 260, 8, "addon_roti", 1),
            ("Fresh Cut Fruit & Chia Bowl", "Seasonal watermelon, papaya, pomegranate & soaked chia", "Fresh & Light", 0, "none", 79.0, 130, 4, "addon_fruit", 1),
        ]
        conn.executemany(
            """
            INSERT INTO addons (
                name, description, category_tag, is_non_veg, non_veg_type,
                price, calories, protein_g, image_key, is_available
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            seed_addons,
        )

    # Seed initial notification
    existing_notifs = conn.execute("SELECT COUNT(*) FROM notifications").fetchone()[0]
    if existing_notifs == 0:
        conn.execute(
            """
            INSERT INTO notifications (title, body, notif_type, category, created_at)
            VALUES (?, ?, 'menu', 'all', ?)
            """,
            (
                "Today's Three Monkeys Kitchen Menu is Live!",
                "Fresh Veg Thalis, Chicken/Fresh Fish/Egg Specials & Macro-Tracked Gym Bowls are ready. Book add-ons before 11:00 AM!",
                now_str,
            ),
        )

    # Seed initial banners shown on Home screen
    existing_banners = conn.execute("SELECT COUNT(*) FROM banners").fetchone()[0]
    if existing_banners == 0:
        conn.executemany(
            """
            INSERT INTO banners (title, subtitle, cta_text, placement, image_url, target_action, is_active, sort_order, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            [
                (
                    "Eat Healthy, Live Happy",
                    "Traditional meals crafted for a healthier you!",
                    "Explore Menu",
                    "top",
                    "asset:veg_thali",
                    "plans",
                    1,
                    1,
                    now_str,
                ),
                (
                    "High-Protein Gym Bowls",
                    "42g+ fresh macro-tracked lunch delivered at 1:00 PM",
                    "Try Gym Plan",
                    "top",
                    "asset:gym_non_veg",
                    "gym_non_veg",
                    1,
                    2,
                    now_str,
                ),
                (
                    "Special Plans",
                    "Eat Smart. Live Better.",
                    "View Plans",
                    "bottom",
                    "asset:gym_veg",
                    "plans",
                    1,
                    3,
                    now_str,
                ),
            ],
        )

    # Seed one demo subscriber so Admin Panel immediately shows rich realistic data
    existing_users = conn.execute("SELECT COUNT(*) FROM users").fetchone()[0]
    if existing_users == 0:
        conn.execute(
            """
            INSERT INTO users (name, phone, address, landmark, pincode, latitude, longitude, distance_km, preferred_category, preferred_non_veg, dietary_notes, created_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                "Aarav Sharma",
                "+919876543210",
                "Flat 402, VIP Hills, Jaihind Enclave, Madhapur, Hyderabad",
                "Near Jai Hind Gandhi Rd",
                "500081",
                17.454162,
                78.388359,
                0.0,
                "gym_non_veg",
                "chicken",
                "Less oil, extra spicy",
                now_str,
            ),
        )
        demo_uid = conn.execute("SELECT id FROM users WHERE phone = ?", ("+919876543210",)).fetchone()[0]
        start_d = date.today() - timedelta(days=2)
        base_end = start_d + timedelta(days=29)
        tomorrow_str = (date.today() + timedelta(days=1)).isoformat()
        eff_end = base_end + timedelta(days=1)
        conn.execute(
            """
            INSERT INTO subscriptions (
                user_id, plan_type, category, non_veg_type, meal_slot,
                start_date, duration_days, base_end_date, effective_end_date,
                amount_paid, payment_method, payment_ref, status, today_kitchen_status, created_at
            ) VALUES (?, 'monthly', 'gym_non_veg', 'chicken', 'lunch', ?, 30, ?, ?, 5499.0, 'UPI', 'TM-UPI-849201', 'active', 'preparing', ?)
            """,
            (demo_uid, start_d.isoformat(), base_end.isoformat(), eff_end.isoformat(), now_str),
        )
        demo_sub_id = conn.execute("SELECT last_insert_rowid()").fetchone()[0]
        conn.execute(
            """
            INSERT INTO subscription_holds (subscription_id, hold_date, meal_slot, reason, created_at)
            VALUES (?, ?, 'lunch', 'Travelling tomorrow - carried forward', ?)
            """,
            (demo_sub_id, tomorrow_str, now_str),
        )
