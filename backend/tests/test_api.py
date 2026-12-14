import asyncio
from datetime import date, timedelta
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
            "preferred_non_veg": "fish",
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
                for nv in ("chicken", "fish", "eggs"):
                    res = await client.get("/api/menu/today", params={"category": cat, "non_veg_type": nv})
                    assert res.status_code == 200
                    menus = res.json()["menus"]
                    assert len(menus) == 1
                    assert menus[0]["non_veg_type"] == nv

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

            # Weekly plan CAN hold and extends end date by +1 day per held day
            r_weekly = await client.post(
                "/api/subscriptions",
                headers=headers,
                json={"plan_type": "weekly", "category": "non_veg", "non_veg_type": "eggs", "meal_slot": "lunch"},
            )
            sub = r_weekly.json()["subscription"]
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
            admin_hdr = {"X-Admin-Pin": "1234"}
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

    asyncio.run(run())
