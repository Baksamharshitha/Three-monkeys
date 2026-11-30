# Three Monkeys Cloud Kitchen

Full-stack Cloud Kitchen mobile app (**Flutter**) and backend + web Admin Console (**FastAPI + SQLite**) for **Three Monkeys**.

## Features

- **OTP Onboarding & Delivery Profile**: Login/register with **Name**, **Delivery Address** (plus landmark & pincode), and **Phone Number + OTP verification**.
- **Home Meal Type & Non-Veg Protein Selection**:
  - Choose between **Vegetarian**, **Non-Veg**, **Gym Veg** (high-protein), and **Gym Non-Veg** (macro-tracked).
  - For Non-Veg and Gym Non-Veg, choose **Chicken**, **Fresh Fish**, or **Eggs**.
  - View today's chef menu, itemized box contents, and calorie/macro breakdown.
- **Flexible Subscriptions (Daily / Weekly / Monthly)**:
  - Subscribe for **Daily (1 day)**, **Weekly (7 days)**, or **Monthly (30 days)** across **Lunch**, **Dinner**, or **Lunch + Dinner**.
  - **Hold Days & Carry-Forward**: Weekly and Monthly subscribers can hold/pause upcoming days (e.g., stop today's lunch) and automatically carry those credits forward, extending the subscription end date.
- **Subscribers-Only Add-Ons with 11:00 AM Cutoff**:
  - Add-ons are strictly hidden/locked unless the user has an active subscription.
  - Add-on booking and payment are enforced **before 11:00 AM** daily.
- **Menu Push Notifications & Admin Suite**:
  - Real-time WebSocket + Android system notifications when the kitchen publishes or updates daily menus or order delivery statuses.
  - Built-in **Mobile Admin Suite** (Profile -> Kitchen Admin Console, default PIN `1234`) and **Web Admin Console** (`/admin`).

## Quick Start

### 1. Run Backend & Web Admin Console
```powershell
python -m uvicorn backend.main:app --host 0.0.0.0 --port 8000
```
Open the Web Admin Console at `http://localhost:8000/admin` (PIN: `1234`).

### 2. Connect Android Device via USB & Run Mobile App
```powershell
adb reverse tcp:8000 tcp:8000
cd mobile_app
flutter run
```

### 3. Tests
```powershell
python -m pytest backend/tests/test_api.py -v
cd mobile_app && flutter test
```
