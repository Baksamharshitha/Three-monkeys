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
