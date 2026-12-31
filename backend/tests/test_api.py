import asyncio
from datetime import date, timedelta
import hashlib
import hmac
import importlib
import os
from pathlib import Path

import httpx
import pytest


def make_client(tmp_path: Path):
    db_file = tmp_path / "test_three_monkeys.db"
    os.environ["THREE_MONKEYS_DB"] = str(db_file)

    import backend.database as db_mod
    import backend.main as main_mod

    importlib.reload(db_mod)
    importlib.reload(main_mod)
    db_mod.init_db()
    transport = httpx.ASGITransport(app=main_mod.app)
    return httpx.AsyncClient(transport=transport, base_url="http://test")


async def register_user(client: httpx.AsyncClient, phone: str = "9876500001", name: str = "Priya Nair"):
    r1 = await client.post("/api/auth/request-otp", json={"phone": phone})
    assert r1.status_code == 200
    otp = r1.json()["demo_otp"]
    r2 = await client.post(
        "/api/auth/verify-otp",
        json={
            "name": name,
            "phone": phone,
            "address": "22B Baker Street, Koramangala",
            "landmark": "Near Sony Signal",
            "pincode": "560034",
            "otp": otp,
            "preferred_category": "non_veg",
            "preferred_non_veg": "eggs",
        },
    )
    assert r2.status_code == 200
    token = r2.json()["token"]
    return {"Authorization": f"Bearer {token}"}, r2.json()["user"]


def test_unregistered_sign_in_rejected_and_default_db_in_root(tmp_path: Path):
    import backend.database as db_mod
    expected_root_db = db_mod.ROOT_DIR / "three_monkeys.db"
    assert db_mod.LEGACY_DB_PATH.name == "three_monkeys.db"
    assert expected_root_db.parent == Path(__file__).resolve().parent.parent.parent

    async def run():
        async with make_client(tmp_path) as client:
            r_req = await client.post(
                "/api/auth/request-otp",
                json={"phone": "9998887776", "mode": "login"},
            )
            assert r_req.status_code == 404
            assert "not registered" in r_req.json()["detail"].lower()

            r_reg_req = await client.post(
                "/api/auth/request-otp",
                json={"phone": "9998887776", "mode": "register"},
            )
            assert r_reg_req.status_code == 200
            r_login_attempt = await client.post(
                "/api/auth/verify-otp",
                json={"phone": "9998887776", "otp": r_reg_req.json()["demo_otp"], "mode": "login"},
            )
            assert r_login_attempt.status_code == 404

    asyncio.run(run())


def test_menu_categories_and_non_veg_subtypes(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            for cat in ("veg", "gym_veg"):
                res = await client.get("/api/menu/today", params={"category": cat})
                assert res.status_code == 200
                assert len(res.json()["menus"]) >= 1

            for cat in ("non_veg", "gym_non_veg"):
                for nv in ("chicken", "eggs"):
                    res = await client.get("/api/menu/today", params={"category": cat, "non_veg_type": nv})
                    assert res.status_code == 200
                    menus = res.json()["menus"]
                    assert len(menus) == 1
                    assert menus[0]["non_veg_type"] == nv
                fish_res = await client.get("/api/menu/today", params={"category": cat, "non_veg_type": "fish"})
                assert fish_res.status_code == 200
                assert all(m["non_veg_type"] != "fish" for m in fish_res.json()["menus"])

    asyncio.run(run())


def test_addons_blocked_without_subscription_and_11am_cutoff(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            headers, _ = await register_user(client, phone="9876500002")

            # 1. Without subscription: add-ons must NOT be shown/allowed
            r = await client.get("/api/addons", headers=headers)
            assert r.status_code == 200
            assert r.json()["has_active_subscription"] is False
            assert r.json()["addons"] == []

            r_order = await client.post(
                "/api/addons/order",
                headers=headers,
                json={"items": [{"addon_id": 1, "quantity": 1}], "payment_method": "UPI"},
            )
            assert r_order.status_code == 403

            # 2. Subscribe to Monthly plan
            r_sub = await client.post(
                "/api/subscriptions",
                headers=headers,
                json={"plan_type": "monthly", "category": "gym_non_veg", "non_veg_type": "chicken", "meal_slot": "lunch"},
            )
            assert r_sub.status_code == 200

            # 3. Set Admin Demo Clock AFTER 11:00 AM (11:15) -> Add-on booking must be blocked
            admin_hdr = {"X-Admin-Pin": "1234"}
            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "11:15"},
            )
            r_after = await client.get("/api/addons", headers=headers)
            assert r_after.json()["has_active_subscription"] is True
            assert r_after.json()["can_order_addons"] is False

            r_fail = await client.post(
                "/api/addons/order",
                headers=headers,
                json={"items": [{"addon_id": 1, "quantity": 1}], "payment_method": "UPI"},
            )
            assert r_fail.status_code == 400

            # 4. Set Admin Demo Clock BEFORE 11:00 AM (09:45) -> Add-on booking & payment succeeds
            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "09:45"},
            )
            r_before = await client.get("/api/addons", headers=headers)
            assert r_before.json()["can_order_addons"] is True
            assert len(r_before.json()["addons"]) >= 5

            r_ok = await client.post(
                "/api/addons/order",
                headers=headers,
                json={"items": [{"addon_id": 1, "quantity": 2}], "payment_method": "UPI"},
            )
            assert r_ok.status_code == 200
            assert r_ok.json()["order"]["payment_status"] == "paid"

    asyncio.run(run())


def test_weekly_and_monthly_hold_carries_forward_and_daily_cannot_hold(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            headers, _ = await register_user(client, phone="9876500003")

            # Daily plan cannot hold
            r_daily = await client.post(
                "/api/subscriptions",
                headers=headers,
                json={"plan_type": "daily", "category": "veg", "meal_slot": "lunch"},
            )
            daily_id = r_daily.json()["subscription"]["id"]
            r_hold_daily = await client.post(
                f"/api/subscriptions/{daily_id}/hold",
                headers=headers,
                json={"hold_date": date.today().isoformat()},
            )
            assert r_hold_daily.status_code == 400

            # Weekly plan CAN hold and extends end date by +1 day per held day (book before 10 AM so Today is in window)
            admin_hdr = {"X-Admin-Pin": "1234"}
            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "07:45"},
            )
            r_weekly = await client.post(
                "/api/subscriptions",
                headers=headers,
                json={"plan_type": "weekly", "category": "non_veg", "non_veg_type": "eggs", "meal_slot": "lunch"},
            )
            sub = r_weekly.json()["subscription"]
            assert isinstance(sub["menu_title"], str) and len(sub["menu_title"]) > 0
            assert isinstance(sub["menu_items"], list) and len(sub["menu_items"]) > 0
            prof_html = (await client.get("/profile")).text
            assert "Active Plan &amp; Menu" in prof_html
            assert "Hold Today" in prof_html
            assert "hold_pick_date" in prof_html
            sub_id = sub["id"]
            orig_end = date.fromisoformat(sub["base_end_date"])

            tomorrow = (date.today() + timedelta(days=1)).isoformat()
            r_hold = await client.post(
                f"/api/subscriptions/{sub_id}/hold",
                headers=headers,
                json={"hold_date": tomorrow, "reason": "Out for lunch meeting"},
            )
            assert r_hold.status_code == 200
            updated_sub = r_hold.json()["subscription"]
            assert updated_sub["held_count"] == 1
            assert date.fromisoformat(updated_sub["effective_end_date"]) == orig_end + timedelta(days=1)

            # Unhold restores original end date
            r_unhold = await client.post(
                f"/api/subscriptions/{sub_id}/unhold",
                headers=headers,
                json={"hold_date": tomorrow},
            )
            assert r_unhold.status_code == 200
            assert date.fromisoformat(r_unhold.json()["subscription"]["effective_end_date"]) == orig_end

            # Same-day hold cutoff at 8:00 AM (08:15 blocked, 07:45 allowed)
            today_iso = date.today().isoformat()
            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "08:15"},
            )
            r_late = await client.post(
                f"/api/subscriptions/{sub_id}/hold",
                headers=headers,
                json={"hold_date": today_iso},
            )
            assert r_late.status_code == 400

            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "07:45"},
            )
            r_early = await client.post(
                f"/api/subscriptions/{sub_id}/hold",
                headers=headers,
                json={"hold_date": today_iso},
            )
            assert r_early.status_code == 200

    asyncio.run(run())


def test_admin_menu_update_creates_notification(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            headers, _ = await register_user(client, phone="9876500004")
            admin_hdr = {"X-Admin-Pin": "1234"}

            r = await client.post(
                "/api/admin/menu",
                headers=admin_hdr,
                json={
                    "category": "gym_veg",
                    "non_veg_type": "none",
                    "meal_slot": "lunch",
                    "title": "High-Protein Soya & Paneer Tikka Bowl",
                    "subtitle": "55g protein gourmet lunch",
                    "items": ["Paneer Tikka", "Soya Edamame", "Quinoa"],
                    "calories": 600,
                    "protein_g": 55,
                    "carbs_g": 48,
                    "fat_g": 16,
                    "send_push": True,
                },
            )
            assert r.status_code == 200
            notifs = (await client.get("/api/notifications", headers=headers)).json()["notifications"]
            assert any("High-Protein Soya & Paneer Tikka Bowl" in n["body"] for n in notifs)

    asyncio.run(run())


def test_scheduled_8am_menu_pricing_update_and_delete_account(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            headers, _ = await register_user(client, phone="9876500005")
            admin_hdr = {"X-Admin-Pin": "1234"}

            # 1. Schedule menu for 08:00 AM today; when kitchen clock is 07:45 AM it is hidden
            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "07:45"},
            )
            r_sched = await client.post(
                "/api/admin/menu",
                headers=admin_hdr,
                json={
                    "category": "veg",
                    "non_veg_type": "none",
                    "meal_slot": "lunch",
                    "title": "Morning 8AM Scheduled Paneer Thali",
                    "subtitle": "Scheduled chef special",
                    "items": ["Paneer", "Dal", "Roti"],
                    "calories": 590,
                    "protein_g": 26,
                    "publish_time": "08:00",
                    "is_scheduled": True,
                    "send_push": False,
                },
            )
            assert r_sched.status_code == 200
            m_before = (await client.get("/api/menu/today", params={"category": "veg"})).json()["menus"]
            assert not any(m["title"] == "Morning 8AM Scheduled Paneer Thali" for m in m_before)

            # At 08:05 AM it becomes visible to users
            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "08:05"},
            )
            m_after = (await client.get("/api/menu/today", params={"category": "veg"})).json()["menus"]
            assert any(m["title"] == "Morning 8AM Scheduled Paneer Thali" for m in m_after)

            # 2. Update subscription price & verify /api/plans reflects it
            r_price = await client.put(
                "/api/admin/pricing",
                headers=admin_hdr,
                json={"category": "veg", "daily": 165, "weekly": 999, "monthly": 3699},
            )
            assert r_price.status_code == 200
            plans = (await client.get("/api/plans")).json()
            assert plans["pricing"]["veg"]["weekly"] == 999

            # 3. Admin routes for users, subscriptions, notifications, and HTML pages
            assert (await client.get("/api/admin/users", headers=admin_hdr)).status_code == 200
            assert (await client.get("/api/admin/subscriptions", headers=admin_hdr)).status_code == 200
            assert (await client.get("/api/admin/notifications", headers=admin_hdr)).status_code == 200
            for url in ("/admin", "/admin/menu", "/admin/pricing", "/admin/notifications", "/admin/users", "/admin/subscriptions"):
                assert (await client.get(url)).status_code == 200

            # 4. Delete account
            r_del = await client.delete("/api/users/me", headers=headers)
            assert r_del.status_code == 200
            assert (await client.get("/api/users/me", headers=headers)).status_code == 401

    asyncio.run(run())


def test_admin_banners_login_holds_and_notification_dismiss(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            # 1. Admin auth login
            assert (await client.post("/api/admin/auth/login", json={"username": "admin", "password": "wrong"})).status_code == 401
            login_res = await client.post("/api/admin/auth/login", json={"username": "admin", "password": "admin@123"})
            assert login_res.status_code == 200
            token_hdr = {"X-Admin-Token": login_res.json()["token"]}

            # 2. Seeded public banners exist & Admin can create/toggle/delete banners
            pub_banners = (await client.get("/api/banners")).json()["banners"]
            assert len(pub_banners) >= 2
            created_b = await client.post(
                "/api/admin/banners",
                headers=token_hdr,
                json={
                    "title": "Blue Fest Promo",
                    "subtitle": "Fresh thali combo",
                    "cta_text": "Order Now",
                    "placement": "top",
                    "target_action": "plans",
                },
            )
            assert created_b.status_code == 200
            bid = created_b.json()["banner"]["id"]
            assert any(b["id"] == bid for b in (await client.get("/api/banners")).json()["banners"])

            await client.post("/api/admin/banners/toggle", headers=token_hdr, json={"banner_id": bid, "is_active": False})
            assert not any(b["id"] == bid for b in (await client.get("/api/banners")).json()["banners"])
            assert (await client.delete(f"/api/admin/banners/{bid}", headers=token_hdr)).status_code == 200

            # 3. Admin HTML pages load cleanly with original charcoal/ember theme & brand logo
            logo_res = await client.get("/admin/logo.png")
            assert logo_res.status_code == 200
            assert "image/png" in logo_res.headers.get("content-type", "")
            for url in ("/admin/login", "/admin", "/admin/banners", "/admin/addons"):
                resp = await client.get(url)
                assert resp.status_code == 200
                assert "/admin/logo.png" in resp.text
                assert "#0f1216" in resp.text
                assert "#ff6b2c" in resp.text
                assert "#061733" not in resp.text
                assert "🐒" not in resp.text

            # 4. Out for Delivery broadcast & user notification delete
            user_hdr, _ = await register_user(client, phone="9876500088", name="Meera")
            ofd = await client.post("/api/admin/notify-out-for-delivery", headers=token_hdr, json={})
            assert ofd.status_code == 200
            nid = ofd.json()["notification"]["id"]
            assert (await client.delete(f"/api/notifications/{nid}", headers=user_hdr)).status_code == 200
            assert not any(n["id"] == nid for n in (await client.get("/api/notifications", headers=user_hdr)).json()["notifications"])

            # 5. Add-On create with image & edit previously existing add-on with uploaded image
            tiny_png_b64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
            data_url = f"data:image/png;base64,{tiny_png_b64}"
            ao_create = await client.post(
                "/api/admin/addons",
                headers=token_hdr,
                json={
                    "name": "Crispy Fry Box",
                    "description": "Crunchy homestyle spice side",
                    "price": 59,
                    "category": "side",
                    "image_data_url": data_url,
                },
            )
            assert ao_create.status_code == 200
            created_ao = ao_create.json()["addon"]
            assert created_ao["image_url"].startswith("/uploads/addons/addon_")
            assert (await client.get(created_ao["image_url"])).status_code == 200

            # Edit first seeded add-on (id=1) to attach/update image
            ao_edit = await client.put(
                "/api/admin/addons/1",
                headers=token_hdr,
                json={
                    "name": "Tandoori Chicken Tikka (120g)",
                    "description": "Updated smoky char-grilled protein",
                    "price": 99,
                    "category": "protein",
                    "image_data_url": data_url,
                },
            )
            assert ao_edit.status_code == 200
            edited_ao = ao_edit.json()["addon"]
            assert edited_ao["price"] == 99
            assert edited_ao["image_url"].startswith("/uploads/addons/addon_")
            assert (await client.get(edited_ao["image_url"])).status_code == 200
            addons_html = (await client.get("/admin/addons")).text
            assert "startEditAddon" in addons_html
            assert "ao_file" in addons_html

            # 6. Independent Customer Website pages & per-item API (/api/menu/item/{category})
            item_res = await client.get("/api/menu/item/non_veg", params={"non_veg_type": "eggs"})
            assert item_res.status_code == 200
            assert item_res.json()["category"] == "non_veg"
            assert item_res.json()["menu"]["non_veg_type"] == "eggs"

            for web_url, expected_mode in (
                ("/", "landing"),
                ("/home", "menu"),
                ("/menu", "menu"),
                ("/meal/veg", "detail"),
                ("/plans", "plans"),
                ("/addons", "addons"),
                ("/profile", "profile"),
                ("/login", "login"),
            ):
                w_resp = await client.get(web_url)
                assert w_resp.status_code == 200
                assert f"const SERVER_PAGE_MODE = '{expected_mode}';" in w_resp.text
                assert "#06234F" in w_resp.text
                assert "Navyara Media. All rights reserved." in w_resp.text
                assert "Privacy Policy" in w_resp.text
                assert "Terms &amp; Conditions" in w_resp.text
                assert "Follow Us" in w_resp.text

            for asset_name in ("veg_thali.jpg", "auth_bg_thali.jpg", "logo_hero_noborder.png"):
                a_resp = await client.get(f"/web/assets/{asset_name}")
                assert a_resp.status_code == 200

    asyncio.run(run())


def test_razorpay_create_order_and_verify_payment_flow(tmp_path: Path, monkeypatch):
    async def run():
        async with make_client(tmp_path) as client:
            import backend.main as main_mod
            import razorpay

            key_id, key_secret = main_mod.get_razorpay_credentials()
            assert key_id.startswith(("rzp_test_", "rzp_live_"))
            assert len(key_secret) > 0

            # Customer web includes Razorpay checkout script, public config, and NEVER leaks secrets
            pub_cfg = await client.get("/api/config/public")
            assert pub_cfg.status_code == 200
            pub_json = pub_cfg.json()
            assert pub_json["razorpay_key_id"] == key_id
            assert "upi" in pub_json["payment_methods_enabled"]
            assert os.getenv("RAZORPAY_TEST_KEY_SECRET", "J2GM") not in pub_cfg.text
            assert os.getenv("RAZORPAY_LIVE_KEY_SECRET", "OvDK") not in pub_cfg.text

            plans_html = (await client.get("/plans")).text
            assert "https://checkout.razorpay.com/v1/checkout.js" in plans_html
            assert "/api/create-order" in plans_html
            assert "/api/verify-payment" in plans_html
            assert key_secret not in plans_html
            assert os.getenv("RAZORPAY_LIVE_KEY_SECRET", "OvDK") not in plans_html

            # Validation: minimum 100 paise
            bad_amt = await client.post("/api/create-order", json={"amount": 50, "currency": "INR"})
            assert bad_amt.status_code == 400

            # Missing verification fields -> 400
            bad_ver = await client.post("/api/verify-payment", json={"razorpay_order_id": "order_1"})
            assert bad_ver.status_code == 400

            # Mock Razorpay SDK Client for deterministic offline order creation
            created_orders = []

            class FakeOrderAPI:
                def create(self, data):
                    created_orders.append(data)
                    return {"id": "order_test_999", "amount": data["amount"], "currency": data["currency"]}

            class FakeRzpClient:
                def __init__(self, auth=None):
                    self.order = FakeOrderAPI()

            monkeypatch.setattr(main_mod.razorpay, "Client", FakeRzpClient)

            # Standard generic order creation
            gen_order = await client.post(
                "/api/create-order",
                json={"amount": 14900, "currency": "INR", "receipt": "rcpt_gen_1"},
            )
            assert gen_order.status_code == 200
            gen_json = gen_order.json()
            assert gen_json["order_id"] == "order_test_999"
            assert gen_json["amount"] == 14900
            assert gen_json["currency"] == "INR"
            assert gen_json["key_id"] == key_id
            assert gen_json["mode"] in ("test", "live")
            assert isinstance(gen_json["payment_methods_enabled"], list)

            # Switching RAZORPAY_MODE between test and live uses matching .env credentials
            monkeypatch.setenv("RAZORPAY_MODE", "live")
            live_id, live_sec = main_mod.get_razorpay_credentials()
            assert live_id.startswith("rzp_live_") and len(live_sec) > 0
            monkeypatch.setenv("RAZORPAY_MODE", "test")
            test_id, test_sec = main_mod.get_razorpay_credentials()
            assert test_id.startswith("rzp_test_") and len(test_sec) > 0

            # Register customer for subscription & add-on Razorpay checkout
            headers, _ = await register_user(client, phone="9876500088", name="Meera Rao")
            sub_order = await client.post(
                "/api/create-order",
                headers=headers,
                json={"order_type": "subscription", "plan_type": "weekly", "category": "veg", "meal_slot": "lunch"},
            )
            assert sub_order.status_code == 200
            assert sub_order.json()["amount"] == 94900
            order_id = sub_order.json()["order_id"]

            # Invalid signature -> 400 and subscription NOT activated
            mismatch = await client.post(
                "/api/verify-payment",
                headers=headers,
                json={
                    "razorpay_order_id": order_id,
                    "razorpay_payment_id": "pay_test_111",
                    "razorpay_signature": "bad_sig",
                    "order_type": "subscription",
                    "plan_type": "weekly",
                    "category": "veg",
                    "meal_slot": "lunch",
                },
            )
            assert mismatch.status_code == 400
            active_before = await client.get("/api/subscriptions/active", headers=headers)
            assert active_before.json()["active_subscription"] is None

            # Valid HMAC-SHA256 signature activates subscription
            pay_id = "pay_test_valid_777"
            valid_sig = hmac.new(
                key_secret.encode("utf-8"),
                f"{order_id}|{pay_id}".encode("utf-8"),
                hashlib.sha256,
            ).hexdigest()
            verified = await client.post(
                "/api/verify-payment",
                headers=headers,
                json={
                    "razorpay_order_id": order_id,
                    "razorpay_payment_id": pay_id,
                    "razorpay_signature": valid_sig,
                    "order_type": "subscription",
                    "plan_type": "weekly",
                    "category": "veg",
                    "meal_slot": "lunch",
                },
            )
            assert verified.status_code == 200
            v_data = verified.json()
            assert v_data["verified"] is True
            assert v_data["subscription"]["payment_ref"] == pay_id
            assert v_data["subscription"]["payment_method"] == "Razorpay"

            # Add-on order via Razorpay (set demo clock to 09:00 AM inside window)
            clock_res = await client.post(
                "/api/admin/settings/clock",
                headers={"X-Admin-Pin": "1234"},
                json={"demo_clock_enabled": True, "demo_clock_time": "09:00"},
            )
            assert clock_res.status_code == 200
            addons_list = (await client.get("/api/addons", headers=headers)).json()["addons"]
            addon_id = addons_list[0]["id"]
            addon_order = await client.post(
                "/api/create-order",
                headers=headers,
                json={"order_type": "addon", "items": [{"addon_id": addon_id, "quantity": 2}]},
            )
            assert addon_order.status_code == 200
            assert addon_order.json()["amount"] == int(round(addons_list[0]["price"] * 2 * 100))

            addon_ord_id = addon_order.json()["order_id"]
            addon_pay_id = "pay_addon_valid_888"
            addon_sig = hmac.new(
                key_secret.encode("utf-8"),
                f"{addon_ord_id}|{addon_pay_id}".encode("utf-8"),
                hashlib.sha256,
            ).hexdigest()
            addon_verified = await client.post(
                "/api/verify-payment",
                headers=headers,
                json={
                    "razorpay_order_id": addon_ord_id,
                    "razorpay_payment_id": addon_pay_id,
                    "razorpay_signature": addon_sig,
                    "order_type": "addon",
                    "items": [{"addon_id": addon_id, "quantity": 2}],
                },
            )
            assert addon_verified.status_code == 200
            assert addon_verified.json()["order"]["payment_ref"] == addon_pay_id
            assert addon_verified.json()["order"]["payment_status"] == "paid"

            # Error handling: Razorpay auth failure -> 401, generic error -> 500
            class AuthFailClient:
                def __init__(self, auth=None):
                    class O:
                        def create(self, data):
                            raise razorpay.errors.BadRequestError("Authentication failed")
                    self.order = O()

            monkeypatch.setattr(main_mod.razorpay, "Client", AuthFailClient)
            auth_err = await client.post("/api/create-order", json={"amount": 500})
            assert auth_err.status_code == 401

            class ServerFailClient:
                def __init__(self, auth=None):
                    class O:
                        def create(self, data):
                            raise RuntimeError("Gateway timeout")
                    self.order = O()

            monkeypatch.setattr(main_mod.razorpay, "Client", ServerFailClient)
            srv_err = await client.post("/api/create-order", json={"amount": 500})
            assert srv_err.status_code == 500

    asyncio.run(run())


def test_daily_plan_10am_cutoff_and_upcoming_dates(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            headers, _ = await register_user(client, phone="9876500099", name="Kiran Reddy")
            admin_hdr = {"X-Admin-Pin": "1234"}
            today_iso = date.today().isoformat()
            tomorrow_iso = (date.today() + timedelta(days=1)).isoformat()

            # 1. Between 12:00 AM and 10:00 AM (09:15) -> Today IS allowed for Daily, Weekly & Monthly plans
            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "09:15"},
            )
            plans_am = (await client.get("/api/plans")).json()
            assert plans_am["daily_booking_window"]["can_book_today"] is True
            assert plans_am["daily_booking_window"]["min_start_date"] == today_iso

            for ptype in ("daily", "weekly", "monthly"):
                r_today_ok = await client.post(
                    "/api/subscriptions",
                    headers=headers,
                    json={"plan_type": ptype, "category": "veg", "meal_slot": "lunch", "start_date": today_iso},
                )
                assert r_today_ok.status_code == 200
                assert r_today_ok.json()["subscription"]["start_date"] == today_iso

            # 2. After 10:00 AM (13:30 / after 1 PM) -> Today MUST be blocked for Daily, Weekly & Monthly plans
            await client.post(
                "/api/admin/settings/clock",
                headers=admin_hdr,
                json={"demo_clock_enabled": True, "demo_clock_time": "13:30"},
            )
            plans_pm = (await client.get("/api/plans")).json()
            assert plans_pm["daily_booking_window"]["can_book_today"] is False
            assert plans_pm["daily_booking_window"]["min_start_date"] == tomorrow_iso

            for ptype in ("daily", "weekly", "monthly"):
                r_today_blocked = await client.post(
                    "/api/subscriptions",
                    headers=headers,
                    json={"plan_type": ptype, "category": "veg", "meal_slot": "lunch", "start_date": today_iso},
                )
                assert r_today_blocked.status_code == 400

                r_rzp_blocked = await client.post(
                    "/api/create-order",
                    headers=headers,
                    json={
                        "order_type": "subscription",
                        "plan_type": ptype,
                        "category": "veg",
                        "meal_slot": "lunch",
                        "start_date": today_iso,
                    },
                )
                assert r_rzp_blocked.status_code == 400

                # Selecting an upcoming date (tomorrow) succeeds for all plans
                r_tomorrow_ok = await client.post(
                    "/api/subscriptions",
                    headers=headers,
                    json={"plan_type": ptype, "category": "veg", "meal_slot": "lunch", "start_date": tomorrow_iso},
                )
                assert r_tomorrow_ok.status_code == 200
                assert r_tomorrow_ok.json()["subscription"]["start_date"] == tomorrow_iso

            plans_html = (await client.get("/plans")).text
            assert "getDailyBookingInfo" in plans_html
            assert "plan_start_date_inp" in plans_html

    asyncio.run(run())


def test_6km_madhapur_delivery_zone_and_open_maps(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            # 1. Service-area endpoint returns exact Madhapur kitchen & 6km rule
            area_in = (await client.get("/api/service-area", params={"lat": 17.4480, "lng": 78.3910})).json()
            assert "C9XQ+M89" in area_in["kitchen_address"]
            assert area_in["max_radius_km"] == 6.0
            assert area_in["within_zone"] is True
            assert area_in["distance_km"] < 2.0

            area_out = (await client.get("/api/service-area", params={"lat": 17.3850, "lng": 78.4867})).json()
            assert area_out["within_zone"] is False
            assert area_out["distance_km"] > 6.0
            assert "coming soon to your place" in area_out["message"].lower()

            # 2. Registration > 6km rejected with coming-soon message
            r_otp = await client.post("/api/auth/request-otp", json={"phone": "9876500111", "mode": "register"})
            assert r_otp.status_code == 200
            otp = r_otp.json()["demo_otp"]

            r_fail = await client.post(
                "/api/auth/verify-otp",
                json={
                    "name": "Far User",
                    "phone": "9876500111",
                    "address": "Charminar, Hyderabad",
                    "latitude": 17.3616,
                    "longitude": 78.4747,
                    "otp": otp,
                    "mode": "register",
                },
            )
            assert r_fail.status_code == 400
            assert "coming soon to your place" in r_fail.json()["detail"].lower()

            # 3. Registration within 6km succeeds and stores coordinates + distance
            r_ok = await client.post(
                "/api/auth/verify-otp",
                json={
                    "name": "Madhapur User",
                    "phone": "9876500111",
                    "address": "VIP Hills, Jaihind Enclave, Madhapur",
                    "latitude": 17.4520,
                    "longitude": 78.3870,
                    "otp": otp,
                    "mode": "register",
                },
            )
            assert r_ok.status_code == 200
            user_data = r_ok.json()["user"]
            assert user_data["distance_km"] is not None
            assert user_data["distance_km"] <= 6.0
            hdrs = {"Authorization": f"Bearer {r_ok.json()['token']}"}

            # 4. Profile update > 6km rejected, <= 6km succeeds
            r_upd_out = await client.put(
                "/api/users/me",
                headers=hdrs,
                json={"address": "LB Nagar, Hyderabad", "latitude": 17.3457, "longitude": 78.5522},
            )
            assert r_upd_out.status_code == 400
            assert "coming soon to your place" in r_upd_out.json()["detail"].lower()

            r_upd_in = await client.put(
                "/api/users/me",
                headers=hdrs,
                json={"address": "HITEC City, Madhapur", "latitude": 17.4435, "longitude": 78.3772},
            )
            assert r_upd_in.status_code == 200
            assert r_upd_in.json()["user"]["distance_km"] <= 6.0

            # 5. Customer Web includes Leaflet OpenStreetMap, typeahead & kitchen address
            web_html = (await client.get("/login")).text
            assert "leaflet" in web_html.lower()
            assert "openstreetmap.org" in web_html.lower()
            assert "C9XQ+M89" in web_html
            assert "openMapPicker" in web_html
            assert "debouncedMapSearch" in web_html

            # 6. Admin Address Restriction page & reset API
            admin_hdr = {"X-Admin-Pin": "1234"}
            dz_page = await client.get("/admin/delivery-zone")
            assert dz_page.status_code == 200
            assert "Address Restriction" in dz_page.text
            assert "renderDeliveryZone" in dz_page.text

            dz_get = (await client.get("/api/admin/settings/delivery-zone", headers=admin_hdr)).json()
            assert dz_get["max_radius_km"] == 6.0
            assert dz_get["restriction_enabled"] is True

            # Admin expands radius to 25 km -> LB Nagar becomes within_zone
            dz_upd = await client.put(
                "/api/admin/settings/delivery-zone",
                headers=admin_hdr,
                json={
                    "kitchen_address": dz_get["kitchen_address"],
                    "kitchen_lat": dz_get["kitchen_lat"],
                    "kitchen_lng": dz_get["kitchen_lng"],
                    "delivery_radius_km": 25.0,
                    "restriction_enabled": True,
                },
            )
            assert dz_upd.status_code == 200
            area_expanded = (await client.get("/api/service-area", params={"lat": 17.3457, "lng": 78.5522})).json()
            assert area_expanded["within_zone"] is True

            # Admin clicks Reset -> restores Madhapur 6.0 km and blocks >6km again
            dz_reset = await client.post("/api/admin/settings/delivery-zone/reset", headers=admin_hdr)
            assert dz_reset.status_code == 200
            assert dz_reset.json()["max_radius_km"] == 6.0
            assert "C9XQ+M89" in dz_reset.json()["kitchen_address"]
            area_restored = (await client.get("/api/service-area", params={"lat": 17.3457, "lng": 78.5522})).json()
            assert area_restored["within_zone"] is False

    asyncio.run(run())


def test_saved_addresses_my_plans_and_web_about_help(tmp_path: Path):
    async def run():
        async with make_client(tmp_path) as client:
            # 1. Web pages render About Three Monkeys, Help & Support, Facebook link, and My Plans
            landing_html = (await client.get("/")).text
            assert "About Three Monkeys" in landing_html
            assert "The Bachelor Flavours" in landing_html
            assert "Help &amp; Support" in landing_html
            assert "support@threemonkeys.kitchen" in landing_html
            assert "https://www.facebook.com/share/1EPpEQRgS2/" in landing_html
            assert "glass-modal" in landing_html
            assert "plan-date-grid" in landing_html

            profile_html = (await client.get("/profile")).text
            assert "My Plans (Active &amp; Taken)" in profile_html
            assert "About Three Monkeys" in profile_html
            assert "Saved Delivery Addresses" in profile_html

            # 2. Registered user gets auto-seeded Home address & can add/switch/delete saved addresses
            hdrs, _ = await register_user(client, phone="9876500112", name="Karthik")
            list_1 = (await client.get("/api/users/me/addresses", headers=hdrs)).json()["addresses"]
            assert len(list_1) == 1
            home_id = list_1[0]["id"]
            home_addr = list_1[0]["address"]
            assert list_1[0]["is_default"] == 1

            # > 6 km address blocked
            out_add = await client.post(
                "/api/users/me/addresses",
                headers=hdrs,
                json={
                    "label": "Far Away",
                    "address": "LB Nagar, Hyderabad",
                    "latitude": 17.3457,
                    "longitude": 78.5522,
                    "make_default": True,
                },
            )
            assert out_add.status_code == 400

            # Inside 6 km succeeds
            work_add = await client.post(
                "/api/users/me/addresses",
                headers=hdrs,
                json={
                    "label": "Work",
                    "address": "Cyber Towers, HITEC City, Madhapur",
                    "landmark": "Near Metro",
                    "pincode": "500081",
                    "latitude": 17.4504,
                    "longitude": 78.3812,
                    "make_default": True,
                },
            )
            assert work_add.status_code == 200
            work_body = work_add.json()
            assert len(work_body["addresses"]) == 2
            assert work_body["user"]["address"] == "Cyber Towers, HITEC City, Madhapur"
            work_id = [a["id"] for a in work_body["addresses"] if a["label"] == "Work"][0]

            # Switch back to Home
            sel_home = await client.put(f"/api/users/me/addresses/{home_id}/select", headers=hdrs)
            assert sel_home.status_code == 200
            assert sel_home.json()["user"]["address"] == home_addr

            # Remove Work address & prevent removing the last remaining address
            del_work = await client.delete(f"/api/users/me/addresses/{work_id}", headers=hdrs)
            assert del_work.status_code == 200
            assert len(del_work.json()["addresses"]) == 1

            del_last = await client.delete(f"/api/users/me/addresses/{home_id}", headers=hdrs)
            assert del_last.status_code == 400

            # 3. Subscribing twice shows both active & taken plans in history
            sub1 = await client.post(
                "/api/subscriptions",
                headers=hdrs,
                json={
                    "plan_type": "daily",
                    "category": "veg",
                    "non_veg_type": "none",
                    "meal_slot": "lunch",
                    "start_date": "2099-01-01",
                    "payment_method": "UPI",
                },
            )
            assert sub1.status_code == 200
            sub2 = await client.post(
                "/api/subscriptions",
                headers=hdrs,
                json={
                    "plan_type": "weekly",
                    "category": "gym_veg",
                    "non_veg_type": "none",
                    "meal_slot": "lunch",
                    "start_date": "2099-01-02",
                    "payment_method": "Card",
                },
            )
            assert sub2.status_code == 200
            active_res = (await client.get("/api/subscriptions/active", headers=hdrs)).json()
            assert active_res["active_subscription"]["plan_type"] == "weekly"
            assert len(active_res["history"]) == 2
            statuses = {h["plan_type"]: h["status"] for h in active_res["history"]}
            assert statuses == {"weekly": "active", "daily": "completed"}

    asyncio.run(run())
