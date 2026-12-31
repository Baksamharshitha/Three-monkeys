"""Multi-route Customer Website UI & per-page API clients for Three Monkeys Cloud Kitchen."""
import html as _html
import json as _json
import os


from backend.database import db_session
from backend.logic import get_delivery_zone_config


def render_customer_web(page_mode: str = "landing", category: str = "veg") -> str:
    allowed_modes = {"landing", "login", "menu", "detail", "plans", "addons", "profile"}
    mode_safe = page_mode if page_mode in allowed_modes else "landing"
    cat_safe = category if category in {"veg", "gym_veg", "non_veg", "gym_non_veg"} else "veg"
    rzp_script_url = _html.escape(os.getenv("RAZORPAY_CHECKOUT_SCRIPT_URL", "https://checkout.razorpay.com/v1/checkout.js").strip(), quote=True)
    with db_session() as conn:
        zone_cfg = get_delivery_zone_config(conn)
    public_env_cfg = {
        "wsPath": os.getenv("WS_NOTIFICATIONS_PATH", "/ws/notifications").strip() or "/ws/notifications",
        "supportEmail": os.getenv("BRAND_SUPPORT_EMAIL", "support@threemonkeys.kitchen").strip(),
        "instagramUrl": os.getenv("SOCIAL_INSTAGRAM_URL", "https://www.instagram.com/3monkeyscloudkitchen?cnvx=eWdqNzFvczA4M2Uw").strip(),
        "facebookUrl": os.getenv("SOCIAL_FACEBOOK_URL", "https://www.facebook.com/share/1EPpEQRgS2/").strip(),
        "youtubeUrl": os.getenv("SOCIAL_YOUTUBE_URL", "https://youtube.com").strip(),
        "razorpayMode": os.getenv("RAZORPAY_MODE", "test").strip().lower(),
        "paymentMethods": [m.strip().lower() for m in os.getenv("PAYMENT_METHODS_ENABLED", "upi,card,netbanking,wallet").split(",") if m.strip()],
        "kitchen": {
            "address": zone_cfg["kitchen_address"],
            "lat": zone_cfg["kitchen_lat"],
            "lng": zone_cfg["kitchen_lng"],
            "radiusKm": zone_cfg["max_radius_km"],
            "restrictionEnabled": zone_cfg["restriction_enabled"],
        },
    }
    html = """<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Three Monkeys • The Bachelor Flavours</title>
  <link rel="icon" href="/admin/logo.png" />
  <link rel="preconnect" href="https://fonts.googleapis.com" />
  <link href="https://fonts.googleapis.com/css2?family=Playfair+Display:wght@600;700&family=Plus+Jakarta+Sans:wght@400;500;600;700&display=swap" rel="stylesheet" />
  <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" />
  <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
  <script src="__RZP_SCRIPT_URL__"></script>
  <style>
    :root {
      --bg: #F6F8FC;
      --login-cream: #F7F2E7;
      --white: #FFFFFF;
      --border: #D5E2F4;
      --navy: #06234F;
      --royal: #0B4394;
      --bright: #1D63DC;
      --sky: #E8F0FE;
      --amber: #F59E0B;
      --orange: #EC6A23;
      --text: #091E42;
      --muted: #526585;
      --veg: #15803D;
      --veg-bg: #E8F6EE;
      --nv: #D95338;
      --nv-bg: #FDECE8;
      --shadow-sm: 0 8px 22px rgba(6, 35, 79, 0.06);
      --shadow-md: 0 18px 44px rgba(6, 35, 79, 0.13);
    }
    * { box-sizing: border-box; font-family: 'Plus Jakarta Sans', system-ui, -apple-system, sans-serif; }
    html, body { margin: 0; padding: 0; background: var(--bg); color: var(--text); min-height: 100vh; }
    a { color: inherit; text-decoration: none; }
    button { font-family: inherit; cursor: pointer; border: none; outline: none; }
    input, textarea, select { font-family: inherit; outline: none; }

    .container { width: 100%; max-width: 1180px; margin: 0 auto; padding: 0 24px; }
    .serif { font-family: 'Playfair Display', Georgia, serif; }

    /* ---------- Keyframe Animations ---------- */
    @keyframes pageEnter {
      from { opacity: 0; transform: translateY(14px); }
      to { opacity: 1; transform: translateY(0); }
    }
    @keyframes cardEnter {
      from { opacity: 0; transform: translateY(22px) scale(0.97); }
      to { opacity: 1; transform: translateY(0) scale(1); }
    }
    @keyframes detailZoomOut {
      0% { opacity: 0; transform: scale(1.26); }
      100% { opacity: 1; transform: scale(1); }
    }
    @keyframes steamRise {
      0% { opacity: 0; transform: translateY(10px) scale(0.85); }
      45% { opacity: 0.72; }
      100% { opacity: 0; transform: translateY(-24px) scale(1.18); }
    }
    @keyframes haloPulse {
      0%, 100% { box-shadow: 0 0 0 0 rgba(245, 158, 11, 0.25), 0 22px 46px rgba(6, 35, 79, 0.25); }
      50% { box-shadow: 0 0 0 14px rgba(245, 158, 11, 0.05), 0 26px 54px rgba(6, 35, 79, 0.34); }
    }
    @keyframes routeExit {
      from { opacity: 1; transform: scale(1); }
      to { opacity: 0; transform: scale(0.975); }
    }
    .anim-exit { animation: routeExit 0.18s ease forwards; }

    /* ---------- 1. Starting Landing Page (/) ---------- */
    .landing-page {
      position: relative;
      min-height: 100vh;
      width: 100%;
      background: url('/web/assets/auth_bg_thali.jpg') center center / cover no-repeat;
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      overflow: hidden;
      color: #fff;
    }
    .landing-page::before {
      content: '';
      position: absolute;
      inset: 0;
      background: linear-gradient(
        180deg,
        rgba(4, 21, 48, 0.58) 0%,
        rgba(6, 35, 79, 0.72) 48%,
        rgba(4, 21, 48, 0.93) 100%
      );
      z-index: 1;
    }
    .landing-topbar { position: relative; z-index: 3; width: 100%; padding: 22px 0; }
    .landing-brand { display: flex; align-items: center; gap: 12px; }
    .landing-brand img {
      width: 50px;
      height: 50px;
      border-radius: 14px;
      background: var(--login-cream);
      border: 1.5px solid rgba(255,255,255,0.4);
      padding: 2px;
      object-fit: contain;
      box-shadow: 0 8px 20px rgba(0,0,0,0.3);
    }
    .landing-brand-name { font-size: 18px; font-weight: 700; letter-spacing: 0.04em; color: #fff; }
    .landing-brand-tag { font-size: 12px; color: #FDE68A; font-weight: 500; }

    .landing-main {
      position: relative;
      z-index: 3;
      flex: 1;
      display: flex;
      align-items: center;
      justify-content: center;
      text-align: center;
      padding: 28px 0 44px;
    }
    .landing-hero-center { max-width: 780px; margin: 0 auto; animation: pageEnter 0.5s ease; }
    .landing-badge {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      padding: 8px 18px;
      border-radius: 999px;
      background: rgba(247, 242, 231, 0.16);
      border: 1px solid rgba(245, 158, 11, 0.55);
      color: #FDE68A;
      font-size: 13px;
      font-weight: 600;
      backdrop-filter: blur(8px);
      margin-bottom: 22px;
    }
    .landing-h1 {
      font-family: 'Playfair Display', Georgia, serif;
      margin: 0 0 12px;
      font-size: clamp(40px, 5.6vw, 66px);
      font-weight: 700;
      line-height: 1.12;
      color: #FFFFFF;
      text-shadow: 0 8px 28px rgba(0,0,0,0.45);
    }
    .landing-accent { width: 82px; height: 3.5px; background: var(--orange); border-radius: 4px; margin: 18px auto 22px; }
    .landing-desc {
      margin: 0 auto 32px;
      font-size: 17.5px;
      line-height: 1.7;
      color: rgba(255, 255, 255, 0.94);
      max-width: 660px;
      text-shadow: 0 2px 12px rgba(0,0,0,0.35);
    }
    .landing-cta-row { display: flex; align-items: center; justify-content: center; gap: 14px; flex-wrap: wrap; }
    .btn-ghost-white {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      background: rgba(255,255,255,0.16);
      color: #FFFFFF;
      border: 1.5px solid rgba(255,255,255,0.52);
      padding: 13px 26px;
      border-radius: 999px;
      font-size: 15px;
      font-weight: 600;
      backdrop-filter: blur(8px);
      transition: background 0.16s ease;
    }
    .btn-ghost-white:hover { background: rgba(255,255,255,0.26); }

    .landing-bottom-bar {
      position: relative;
      z-index: 3;
      border-top: 1px solid rgba(255,255,255,0.16);
      background: rgba(4, 19, 44, 0.68);
      backdrop-filter: blur(10px);
      padding: 15px 0;
    }
    .landing-highlights {
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 16px;
      flex-wrap: wrap;
      font-size: 13px;
      color: rgba(255,255,255,0.90);
    }

    /* ---------- 2. Separate Login / Register Page (/login) ---------- */
    .login-page {
      min-height: 100vh;
      width: 100%;
      position: relative;
      background: url('/web/assets/auth_bg_thali.jpg') center center / cover no-repeat;
      display: flex;
      flex-direction: column;
      justify-content: center;
      align-items: center;
      padding: 28px 20px;
    }
    .login-page::before {
      content: '';
      position: absolute;
      inset: 0;
      background: radial-gradient(circle at top, rgba(11, 67, 148, 0.72), rgba(6, 35, 79, 0.94));
      z-index: 1;
    }
    .login-wrap { position: relative; z-index: 2; width: 100%; max-width: 900px; animation: pageEnter 0.42s ease; }
    .login-back-link {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      color: #fff;
      font-size: 13.5px;
      font-weight: 500;
      margin-bottom: 16px;
      background: rgba(255,255,255,0.14);
      padding: 8px 16px;
      border-radius: 999px;
      border: 1px solid rgba(255,255,255,0.28);
    }
    .login-shell {
      display: grid;
      grid-template-columns: 0.95fr 1.05fr;
      background: var(--login-cream);
      border-radius: 30px;
      overflow: hidden;
      box-shadow: 0 28px 72px rgba(0, 0, 0, 0.45);
      border: 1px solid rgba(255,255,255,0.24);
    }
    .login-left {
      background: linear-gradient(155deg, #041530 0%, var(--navy) 55%, var(--royal) 100%);
      color: #fff;
      padding: 36px 30px;
      display: flex;
      flex-direction: column;
      justify-content: space-between;
    }
    .login-left-logo { background: var(--login-cream); border-radius: 22px; padding: 20px; text-align: center; }
    .login-left-logo img { width: 175px; max-width: 85%; height: auto; display: block; margin: 0 auto 6px; }
    .login-right { background: var(--login-cream); padding: 36px 34px; display: flex; flex-direction: column; justify-content: center; }
    .mode-tabs {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 6px;
      background: var(--white);
      padding: 5px;
      border-radius: 999px;
      border: 1px solid var(--border);
      margin-bottom: 20px;
    }
    .mode-tab { background: none; padding: 9px 12px; border-radius: 999px; font-size: 13.5px; font-weight: 600; color: var(--muted); }
    .mode-tab.active { background: var(--royal); color: #fff; }

    /* ---------- 3. Top Navigation Bar (Authenticated Website) ---------- */
    .navbar {
      position: sticky;
      top: 0;
      z-index: 60;
      background: rgba(255, 255, 255, 0.96);
      backdrop-filter: blur(12px);
      border-bottom: 1px solid var(--border);
    }
    .nav-inner { display: flex; align-items: center; justify-content: space-between; gap: 20px; height: 74px; }
    .brand { display: flex; align-items: center; gap: 12px; cursor: pointer; }
    .brand img {
      width: 44px;
      height: 44px;
      border-radius: 12px;
      border: 1px solid var(--border);
      background: var(--login-cream);
      object-fit: contain;
      padding: 2px;
    }
    .brand-title { font-size: 16.5px; font-weight: 700; color: var(--navy); letter-spacing: 0.02em; }
    .brand-sub { font-size: 11.5px; color: var(--bright); font-weight: 500; }

    .nav-links { display: flex; align-items: center; gap: 6px; }
    .nav-link {
      display: inline-flex;
      align-items: center;
      background: none;
      padding: 9px 16px;
      border-radius: 999px;
      font-size: 14px;
      font-weight: 500;
      color: var(--muted);
      transition: all 0.16s ease;
    }
    .nav-link:hover { background: var(--sky); color: var(--royal); }
    .nav-link.active { background: var(--royal); color: #fff; font-weight: 600; }

    .nav-actions { display: flex; align-items: center; gap: 10px; }
    .icon-btn {
      position: relative;
      width: 42px;
      height: 42px;
      border-radius: 12px;
      background: var(--bg);
      border: 1px solid var(--border);
      display: inline-flex;
      align-items: center;
      justify-content: center;
      font-size: 18px;
      color: var(--navy);
    }
    .bell-dot { position: absolute; right: 9px; top: 9px; width: 8px; height: 8px; border-radius: 50%; background: var(--orange); }
    .user-chip {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      padding: 6px 13px 6px 7px;
      border-radius: 999px;
      background: var(--sky);
      border: 1px solid var(--border);
      color: var(--navy);
      font-size: 13px;
      font-weight: 600;
    }
    .user-avatar-sm {
      width: 28px;
      height: 28px;
      border-radius: 50%;
      background: var(--royal);
      color: #fff;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      font-size: 12.5px;
      font-weight: 600;
    }
    .profile-menu-wrap { position: relative; }
    .profile-dropdown {
      position: absolute;
      right: 0;
      top: calc(100% + 10px);
      width: 230px;
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 20px;
      padding: 10px;
      box-shadow: 0 22px 48px rgba(6, 35, 79, 0.18);
      z-index: 90;
      animation: pageEnter 0.18s ease;
    }
    .profile-dd-head {
      padding: 8px 10px 10px;
      border-bottom: 1px solid var(--border);
      margin-bottom: 6px;
    }
    .profile-dd-btn {
      width: 100%;
      background: transparent;
      border-radius: 12px;
      padding: 10px 12px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      font-size: 13.5px;
      font-weight: 600;
      color: var(--navy);
      text-align: left;
      transition: background 0.15s ease, color 0.15s ease;
    }
    .profile-dd-btn:hover { background: var(--sky); color: var(--royal); }
    .profile-dd-btn.danger { color: var(--nv); margin-top: 2px; }
    .profile-dd-btn.danger:hover { background: var(--nv-bg); color: var(--nv); }

    /* Buttons & Fields */
    .btn-ember {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      background: var(--orange);
      color: #fff;
      padding: 14px 28px;
      border-radius: 999px;
      font-size: 15px;
      font-weight: 600;
      box-shadow: 0 12px 26px rgba(236, 106, 35, 0.34);
      transition: transform 0.16s ease;
    }
    .btn-ember:hover { transform: translateY(-1px); }
    .btn-royal {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      background: var(--royal);
      color: #fff;
      padding: 12px 22px;
      border-radius: 999px;
      font-size: 14px;
      font-weight: 500;
      transition: opacity 0.16s;
    }
    .btn-royal:hover { opacity: 0.94; }
    .btn-royal:disabled { opacity: 0.55; cursor: not-allowed; }
    .btn-outline-blue {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 6px;
      background: var(--white);
      color: var(--royal);
      border: 1.4px solid var(--royal);
      padding: 10px 18px;
      border-radius: 999px;
      font-size: 13.5px;
      font-weight: 600;
    }
    .btn-outline-blue:disabled { opacity: 0.5; cursor: not-allowed; }
    .field {
      width: 100%;
      background: var(--white);
      border: 1px solid var(--border);
      border-radius: 14px;
      padding: 12px 14px;
      font-size: 14px;
      color: var(--navy);
      margin-bottom: 11px;
      transition: border-color 0.15s;
    }
    .field:focus { border-color: var(--royal); }

    /* ---------- 4. Signature Editorial Home Screen (/home) ---------- */
    .home-stage { animation: pageEnter 0.42s ease; }
    .home-signature-hero {
      position: relative;
      background: radial-gradient(circle at 82% 18%, rgba(245, 158, 11, 0.16) 0%, transparent 45%),
                  linear-gradient(130deg, #041530 0%, var(--navy) 56%, var(--royal) 100%);
      color: #fff;
      padding: 36px 0 46px;
      border-bottom-left-radius: 50% 26px;
      border-bottom-right-radius: 50% 26px;
      overflow: hidden;
    }
    .home-hero-bar {
      display: flex;
      align-items: flex-end;
      justify-content: space-between;
      gap: 24px;
      flex-wrap: wrap;
    }

    .filter-strip {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 14px;
      flex-wrap: wrap;
      margin: 28px 0 22px;
    }
    .filter-pills { display: flex; gap: 8px; flex-wrap: wrap; }
    .filter-pill {
      background: var(--white);
      border: 1.4px solid var(--border);
      color: var(--muted);
      padding: 8px 18px;
      border-radius: 999px;
      font-size: 13px;
      font-weight: 600;
      transition: all 0.18s ease;
    }
    .filter-pill:hover { border-color: var(--royal); color: var(--royal); }
    .filter-pill.active { background: var(--royal); border-color: var(--royal); color: #fff; box-shadow: 0 6px 14px rgba(11, 67, 148, 0.22); }

    /* Bespoke 2x2 Signature Gallery Cards (Warm Cream Arch Cap + Elevated Plated Disc) */
    .signature-grid {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 24px;
    }
    .sig-card {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 28px;
      overflow: hidden;
      display: flex;
      flex-direction: column;
      cursor: pointer;
      box-shadow: var(--shadow-sm);
      transition: transform 0.3s cubic-bezier(0.22, 1, 0.36, 1), box-shadow 0.3s ease, border-color 0.25s ease;
      animation: cardEnter 0.45s cubic-bezier(0.22, 1, 0.36, 1) both;
    }
    .sig-card:hover {
      transform: translateY(-6px);
      border-color: var(--royal);
      box-shadow: 0 24px 48px rgba(11, 67, 148, 0.15);
    }
    .sig-card-cap {
      background: linear-gradient(135deg, var(--login-cream) 0%, #EEF4FD 100%);
      padding: 20px 24px 56px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      border-bottom: 1px solid rgba(213, 226, 244, 0.7);
    }
    .sig-index {
      font-size: 11px;
      font-weight: 700;
      letter-spacing: 0.08em;
      color: var(--royal);
    }
    .sig-plate-ring {
      width: 176px;
      height: 176px;
      margin: -88px auto 14px;
      border-radius: 50%;
      overflow: hidden;
      border: 4px solid var(--white);
      box-shadow: 0 14px 32px rgba(6, 35, 79, 0.18);
      background: var(--white);
      transition: transform 0.4s cubic-bezier(0.22, 1, 0.36, 1), box-shadow 0.3s ease;
    }
    .sig-card:hover .sig-plate-ring {
      transform: scale(1.06);
      box-shadow: 0 0 0 4px rgba(245, 158, 11, 0.45), 0 18px 36px rgba(6, 35, 79, 0.22);
    }
    .sig-plate-ring img {
      width: 100%;
      height: 100%;
      object-fit: cover;
      transform: scale(1.34);
      transition: transform 0.5s cubic-bezier(0.22, 1, 0.36, 1);
      display: block;
    }
    .sig-card:hover .sig-plate-ring img { transform: scale(1.42) rotate(3deg); }
    .sig-card-body { padding: 0 26px 24px; text-align: center; flex: 1; display: flex; flex-direction: column; }
    .sig-card-footer {
      margin-top: auto;
      padding-top: 14px;
      border-top: 1px solid var(--border);
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 12px;
    }
    .sig-explore-pill {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      background: var(--sky);
      color: var(--royal);
      padding: 9px 18px;
      border-radius: 999px;
      font-size: 13px;
      font-weight: 600;
      transition: all 0.2s ease;
    }
    .sig-card:hover .sig-explore-pill { background: var(--royal); color: #fff; }

    /* ---------- 5. Dedicated Meal Detail Page (/meal/{category}) ---------- */
    .detail-page-wrap { animation: pageEnter 0.38s ease; }
    .detail-curved-top {
      position: relative;
      background: radial-gradient(circle at 50% 85%, rgba(245, 158, 11, 0.18) 0%, transparent 55%),
                  linear-gradient(135deg, #041530 0%, var(--navy) 55%, var(--royal) 100%);
      color: #fff;
      padding: 28px 0 176px;
      border-bottom-left-radius: 50% 42px;
      border-bottom-right-radius: 50% 42px;
      overflow: hidden;
    }
    .detail-plate-stage {
      position: relative;
      width: 344px;
      height: 344px;
      margin: -172px auto 24px;
      z-index: 4;
    }
    .detail-plate-stage::before {
      content: '';
      position: absolute;
      inset: -16px;
      border-radius: 50%;
      border: 1.5px dashed rgba(245, 158, 11, 0.45);
      pointer-events: none;
    }
    .steam-wisp {
      position: absolute;
      top: -28px;
      width: 10px;
      height: 36px;
      border-radius: 999px;
      background: linear-gradient(180deg, rgba(29, 99, 220, 0), rgba(29, 99, 220, 0.38), rgba(255, 255, 255, 0));
      filter: blur(2px);
      animation: steamRise 2.4s ease-in-out infinite;
    }
    .detail-big-plate {
      width: 344px;
      height: 344px;
      border-radius: 50%;
      overflow: hidden;
      background: var(--white);
      border: 6px solid var(--white);
      animation: detailZoomOut 0.54s cubic-bezier(0.22, 1, 0.36, 1) both, haloPulse 3.2s ease-in-out infinite;
    }
    .detail-big-plate img { width: 100%; height: 100%; object-fit: cover; display: block; transition: transform 0.35s ease; }
    .detail-macro-lux {
      max-width: 780px;
      margin: 0 auto 28px;
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 14px;
    }
    .macro-pod {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 20px;
      padding: 15px 14px;
      text-align: center;
      box-shadow: var(--shadow-sm);
      transition: transform 0.2s ease, border-color 0.2s ease;
    }
    .macro-pod:hover { transform: translateY(-2px); border-color: var(--royal); }
    .macro-pod-val { font-size: 20px; font-weight: 700; color: var(--navy); margin-bottom: 2px; }
    .macro-pod-lbl { font-size: 12px; color: var(--muted); font-weight: 500; }

    .detail-bento-grid {
      max-width: 1040px;
      margin: 0 auto;
      display: grid;
      grid-template-columns: 1.18fr 0.82fr;
      gap: 24px;
      align-items: start;
    }
    .detail-includes-card {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 26px;
      overflow: hidden;
      box-shadow: var(--shadow-sm);
      margin-bottom: 18px;
    }
    .detail-card-cream-cap {
      background: linear-gradient(135deg, var(--login-cream) 0%, #EEF4FD 100%);
      padding: 18px 24px;
      border-bottom: 1px solid var(--border);
      display: flex;
      justify-content: space-between;
      align-items: center;
    }
    .detail-promise-card {
      background: linear-gradient(135deg, #06234F 0%, #0B4394 100%);
      color: #fff;
      border-radius: 24px;
      padding: 22px 24px;
      border: 1px solid rgba(245, 158, 11, 0.35);
      box-shadow: var(--shadow-sm);
    }
    .detail-cta-vault {
      background: linear-gradient(155deg, #041530 0%, var(--navy) 55%, var(--royal) 100%);
      color: #fff;
      border-radius: 26px;
      padding: 26px;
      border: 1.5px solid rgba(245, 158, 11, 0.45);
      box-shadow: var(--shadow-md);
      position: sticky;
      top: 94px;
    }
    .detail-protein-pill {
      display: inline-flex;
      align-items: center;
      gap: 7px;
      padding: 9px 18px;
      border-radius: 999px;
      font-size: 13px;
      font-weight: 600;
      border: 1.5px solid var(--border);
      background: var(--white);
      color: var(--navy);
      transition: all 0.18s ease;
    }
    .detail-protein-pill:hover { border-color: var(--royal); color: var(--royal); }
    .detail-protein-pill.active { background: var(--royal); border-color: var(--royal); color: #fff; box-shadow: 0 8px 18px rgba(11, 67, 148, 0.24); }
    .stagger-1 { animation: cardEnter 0.42s 0.06s cubic-bezier(0.22, 1, 0.36, 1) both; }
    .stagger-2 { animation: cardEnter 0.42s 0.14s cubic-bezier(0.22, 1, 0.36, 1) both; }
    .stagger-3 { animation: cardEnter 0.42s 0.22s cubic-bezier(0.22, 1, 0.36, 1) both; }

    /* Shared Inner Cards */
    .web-banner {
      background: radial-gradient(circle at 84% 20%, rgba(245, 158, 11, 0.18) 0%, transparent 44%),
                  linear-gradient(135deg, #041530 0%, var(--navy) 52%, var(--royal) 100%);
      color: #fff;
      padding: 34px 0 46px;
      border-bottom-left-radius: 50% 24px;
      border-bottom-right-radius: 50% 24px;
      margin-bottom: 28px;
    }
    .web-banner h1 { margin: 0 0 6px; font-size: 30px; font-weight: 700; }
    .web-banner p { margin: 0; font-size: 14.5px; color: rgba(255,255,255,0.84); }
    .section-title { margin: 0; font-size: 22px; font-weight: 600; color: var(--navy); }
    .section-sub { margin: 4px 0 0; font-size: 13.5px; color: var(--muted); }
    .card {
      background: var(--white);
      border: 1px solid var(--border);
      border-radius: 24px;
      padding: 22px;
      box-shadow: var(--shadow-sm);
    }
    .grid-2 { display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 20px; }
    .split-layout { display: grid; grid-template-columns: 1.25fr 0.85fr; gap: 24px; align-items: start; }
    .split-equal { display: grid; grid-template-columns: 1fr 1fr; gap: 24px; align-items: start; }

    .badge {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      padding: 4px 11px;
      border-radius: 999px;
      font-size: 11.5px;
      font-weight: 600;
    }
    .badge.veg { background: var(--veg-bg); color: var(--veg); }
    .badge.nv { background: var(--nv-bg); color: var(--nv); }
    .badge.blue { background: var(--sky); color: var(--royal); }

    .includes-cols { display: grid; grid-template-columns: 1fr 1px 1fr; gap: 18px; }
    .inc-item {
      display: flex;
      align-items: center;
      gap: 10px;
      font-size: 13.8px;
      font-weight: 500;
      padding: 7px 10px;
      border-radius: 12px;
      color: var(--text);
      transition: background 0.16s ease;
    }
    .inc-item:hover { background: var(--bg); }
    .inc-check {
      width: 22px;
      height: 22px;
      border-radius: 50%;
      background: var(--sky);
      color: var(--royal);
      display: inline-flex;
      align-items: center;
      justify-content: center;
      font-size: 11.5px;
      font-weight: 700;
      flex-shrink: 0;
    }

    /* ---------- 6. Luxury Membership Plans (/plans) ---------- */
    .active-pass-card {
      background: linear-gradient(135deg, #041530 0%, var(--navy) 58%, #104CA3 100%);
      color: #fff;
      border-radius: 24px;
      padding: 20px 24px;
      border: 1.5px solid rgba(245, 158, 11, 0.55);
      box-shadow: 0 16px 34px rgba(6, 35, 79, 0.18);
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 18px;
      flex-wrap: wrap;
      margin-bottom: 26px;
    }
    .plans-tier-grid {
      display: grid;
      grid-template-columns: repeat(3, minmax(0, 1fr));
      gap: 20px;
      margin-bottom: 28px;
    }
    .tier-card {
      position: relative;
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 26px;
      overflow: hidden;
      cursor: pointer;
      display: flex;
      flex-direction: column;
      box-shadow: var(--shadow-sm);
      transition: transform 0.24s cubic-bezier(0.22, 1, 0.36, 1), box-shadow 0.24s ease, border-color 0.2s ease;
    }
    .tier-card:hover { transform: translateY(-4px); border-color: var(--bright); box-shadow: var(--shadow-md); }
    .tier-card.selected {
      border: 2.5px solid var(--royal);
      box-shadow: 0 20px 42px rgba(11, 67, 148, 0.18);
      transform: translateY(-4px);
    }
    .tier-card-top {
      background: linear-gradient(135deg, var(--login-cream) 0%, #EEF4FD 100%);
      padding: 20px 22px 18px;
      border-bottom: 1px solid var(--border);
    }
    .tier-card.selected .tier-card-top {
      background: linear-gradient(135deg, #E8F0FE 0%, var(--login-cream) 100%);
    }
    .tier-radio-pill {
      width: 24px;
      height: 24px;
      border-radius: 50%;
      border: 2px solid var(--border);
      background: var(--white);
      display: inline-flex;
      align-items: center;
      justify-content: center;
      font-size: 13px;
      font-weight: 700;
      color: #fff;
      transition: all 0.18s ease;
    }
    .tier-card.selected .tier-radio-pill { background: var(--royal); border-color: var(--royal); }
    .tier-card-body { padding: 20px 22px 22px; flex: 1; display: flex; flex-direction: column; }
    .tier-feat { display: flex; align-items: center; gap: 8px; font-size: 13px; color: var(--muted); margin-bottom: 8px; }

    .plans-checkout-grid {
      display: grid;
      grid-template-columns: 1.15fr 0.85fr;
      gap: 24px;
      align-items: start;
    }
    .cuisine-visual-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; margin-bottom: 16px; }
    .cuisine-tile {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 18px;
      padding: 12px 14px;
      display: flex;
      align-items: center;
      gap: 12px;
      cursor: pointer;
      transition: all 0.18s ease;
    }
    .cuisine-tile:hover { border-color: var(--bright); transform: translateY(-1px); }
    .cuisine-tile.selected { border: 2px solid var(--royal); background: #F4F8FF; box-shadow: 0 8px 18px rgba(11, 67, 148, 0.1); }
    .cuisine-thumb {
      width: 48px;
      height: 48px;
      border-radius: 50%;
      overflow: hidden;
      border: 2px solid var(--border);
      flex-shrink: 0;
    }
    .cuisine-thumb img { width: 100%; height: 100%; object-fit: cover; transform: scale(1.3); display: block; }
    .checkout-vault {
      background: linear-gradient(155deg, #041530 0%, var(--navy) 55%, var(--royal) 100%);
      color: #fff;
      border-radius: 26px;
      padding: 26px;
      border: 1.5px solid rgba(245, 158, 11, 0.42);
      box-shadow: var(--shadow-md);
    }
    .vault-row {
      display: flex;
      justify-content: space-between;
      align-items: center;
      font-size: 13.5px;
      padding: 9px 0;
      border-bottom: 1px solid rgba(255, 255, 255, 0.12);
    }
    .dot { width: 8px; height: 8px; border-radius: 50%; display: inline-block; }
    .dot.veg { background: var(--veg); }
    .dot.nv { background: var(--nv); }

    /* ---------- 7. Kitchen Add-Ons (/addons) ---------- */
    .addon-card {
      background: var(--white);
      border: 1px solid var(--border);
      border-radius: 20px;
      padding: 15px;
      display: flex;
      align-items: center;
      gap: 14px;
      box-shadow: var(--shadow-sm);
    }
    .addon-thumb {
      width: 68px;
      height: 68px;
      border-radius: 16px;
      object-fit: cover;
      background: var(--sky);
      display: flex;
      align-items: center;
      justify-content: center;
      font-size: 28px;
      flex-shrink: 0;
    }
    .qty-box { display: inline-flex; align-items: center; background: var(--royal); color: #fff; border-radius: 999px; padding: 2px 6px; }
    .qty-box button { background: none; color: #fff; padding: 4px 10px; font-weight: 600; font-size: 15px; }

    .active-plan-strip {
      background: linear-gradient(135deg, var(--navy), var(--royal));
      color: #fff;
      border-radius: 20px;
      padding: 16px 20px;
      border: 1px solid rgba(245, 158, 11, 0.45);
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 16px;
      flex-wrap: wrap;
      margin-bottom: 18px;
    }

    /* ---------- 8. Executive Customer Profile Atelier (/profile) ---------- */
    .profile-atelier-wrap { padding: 30px 0 54px; animation: pageEnter 0.35s ease; }
    .profile-atelier-layout {
      display: grid;
      grid-template-columns: 350px 1fr;
      gap: 26px;
      align-items: start;
    }
    .profile-id-rail {
      background: radial-gradient(circle at 85% 12%, rgba(245, 158, 11, 0.22) 0%, transparent 45%),
                  linear-gradient(160deg, #041530 0%, var(--navy) 56%, var(--royal) 100%);
      color: #fff;
      border-radius: 28px;
      padding: 28px 24px;
      border: 1.5px solid rgba(245, 158, 11, 0.42);
      box-shadow: var(--shadow-md);
      position: sticky;
      top: 94px;
    }
    .profile-avatar-ring {
      width: 92px;
      height: 92px;
      border-radius: 50%;
      padding: 3.5px;
      background: linear-gradient(135deg, var(--amber), var(--orange));
      box-shadow: 0 14px 30px rgba(0, 0, 0, 0.32);
      margin: 0 auto 14px;
    }
    .profile-avatar-inner {
      width: 100%;
      height: 100%;
      border-radius: 50%;
      background: var(--login-cream);
      color: var(--navy);
      display: flex;
      align-items: center;
      justify-content: center;
      font-family: 'Playfair Display', Georgia, serif;
      font-size: 36px;
      font-weight: 700;
    }
    .profile-rail-metrics {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 8px;
      margin: 20px 0;
    }
    .rail-metric-box {
      background: rgba(255, 255, 255, 0.10);
      border: 1px solid rgba(255, 255, 255, 0.16);
      border-radius: 16px;
      padding: 12px 6px;
      text-align: center;
    }
    .rail-metric-val { font-size: 20px; font-weight: 700; color: #FDE68A; }
    .rail-metric-lbl { font-size: 11px; color: rgba(255, 255, 255, 0.78); margin-top: 2px; }
    .rail-active-box {
      background: rgba(247, 242, 231, 0.10);
      border: 1px solid rgba(245, 158, 11, 0.38);
      border-radius: 18px;
      padding: 14px 16px;
      margin-bottom: 18px;
    }
    .rail-link-btn {
      width: 100%;
      background: rgba(255, 255, 255, 0.08);
      border: 1px solid rgba(255, 255, 255, 0.14);
      color: #fff;
      border-radius: 13px;
      padding: 10px 14px;
      font-size: 13px;
      font-weight: 500;
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 8px;
      transition: background 0.16s ease;
    }
    .rail-link-btn:hover { background: rgba(255, 255, 255, 0.16); }

    .hold-concierge-card {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 26px;
      overflow: hidden;
      box-shadow: var(--shadow-sm);
    }
    .hold-today-box {
      background: linear-gradient(135deg, #06234F 0%, #0B4394 100%);
      color: #fff;
      border-radius: 20px;
      padding: 18px 20px;
      margin-bottom: 16px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 14px;
      flex-wrap: wrap;
    }
    .hold-day-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 12px 14px;
      border-radius: 16px;
      border: 1.5px solid var(--border);
      background: var(--bg);
      margin-bottom: 10px;
      transition: border-color 0.16s ease, background 0.16s ease;
    }
    .hold-day-row.held { border-color: var(--royal); background: var(--sky); }
    .cal-badge {
      width: 46px;
      height: 48px;
      border-radius: 12px;
      background: var(--white);
      border: 1px solid var(--border);
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      flex-shrink: 0;
    }
    .field-lbl { display: block; font-size: 12px; font-weight: 600; color: var(--muted); margin-bottom: 5px; }
    .profile-action-tile {
      width: 100%;
      background: var(--bg);
      border: 1px solid var(--border);
      border-radius: 14px;
      padding: 11px 14px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      font-size: 13.5px;
      font-weight: 600;
      color: var(--navy);
      margin-bottom: 9px;
      transition: background 0.15s ease, border-color 0.15s ease;
    }
    .profile-action-tile:hover { background: var(--sky); border-color: var(--royal); }

    /* ---------- Scrollable Legal Footer ---------- */
    .site-footer {
      background: #041530;
      color: rgba(255, 255, 255, 0.86);
      border-top: 1px solid rgba(255, 255, 255, 0.12);
      padding: 52px 0 28px;
      margin-top: 32px;
    }
    .site-footer-grid { display: grid; grid-template-columns: 1.05fr 1fr 1fr 0.85fr; gap: 26px; margin-bottom: 34px; }
    @media (max-width: 1120px) {
      .site-footer-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
    }
    .site-footer h3 { margin: 0 0 12px; font-size: 16px; font-weight: 600; color: #FDE68A; }
    .site-footer p, .site-footer li { font-size: 13px; line-height: 1.65; color: rgba(255, 255, 255, 0.78); margin: 0 0 8px; }
    .site-footer ul { margin: 0; padding-left: 16px; }
    .follow-links { display: flex; flex-direction: column; gap: 9px; margin-top: 8px; }
    .follow-pill {
      display: inline-flex;
      align-items: center;
      gap: 9px;
      padding: 9px 14px;
      border-radius: 12px;
      background: rgba(255, 255, 255, 0.08);
      border: 1px solid rgba(255, 255, 255, 0.16);
      color: #fff;
      font-size: 13px;
      font-weight: 500;
      transition: background 0.16s;
    }
    .follow-pill:hover { background: rgba(255, 255, 255, 0.16); }
    .copyright-bar {
      border-top: 1px solid rgba(255, 255, 255, 0.14);
      padding-top: 20px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      flex-wrap: wrap;
      gap: 12px;
      font-size: 13px;
      color: rgba(255, 255, 255, 0.74);
    }

    /* Modals & Toast */
    .modal-backdrop {
      position: fixed;
      inset: 0;
      background: rgba(6, 35, 79, 0.5);
      display: none;
      align-items: center;
      justify-content: center;
      padding: 20px;
      z-index: 100;
    }
    .modal-backdrop.open { display: flex; }
    .modal-dialog {
      width: 100%;
      max-width: 470px;
      max-height: 90vh;
      overflow-y: auto;
      background: var(--white);
      border-radius: 24px;
      padding: 24px;
      box-shadow: 0 28px 64px rgba(4, 18, 44, 0.36);
      position: relative;
    }
    .modal-dialog.glass-modal {
      background: linear-gradient(155deg, rgba(255, 255, 255, 0.88) 0%, rgba(235, 243, 255, 0.80) 100%);
      backdrop-filter: blur(26px) saturate(185%);
      -webkit-backdrop-filter: blur(26px) saturate(185%);
      border: 1.5px solid rgba(255, 255, 255, 0.94);
      color: var(--navy);
      box-shadow: 0 28px 72px rgba(6, 35, 79, 0.24), inset 0 1px 0 rgba(255, 255, 255, 0.9);
    }
    .modal-dialog.glass-modal .modal-close {
      background: rgba(6, 35, 79, 0.08);
      color: var(--navy);
      border: 1px solid rgba(6, 35, 79, 0.14);
    }
    .glass-notif-card {
      background: linear-gradient(145deg, rgba(255, 255, 255, 0.85), rgba(255, 255, 255, 0.62));
      border: 1.2px solid rgba(255, 255, 255, 0.96);
      border-radius: 20px;
      padding: 15px 16px;
      margin-bottom: 12px;
      backdrop-filter: blur(14px);
      -webkit-backdrop-filter: blur(14px);
      box-shadow: 0 8px 22px rgba(6, 35, 79, 0.07);
    }
    .plan-date-grid {
      display: grid;
      grid-template-columns: repeat(3, minmax(0, 1fr));
      gap: 10px;
      margin-bottom: 12px;
    }
    .plan-date-card {
      display: flex;
      flex-direction: column;
      align-items: flex-start;
      gap: 3px;
      padding: 11px 13px;
      border-radius: 15px;
      border: 1.5px solid var(--border);
      background: var(--white);
      color: var(--navy);
      text-align: left;
      transition: all 0.16s ease;
    }
    .plan-date-card.active {
      background: linear-gradient(135deg, var(--navy) 0%, var(--royal) 100%);
      border-color: var(--royal);
      color: #fff;
      box-shadow: 0 10px 20px rgba(11, 67, 148, 0.22);
    }
    .plan-date-card:disabled {
      background: #F1F5F9;
      border-color: #E2E8F0;
      color: #94A3B8;
      cursor: not-allowed;
    }
    .modal-close {
      position: absolute;
      right: 16px;
      top: 16px;
      width: 34px;
      height: 34px;
      border-radius: 50%;
      background: rgba(6, 35, 79, 0.08);
      color: var(--navy);
      font-size: 16px;
      font-weight: 600;
    }
    .otp-chip {
      background: var(--sky);
      border: 1px solid var(--border);
      color: var(--royal);
      font-weight: 600;
      font-size: 12.5px;
      text-align: center;
      padding: 8px 12px;
      border-radius: 12px;
      margin-bottom: 10px;
    }
    .auth-err {
      background: var(--nv-bg);
      color: var(--nv);
      border: 1px solid rgba(217, 83, 56, 0.3);
      padding: 10px 12px;
      border-radius: 12px;
      font-size: 12.5px;
      font-weight: 500;
      text-align: center;
      margin-bottom: 12px;
    }
    .toast {
      position: fixed;
      top: 20px;
      right: 20px;
      background: var(--navy);
      color: #fff;
      padding: 12px 20px;
      border-radius: 14px;
      font-size: 13.5px;
      font-weight: 500;
      box-shadow: var(--shadow-md);
      z-index: 150;
      display: none;
    }
    .modal-dialog.map-modal-wide { max-width: 760px; }
    .map-search-row { display: flex; gap: 8px; margin-bottom: 10px; flex-wrap: wrap; }
    .map-search-row .field { margin-bottom: 0; flex: 1; min-width: 210px; }
    .osm-map-canvas {
      width: 100%;
      height: 330px;
      border-radius: 18px;
      border: 1px solid var(--border);
      overflow: hidden;
      background: #E8F0FE;
    }
    .map-suggest-list {
      max-height: 148px;
      overflow-y: auto;
      border: 1px solid var(--border);
      border-radius: 14px;
      margin-bottom: 10px;
      background: var(--white);
    }
    .map-suggest-item {
      width: 100%;
      text-align: left;
      padding: 10px 12px;
      background: transparent;
      border-bottom: 1px solid var(--border);
      font-size: 12.5px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 10px;
    }
    .map-suggest-item:last-child { border-bottom: none; }
    .map-suggest-item:hover { background: var(--sky); }
    .zone-banner-ok {
      background: var(--veg-bg);
      color: var(--veg);
      border: 1px solid rgba(21, 128, 61, 0.25);
      border-radius: 14px;
      padding: 11px 14px;
      font-size: 13px;
      font-weight: 600;
      margin-top: 12px;
    }
    .zone-banner-warn {
      background: var(--nv-bg);
      color: var(--nv);
      border: 1px solid rgba(217, 83, 56, 0.35);
      border-radius: 14px;
      padding: 12px 14px;
      font-size: 13px;
      font-weight: 600;
      margin-top: 12px;
      line-height: 1.45;
    }
    .map-pick-btn {
      width: 100%;
      margin-bottom: 10px;
      padding: 10px 14px;
      border-radius: 14px;
      background: var(--sky);
      color: var(--royal);
      border: 1px dashed var(--royal);
      font-size: 13px;
      font-weight: 600;
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
    }
    .map-pick-btn:hover { background: #dbe8fd; }

    @media (max-width: 960px) {
      .site-footer-grid, .login-shell, .split-layout, .split-equal, .detail-bento-grid, .plans-tier-grid, .plans-checkout-grid, .profile-atelier-layout { grid-template-columns: 1fr; }
      .signature-grid { grid-template-columns: 1fr; }
      .detail-cta-vault, .profile-id-rail { position: static; }
    }
    @media (max-width: 640px) {
      .grid-2, .detail-macro-lux, .cuisine-visual-grid, .includes-cols { grid-template-columns: 1fr; }
      .detail-curved-top { padding: 24px 0 130px; }
      .detail-plate-stage, .detail-big-plate { width: 256px; height: 256px; }
      .detail-plate-stage { margin: -128px auto 18px; }
      .nav-links { display: none; }
      .mobile-subnav { display: flex !important; }
    }
    .mobile-subnav { display: none; gap: 6px; padding: 8px 16px; border-top: 1px solid var(--border); background: var(--white); overflow-x: auto; }
  </style>
</head>
<body>
  <div id="toast" class="toast"></div>
  <div id="root"></div>

  <div id="modal_backdrop" class="modal-backdrop" onclick="if(event.target===this) closeModal()">
    <div id="modal_dialog" class="modal-dialog"></div>
  </div>

<script>
const SERVER_PAGE_MODE = '__PAGE_MODE__';
const SERVER_CATEGORY = '__CATEGORY__';
const PUBLIC_ENV_CONFIG = __PUBLIC_ENV_CONFIG__;

const DISHES = [
  { key: 'veg', num: '01 / HERITAGE THALI', title: 'Pure Veg Daily', tag: 'PURE VEG', sub: 'Traditional homestyle south Indian thali', img: '/web/assets/veg_thali.jpg', nv: false },
  { key: 'gym_veg', num: '02 / PLANT PROTEIN', title: 'Gym Veg Bowl', tag: 'GYM VEG', sub: '52g protein grilled paneer & quinoa', img: '/web/assets/gym_veg.jpg', nv: false },
  { key: 'non_veg', num: '03 / ROYAL NON-VEG', title: 'Non-Veg Daily', tag: 'NON-VEG', sub: 'Chicken or Eggs traditional meal', img: '/web/assets/non_veg_thali.jpg', nv: true },
  { key: 'gym_non_veg', num: '04 / LEAN MACRO BOX', title: 'Gym Non-Veg', tag: 'GYM PRO', sub: '55g+ lean grilled protein macro box', img: '/web/assets/gym_non_veg.jpg', nv: true },
];

const CAT_LABEL = { veg: 'Pure Veg', non_veg: 'Non-Veg', gym_veg: 'Gym Veg', gym_non_veg: 'Gym Non-Veg' };
const NV_LABEL = { chicken: 'Chicken', fish: 'Fresh Fish', eggs: 'Farm Eggs', none: '' };

function resolveRouteFromLocation() {
  const path = window.location.pathname;
  const params = new URLSearchParams(window.location.search);
  const qCat = params.get('cat');
  const qNv = params.get('nv');
  if (path === '/login' || path === '/register') {
    const m = params.get('mode');
    return { mode: 'login', cat: SERVER_CATEGORY, nv: 'chicken', authMode: (m === 'login' || m === 'register') ? m : (path === '/login' ? 'login' : 'register') };
  }
  if (path.startsWith('/meal')) {
    const seg = path.split('/')[2] || qCat || SERVER_CATEGORY;
    const cat = ['veg', 'gym_veg', 'non_veg', 'gym_non_veg'].includes(seg) ? seg : 'veg';
    return { mode: 'detail', cat, nv: qNv || 'chicken', authMode: 'register' };
  }
  if (path === '/plans') return { mode: 'plans', cat: qCat || 'veg', nv: qNv || 'chicken', authMode: 'register' };
  if (path === '/addons') return { mode: 'addons', cat: 'veg', nv: 'chicken', authMode: 'register' };
  if (path === '/profile') return { mode: 'profile', cat: 'veg', nv: 'chicken', authMode: 'register' };
  if (path === '/home' || path === '/menu') return { mode: 'menu', cat: 'veg', nv: 'chicken', authMode: 'register' };
  return { mode: SERVER_PAGE_MODE, cat: qCat || SERVER_CATEGORY, nv: qNv || 'chicken', authMode: 'register' };
}

const _initRoute = resolveRouteFromLocation();

const state = {
  token: localStorage.getItem('tm_cust_token') || '',
  user: null,
  savedAddresses: [],
  addrLabel: 'Home',
  activeSub: null,
  history: [],
  menus: [],
  detailData: null, // Loaded from GET /api/menu/item/{category}
  pricing: {
    veg: { daily: 149, weekly: 949, monthly: 3499 },
    non_veg: { daily: 189, weekly: 1199, monthly: 4499 },
    gym_veg: { daily: 199, weekly: 1249, monthly: 4699 },
    gym_non_veg: { daily: 229, weekly: 1449, monthly: 5499 },
  },
  addonsData: { has_active_subscription: false, can_order_addons: false, window: { seconds_remaining: 0 }, addons: [] },
  notifications: [],
  unreadNotifs: 0,
  cart: {},
  page: _initRoute.mode, // landing | login | menu | detail | plans | addons | profile
  menuFilter: 'all',
  profileMenuOpen: false,
  selectedCat: _initRoute.cat,
  selectedNv: _initRoute.nv,
  selectedPlan: null, // No plan pre-selected
  planCat: _initRoute.cat || 'veg',
  planNv: _initRoute.nv || 'chicken',
  planStartDate: '',
  dailyBookingWindow: null,
  payMethod: 'UPI',
  addonPayMethod: 'UPI',
  payBusy: false,
  authMode: _initRoute.authMode,
  authPhone: '',
  authName: '',
  authAddr: '',
  authLand: '',
  authPin: '',
  authLat: null,
  authLng: null,
  authDistKm: null,
  profileLat: null,
  profileLng: null,
  profileDistKm: null,
  authOtp: '',
  authDemoOtp: '',
  authErr: '',
  authBusy: false,
};

let countdownInterval = null;
let wsConn = null;

function esc(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, m => ({ '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;' }[m]));
}

function showToast(msg, isErr = false) {
  const el = document.getElementById('toast');
  el.textContent = msg;
  el.style.background = isErr ? '#D95338' : '#06234F';
  el.style.display = 'block';
  clearTimeout(showToast._t);
  showToast._t = setTimeout(() => { el.style.display = 'none'; }, 3200);
}

async function api(path, opts = {}) {
  const headers = Object.assign({ 'Content-Type': 'application/json' }, opts.headers || {});
  if (state.token) headers['Authorization'] = 'Bearer ' + state.token;
  const res = await fetch(path, Object.assign({}, opts, { headers }));
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const err = new Error(data.detail || ('Request failed (' + res.status + ')'));
    err.status = res.status;
    throw err;
  }
  return data;
}

function dishImg(cat, nv) {
  if (cat === 'veg') return '/web/assets/veg_thali.jpg';
  if (cat === 'gym_veg') return '/web/assets/gym_veg.jpg';
  if (nv === 'fish') return '/web/assets/non_veg_fish.jpg';
  if (nv === 'eggs') return '/web/assets/non_veg_eggs.jpg';
  return cat === 'gym_non_veg' ? '/web/assets/gym_non_veg.jpg' : '/web/assets/non_veg_thali.jpg';
}

function openModal(html, wide = false, glass = false) {
  const dlg = document.getElementById('modal_dialog');
  dlg.classList.toggle('map-modal-wide', Boolean(wide));
  dlg.classList.toggle('glass-modal', Boolean(glass));
  dlg.innerHTML = `<button class="modal-close" onclick="closeModal()">✕</button>` + html;
  document.getElementById('modal_backdrop').classList.add('open');
}
function closeModal() {
  const dlg = document.getElementById('modal_dialog');
  dlg.classList.remove('map-modal-wide');
  dlg.classList.remove('glass-modal');
  document.getElementById('modal_backdrop').classList.remove('open');
}

const KITCHEN_CFG = (PUBLIC_ENV_CONFIG && PUBLIC_ENV_CONFIG.kitchen) || {
  address: 'C9XQ+M89, Jai Hind Gandhi Rd, VIP Hills, Jaihind Enclave, Madhapur, Hyderabad, Telangana 500081',
  lat: 17.454162,
  lng: 78.388359,
  radiusKm: 6.0,
};

function calcDistanceKm(lat1, lon1, lat2, lon2) {
  const R = 6371;
  const toRad = d => d * Math.PI / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a = Math.sin(dLat / 2) ** 2 + Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLon / 2) ** 2;
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

const _mapPicker = {
  target: 'profile',
  map: null,
  marker: null,
  lat: KITCHEN_CFG.lat,
  lng: KITCHEN_CFG.lng,
  address: '',
  landmark: '',
  pincode: '',
  distanceKm: 0,
  withinZone: true,
  message: '',
  results: [],
};

function _updateMapPickerUI() {
  const box = document.getElementById('map_zone_feedback');
  const btn = document.getElementById('map_confirm_btn');
  const addrPrev = document.getElementById('map_selected_addr');
  if (addrPrev) addrPrev.textContent = _mapPicker.address || 'Tap anywhere on Map to select your delivery point';
  if (box) {
    box.className = _mapPicker.withinZone ? 'zone-banner-ok' : 'zone-banner-warn';
    box.innerHTML = _mapPicker.withinZone
      ? `✓ Within ${KITCHEN_CFG.radiusKm} km delivery zone (${_mapPicker.distanceKm.toFixed(2)} km from Madhapur kitchen)`
      : `🚫 <b>We're coming soon to your place!</b> Currently we deliver only within ${KITCHEN_CFG.radiusKm} km of our Madhapur kitchen (selected location is <b>${_mapPicker.distanceKm.toFixed(2)} km</b> away).`;
  }
  if (btn) {
    btn.disabled = !_mapPicker.withinZone;
    btn.textContent = _mapPicker.withinZone
      ? 'Confirm Delivery Location (' + _mapPicker.distanceKm.toFixed(2) + ' km)'
      : 'Coming Soon to Your Place (> 6 km)';
  }
}

async function _selectMapPoint(lat, lng, preset) {
  _mapPicker.lat = Number(lat);
  _mapPicker.lng = Number(lng);
  _mapPicker.distanceKm = calcDistanceKm(KITCHEN_CFG.lat, KITCHEN_CFG.lng, _mapPicker.lat, _mapPicker.lng);
  _mapPicker.withinZone = _mapPicker.distanceKm <= KITCHEN_CFG.radiusKm;
  if (_mapPicker.marker) _mapPicker.marker.setLatLng([_mapPicker.lat, _mapPicker.lng]);
  if (_mapPicker.map) _mapPicker.map.panTo([_mapPicker.lat, _mapPicker.lng]);
  if (preset && preset.address) {
    _mapPicker.address = preset.address;
    _mapPicker.landmark = preset.landmark || '';
    _mapPicker.pincode = preset.pincode || '';
    _updateMapPickerUI();
    return;
  }
  _mapPicker.address = 'Resolving street address...';
  _updateMapPickerUI();
  try {
    const rev = await api('/api/maps/reverse?lat=' + encodeURIComponent(_mapPicker.lat) + '&lng=' + encodeURIComponent(_mapPicker.lng));
    _mapPicker.address = rev.address || _mapPicker.address;
    _mapPicker.landmark = rev.landmark || '';
    _mapPicker.pincode = rev.pincode || '';
    if (typeof rev.distance_km === 'number') _mapPicker.distanceKm = rev.distance_km;
    if (typeof rev.within_zone === 'boolean') _mapPicker.withinZone = rev.within_zone;
  } catch (_) {
    _mapPicker.address = `Pinned Location (${_mapPicker.lat.toFixed(5)}, ${_mapPicker.lng.toFixed(5)})`;
  }
  _updateMapPickerUI();
}

let _mapSearchTimer = null;
function debouncedMapSearch(raw) {
  clearTimeout(_mapSearchTimer);
  const q = (raw || '').trim();
  const listEl = document.getElementById('map_suggest_list');
  if (q.length < 2) {
    if (listEl) listEl.style.display = 'none';
    return;
  }
  _mapSearchTimer = setTimeout(() => searchMapPlaces(true), 300);
}

async function searchMapPlaces(silent = false) {
  const inp = document.getElementById('map_search_inp');
  const q = (inp ? inp.value : '').trim();
  const listEl = document.getElementById('map_suggest_list');
  if (q.length < 2) {
    if (!silent) showToast('Enter at least 2 characters to search Map.', true);
    if (listEl) listEl.style.display = 'none';
    return;
  }
  if (listEl) {
    listEl.style.display = 'block';
    listEl.innerHTML = '<div style="padding:10px 12px;font-size:12.5px;color:var(--muted)">Searching Map...</div>';
  }
  try {
    const res = await api('/api/maps/search?q=' + encodeURIComponent(q));
    _mapPicker.results = res.results || [];
    if (!listEl) return;
    if (!_mapPicker.results.length) {
      listEl.innerHTML = '<div style="padding:10px 12px;font-size:12.5px;color:var(--muted)">No matching places found. Tap directly on the map below.</div>';
      return;
    }
    listEl.innerHTML = _mapPicker.results.map((r, idx) => `
      <button type="button" class="map-suggest-item" onclick="pickSearchSuggestion(${idx})">
        <span style="flex:1;color:var(--navy);font-weight:500">${esc(r.display_name)}</span>
        <span class="badge ${r.within_zone ? 'blue' : ''}" style="${r.within_zone ? '' : 'background:var(--nv-bg);color:var(--nv)'}">
          ${r.within_zone ? r.distance_km + ' km' : r.distance_km + ' km • Coming Soon'}
        </span>
      </button>
    `).join('');
  } catch (e) {
    if (listEl) listEl.innerHTML = '<div style="padding:10px 12px;font-size:12.5px;color:var(--nv)">Search unavailable. Tap directly on the map.</div>';
  }
}

function pickSearchSuggestion(idx) {
  const item = _mapPicker.results[idx];
  if (!item) return;
  const listEl = document.getElementById('map_suggest_list');
  if (listEl) listEl.style.display = 'none';
  if (_mapPicker.map) _mapPicker.map.setView([item.latitude, item.longitude], 15);
  _selectMapPoint(item.latitude, item.longitude, item);
}

function useBrowserGpsOnMap() {
  if (!navigator.geolocation) { showToast('Geolocation is not supported by your browser.', true); return; }
  navigator.geolocation.getCurrentPosition(
    (pos) => {
      const lat = pos.coords.latitude;
      const lng = pos.coords.longitude;
      if (_mapPicker.map) _mapPicker.map.setView([lat, lng], 15);
      _selectMapPoint(lat, lng);
    },
    () => showToast('Unable to read GPS location. Please search or tap on the map.', true),
    { enableHighAccuracy: true, timeout: 8000 }
  );
}

function confirmMapSelection() {
  if (!_mapPicker.withinZone) {
    showToast("We're coming soon to your place! Please choose an address within 6 km.", true);
    return;
  }
  if (_mapPicker.target === 'auth') {
    state.authAddr = _mapPicker.address;
    state.authLand = _mapPicker.landmark;
    state.authPin = _mapPicker.pincode;
    state.authLat = _mapPicker.lat;
    state.authLng = _mapPicker.lng;
    state.authDistKm = _mapPicker.distanceKm;
    state.authErr = '';
    closeModal();
    render();
    showToast('Delivery location pinned (' + _mapPicker.distanceKm.toFixed(2) + ' km from Madhapur)');
  } else {
    state.profileLat = _mapPicker.lat;
    state.profileLng = _mapPicker.lng;
    state.profileDistKm = _mapPicker.distanceKm;
    const addrEl = document.getElementById('p_addr');
    const landEl = document.getElementById('p_land');
    const pinEl = document.getElementById('p_pin');
    const pillEl = document.getElementById('profile_zone_pill');
    if (addrEl) addrEl.value = _mapPicker.address;
    if (landEl && _mapPicker.landmark) landEl.value = _mapPicker.landmark;
    if (pinEl && _mapPicker.pincode) pinEl.value = _mapPicker.pincode;
    if (pillEl) {
      pillEl.className = 'zone-banner-ok';
      pillEl.innerHTML = `✓ Verified within ${KITCHEN_CFG.radiusKm} km zone (${_mapPicker.distanceKm.toFixed(2)} km from Madhapur kitchen)`;
    }
    closeModal();
    showToast('Location selected! Click "Save Address & Preferences" to update.');
  }
}

function openMapPicker(target) {
  _mapPicker.target = target;
  const initLat = target === 'auth'
    ? (state.authLat ?? KITCHEN_CFG.lat)
    : (state.profileLat ?? (state.user && state.user.latitude) ?? KITCHEN_CFG.lat);
  const initLng = target === 'auth'
    ? (state.authLng ?? KITCHEN_CFG.lng)
    : (state.profileLng ?? (state.user && state.user.longitude) ?? KITCHEN_CFG.lng);
  _mapPicker.lat = Number(initLat);
  _mapPicker.lng = Number(initLng);
  _mapPicker.address = target === 'auth'
    ? (state.authAddr || KITCHEN_CFG.address)
    : ((document.getElementById('p_addr')?.value || (state.user && state.user.address)) || KITCHEN_CFG.address);

  openModal(`
    <h3 style="margin:0 0 4px;color:var(--navy);font-weight:700">Select Delivery Location (Map)</h3>
    <p style="margin:0 0 12px;font-size:12.5px;color:var(--muted)">
      Kitchen: <b>${esc(KITCHEN_CFG.address)}</b> • Delivery within <b>${KITCHEN_CFG.radiusKm} km radius</b> only.
    </p>
    <div class="map-search-row">
      <input id="map_search_inp" class="field" autocomplete="off" placeholder="Type area, street or landmark in Hyderabad..." oninput="debouncedMapSearch(this.value)" onkeydown="if(event.key==='Enter'){event.preventDefault();searchMapPlaces();}" />
      <button type="button" class="btn-royal" style="padding:10px 16px;font-size:13px" onclick="searchMapPlaces()">Search</button>
      <button type="button" class="btn-outline-blue" style="padding:10px 14px;font-size:12.5px;border-radius:12px" onclick="useBrowserGpsOnMap()">📍 My GPS</button>
    </div>
    <div id="map_suggest_list" class="map-suggest-list" style="display:none"></div>
    <div id="osm_map_canvas" class="osm-map-canvas"></div>
    <div style="margin-top:10px;font-size:12.5px;color:var(--navy)">
      <b>Selected Pin:</b> <span id="map_selected_addr">${esc(_mapPicker.address)}</span>
    </div>
    <div id="map_zone_feedback" class="zone-banner-ok"></div>
    <div style="display:flex;gap:10px;margin-top:14px;justify-content:flex-end;flex-wrap:wrap">
      <button type="button" class="btn-outline-blue" style="border-radius:999px;padding:10px 18px" onclick="closeModal()">Cancel</button>
      <button type="button" id="map_confirm_btn" class="btn-royal" style="padding:10px 20px" onclick="confirmMapSelection()">Confirm Delivery Location</button>
    </div>
  `, true);

  setTimeout(() => {
    const el = document.getElementById('osm_map_canvas');
    if (!el || typeof window.L === 'undefined') {
      if (el) el.innerHTML = '<div style="padding:24px;text-align:center;color:var(--muted)">Map library loading failed. Please check internet connection.</div>';
      return;
    }
    const map = L.map('osm_map_canvas').setView([_mapPicker.lat, _mapPicker.lng], 13);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
      attribution: '&copy; OpenStreetMap contributors',
    }).addTo(map);
    L.circle([KITCHEN_CFG.lat, KITCHEN_CFG.lng], {
      radius: KITCHEN_CFG.radiusKm * 1000,
      color: '#0B4394',
      fillColor: '#1D63DC',
      fillOpacity: 0.10,
      weight: 2,
    }).addTo(map);
    L.circleMarker([KITCHEN_CFG.lat, KITCHEN_CFG.lng], {
      radius: 8,
      color: '#FFFFFF',
      weight: 2,
      fillColor: '#EC6A23',
      fillOpacity: 1,
    }).addTo(map).bindPopup('<b>Three Monkeys Cloud Kitchen</b><br/>Madhapur (6 km hub)');

    const marker = L.marker([_mapPicker.lat, _mapPicker.lng], { draggable: true }).addTo(map);
    marker.on('dragend', () => {
      const p = marker.getLatLng();
      _selectMapPoint(p.lat, p.lng);
    });
    map.on('click', (ev) => {
      _selectMapPoint(ev.latlng.lat, ev.latlng.lng);
    });
    _mapPicker.map = map;
    _mapPicker.marker = marker;
    _selectMapPoint(_mapPicker.lat, _mapPicker.lng, {
      address: _mapPicker.address,
      landmark: target === 'auth' ? state.authLand : (state.user && state.user.landmark) || '',
      pincode: target === 'auth' ? state.authPin : (state.user && state.user.pincode) || '',
    });
  }, 60);
}

function fmtSec(sec) {
  const h = Math.floor(sec / 3600);
  const m = Math.floor((sec % 3600) / 60);
  const s = sec % 60;
  return String(h).padStart(2,'0') + 'h ' + String(m).padStart(2,'0') + 'm ' + String(s).padStart(2,'0') + 's';
}

function startTimers() {
  clearInterval(countdownInterval);
  countdownInterval = setInterval(() => {
    const w = state.addonsData && state.addonsData.window;
    if (w && w.is_before_cutoff && w.seconds_remaining > 0) {
      w.seconds_remaining -= 1;
      const el = document.getElementById('addon_countdown');
      if (el) el.textContent = 'Closes in: ' + fmtSec(w.seconds_remaining);
    }
  }, 1000);
}

function connectWs() {
  try {
    if (wsConn) wsConn.close();
    const proto = location.protocol === 'https:' ? 'wss:' : 'ws:';
    const wsPath = (PUBLIC_ENV_CONFIG && PUBLIC_ENV_CONFIG.wsPath) || '/ws/notifications';
    wsConn = new WebSocket(proto + '//' + location.host + wsPath);
    wsConn.onmessage = (ev) => {
      try {
        const n = JSON.parse(ev.data);
        state.notifications.unshift(n);
        state.unreadNotifs += 1;
        showToast(n.title || 'Kitchen Update');
        render();
      } catch (_) {}
    };
  } catch (_) {}
}

/* ---------- Per-Page API Loaders (clean separation per endpoint) ---------- */
async function loadMenuPageData() {
  const [menuRes, plansRes] = await Promise.all([api('/api/menu/today'), api('/api/plans')]);
  state.menus = menuRes.menus || [];
  if (plansRes.pricing) state.pricing = plansRes.pricing;
  if (state.token) {
    const [subRes, notifRes] = await Promise.all([api('/api/subscriptions/active'), api('/api/notifications')]);
    state.activeSub = subRes.active_subscription;
    state.history = subRes.history || [];
    state.notifications = notifRes.notifications || [];
  }
}

async function loadDetailPageData(cat, nvType) {
  const q = nvType && nvType !== 'none' ? ('?non_veg_type=' + encodeURIComponent(nvType)) : '';
  const detailRes = await api('/api/menu/item/' + encodeURIComponent(cat) + q);
  state.detailData = detailRes;
  if (state.token) {
    const notifRes = await api('/api/notifications').catch(() => ({ notifications: [] }));
    state.notifications = notifRes.notifications || [];
  }
}

async function loadPlansPageData() {
  const [plansRes, subRes, notifRes] = await Promise.all([
    api('/api/plans'),
    api('/api/subscriptions/active'),
    api('/api/notifications'),
  ]);
  if (plansRes.pricing) state.pricing = plansRes.pricing;
  state.dailyBookingWindow = plansRes.daily_booking_window || null;
  state.activeSub = subRes.active_subscription;
  state.history = subRes.history || [];
  state.notifications = notifRes.notifications || [];
}

async function loadAddonsPageData() {
  const [addRes, notifRes] = await Promise.all([api('/api/addons'), api('/api/notifications')]);
  state.addonsData = addRes;
  state.notifications = notifRes.notifications || [];
}

async function loadProfilePageData() {
  const [meRes, subRes, menuRes, notifRes] = await Promise.all([
    api('/api/users/me'),
    api('/api/subscriptions/active'),
    api('/api/menu/today').catch(() => ({ menus: [] })),
    api('/api/notifications'),
  ]);
  state.user = meRes.user;
  state.savedAddresses = meRes.addresses || [];
  state.activeSub = subRes.active_subscription;
  state.history = subRes.history || [];
  if (menuRes && menuRes.menus) state.menus = menuRes.menus;
  state.notifications = notifRes.notifications || [];
}

async function loadActivePageApis() {
  try {
    if (state.page === 'detail') await loadDetailPageData(state.selectedCat, state.selectedNv);
    else if (state.page === 'plans') await loadPlansPageData();
    else if (state.page === 'addons') await loadAddonsPageData();
    else if (state.page === 'profile') await loadProfilePageData();
    else await loadMenuPageData();
  } catch (_) {}
}

async function bootstrap() {
  if (state.token) {
    try {
      const me = await api('/api/users/me');
      state.user = me.user;
      state.savedAddresses = me.addresses || [];
      state.activeSub = me.active_subscription;
      if (state.page === 'login' || state.page === 'landing') {
        window.location.replace('/home');
        return;
      }
      await loadActivePageApis();
      connectWs();
      startTimers();
    } catch (_) {
      localStorage.removeItem('tm_cust_token');
      state.token = '';
      state.user = null;
    }
  }

  if (!state.user && !['landing', 'login'].includes(state.page)) {
    window.location.replace('/login?mode=login');
    return;
  }

  render();
}

/* ---------- 1. Starting Landing Page (/) ---------- */
function renderLandingPage() {
  return `
    <div class="landing-page">
      <div class="landing-topbar">
        <div class="container">
          <div class="landing-brand">
            <img src="/admin/logo.png" alt="Three Monkeys" />
            <div>
              <div class="landing-brand-name">THREE MONKEYS</div>
              <div class="landing-brand-tag">The Bachelor Flavours</div>
            </div>
          </div>
        </div>
      </div>

      <main class="landing-main">
        <div class="container">
          <div class="landing-hero-center">
            <div class="landing-badge">🍽️ Fresh Morning Kitchen • 1:00 PM Lunch Delivery</div>
            <h1 class="landing-h1">The Bachelor Flavours</h1>
            <div class="landing-accent"></div>
            <p class="landing-desc">
              Authentic Pure Veg, traditional Non-Veg (Chicken &amp; Farm Eggs), and Macro-Tracked Gym meals
              crafted every morning with cold-pressed oils and delivered hot by 1:00 PM.
            </p>
            <div class="landing-cta-row">
              <a href="/login?mode=register" class="btn-ember">Get Started →</a>
              <a href="/login?mode=login" class="btn-ghost-white">Already Registered? Sign In</a>
            </div>
          </div>
        </div>
      </main>

      <div class="landing-bottom-bar">
        <div class="container landing-highlights">
          <span>🕒 Daily Lunch Delivery: <b>1:00 PM</b></span>
          <span>⏸️ Hold Any Meal Day: <b>Before 8:00 AM</b> (+1 Day Carry-Forward)</span>
          <span>⊕ Subscribers Add-Ons: <b>8:00 AM – 11:00 AM</b></span>
        </div>
      </div>
    </div>

    ${renderSiteLegalFooter()}
  `;
}

/* ---------- 2. Dedicated Login / Register Page (/login) ---------- */
function switchLoginPageMode(mode) {
  state.authMode = mode;
  state.authErr = '';
  state.authDemoOtp = '';
  state.authOtp = '';
  render();
}

function renderLoginPage() {
  const isReg = state.authMode === 'register';
  return `
    <div class="login-page">
      <div class="login-wrap">
        <a href="/" class="login-back-link">← Back to Three Monkeys</a>
        <div class="login-shell">
          <div class="login-left">
            <div class="login-left-logo">
              <img src="/web/assets/logo_hero_noborder.png" alt="Three Monkeys Cloud Kitchen" />
              <div style="font-size:15px;font-weight:600;color:var(--navy)">The Bachelor Flavours</div>
            </div>
            <div style="margin-top:22px;font-size:13.5px;color:rgba(255,255,255,0.86);line-height:1.6">
              <div style="margin-bottom:8px">✓ Freshly cooked South Indian &amp; Macro Gym lunches every morning</div>
              <div style="margin-bottom:8px">✓ Flexible Daily, Weekly &amp; Monthly plans arriving at 1:00 PM</div>
              <div>✓ Hold meals before 8:00 AM or add extra protein between 8:00 AM – 11:00 AM</div>
            </div>
          </div>

          <div class="login-right">
            <div class="mode-tabs">
              <button type="button" class="mode-tab ${isReg ? 'active' : ''}" onclick="switchLoginPageMode('register')">Register</button>
              <button type="button" class="mode-tab ${!isReg ? 'active' : ''}" onclick="switchLoginPageMode('login')">Sign In</button>
            </div>

            <h2 style="margin:0 0 4px;font-size:22px;color:var(--navy);font-weight:600">${isReg ? 'Create Your Account' : 'Welcome Back'}</h2>
            <p style="margin:0 0 18px;font-size:13px;color:var(--muted)">
              ${isReg ? 'Enter your name, delivery address &amp; mobile number to get started.' : 'Sign in with your registered mobile number to open your meal home.'}
            </p>

            <form onsubmit="handleVerifyAuth(event)">
              ${isReg ? `
                <input id="auth_name" class="field" placeholder="Full Name" value="${esc(state.authName)}" oninput="state.authName=this.value" required />
                <button type="button" class="map-pick-btn" onclick="openMapPicker('auth')">
                  <span>🗺️ Select Delivery Location on Map (6 km Madhapur)</span>
                </button>
                ${state.authLat != null ? `
                  <div class="${state.authDistKm <= KITCHEN_CFG.radiusKm ? 'zone-banner-ok' : 'zone-banner-warn'}" style="margin:0 0 10px">
                    ${state.authDistKm <= KITCHEN_CFG.radiusKm
                      ? `✓ Pinned ${state.authDistKm.toFixed(2)} km from Madhapur kitchen`
                      : `🚫 We're coming soon to your place! (${state.authDistKm.toFixed(2)} km > 6 km)`}
                  </div>
                ` : ''}
                <input id="auth_addr" class="field" placeholder="Delivery Address (or pick on Map above)" value="${esc(state.authAddr)}" oninput="state.authAddr=this.value" required />
              ` : ''}
              <input id="auth_phone" class="field" type="tel" placeholder="Enter Mobile Number" value="${esc(state.authPhone)}" oninput="state.authPhone=this.value" required />
              <button type="button" class="btn-outline-blue" style="width:100%;border-radius:14px;margin-bottom:10px" ${state.authBusy ? 'disabled' : ''} onclick="handleRequestOtp()">Request OTP</button>
              ${state.authDemoOtp ? `<div class="otp-chip">Verification Code: ${esc(state.authDemoOtp)}</div>` : ''}
              <input id="auth_otp" class="field" style="text-align:center;font-size:16px;font-weight:600;letter-spacing:5px" maxlength="6" placeholder="Enter 6-Digit OTP" value="${esc(state.authOtp)}" oninput="state.authOtp=this.value" />
              ${state.authErr ? `<div class="auth-err">${esc(state.authErr)}</div>` : ''}
              <button type="submit" class="btn-royal" style="width:100%;background:var(--navy);padding:13px 18px;font-size:15px" ${state.authBusy ? 'disabled' : ''}>
                ${isReg ? 'Verify OTP & Register' : 'Sign In & Open Home →'}
              </button>
            </form>

            <button type="button" style="background:none;width:100%;margin-top:14px;color:var(--royal);font-size:13px;font-weight:500" onclick="switchLoginPageMode('${isReg ? 'login' : 'register'}')">
              ${isReg ? 'Already have an account? Sign In' : 'Not registered yet? Create Account'}
            </button>
          </div>
        </div>
      </div>
    </div>
  `;
}

async function handleRequestOtp() {
  state.authPhone = (document.getElementById('auth_phone')?.value || '').trim();
  if (state.authMode === 'register') {
    state.authName = (document.getElementById('auth_name')?.value || '').trim();
    state.authAddr = (document.getElementById('auth_addr')?.value || '').trim();
  }
  if (state.authPhone.replace(/\\D/g, '').length < 10) {
    state.authErr = 'Please enter a valid 10-digit mobile number.';
    render();
    return;
  }
  state.authBusy = true;
  state.authErr = '';
  render();
  try {
    const res = await api('/api/auth/request-otp', {
      method: 'POST',
      body: JSON.stringify({ phone: state.authPhone, mode: state.authMode }),
    });
    state.authDemoOtp = res.demo_otp || '';
    showToast('Verification OTP generated');
  } catch (e) {
    if (e.status === 404) {
      state.authMode = 'register';
      state.authDemoOtp = '';
      state.authOtp = '';
      state.authErr = e.message + ' Please complete registration below.';
    } else {
      state.authErr = e.message;
    }
  } finally {
    state.authBusy = false;
    render();
  }
}

async function handleVerifyAuth(ev) {
  ev.preventDefault();
  state.authPhone = (document.getElementById('auth_phone')?.value || '').trim();
  state.authOtp = (document.getElementById('auth_otp')?.value || '').trim();
  if (state.authMode === 'register') {
    state.authName = (document.getElementById('auth_name')?.value || '').trim();
    state.authAddr = (document.getElementById('auth_addr')?.value || '').trim();
    if (state.authName.length < 2 || state.authAddr.length < 2) {
      state.authErr = 'Please enter your full name and delivery address.';
      render();
      return;
    }
    if (state.authLat != null && state.authLng != null && calcDistanceKm(KITCHEN_CFG.lat, KITCHEN_CFG.lng, state.authLat, state.authLng) > KITCHEN_CFG.radiusKm) {
      state.authErr = "We're coming soon to your place! Delivery is currently limited to 6 km around Madhapur.";
      render();
      return;
    }
  }
  if (state.authOtp.length < 4) {
    state.authErr = 'Please enter the 6-digit OTP.';
    render();
    return;
  }
  state.authBusy = true;
  state.authErr = '';
  render();
  try {
    const res = await api('/api/auth/verify-otp', {
      method: 'POST',
      body: JSON.stringify({
        name: state.authName,
        phone: state.authPhone,
        address: state.authAddr,
        landmark: state.authLand || '',
        pincode: state.authPin || '',
        latitude: state.authLat,
        longitude: state.authLng,
        otp: state.authOtp,
        mode: state.authMode,
        preferred_category: 'veg',
        preferred_non_veg: 'chicken',
      }),
    });
    state.token = res.token;
    state.user = res.user;
    localStorage.setItem('tm_cust_token', res.token);
    window.location.replace('/home');
  } catch (e) {
    if (e.status === 404) {
      state.authMode = 'register';
      state.authDemoOtp = '';
      state.authOtp = '';
      state.authErr = e.message + ' Please complete registration below.';
    } else {
      state.authErr = e.message;
    }
    state.authBusy = false;
    render();
  }
}

/* ---------- 3. Shared Website Header & Scrollable Legal Footer ---------- */
function toggleProfileMenu(ev) {
  if (ev) ev.stopPropagation();
  state.profileMenuOpen = !state.profileMenuOpen;
  render();
}

function openProfileFromMenu(ev) {
  if (ev) ev.preventDefault();
  state.profileMenuOpen = false;
  return navRoute(null, '/profile', 'profile');
}

document.addEventListener('click', (e) => {
  if (state.profileMenuOpen && !e.target.closest('.profile-menu-wrap')) {
    state.profileMenuOpen = false;
    render();
  }
});

function renderNavbar() {
  const u = state.user;
  const navItems = [
    { key: 'menu', href: '/home', label: "Today's Menu" },
    { key: 'plans', href: '/plans', label: 'Meal Plans' },
    { key: 'addons', href: '/addons', label: 'Kitchen Add-Ons' },
  ];
  return `
    <header class="navbar">
      <div class="container nav-inner">
        <a href="/home" class="brand" onclick="return navRoute(event, '/home', 'menu')">
          <img src="/admin/logo.png" alt="Three Monkeys" />
          <div>
            <div class="brand-title">THREE MONKEYS</div>
            <div class="brand-sub">The Bachelor Flavours</div>
          </div>
        </a>

        <nav class="nav-links">
          ${navItems.map(n => `
            <a href="${n.href}" class="nav-link ${state.page === n.key || (n.key==='menu' && state.page==='detail') ? 'active' : ''}" onclick="return navRoute(event, '${n.href}', '${n.key}')">${n.label}</a>
          `).join('')}
        </nav>

        <div class="nav-actions">
          <button class="icon-btn" onclick="openNotificationsModal()" title="Kitchen Alerts">
            🔔${state.unreadNotifs > 0 ? '<span class="bell-dot"></span>' : ''}
          </button>
          <div class="profile-menu-wrap">
            <button type="button" class="user-chip" onclick="toggleProfileMenu(event)" aria-expanded="${state.profileMenuOpen ? 'true' : 'false'}">
              <span class="user-avatar-sm">${esc((u.name || 'M')[0].toUpperCase())}</span>
              <span>Hi, ${esc((u.name || 'Guest').split(' ')[0])}</span>
              <span style="font-size:10px;opacity:0.75;margin-left:2px">▾</span>
            </button>
            ${state.profileMenuOpen ? `
              <div class="profile-dropdown">
                <div class="profile-dd-head">
                  <div style="font-weight:700;font-size:13.5px;color:var(--navy)">${esc(u.name || 'Member')}</div>
                  <div style="font-size:11.5px;color:var(--muted)">${esc(u.phone || '')}</div>
                </div>
                <button type="button" class="profile-dd-btn" onclick="openProfileFromMenu(event)">
                  <span>👤 Profile</span>
                  <span style="font-size:12px;color:var(--royal)">→</span>
                </button>
                <button type="button" class="profile-dd-btn danger" onclick="logoutCustomer()">
                  <span>🚪 Logout</span>
                  <span style="font-size:12px">→</span>
                </button>
              </div>
            ` : ''}
          </div>
        </div>
      </div>

      <div class="mobile-subnav">
        ${navItems.map(n => `
          <a href="${n.href}" class="nav-link ${state.page === n.key || (n.key==='menu' && state.page==='detail') ? 'active' : ''}" style="white-space:nowrap;padding:7px 13px;font-size:12.5px" onclick="return navRoute(event, '${n.href}', '${n.key}')">${n.label}</a>
        `).join('')}
      </div>
    </header>
  `;
}

function renderSiteLegalFooter() {
  return `
    <footer class="site-footer">
      <div class="container">
        <div class="site-footer-grid">
          <div>
            <h3>About Three Monkeys</h3>
            <p>
              <b>Three Monkeys — The Bachelor Flavours.</b> Freshly prepared Pure Veg, traditional Non-Veg
              (Chicken &amp; Farm Eggs), and Macro-Tracked Gym meals cooked every morning with zero preservatives.
            </p>
            <h3 style="margin-top:18px">Help &amp; Support</h3>
            <ul>
              <li><b>Daily Lunch Delivery:</b> Fresh hot delivery by <b>1:00 PM</b> daily.</li>
              <li><b>Hold Meal Rule:</b> Pause any upcoming day before <b>8:00 AM</b> (+1 day carry-forward).</li>
              <li><b>Add-Ons Window:</b> Active subscribers order extras between <b>8:00 AM – 11:00 AM</b>.</li>
              <li><b>Support Desk:</b> <a href="mailto:${esc(PUBLIC_ENV_CONFIG.supportEmail || 'support@threemonkeys.kitchen')}" style="color:#FDE68A">${esc(PUBLIC_ENV_CONFIG.supportEmail || 'support@threemonkeys.kitchen')}</a></li>
              <li><b>Kitchen Hub:</b> Madhapur (${esc(String(KITCHEN_CFG.radiusKm))} km Delivery Radius)</li>
            </ul>
          </div>

          <div>
            <h3>Privacy Policy</h3>
            <p>
              Three Monkeys Cloud Kitchen respects your privacy. Your full name, mobile number, delivery address, landmark,
              pincode, and dietary notes are collected solely to verify OTP login and deliver freshly cooked 1:00 PM tiffin meals accurately.
            </p>
            <ul>
              <li>OTP verification tokens and session identifiers protect your customer account.</li>
              <li>Payment references for subscriptions and add-ons are recorded securely without storing raw card or UPI PINs.</li>
              <li>Hold schedules and kitchen notifications are used strictly to prepare the exact daily box count.</li>
              <li>You may update your delivery address or permanently delete your account anytime from Profile &amp; Holds.</li>
            </ul>
          </div>

          <div>
            <h3>Terms &amp; Conditions</h3>
            <p>
              By registering or subscribing to Three Monkeys Cloud Kitchen plans (Daily Trial — 1 Day, Weekly Flex — 7 Days,
              or Monthly Pro — 30 Days), you agree to the following kitchen service guidelines:
            </p>
            <ul>
              <li><b>Lunch Delivery Window:</b> All daily subscription plates and add-ons are prepared fresh each morning for 1:00 PM delivery.</li>
              <li><b>Hold Meal &amp; Carry-Forward:</b> Weekly and Monthly subscribers can hold a scheduled meal day before <b>8:00 AM</b> on that date; each held day extends the subscription end date by +1 day.</li>
              <li><b>Kitchen Add-Ons:</b> Extra protein &amp; homestyle sides are exclusively open to active subscribers between <b>8:00 AM and 11:00 AM</b> daily.</li>
              <li><b>Account Responsibility:</b> Customers must register with accurate delivery details before signing in.</li>
            </ul>
          </div>

          <div>
            <h3>Follow Us</h3>
            <p>Stay connected for seasonal menus, chef specials, and daily kitchen updates.</p>
            <div class="follow-links">
              <a class="follow-pill" href="${esc(PUBLIC_ENV_CONFIG.instagramUrl || 'https://www.instagram.com/3monkeyscloudkitchen?cnvx=eWdqNzFvczA4M2Uw')}" target="_blank" rel="noopener">📸 Instagram • @3monkeyscloudkitchen</a>
              <a class="follow-pill" href="${esc(PUBLIC_ENV_CONFIG.facebookUrl || 'https://www.facebook.com/share/1EPpEQRgS2/')}" target="_blank" rel="noopener">📘 Facebook • Three Monkeys Cloud Kitchen</a>
              <a class="follow-pill" href="${esc(PUBLIC_ENV_CONFIG.youtubeUrl || 'https://youtube.com')}" target="_blank" rel="noopener">▶️ YouTube • Heritage Recipes</a>
              <a class="follow-pill" href="mailto:${esc(PUBLIC_ENV_CONFIG.supportEmail || 'support@threemonkeys.kitchen')}">✉️ ${esc(PUBLIC_ENV_CONFIG.supportEmail || 'support@threemonkeys.kitchen')}</a>
            </div>
          </div>
        </div>

        <div class="copyright-bar">
          <div style="display:flex;align-items:center;gap:10px;flex-wrap:wrap">
            <img src="/admin/logo.png" alt="Logo" style="width:28px;height:28px;border-radius:8px;background:var(--login-cream)" />
            <span><b>Three Monkeys Cloud Kitchen</b> • ${esc(KITCHEN_CFG.address)} (6 km Delivery Zone)</span>
          </div>
          <div>©2026 Navyara Media. All rights reserved.</div>
        </div>
      </div>
    </footer>
  `;
}

/* ---------- 4. Premium Signature Home Screen (/home) ---------- */
function renderMenuPage() {
  const filteredDishes = DISHES.filter(d => {
    if (state.menuFilter === 'veg') return !d.nv;
    if (state.menuFilter === 'non_veg') return d.nv;
    if (state.menuFilter === 'gym') return d.key.startsWith('gym');
    return true;
  });

  return `
    <div id="home_stage" class="home-stage">
      <section class="home-signature-hero">
        <div class="container home-hero-bar">
          <div style="max-width:650px">
            <span class="badge" style="background:rgba(245,158,11,0.22);color:#FDE68A;border:1px solid rgba(245,158,11,0.45);margin-bottom:12px">
              🕒 Crafted Fresh Every Morning • 1:00 PM Lunch
            </span>
            <h1 class="serif" style="margin:0 0 8px;font-size:36px;font-weight:700;line-height:1.15">
              Welcome, ${esc((state.user.name || 'Guest').split(' ')[0])}
            </h1>
            <p style="margin:0;color:rgba(255,255,255,0.85);font-size:15px;line-height:1.6">
              Select any heritage lunch box below to open its full dish showcase, nutrition profile, and full ingredients.
            </p>
          </div>
          <div style="display:flex;gap:10px;flex-wrap:wrap">
            <a href="/plans" class="btn-ember" style="padding:12px 24px;font-size:14px" onclick="return navRoute(event, '/plans', 'plans')">Explore Meal Plans →</a>
            <a href="/addons" class="btn-ghost-white" style="padding:11px 22px;font-size:13.5px" onclick="return navRoute(event, '/addons', 'addons')">⊕ Add-Ons (8–11 AM)</a>
          </div>
        </div>
      </section>

      <div class="container" style="padding-bottom:44px">
        ${state.activeSub ? `
          <a href="/profile" class="active-plan-strip" style="margin-top:24px" onclick="return navRoute(event, '/profile', 'profile')">
            <div>
              <div style="font-weight:600;font-size:15.5px">
                Active ${esc(state.activeSub.plan_type.toUpperCase())} Plan • ${esc(CAT_LABEL[state.activeSub.category] || state.activeSub.category)}
              </div>
              <div style="font-size:12.5px;color:rgba(255,255,255,0.82);margin-top:3px">
                ${esc(state.activeSub.start_date)} → ${esc(state.activeSub.effective_end_date)} • Arrives hot by 1:00 PM
              </div>
            </div>
            <span style="background:var(--amber);color:var(--navy);padding:6px 14px;border-radius:999px;font-weight:600;font-size:12.5px">My Plans →</span>
          </a>
        ` : ''}

        <div class="filter-strip">
          <div>
            <h2 class="section-title">Today's Signature Kitchen Collection</h2>
            <p class="section-sub">Click any plated box to open its dedicated detail page.</p>
          </div>
          <div class="filter-pills">
            <button class="filter-pill ${state.menuFilter==='all'?'active':''}" onclick="state.menuFilter='all';render()">All Meals</button>
            <button class="filter-pill ${state.menuFilter==='veg'?'active':''}" onclick="state.menuFilter='veg';render()">Pure Veg</button>
            <button class="filter-pill ${state.menuFilter==='non_veg'?'active':''}" onclick="state.menuFilter='non_veg';render()">Non-Veg</button>
            <button class="filter-pill ${state.menuFilter==='gym'?'active':''}" onclick="state.menuFilter='gym';render()">Gym Pro</button>
          </div>
        </div>

        <div class="signature-grid">
          ${filteredDishes.map((d, idx) => {
            const m = state.menus.find(x => x.category === d.key) || {};
            const pr = Math.round((state.pricing[d.key] && state.pricing[d.key].daily) || 149);
            return `
              <a href="/meal/${d.key}" class="sig-card" style="animation-delay:${idx * 80}ms" onclick="return openAnimatedMeal('${d.key}', event)">
                <div class="sig-card-cap">
                  <span class="sig-index">${d.num}</span>
                  <span class="badge ${d.nv ? 'nv' : 'veg'}">${d.nv ? 'Non-Veg' : 'Pure Veg'}</span>
                </div>
                <div class="sig-plate-ring"><img src="${d.img}" alt="${d.title}" /></div>
                <div class="sig-card-body">
                  <div style="font-size:12.5px;font-weight:600;color:var(--royal);margin-bottom:4px">${d.title}</div>
                  <h3 class="serif" style="margin:0 0 8px;font-size:22px;font-weight:600;color:var(--navy)">${esc(m.title || d.title)}</h3>
                  <p style="margin:0 0 14px;font-size:13.5px;color:var(--muted);line-height:1.5">${esc(m.subtitle || d.sub)}</p>
                  <div style="display:flex;justify-content:center;gap:8px;flex-wrap:wrap;margin-bottom:16px">
                    <span class="badge blue">💪 ${m.protein_g || 28}g Protein</span>
                    <span class="badge blue">🔥 ${m.calories || 580} kcal</span>
                    <span class="badge blue">🕒 1:00 PM</span>
                  </div>
                  <div class="sig-card-footer">
                    <div style="text-align:left">
                      <span style="font-size:21px;font-weight:600;color:var(--navy)">₹${pr}</span>
                      <span style="font-size:12px;color:var(--muted)"> / meal</span>
                    </div>
                    <span class="sig-explore-pill">View Dish Details →</span>
                  </div>
                </div>
              </a>
            `;
          }).join('')}
        </div>
      </div>
    </div>
  `;
}

/* ---------- 5. Dedicated Signature Meal Detail Page (/meal/{category} -> GET /api/menu/item/{category}) ---------- */
function renderDetailPage() {
  const cat = state.selectedCat;
  const isNv = cat === 'non_veg' || cat === 'gym_non_veg';
  const isGym = cat === 'gym_veg' || cat === 'gym_non_veg';
  const dInfo = state.detailData || {};
  const nvKey = dInfo.non_veg_type || (isNv ? state.selectedNv : 'none');
  const menu = dInfo.menu || {
    title: CAT_LABEL[cat],
    subtitle: 'Prepared fresh every morning.',
    items: ['Steamed Rice', 'Signature Curry', 'Poriyal', 'Curd'],
    calories: 580,
    protein_g: 28,
    carbs_g: 62,
    chef_note: 'Cold-pressed oils & heritage spices.',
  };
  const img = dishImg(cat, nvKey);
  const scale = (img.includes('fish') || img.includes('eggs')) ? 1.06 : 1.34;
  const pObj = dInfo.pricing || state.pricing[cat] || { daily: 149, weekly: 949, monthly: 3499 };
  const singlePrice = Math.round(pObj.daily || 149);
  const weeklyPerMeal = Math.round((pObj.weekly || singlePrice * 7) / 7);
  const monthlyPerMeal = Math.round((pObj.monthly || singlePrice * 30) / 30);
  const items = menu.items || [];
  const half = Math.ceil(items.length / 2);

  return `
    <div id="detail_stage" class="detail-page-wrap">
      <div class="detail-curved-top">
        <div class="container" style="display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap">
          <a href="/home" class="btn-ghost-white" style="padding:8px 18px;font-size:13.5px" onclick="return backToHomeMenu(event)">
            ← Back to Collection
          </a>
          <span class="badge" style="background:rgba(245,158,11,0.2);border:1px solid rgba(245,158,11,0.45);color:#FDE68A;padding:7px 16px;font-size:12px;letter-spacing:0.04em">
            ${esc(CAT_LABEL[cat].toUpperCase())} • ${isGym ? 'GYM NUTRITION' : 'HERITAGE DAILY'}
          </span>
          <span style="font-size:12.5px;color:rgba(255,255,255,0.82);font-weight:500">🕒 1:00 PM Lunch</span>
        </div>
      </div>

      <div class="detail-plate-stage">
        <span class="steam-wisp" style="left:36%;animation-delay:0s"></span>
        <span class="steam-wisp" style="left:50%;animation-delay:0.7s"></span>
        <span class="steam-wisp" style="left:64%;animation-delay:1.3s"></span>
        <div class="detail-big-plate">
          <img src="${img}" alt="${esc(menu.title)}" style="transform:scale(${scale})" />
        </div>
      </div>

      <div class="container" style="padding-bottom:48px">
        <div class="stagger-1" style="text-align:center;max-width:740px;margin:0 auto 24px">
          <div style="font-size:12px;font-weight:700;letter-spacing:0.12em;color:var(--royal);text-transform:uppercase;margin-bottom:6px">
            Three Monkeys Signature Platter
          </div>
          <h1 class="serif" style="margin:0 0 10px;font-size:36px;font-weight:700;color:var(--navy);line-height:1.15">${esc(menu.title)}</h1>
          <p style="margin:0 0 20px;font-size:15.5px;color:var(--muted);line-height:1.6">${esc(menu.subtitle)}</p>

          ${isNv ? `
            <div style="display:inline-flex;justify-content:center;gap:10px;flex-wrap:wrap;padding:6px;background:var(--white);border:1px solid var(--border);border-radius:999px;box-shadow:var(--shadow-sm)">
              ${['chicken', 'eggs'].map(nv => `
                <button class="detail-protein-pill ${state.selectedNv === nv ? 'active' : ''}" onclick="switchDetailProtein('${nv}')">
                  ${nv === 'chicken' ? '🍗 Chicken' : '🥚 Farm Eggs'}
                </button>
              `).join('')}
            </div>
          ` : ''}
        </div>

        <div class="detail-macro-lux stagger-2">
          <div class="macro-pod">
            <div style="font-size:18px;margin-bottom:4px">💪</div>
            <div class="macro-pod-val">${menu.protein_g || 28}g Protein</div>
            <div class="macro-pod-lbl">High Clean Nutrition</div>
          </div>
          <div class="macro-pod">
            <div style="font-size:18px;margin-bottom:4px">🔥</div>
            <div class="macro-pod-val">${menu.calories || 580} kcal</div>
            <div class="macro-pod-lbl">Balanced Midday Energy</div>
          </div>
          <div class="macro-pod">
            <div style="font-size:18px;margin-bottom:4px">🌾</div>
            <div class="macro-pod-val">${menu.carbs_g || 62}g Carbs</div>
            <div class="macro-pod-lbl">Light on Stomach</div>
          </div>
        </div>

        <div class="detail-bento-grid">
          <div class="stagger-2">
            <div class="detail-includes-card">
              <div class="detail-card-cream-cap">
                <div>
                  <div style="font-size:11px;font-weight:700;letter-spacing:0.08em;color:var(--royal);text-transform:uppercase">Curated Courses</div>
                  <h3 class="serif" style="margin:2px 0 0;font-size:21px;color:var(--navy)">What's Inside Your Box</h3>
                </div>
                <span class="badge blue">${items.length} Fresh Items</span>
              </div>
              <div style="padding:20px 24px">
                <div class="includes-cols">
                  <div>
                    ${items.slice(0, half).map(it => `
                      <div class="inc-item"><span class="inc-check">✓</span><span>${esc(it)}</span></div>
                    `).join('')}
                  </div>
                  <div style="background:var(--border)"></div>
                  <div>
                    ${items.slice(half).map(it => `
                      <div class="inc-item"><span class="inc-check">✓</span><span>${esc(it)}</span></div>
                    `).join('')}
                  </div>
                </div>
              </div>
            </div>

            <div class="detail-promise-card">
              <div style="display:flex;align-items:center;gap:10px;margin-bottom:10px">
                <span style="background:rgba(245,158,11,0.22);border:1px solid rgba(245,158,11,0.45);color:#FDE68A;padding:4px 12px;border-radius:999px;font-size:11.5px;font-weight:600">
                  🕒 ${esc(dInfo.delivery_note || 'Your meal will come to your plate at 1:00 PM')}
                </span>
              </div>
              <div class="serif" style="font-size:18px;font-weight:600;margin-bottom:6px;color:#fff">Heritage Kitchen Craft</div>
              <p style="margin:0;font-size:13.8px;line-height:1.65;color:rgba(255,255,255,0.84)">
                ${esc(menu.chef_note || 'Freshly prepared every morning using heritage recipes, cold-pressed oils, and zero preservatives.')}
              </p>
            </div>
          </div>

          <div class="stagger-3">
            <div class="detail-cta-vault">
              <div style="font-size:11px;font-weight:700;letter-spacing:0.09em;color:#FDE68A;text-transform:uppercase;margin-bottom:6px">
                Subscription &amp; Trial Pricing
              </div>
              <div style="display:flex;align-items:baseline;gap:8px;margin-bottom:14px">
                <span class="serif" style="font-size:36px;font-weight:700;color:#fff">₹${singlePrice}</span>
                <span style="font-size:13.5px;color:rgba(255,255,255,0.78)">/ Daily Trial Meal</span>
              </div>

              <div style="background:rgba(255,255,255,0.08);border:1px solid rgba(255,255,255,0.14);border-radius:16px;padding:13px 15px;margin-bottom:16px">
                <div style="display:flex;justify-content:space-between;font-size:13px;margin-bottom:7px;color:rgba(255,255,255,0.9)">
                  <span>Weekly Flex (7 Days)</span>
                  <b style="color:#FDE68A">₹${weeklyPerMeal} / meal</b>
                </div>
                <div style="display:flex;justify-content:space-between;font-size:13px;color:rgba(255,255,255,0.9)">
                  <span>Monthly Pro (30 Days)</span>
                  <b style="color:#FDE68A">₹${monthlyPerMeal} / meal</b>
                </div>
              </div>

              <div style="font-size:12.8px;color:rgba(255,255,255,0.84);line-height:1.7;margin-bottom:18px">
                <div>✓ Cooked fresh daily with cold-pressed oils</div>
                <div>✓ Delivered hot strictly at 1:00 PM</div>
                <div>✓ Hold &amp; carry-forward before 8:00 AM</div>
              </div>

              <a href="/plans?cat=${encodeURIComponent(cat)}&nv=${encodeURIComponent(state.selectedNv)}" class="btn-ember" style="width:100%;padding:14px 24px;font-size:15px" onclick="return navRoute(event, '/plans?cat=${encodeURIComponent(cat)}&nv=${encodeURIComponent(state.selectedNv)}', 'plans')">
                Add to Plan →
              </a>
              <a href="/home" style="display:block;text-align:center;margin-top:12px;font-size:13px;color:rgba(255,255,255,0.78)" onclick="return backToHomeMenu(event)">
                Compare Other Boxes
              </a>
            </div>
          </div>
        </div>
      </div>
    </div>
  `;
}

/* ---------- 6. Luxury Membership Plans Page (/plans) ---------- */
function localDateIso(offsetDays = 0) {
  const now = new Date();
  const shifted = new Date(now.getTime() - now.getTimezoneOffset() * 60000 + offsetDays * 86400000);
  return shifted.toISOString().slice(0, 10);
}

function getDailyBookingInfo() {
  const todayIso = localDateIso(0);
  const tomorrowIso = localDateIso(1);
  const dayAfterIso = localDateIso(2);
  const win = state.dailyBookingWindow;
  const now = new Date();
  const canBookToday = win ? !!win.can_book_today : (now.getHours() < 10);
  const minDailyDate = (win && win.min_start_date) ? win.min_start_date : (canBookToday ? todayIso : tomorrowIso);
  return { todayIso, tomorrowIso, dayAfterIso, canBookToday, minDailyDate };
}

function selectPlanTier(planKey) {
  state.selectedPlan = planKey;
  const info = getDailyBookingInfo();
  if (!state.planStartDate || state.planStartDate < info.minDailyDate) {
    state.planStartDate = info.minDailyDate;
  }
  render();
}
function renderPlansPage() {
  const sub = state.activeSub;
  const dInfo = getDailyBookingInfo();
  const minAllowedDate = dInfo.minDailyDate;
  const effectiveStartDate = (state.planStartDate && state.planStartDate >= minAllowedDate) ? state.planStartDate : minAllowedDate;
  const pMatrix = state.pricing[state.planCat] || { daily: 149, weekly: 949, monthly: 3499 };
  const isNv = state.planCat === 'non_veg' || state.planCat === 'gym_non_veg';
  const tiers = [
    {
      key: 'daily',
      title: 'Daily Trial',
      tag: '1 Day Pass',
      sub: 'Experience our signature freshly cooked 1:00 PM plate.',
      days: 1,
      feats: ['1 Hot 1:00 PM Lunch Box', 'Fresh Morning Kitchen Cook', 'Ideal First-Time Tasting'],
    },
    {
      key: 'weekly',
      title: 'Weekly Flex',
      tag: 'Most Popular',
      sub: 'Curated 7-day rotating heritage menu with hold flexibility.',
      days: 7,
      feats: ['7 Days Rotating Heritage Menus', 'Hold & Carry-Forward (Before 8 AM)', '8–11 AM Kitchen Add-On Access'],
    },
    {
      key: 'monthly',
      title: 'Monthly Pro',
      tag: 'Best Value',
      sub: 'Our lowest per-meal rate for effortless everyday nourishment.',
      days: 30,
      feats: ['30 Days Priority Kitchen Slot', 'Unlimited Before-8 AM Day Holds', 'Lowest Per-Meal Membership Rate'],
    },
  ];
  const selTier = tiers.find(t => t.key === state.selectedPlan) || null;
  const selPrice = selTier ? Math.round(pMatrix[selTier.key] || 0) : null;

  return `
    <div style="animation:pageEnter 0.35s ease">
      <section class="web-banner">
        <div class="container" style="display:flex;justify-content:space-between;align-items:flex-end;gap:18px;flex-wrap:wrap">
          <div>
            <span class="badge" style="background:rgba(245,158,11,0.22);color:#FDE68A;border:1px solid rgba(245,158,11,0.45);margin-bottom:10px">
              ✦ THREE MONKEYS MEMBERSHIP STUDIO
            </span>
            <h1 class="serif">Curated Meal Plans</h1>
            <p>Bachelor flavours prepared every morning and delivered hot to your table strictly at 1:00 PM.</p>
          </div>
          <div style="font-size:13px;color:rgba(255,255,255,0.85)">
            Pause any Weekly or Monthly day before 8:00 AM (+1 day auto carry-forward)
          </div>
        </div>
      </section>

      <div class="container" style="padding-bottom:46px">
        ${sub ? `
          <div class="active-pass-card">
            <div>
              <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin-bottom:5px">
                <span style="background:var(--amber);color:var(--navy);padding:4px 12px;border-radius:999px;font-size:11px;font-weight:700">ACTIVE PASS • ${esc(sub.plan_type.toUpperCase())}</span>
                <span style="font-size:12.5px;color:#FDE68A;font-weight:600">🕒 Arrives 1:00 PM Daily</span>
              </div>
              <div class="serif" style="font-size:21px;font-weight:700;color:#fff">
                ${esc(CAT_LABEL[sub.category] || sub.category)}${sub.non_veg_type !== 'none' ? ' • ' + esc(NV_LABEL[sub.non_veg_type] || '') : ''}
              </div>
            </div>
            <div style="display:flex;gap:18px;align-items:center;flex-wrap:wrap">
              <div style="text-align:right">
                <div style="font-size:11.5px;color:rgba(255,255,255,0.72)">Validity Window</div>
                <div style="font-size:14px;font-weight:600">${esc(sub.start_date)} → <span style="color:var(--amber)">${esc(sub.effective_end_date)}</span></div>
              </div>
              <a href="/profile" class="btn-ghost-white" style="padding:9px 16px;font-size:12.5px" onclick="return navRoute(event, '/profile', 'profile')">Manage Holds →</a>
            </div>
          </div>
        ` : ''}

        <div style="margin-bottom:14px">
          <div style="font-size:12px;font-weight:700;letter-spacing:0.08em;color:var(--royal);text-transform:uppercase">Step 01</div>
          <h2 class="serif" style="margin:2px 0 0;font-size:24px;color:var(--navy)">${sub ? 'Switch or Upgrade Your Membership Tier' : 'Select Your Membership Tier'}</h2>
        </div>

        <div class="plans-tier-grid">
          ${tiers.map(t => {
            const pr = Math.round(pMatrix[t.key] || 0);
            const per = Math.round(pr / t.days);
            const sel = state.selectedPlan === t.key;
            return `
              <div class="tier-card ${sel ? 'selected' : ''}" onclick="selectPlanTier('${t.key}')">
                <div class="tier-card-top">
                  <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:10px">
                    <span class="badge ${t.key === 'monthly' ? 'nv' : 'blue'}" style="${t.key === 'weekly' ? 'background:rgba(245,158,11,0.2);color:#92400E' : ''}">${t.tag}</span>
                    <span class="tier-radio-pill">${sel ? '✓' : ''}</span>
                  </div>
                  <div class="serif" style="font-size:22px;font-weight:700;color:var(--navy)">${t.title}</div>
                  <div style="display:flex;align-items:baseline;gap:8px;margin-top:8px">
                    <span style="font-size:30px;font-weight:700;color:var(--royal)">₹${pr}</span>
                    <span style="font-size:12.5px;color:var(--muted);font-weight:600">(₹${per} / meal)</span>
                  </div>
                </div>
                <div class="tier-card-body">
                  <p style="margin:0 0 14px;font-size:13px;color:var(--muted);line-height:1.5">${t.sub}</p>
                  <div style="margin-top:auto">
                    ${t.feats.map(f => `<div class="tier-feat"><span style="color:var(--royal);font-weight:700">✓</span><span>${f}</span></div>`).join('')}
                  </div>
                </div>
              </div>
            `;
          }).join('')}
        </div>

        <div class="plans-checkout-grid">
          <div class="card" style="padding:26px">
            <div style="font-size:12px;font-weight:700;letter-spacing:0.08em;color:var(--royal);text-transform:uppercase">Step 02</div>
            <h3 class="serif" style="margin:2px 0 14px;font-size:22px;color:var(--navy)">Customize Cuisine &amp; Protein</h3>
            <div class="cuisine-visual-grid">
              ${['veg', 'non_veg', 'gym_veg', 'gym_non_veg'].map(c => {
                const sel = state.planCat === c;
                const nvDot = c === 'non_veg' || c === 'gym_non_veg';
                const cImg = dishImg(c, nvDot ? state.planNv : 'none');
                return `
                  <div class="cuisine-tile ${sel ? 'selected' : ''}" onclick="state.planCat='${c}';render()">
                    <div class="cuisine-thumb"><img src="${cImg}" alt="${CAT_LABEL[c]}" /></div>
                    <div style="flex:1;min-width:0">
                      <div style="display:flex;align-items:center;gap:6px;margin-bottom:2px">
                        <span class="dot ${nvDot ? 'nv' : 'veg'}"></span>
                        <span style="font-weight:600;font-size:14px;color:var(--navy)">${CAT_LABEL[c]}</span>
                      </div>
                      <div style="font-size:11.5px;color:var(--muted)">₹${Math.round((state.pricing[c] && state.pricing[c].daily) || 149)}/day base</div>
                    </div>
                    ${sel ? '<span style="color:var(--royal);font-weight:700">✓</span>' : ''}
                  </div>
                `;
              }).join('')}
            </div>

            ${isNv ? `
              <div style="margin-top:6px;padding-top:14px;border-top:1px solid var(--border)">
                <div style="font-weight:600;font-size:14px;color:var(--navy);margin-bottom:10px">Select Non-Veg Protein Preference</div>
                <div style="display:flex;gap:10px;flex-wrap:wrap">
                  ${['chicken', 'eggs'].map(nv => `
                    <button class="detail-protein-pill ${state.planNv === nv ? 'active' : ''}" onclick="state.planNv='${nv}';render()">
                      ${nv === 'chicken' ? '🍗 Chicken' : '🥚 Farm Eggs'}
                    </button>
                  `).join('')}
                </div>
              </div>
            ` : ''}

            <div style="margin-top:14px;padding-top:14px;border-top:1px solid var(--border)">
              <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;flex-wrap:wrap;margin-bottom:8px">
                <div style="font-weight:600;font-size:14.5px;color:var(--navy)">
                  Select Plan Start Date
                </div>
                <span class="badge ${dInfo.canBookToday ? 'veg' : 'nv'}">
                  ${dInfo.canBookToday ? 'Same-Day Open (12 AM – 10 AM)' : 'Today Closed After 10 AM'}
                </span>
              </div>
              <p style="margin:0 0 12px;font-size:12.5px;color:var(--muted);line-height:1.5">
                ${dInfo.canBookToday
                  ? 'Ordering between 12:00 AM and 10:00 AM — tap Today or Tomorrow below for 1:00 PM lunch.'
                  : 'Today (' + dInfo.todayIso + ') is closed after 10:00 AM for 1:00 PM lunch across Daily, Weekly & Monthly plans. Choose Tomorrow or any upcoming date.'}
              </p>
              <div class="plan-date-grid">
                <button type="button" class="plan-date-card ${effectiveStartDate === dInfo.todayIso ? 'active' : ''}" ${!dInfo.canBookToday ? 'disabled' : ''} onclick="state.planStartDate='${dInfo.todayIso}';render()">
                  <span style="font-size:13.5px;font-weight:700">${!dInfo.canBookToday ? 'Today Closed' : 'Today'} ${effectiveStartDate === dInfo.todayIso ? '✓' : ''}</span>
                  <span style="font-size:11.5px;opacity:0.86">${dInfo.todayIso}</span>
                </button>
                <button type="button" class="plan-date-card ${effectiveStartDate === dInfo.tomorrowIso ? 'active' : ''}" onclick="state.planStartDate='${dInfo.tomorrowIso}';render()">
                  <span style="font-size:13.5px;font-weight:700">Tomorrow ${effectiveStartDate === dInfo.tomorrowIso ? '✓' : ''}</span>
                  <span style="font-size:11.5px;opacity:0.86">${dInfo.tomorrowIso}</span>
                </button>
                <button type="button" class="plan-date-card ${effectiveStartDate === dInfo.dayAfterIso ? 'active' : ''}" onclick="state.planStartDate='${dInfo.dayAfterIso}';render()">
                  <span style="font-size:13.5px;font-weight:700">Day After ${effectiveStartDate === dInfo.dayAfterIso ? '✓' : ''}</span>
                  <span style="font-size:11.5px;opacity:0.86">${dInfo.dayAfterIso}</span>
                </button>
              </div>
              <label class="field-lbl" style="margin-bottom:5px">Or Pick Any Upcoming Start Date</label>
              <input id="plan_start_date_inp" type="date" class="field" style="margin-bottom:0" min="${minAllowedDate}" value="${esc(effectiveStartDate)}" onchange="state.planStartDate=this.value;render()" />
            </div>

            <div style="background:var(--login-cream);border:1px solid rgba(245,158,11,0.35);color:var(--navy);padding:13px 16px;border-radius:16px;font-size:13px;font-weight:500;margin-top:14px">
              🕒 Fresh morning kitchen prep • Delivered hot at <b>1:00 PM</b>
            </div>
          </div>

          <div class="checkout-vault">
            <div style="font-size:11px;font-weight:700;letter-spacing:0.09em;color:#FDE68A;text-transform:uppercase;margin-bottom:4px">
              Step 03 • Order Summary
            </div>
            <h3 class="serif" style="margin:0 0 14px;font-size:22px;color:#fff">Activate Your Tiffin</h3>

            <div class="vault-row">
              <span style="color:rgba(255,255,255,0.75)">Selected Tier</span>
              <b>${selTier ? esc(selTier.title) + ' (' + selTier.days + 'd)' : 'Not Selected'}</b>
            </div>
            <div class="vault-row">
              <span style="color:rgba(255,255,255,0.75)">Cuisine Box</span>
              <b>${esc(CAT_LABEL[state.planCat])}${isNv ? ' • ' + esc(NV_LABEL[state.planNv]) : ''}</b>
            </div>
            <div class="vault-row">
              <span style="color:rgba(255,255,255,0.75)">${state.selectedPlan === 'daily' ? 'Meal Date' : 'Starts On'}</span>
              <b style="color:#FDE68A">${esc(effectiveStartDate)} • 1:00 PM</b>
            </div>
            <div class="vault-row" style="border-bottom:none;padding:14px 0 16px;font-size:18px">
              <span>Payable Total</span>
              <span class="serif" style="font-size:28px;font-weight:700;color:#FDE68A">${selPrice !== null ? '₹' + selPrice : '—'}</span>
            </div>

            <div style="background:rgba(255,255,255,0.08);border:1px solid rgba(255,255,255,0.14);border-radius:14px;padding:10px 14px;font-size:12px;color:rgba(255,255,255,0.88);margin-bottom:14px">
              🛡️ Secured by <b>Razorpay Checkout</b> (UPI, Cards, Wallets &amp; Netbanking)
            </div>

            <button class="btn-ember" style="width:100%;padding:14px 20px;font-size:15px;${selPrice===null ? 'opacity:0.65;box-shadow:none' : ''}" ${state.payBusy ? 'disabled' : ''} onclick="subscribeFromWeb()">
              ${state.payBusy ? 'Opening Razorpay...' : (selPrice !== null ? `Pay ₹${selPrice} with Razorpay →` : 'Choose a Plan Tier Above')}
            </button>
          </div>
        </div>
      </div>
    </div>
  `;
}

/* ---------- 7. Kitchen Add-Ons Page (/addons) ---------- */
function renderAddonsPage() {
  const ad = state.addonsData || {};
  const canOrder = !!ad.can_order_addons;
  const win = ad.window || {};
  const items = ad.addons || [];
  let cartTotal = 0;
  let cartCount = 0;
  items.forEach(a => {
    const q = state.cart[a.id] || 0;
    cartCount += q;
    cartTotal += q * a.price;
  });

  return `
    <div style="animation:pageEnter 0.35s ease">
      <section class="web-banner">
        <div class="container" style="display:flex;justify-content:space-between;align-items:center;gap:16px;flex-wrap:wrap">
          <div>
            <h1>Kitchen Add-Ons</h1>
            <p>Extra protein &amp; homestyle sides packed hot inside your 1:00 PM lunch box.</p>
          </div>
          <span class="badge" style="background:rgba(255,255,255,0.16);color:#fff;padding:8px 16px;font-size:12.5px">
            ${canOrder ? '⚡ Booking Open • 8:00 AM – 11:00 AM' : '🕒 Available Daily • 8:00 AM – 11:00 AM'}
          </span>
        </div>
      </section>

      <div class="container" style="padding-bottom:36px">
        ${!ad.has_active_subscription ? `
          <div class="card" style="max-width:560px;margin:16px auto;text-align:center;padding:34px">
            <div style="width:66px;height:66px;margin:0 auto 14px;border-radius:18px;background:var(--sky);display:flex;align-items:center;justify-content:center;font-size:28px">🔒</div>
            <h2 style="margin:0 0 8px;color:var(--navy);font-size:20px">Subscribers-Only Kitchen Add-Ons</h2>
            <p style="margin:0 0 22px;color:var(--muted);font-size:14px;line-height:1.55">
              Add-ons can be booked only when you have an active Daily, Weekly, or Monthly subscription (between 8:00 AM and 11:00 AM).
            </p>
            <a href="/plans" class="btn-royal" onclick="return navRoute(event, '/plans', 'plans')">Choose a Subscription Plan →</a>
          </div>
        ` : `
          <div class="card" style="display:flex;align-items:center;gap:14px;margin-bottom:22px">
            <div style="width:46px;height:46px;border-radius:14px;background:${canOrder ? 'var(--sky)' : 'var(--nv-bg)'};display:flex;align-items:center;justify-content:center;font-size:22px">
              ${canOrder ? '⏱️' : '🔒'}
            </div>
            <div>
              <div style="font-weight:600;font-size:14.5px;color:${canOrder ? 'var(--royal)' : 'var(--nv)'}">
                ${canOrder ? 'Add-On Window Open Now' : 'Add-On Window Closed Now'}
              </div>
              <div id="addon_countdown" style="font-size:13px;color:var(--muted);margin-top:2px">
                ${canOrder ? 'Closes in: ' + fmtSec(win.seconds_remaining || 0) : 'Available daily between 8:00 AM to 11:00 AM.'}
              </div>
            </div>
          </div>

          <div class="split-layout">
            <div>
              <div class="grid-2" style="gap:14px">
                ${items.map(a => {
                  const qty = state.cart[a.id] || 0;
                  const thumb = a.image_url
                    ? `<img class="addon-thumb" src="${esc(a.image_url)}" alt="${esc(a.name)}" />`
                    : `<div class="addon-thumb">${a.non_veg_type === 'chicken' ? '🍗' : a.non_veg_type === 'fish' ? '🐟' : a.non_veg_type === 'eggs' ? '🥚' : '🥗'}</div>`;
                  return `
                    <div class="addon-card">
                      ${thumb}
                      <div style="flex:1;min-width:0">
                        <div style="font-weight:600;font-size:14.5px;color:var(--navy)">${esc(a.name)}</div>
                        <div style="font-size:12px;color:var(--muted);margin:3px 0 7px">${esc(a.description)}</div>
                        <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap">
                          <b style="color:var(--royal);font-size:15px">₹${Math.round(a.price)}</b>
                          <span class="badge blue" style="font-size:10.5px">${a.protein_g}g pro • ${a.calories} kcal</span>
                        </div>
                      </div>
                      ${canOrder ? (qty === 0
                        ? `<button class="btn-royal" style="padding:8px 15px;font-size:12.5px" onclick="updateCart(${a.id},1)">ADD</button>`
                        : `<div class="qty-box"><button onclick="updateCart(${a.id},-1)">-</button><span>${qty}</span><button onclick="updateCart(${a.id},1)">+</button></div>`)
                        : `<span class="badge" style="background:var(--bg);color:var(--muted)">Closed</span>`}
                    </div>
                  `;
                }).join('')}
              </div>
            </div>

            <div class="card">
              <h3 style="margin:0 0 8px;font-size:17px;color:var(--navy)">Add-On Tray</h3>
              <p style="margin:0 0 14px;font-size:12.5px;color:var(--muted)">Packed fresh with your 1:00 PM lunch delivery.</p>
              ${cartCount === 0 ? `
                <div style="padding:20px 0;text-align:center;color:var(--muted);font-size:13px">Select add-ons from the left to build your tray.</div>
              ` : `
                <div style="border-top:1px solid var(--border);padding-top:10px;margin-bottom:14px">
                  ${items.filter(a => (state.cart[a.id] || 0) > 0).map(a => `
                    <div style="display:flex;justify-content:space-between;font-size:13.5px;margin-bottom:8px">
                      <span>${esc(a.name)} ×${state.cart[a.id]}</span>
                      <b>₹${Math.round(a.price * state.cart[a.id])}</b>
                    </div>
                  `).join('')}
                  <div style="display:flex;justify-content:space-between;border-top:1px solid var(--border);padding-top:10px;margin-top:10px;font-size:16px;font-weight:600;color:var(--navy)">
                    <span>Total</span>
                    <span style="color:var(--royal)">₹${Math.round(cartTotal)}</span>
                  </div>
                </div>
                <div style="font-size:11.5px;color:var(--muted);margin-bottom:12px">🛡️ Secured by Razorpay Checkout (UPI, Cards, Netbanking)</div>
                <button class="btn-royal" style="width:100%" ${(!canOrder || state.payBusy) ? 'disabled' : ''} onclick="bookAddonsFromWeb()">${state.payBusy ? 'Opening Razorpay...' : `Pay ₹${Math.round(cartTotal)} &amp; Book Add-Ons`}</button>
              `}
            </div>
          </div>
        `}
      </div>
    </div>
  `;
}

/* ---------- 8. Executive Customer Profile Atelier (/profile) ---------- */
function renderProfilePage() {
  const u = state.user;
  const sub = state.activeSub;
  const taken = sub?.delivered_count || 0;
  const held = sub?.held_count || 0;
  const plansCount = (state.history || []).length || (sub ? 1 : 0);
  const now = new Date();
  const isPast8 = now.getHours() >= 8;
  const todayIso = new Date(now.getTime() - now.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
  const days = (sub?.calendar_days || []).filter(d => d.date >= todayIso);
  const matchedMenu = sub
    ? (state.menus || []).find(m => m.category === sub.category && (m.non_veg_type || 'none') === (sub.non_veg_type || 'none'))
      || (state.menus || []).find(m => m.category === sub.category)
    : null;
  const activeMenuTitle = (sub && sub.menu_title) || (matchedMenu && matchedMenu.title) || (sub ? (CAT_LABEL[sub.category] || sub.category) + ' Signature Box' : '');
  const activeMenuItems = (sub && Array.isArray(sub.menu_items) && sub.menu_items.length)
    ? sub.menu_items
    : ((matchedMenu && matchedMenu.items) || []);
  const canHoldPlan = Boolean(sub && (sub.plan_type === 'weekly' || sub.plan_type === 'monthly'));
  const minPickDate = isPast8
    ? new Date(now.getTime() - now.getTimezoneOffset() * 60000 + 86400000).toISOString().slice(0, 10)
    : todayIso;

  return `
    <div class="profile-atelier-wrap">
      <div class="container profile-atelier-layout">
        <aside class="profile-id-rail">
          <div style="text-align:center">
            <div class="profile-avatar-ring">
              <div class="profile-avatar-inner">${esc((u.name || 'M')[0].toUpperCase())}</div>
            </div>
            <span class="badge" style="background:rgba(245,158,11,0.22);border:1px solid rgba(245,158,11,0.45);color:#FDE68A;margin-bottom:8px">
              👑 ${sub ? esc(sub.plan_type.toUpperCase()) + ' MEMBER' : 'CUSTOMER MEMBER'}
            </span>
            <h1 class="serif" style="margin:0 0 4px;font-size:26px;font-weight:700;color:#fff">${esc(u.name)}</h1>
            <p style="margin:0;font-size:13.5px;color:rgba(255,255,255,0.8)">${esc(u.phone)}</p>
          </div>

          <div class="profile-rail-metrics">
            <div class="rail-metric-box">
              <div class="rail-metric-val">${taken}</div>
              <div class="rail-metric-lbl">Meals Taken</div>
            </div>
            <div class="rail-metric-box">
              <div class="rail-metric-val">${plansCount}</div>
              <div class="rail-metric-lbl">Plans</div>
            </div>
            <div class="rail-metric-box">
              <div class="rail-metric-val">${held}</div>
              <div class="rail-metric-lbl">Held Meals</div>
            </div>
          </div>

          ${sub ? `
            <div class="rail-active-box">
              <div style="font-size:10.5px;color:#FDE68A;font-weight:700;letter-spacing:0.08em;text-transform:uppercase">Active Tiffin Pass</div>
              <div class="serif" style="font-size:18px;font-weight:600;color:#fff;margin:3px 0">${esc(CAT_LABEL[sub.category] || sub.category)}</div>
              <div style="font-size:12px;color:rgba(255,255,255,0.82)">${esc(sub.start_date)} → ${esc(sub.effective_end_date)} • 1:00 PM</div>
              <a href="/plans" style="display:inline-block;margin-top:8px;font-size:12px;font-weight:600;color:#FDE68A" onclick="return navRoute(event, '/plans', 'plans')">Switch or Upgrade Plan →</a>
            </div>
          ` : `
            <div class="rail-active-box" style="text-align:center">
              <div style="font-size:13px;color:rgba(255,255,255,0.86);margin-bottom:10px">No active subscription yet</div>
              <a href="/plans" class="btn-ember" style="width:100%;padding:10px 16px;font-size:13px" onclick="return navRoute(event, '/plans', 'plans')">Choose Meal Plan →</a>
            </div>
          `}

          <div style="border-top:1px solid rgba(255,255,255,0.14);padding-top:14px">
            <button class="rail-link-btn" onclick="openInfoModal('Privacy Policy',['Your name, mobile number, and delivery address are used strictly for fresh 1:00 PM tiffin delivery and OTP verification.','Payment references are stored securely without retaining raw card credentials.','You may permanently delete your account and associated records anytime from this screen.'])">
              <span>🔒 Privacy Policy</span><span>→</span>
            </button>
            <button class="rail-link-btn" onclick="openInfoModal('Help & Support',['Daily Lunch Delivery: Freshly cooked meals are delivered hot by 1:00 PM daily.','Hold Meal Rule: Weekly & Monthly members can hold a meal day before 8:00 AM (+1 day carry-forward).','Add-Ons Window: Extra sides & protein add-ons can be ordered daily between 8:00 AM and 11:00 AM.','Support Email: ' + (PUBLIC_ENV_CONFIG.supportEmail || 'support@threemonkeys.kitchen'),'Kitchen Hub: ' + KITCHEN_CFG.address + ' (' + KITCHEN_CFG.radiusKm + ' km delivery radius).'])">
              <span>💬 Help &amp; Support</span><span>→</span>
            </button>
            <button class="rail-link-btn" onclick="openInfoModal('About Three Monkeys',['Three Monkeys — The Bachelor Flavours.','Freshly prepared Pure Veg, Non-Veg (Chicken & Eggs), and Macro-Tracked Gym meals cooked each morning with cold-pressed oils and zero preservatives.','Delivering across ' + KITCHEN_CFG.radiusKm + ' km around our Madhapur kitchen hub at 1:00 PM daily.','©2026 Navyara Media. All rights reserved.'])">
              <span>🐒 About Three Monkeys</span><span>→</span>
            </button>
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:10px">
              <button class="btn-ghost-white" style="padding:9px 12px;font-size:12.5px" onclick="logoutCustomer()">Logout</button>
              <button class="btn-ghost-white" style="padding:9px 12px;font-size:12.5px;border-color:rgba(253,164,175,0.6);color:#FECDD3" onclick="deleteAccountPrompt()">Delete</button>
            </div>
          </div>
        </aside>

        <div>
          <div class="hold-concierge-card" style="margin-bottom:22px">
            <div class="detail-card-cream-cap">
              <div>
                <div style="font-size:11px;font-weight:700;letter-spacing:0.08em;color:var(--royal);text-transform:uppercase">Current Membership</div>
                <h3 class="serif" style="margin:2px 0 0;font-size:21px;color:var(--navy)">Active Plan &amp; Menu</h3>
              </div>
              <span class="badge ${sub ? 'blue' : ''}" style="${sub ? 'background:var(--royal);color:#fff' : 'background:var(--nv-bg);color:var(--nv)'}">
                ${sub ? 'ACTIVE • ' + esc(sub.plan_type.toUpperCase()) : 'NO ACTIVE PLAN'}
              </span>
            </div>

            <div style="padding:22px">
              ${sub ? `
                <div style="background:linear-gradient(135deg,#041530 0%,var(--navy) 58%,var(--royal) 100%);color:#fff;border-radius:20px;padding:18px 20px;border:1px solid rgba(245,158,11,0.45);margin-bottom:14px">
                  <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:14px;flex-wrap:wrap;margin-bottom:12px">
                    <div>
                      <div style="font-size:11px;color:#FDE68A;font-weight:700;letter-spacing:0.06em;text-transform:uppercase">
                        ${esc(CAT_LABEL[sub.category] || sub.category)}${sub.non_veg_type && sub.non_veg_type !== 'none' ? ' • ' + esc(NV_LABEL[sub.non_veg_type] || sub.non_veg_type) : ''}
                      </div>
                      <div class="serif" style="font-size:21px;font-weight:700;color:#fff;margin-top:2px">${esc(activeMenuTitle)}</div>
                    </div>
                    <a href="/plans" class="btn-ghost-white" style="padding:7px 14px;font-size:12px" onclick="return navRoute(event, '/plans', 'plans')">Switch Plan →</a>
                  </div>
                  <div style="display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px;background:rgba(255,255,255,0.10);border:1px solid rgba(255,255,255,0.16);border-radius:14px;padding:11px 14px">
                    <div>
                      <div style="font-size:10.5px;color:rgba(255,255,255,0.72)">From Date</div>
                      <div style="font-size:13.5px;font-weight:700;color:#fff">${esc(sub.start_date)}</div>
                    </div>
                    <div>
                      <div style="font-size:10.5px;color:rgba(255,255,255,0.72)">To Date</div>
                      <div style="font-size:13.5px;font-weight:700;color:#FDE68A">${esc(sub.effective_end_date)}</div>
                    </div>
                    <div>
                      <div style="font-size:10.5px;color:rgba(255,255,255,0.72)">Remaining Meals</div>
                      <div style="font-size:13.5px;font-weight:700;color:#fff">${sub.remaining_meals ?? 0} left • 1:00 PM</div>
                    </div>
                  </div>
                </div>
                ${activeMenuItems.length ? `
                  <div>
                    <div style="font-size:12px;font-weight:700;color:var(--navy);margin-bottom:8px">Today's Menu Includes:</div>
                    <div style="display:flex;gap:7px;flex-wrap:wrap">
                      ${activeMenuItems.map(it => `<span class="badge blue" style="font-size:12px;padding:5px 11px">✓ ${esc(it)}</span>`).join('')}
                    </div>
                  </div>
                ` : ''}
              ` : `
                <div style="display:flex;justify-content:space-between;align-items:center;gap:14px;flex-wrap:wrap">
                  <div>
                    <div style="font-weight:600;color:var(--navy);font-size:15px">No Active Subscription</div>
                    <div style="font-size:13px;color:var(--muted);margin-top:3px">Subscribe to Pure Veg, Non-Veg, or Gym meals for 1:00 PM daily lunch delivery.</div>
                  </div>
                  <a href="/plans" class="btn-royal" style="padding:10px 18px;font-size:13px" onclick="return navRoute(event, '/plans', 'plans')">Explore Plans →</a>
                </div>
              `}
            </div>
          </div>

          <div class="hold-concierge-card" style="margin-bottom:22px">
            <div class="detail-card-cream-cap">
              <div>
                <div style="font-size:11px;font-weight:700;letter-spacing:0.08em;color:var(--royal);text-transform:uppercase">Plan History &amp; Active Pass</div>
                <h3 class="serif" style="margin:2px 0 0;font-size:21px;color:var(--navy)">My Plans (Active &amp; Taken)</h3>
              </div>
              <span class="badge blue">${(state.history || []).length} ${(state.history || []).length === 1 ? 'Plan' : 'Plans'}</span>
            </div>
            <div style="padding:22px">
              ${(state.history || []).length ? `
                <div style="display:grid;gap:12px">
                  ${(state.history || []).map(p => {
                    const isAct = p.status === 'active';
                    const pLabel = p.plan_type === 'daily' ? 'Daily Trial (1 Day)' : (p.plan_type === 'monthly' ? 'Monthly Pro (30 Days)' : 'Weekly Flex (7 Days)');
                    const cLabel = (CAT_LABEL[p.category] || p.category) + (p.non_veg_type && p.non_veg_type !== 'none' ? ' • ' + (NV_LABEL[p.non_veg_type] || p.non_veg_type) : '');
                    return `
                      <div style="padding:15px 17px;border-radius:16px;border:1.5px solid ${isAct ? 'var(--royal)' : 'var(--border)'};background:${isAct ? '#F8FBFF' : 'var(--bg)'}">
                        <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:12px;flex-wrap:wrap;margin-bottom:8px">
                          <div>
                            <div style="font-size:15px;font-weight:700;color:var(--navy)">${esc(pLabel)} • ${esc(cLabel)}</div>
                            <div style="font-size:12.5px;color:var(--muted);margin-top:2px">${esc(p.menu_title || cLabel + ' Signature Box')}</div>
                          </div>
                          <span class="badge ${isAct ? 'blue' : ''}" style="${isAct ? 'background:var(--royal);color:#fff' : 'background:rgba(15,23,42,0.08);color:var(--navy)'}">
                            ${isAct ? 'ACTIVE PLAN' : 'TAKEN • ' + esc((p.status || 'completed').toUpperCase())}
                          </span>
                        </div>
                        <div style="display:flex;gap:16px;flex-wrap:wrap;font-size:12.5px;color:var(--navy)">
                          <span>📅 <b>${esc(p.start_date)}</b> → <b>${esc(p.effective_end_date)}</b></span>
                          <span>💳 <b>₹${Math.round(p.amount_paid || 0)}</b> (${esc(p.payment_method || 'UPI')})</span>
                          <span>🍽️ ${isAct ? (p.remaining_meals ?? 0) + ' remaining' : (p.delivered_count ?? 0) + ' delivered'}${p.held_count ? ' • ' + p.held_count + ' held' : ''}</span>
                        </div>
                      </div>
                    `;
                  }).join('')}
                </div>
              ` : `
                <div style="display:flex;justify-content:space-between;align-items:center;gap:14px;flex-wrap:wrap">
                  <div style="font-size:13.5px;color:var(--muted)">No taken or active meal plans yet. Choose Daily Trial, Weekly Flex, or Monthly Pro to get started.</div>
                  <a href="/plans" class="btn-royal" style="padding:10px 18px;font-size:13px" onclick="return navRoute(event, '/plans', 'plans')">Choose Plan →</a>
                </div>
              `}
            </div>
          </div>

          <div class="hold-concierge-card" style="margin-bottom:22px">
              <div class="detail-card-cream-cap">
                <div>
                  <div style="font-size:11px;font-weight:700;letter-spacing:0.08em;color:var(--royal);text-transform:uppercase">Schedule Control</div>
                  <h3 class="serif" style="margin:2px 0 0;font-size:21px;color:var(--navy)">Hold Meal Concierge</h3>
                </div>
                <span class="badge blue">Cutoff: 8:00 AM</span>
              </div>

              <div style="padding:22px">
                <p style="margin:0 0 16px;font-size:13.5px;color:var(--muted);line-height:1.55">
                  ${!sub
                    ? 'Activate a Weekly or Monthly plan above to hold Today or any upcoming date before 8:00 AM (+1 day auto carry-forward).'
                    : sub.plan_type === 'daily'
                      ? 'Your active Daily Trial covers 1 day only. Day holds & carry-forward are available on Weekly and Monthly plans.'
                      : sub.today_is_held
                        ? 'Today\\'s lunch is paused and carried forward (+1 day). Effective end date: ' + esc(sub.effective_end_date) + '.'
                        : isPast8
                          ? 'Today\\'s 8:00 AM cutoff has passed. Pick an upcoming date below before 8:00 AM on that day (+1 day carry-forward).'
                          : 'Hold today\\'s lunch or select any upcoming date below before 8:00 AM (+1 day carry-forward).'}
                </p>

                <div class="hold-today-box">
                  <div>
                    <div style="font-size:11px;color:#FDE68A;font-weight:700;letter-spacing:0.06em">TODAY (${todayIso})</div>
                    <div style="font-size:15px;font-weight:600;margin-top:2px">
                      ${!sub
                        ? 'No Active Plan'
                        : sub.plan_type === 'daily'
                          ? 'Daily Trial • Upgrade to Weekly/Monthly to Hold'
                          : (sub.today_is_held ? 'Lunch Paused (+1 Day Carried Forward)' : (isPast8 ? 'Kitchen Prep Started (>8:00 AM)' : 'Scheduled for 1:00 PM Delivery'))}
                    </div>
                  </div>
                  <button class="${(sub && sub.today_is_held) ? 'btn-ghost-white' : 'btn-ember'}" style="padding:10px 18px;font-size:13px" ${(!canHoldPlan || isPast8) ? 'disabled' : ''} onclick="toggleHoldDate('${todayIso}', ${(sub && sub.today_is_held) ? 'true' : 'false'})">
                    ${!sub
                      ? 'Hold Today'
                      : sub.plan_type === 'daily'
                        ? 'Weekly / Monthly Only'
                        : (isPast8 ? 'Cutoff Passed' : (sub.today_is_held ? 'Resume Today' : 'Hold Today'))}
                  </button>
                </div>

                <div style="display:flex;gap:10px;align-items:center;flex-wrap:wrap;margin-bottom:16px;padding:12px 14px;background:var(--bg);border:1px solid var(--border);border-radius:16px">
                  <div style="flex:1;min-width:170px">
                    <label class="field-lbl" style="margin-bottom:4px">Select Specific Date to Hold</label>
                    <input id="hold_pick_date" type="date" class="field" style="margin-bottom:0;padding:9px 12px" min="${minPickDate}" max="${sub ? esc(sub.effective_end_date) : ''}" value="${minPickDate}" ${!canHoldPlan ? 'disabled' : ''} />
                  </div>
                  <button type="button" class="btn-royal" style="padding:11px 18px;font-size:13px;align-self:flex-end" ${!canHoldPlan ? 'disabled' : ''} onclick="holdSelectedCustomDate()">
                    Hold Selected Date
                  </button>
                  ${!canHoldPlan ? `<a href="/plans" class="btn-outline-blue" style="padding:10px 16px;font-size:12.5px;align-self:flex-end" onclick="return navRoute(event, '/plans', 'plans')">${sub ? 'Upgrade to Weekly/Monthly' : 'Choose Plan'}</a>` : ''}
                </div>

                ${canHoldPlan ? `
                  <div style="max-height:300px;overflow-y:auto;padding-right:4px">
                    ${days.map(d => {
                      const locked = d.date === todayIso && isPast8;
                      const dd = (d.date || '').split('-')[2] || '--';
                      return `
                        <div class="hold-day-row ${d.is_held ? 'held' : ''}">
                          <div style="display:flex;align-items:center;gap:12px">
                            <div class="cal-badge">
                              <span style="font-size:10px;font-weight:700;color:var(--royal);text-transform:uppercase">${esc((d.weekday || '').slice(0,3))}</span>
                              <span style="font-size:16px;font-weight:700;color:var(--navy)">${esc(dd)}</span>
                            </div>
                            <div>
                              <div style="font-weight:600;font-size:13.8px;color:var(--navy)">${d.date === todayIso ? 'Today (' + d.date + ')' : d.date}</div>
                              <div style="font-size:12px;color:${locked ? 'var(--nv)' : 'var(--muted)'}">
                                ${d.is_held ? 'Held • Carried forward +1 day' : (locked ? 'Cutoff passed (8:00 AM)' : 'Scheduled • Hold before 8:00 AM')}
                              </div>
                            </div>
                          </div>
                          <button class="${d.is_held ? 'btn-outline-blue' : 'btn-royal'}" style="padding:8px 16px;font-size:12.5px" ${locked ? 'disabled' : ''} onclick="toggleHoldDate('${d.date}', ${d.is_held ? 'true' : 'false'})">
                            ${d.is_held ? 'Resume' : 'Hold'}
                          </button>
                        </div>`;
                    }).join('')}
                  </div>
                ` : ''}
              </div>
            </div>

          <div class="hold-concierge-card">
              <div class="detail-card-cream-cap">
                <div>
                  <div style="font-size:11px;font-weight:700;letter-spacing:0.08em;color:var(--royal);text-transform:uppercase">Address Book &amp; Delivery Zone</div>
                  <h3 class="serif" style="margin:2px 0 0;font-size:21px;color:var(--navy)">Saved Delivery Addresses</h3>
                </div>
                <span class="badge blue">${(state.savedAddresses || []).length} Saved</span>
              </div>
              <div style="padding:22px">
                <div id="profile_zone_pill" class="${(u.distance_km != null && u.distance_km > KITCHEN_CFG.radiusKm) ? 'zone-banner-warn' : 'zone-banner-ok'}" style="margin:0 0 16px">
                  ${u.distance_km != null
                    ? (u.distance_km <= KITCHEN_CFG.radiusKm
                        ? `✓ Active Delivery Zone: Within ${KITCHEN_CFG.radiusKm} km (${Number(u.distance_km).toFixed(2)} km from Madhapur kitchen)`
                        : `🚫 We're coming soon to your place! (${Number(u.distance_km).toFixed(2)} km > ${KITCHEN_CFG.radiusKm} km)`)
                    : `📍 Delivery Location & Zone: Madhapur (${KITCHEN_CFG.radiusKm} km delivery radius)`}
                </div>

                ${(state.savedAddresses || []).length ? `
                  <div style="display:grid;gap:10px;margin-bottom:18px">
                    ${(state.savedAddresses || []).map(a => `
                      <div style="padding:13px 15px;border-radius:15px;border:1.5px solid ${a.is_default ? 'var(--royal)' : 'var(--border)'};background:${a.is_default ? '#F8FBFF' : 'var(--bg)'}">
                        <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:10px;flex-wrap:wrap">
                          <div style="flex:1;min-width:200px">
                            <div style="display:flex;align-items:center;gap:8px;margin-bottom:4px">
                              <span style="font-weight:700;font-size:13.5px;color:var(--navy)">📍 ${esc(a.label || 'Home')}</span>
                              ${a.is_default ? '<span class="badge blue" style="background:var(--royal);color:#fff;font-size:10.5px;padding:2px 8px">ACTIVE</span>' : ''}
                              ${a.distance_km != null ? `<span style="font-size:11.5px;color:var(--muted)">${Number(a.distance_km).toFixed(2)} km</span>` : ''}
                            </div>
                            <div style="font-size:13px;color:var(--navy);line-height:1.45">${esc(a.address)}</div>
                            ${(a.landmark || a.pincode) ? `<div style="font-size:12px;color:var(--muted);margin-top:2px">${[a.landmark, a.pincode].filter(Boolean).map(esc).join(' • ')}</div>` : ''}
                          </div>
                          <div style="display:flex;gap:8px;align-items:center">
                            ${!a.is_default ? `<button type="button" class="btn-outline-blue" style="padding:6px 12px;font-size:12px" onclick="selectSavedAddress(${a.id})">Deliver Here</button>` : ''}
                            ${(state.savedAddresses || []).length > 1 ? `<button type="button" style="background:none;color:var(--nv);font-size:12px;font-weight:600;padding:4px 6px" onclick="deleteSavedAddress(${a.id})">Remove</button>` : ''}
                          </div>
                        </div>
                      </div>
                    `).join('')}
                  </div>
                ` : ''}

                <button type="button" class="map-pick-btn" onclick="openMapPicker('profile')">
                  <span>🗺️ Pick / Change Address on Map (${KITCHEN_CFG.radiusKm} km Radius)</span>
                </button>

                <form onsubmit="saveProfile(event)" style="margin-top:12px">
                  <div style="display:grid;grid-template-columns:1fr 1.6fr;gap:12px">
                    <div>
                      <label class="field-lbl">Address Label</label>
                      <input id="p_addr_label" class="field" placeholder="Home / Office / Other" value="${esc(state.addrLabel || 'Home')}" />
                    </div>
                    <div>
                      <label class="field-lbl">Full Name</label>
                      <input id="p_name" class="field" placeholder="Full Name" value="${esc(u.name || '')}" required />
                    </div>
                  </div>
                  <label class="field-lbl">Delivery Address</label>
                  <input id="p_addr" class="field" placeholder="Delivery Address" value="${esc(u.address || '')}" required />
                  <div style="display:grid;grid-template-columns:1.3fr 1fr;gap:12px">
                    <div>
                      <label class="field-lbl">Landmark</label>
                      <input id="p_land" class="field" placeholder="Landmark" value="${esc(u.landmark || '')}" />
                    </div>
                    <div>
                      <label class="field-lbl">Pincode</label>
                      <input id="p_pin" class="field" placeholder="Pincode" value="${esc(u.pincode || '')}" />
                    </div>
                  </div>
                  <label class="field-lbl">Chef / Spice Notes</label>
                  <input id="p_notes" class="field" placeholder="Less spicy, no onion, extra sambar..." value="${esc(u.dietary_notes || '')}" />
                  <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:4px">
                    <button type="submit" class="btn-royal" style="padding:13px;font-size:13.5px">Update Active Address</button>
                    <button type="button" class="btn-outline-blue" style="padding:13px;font-size:13.5px" onclick="saveNewAddressToBook()">+ Save as New Address</button>
                  </div>
                </form>
              </div>
            </div>
        </div>
      </div>
    </div>
  `;
}

function render() {
  const root = document.getElementById('root');
  if (state.page === 'login') {
    root.innerHTML = renderLoginPage();
    return;
  }
  if (!state.user || state.page === 'landing') {
    root.innerHTML = renderLandingPage();
    return;
  }

  let content = '';
  if (state.page === 'detail') content = renderDetailPage();
  else if (state.page === 'plans') content = renderPlansPage();
  else if (state.page === 'addons') content = renderAddonsPage();
  else if (state.page === 'profile') content = renderProfilePage();
  else content = renderMenuPage();

  root.innerHTML = renderNavbar() + content + renderSiteLegalFooter();
}

/* ---------- Navigation & Per-Route Transitions ---------- */
async function navRoute(ev, url, pageKey) {
  if (ev) ev.preventDefault();
  state.profileMenuOpen = false;
  const stage = document.getElementById('home_stage') || document.getElementById('detail_stage');
  if (stage) stage.classList.add('anim-exit');
  window.history.pushState({}, '', url);
  const resolved = resolveRouteFromLocation();
  state.page = pageKey || resolved.mode;
  state.planCat = resolved.cat || state.planCat;
  state.planNv = resolved.nv || state.planNv;
  await loadActivePageApis();
  window.scrollTo({ top: 0 });
  render();
  return false;
}

function openAnimatedMeal(cat, ev) {
  if (ev) ev.preventDefault();
  const stage = document.getElementById('home_stage');
  if (stage) stage.classList.add('anim-exit');
  setTimeout(async () => {
    state.selectedCat = cat;
    state.page = 'detail';
    window.history.pushState({}, '', '/meal/' + encodeURIComponent(cat));
    await loadDetailPageData(cat, state.selectedNv);
    window.scrollTo({ top: 0 });
    render();
  }, 160);
  return false;
}

function backToHomeMenu(ev) {
  if (ev) ev.preventDefault();
  const stage = document.getElementById('detail_stage');
  if (stage) stage.classList.add('anim-exit');
  setTimeout(async () => {
    state.page = 'menu';
    window.history.pushState({}, '', '/home');
    await loadMenuPageData();
    window.scrollTo({ top: 0 });
    render();
  }, 150);
  return false;
}

async function switchDetailProtein(nv) {
  state.selectedNv = nv;
  await loadDetailPageData(state.selectedCat, nv);
  render();
}

window.addEventListener('popstate', async () => {
  const r = resolveRouteFromLocation();
  state.page = r.mode;
  state.selectedCat = r.cat;
  state.selectedNv = r.nv;
  await loadActivePageApis();
  render();
});

async function openRazorpayCheckout(orderPayload, verifyPayload, description, onVerified) {
  if (state.payBusy) return;
  if (typeof window.Razorpay !== 'function') {
    showToast('Razorpay Checkout SDK could not load. Please check your internet connection.', true);
    return;
  }
  state.payBusy = true;
  render();
  try {
    const order = await api('/api/create-order', {
      method: 'POST',
      body: JSON.stringify(orderPayload),
    });

    const enabledList = order.payment_methods_enabled || (PUBLIC_ENV_CONFIG && PUBLIC_ENV_CONFIG.paymentMethods) || ['upi', 'card', 'netbanking', 'wallet'];
    const methodFlags = {
      upi: enabledList.includes('upi'),
      card: enabledList.includes('card'),
      netbanking: enabledList.includes('netbanking'),
      wallet: enabledList.includes('wallet'),
    };

    const rzp = new window.Razorpay({
      key: order.key_id,
      amount: order.amount,
      currency: order.currency || 'INR',
      name: 'Three Monkeys Cloud Kitchen',
      description: description,
      image: '/admin/logo.png',
      order_id: order.order_id,
      method: methodFlags,
      prefill: {
        name: (state.user && state.user.name) || '',
        contact: (state.user && state.user.phone) || '',
      },
      theme: { color: '#0B4394' },
      modal: {
        ondismiss: () => {
          state.payBusy = false;
          showToast('Payment cancelled before completion.', true);
          render();
        },
      },
      handler: async (rzpRes) => {
        try {
          const verified = await api('/api/verify-payment', {
            method: 'POST',
            body: JSON.stringify(Object.assign({}, verifyPayload, {
              razorpay_order_id: rzpRes.razorpay_order_id,
              razorpay_payment_id: rzpRes.razorpay_payment_id,
              razorpay_signature: rzpRes.razorpay_signature,
            })),
          });
          state.payBusy = false;
          await onVerified(verified);
        } catch (err) {
          state.payBusy = false;
          showToast(err.message || 'Payment verification failed.', true);
          render();
        }
      },
    });

    rzp.on('payment.failed', (resp) => {
      state.payBusy = false;
      const reason = (resp && resp.error && (resp.error.description || resp.error.reason)) || 'Payment failed. Please try again.';
      showToast(reason, true);
      render();
    });

    rzp.open();
  } catch (e) {
    state.payBusy = false;
    showToast(e.message || 'Unable to initiate Razorpay order.', true);
    render();
  }
}

async function subscribeFromWeb() {
  if (!state.selectedPlan) { showToast('Please select a Daily, Weekly, or Monthly plan first.'); return; }
  const dInfo = getDailyBookingInfo();
  const minDate = dInfo.minDailyDate;
  const startDate = (state.planStartDate && state.planStartDate >= minDate) ? state.planStartDate : minDate;
  if (startDate === dInfo.todayIso && !dInfo.canBookToday) {
    showToast('Today is closed after 10:00 AM for all plans. Please select an upcoming date.', true);
    return;
  }
  const nv = (state.planCat === 'non_veg' || state.planCat === 'gym_non_veg') ? state.planNv : 'none';
  const baseBody = {
    order_type: 'subscription',
    plan_type: state.selectedPlan,
    category: state.planCat,
    non_veg_type: nv,
    meal_slot: 'lunch',
    start_date: startDate,
  };
  await openRazorpayCheckout(
    baseBody,
    Object.assign({}, baseBody, { payment_method: 'Razorpay' }),
    (CAT_LABEL[state.planCat] || state.planCat) + ' • ' + state.selectedPlan.toUpperCase() + ' (' + startDate + ')',
    async () => {
      await loadPlansPageData();
      showToast('Payment verified! Subscription activated starting ' + startDate + ' (1:00 PM).');
      render();
    }
  );
}

function updateCart(id, delta) {
  const next = (state.cart[id] || 0) + delta;
  if (next <= 0) delete state.cart[id];
  else state.cart[id] = Math.min(10, next);
  render();
}

async function bookAddonsFromWeb() {
  const items = Object.entries(state.cart).map(([id, qty]) => ({ addon_id: Number(id), quantity: qty }));
  if (!items.length) return;
  const baseBody = { order_type: 'addon', items };
  await openRazorpayCheckout(
    baseBody,
    Object.assign({}, baseBody, { payment_method: 'Razorpay' }),
    'Three Monkeys Kitchen Add-Ons (1:00 PM Lunch)',
    async () => {
      state.cart = {};
      await loadAddonsPageData();
      showToast('Payment verified! Add-ons booked for your 1:00 PM lunch.');
      render();
    }
  );
}

async function toggleHoldDate(dateIso, isHeld) {
  if (!state.activeSub) { showToast('Activate a Weekly or Monthly plan first.', true); return; }
  try {
    const res = await api('/api/subscriptions/' + state.activeSub.id + '/' + (isHeld ? 'unhold' : 'hold'), {
      method: 'POST',
      body: JSON.stringify({ hold_date: dateIso, reason: 'Web customer hold' }),
    });
    state.activeSub = res.subscription;
    showToast(res.message || 'Hold schedule updated!');
    render();
  } catch (e) { showToast(e.message, true); }
}

async function holdSelectedCustomDate() {
  const inp = document.getElementById('hold_pick_date');
  const val = inp ? inp.value : '';
  if (!val) { showToast('Please choose a date to hold.', true); return; }
  const isHeld = Boolean(state.activeSub && (state.activeSub.held_dates || []).includes(val));
  await toggleHoldDate(val, isHeld);
}

async function saveProfile(ev) {
  ev.preventDefault();
  const lat = state.profileLat ?? (state.user && state.user.latitude) ?? null;
  const lng = state.profileLng ?? (state.user && state.user.longitude) ?? null;
  if (lat != null && lng != null && calcDistanceKm(KITCHEN_CFG.lat, KITCHEN_CFG.lng, lat, lng) > KITCHEN_CFG.radiusKm) {
    showToast("We're coming soon to your place! Currently we deliver within 6 km of Madhapur.", true);
    return;
  }
  try {
    const res = await api('/api/users/me', {
      method: 'PUT',
      body: JSON.stringify({
        name: document.getElementById('p_name').value,
        address: document.getElementById('p_addr').value,
        landmark: document.getElementById('p_land').value,
        pincode: document.getElementById('p_pin').value,
        latitude: lat,
        longitude: lng,
        dietary_notes: document.getElementById('p_notes').value,
      }),
    });
    state.user = res.user;
    state.savedAddresses = res.addresses || state.savedAddresses || [];
    state.profileLat = res.user.latitude ?? null;
    state.profileLng = res.user.longitude ?? null;
    state.profileDistKm = res.user.distance_km ?? null;
    showToast('Delivery address updated!');
    render();
  } catch (e) { showToast(e.message, true); }
}

async function saveNewAddressToBook() {
  const lat = state.profileLat ?? state.user?.latitude ?? null;
  const lng = state.profileLng ?? state.user?.longitude ?? null;
  const distKm = state.profileDistKm ?? ((lat != null && lng != null) ? distanceKmFromKitchen(lat, lng) : null);
  if (distKm != null && !isWithinKitchenZone(lat, lng)) {
    showToast(comingSoonMsg(distKm), true);
    return;
  }
  const addressVal = (document.getElementById('p_addr')?.value || '').trim();
  if (!addressVal) {
    showToast('Please enter or pick a delivery address', true);
    return;
  }
  const labelVal = (document.getElementById('p_addr_label')?.value || 'Home').trim() || 'Home';
  state.addrLabel = labelVal;
  try {
    const res = await api('/api/users/me/addresses', {
      method: 'POST',
      body: JSON.stringify({
        label: labelVal,
        name: (document.getElementById('p_name')?.value || '').trim(),
        address: addressVal,
        landmark: (document.getElementById('p_land')?.value || '').trim(),
        pincode: (document.getElementById('p_pin')?.value || '').trim(),
        latitude: lat,
        longitude: lng,
        dietary_notes: (document.getElementById('p_notes')?.value || '').trim(),
        make_default: true,
      }),
    });
    state.user = res.user;
    state.savedAddresses = res.addresses || [];
    state.profileLat = res.user.latitude ?? null;
    state.profileLng = res.user.longitude ?? null;
    state.profileDistKm = res.user.distance_km ?? null;
    showToast('New address saved to Address Book!');
    render();
  } catch (e) { showToast(e.message, true); }
}

async function selectSavedAddress(addrId) {
  try {
    const res = await api('/api/users/me/addresses/' + addrId + '/select', { method: 'PUT' });
    state.user = res.user;
    state.savedAddresses = res.addresses || [];
    state.profileLat = res.user.latitude ?? null;
    state.profileLng = res.user.longitude ?? null;
    state.profileDistKm = res.user.distance_km ?? null;
    showToast('Active delivery address switched!');
    render();
  } catch (e) { showToast(e.message, true); }
}

async function deleteSavedAddress(addrId) {
  try {
    const res = await api('/api/users/me/addresses/' + addrId, { method: 'DELETE' });
    state.user = res.user;
    state.savedAddresses = res.addresses || [];
    showToast('Address removed from Address Book');
    render();
  } catch (e) { showToast(e.message, true); }
}

function openNotificationsModal() {
  state.unreadNotifs = 0;
  openModal(`
    <div style="display:flex;align-items:center;gap:11px;margin-bottom:6px">
      <div style="width:40px;height:40px;border-radius:13px;background:var(--sky);border:1px solid var(--border);display:flex;align-items:center;justify-content:center;font-size:18px">🔔</div>
      <div>
        <h3 style="margin:0;color:var(--navy);font-weight:700;font-size:18px">Notifications</h3>
        <p style="margin:2px 0 0;font-size:12px;color:var(--muted)">Kitchen alerts &amp; daily menu updates.</p>
      </div>
    </div>
    <div style="margin-top:14px">
      ${state.notifications.length === 0 ? '<div class="glass-notif-card" style="text-align:center;color:var(--muted);padding:26px 14px">No notifications right now</div>' : state.notifications.map(n => `
        <div class="glass-notif-card">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:7px">
            <span class="badge blue" style="background:var(--sky);color:var(--royal)">${esc((n.notif_type || 'ALERT').toUpperCase())}</span>
            <button style="background:var(--bg);border:1px solid var(--border);color:var(--muted);padding:4px 10px;border-radius:999px;font-size:11.5px;font-weight:600" onclick="dismissNotif(${n.id})">Dismiss</button>
          </div>
          <div style="font-weight:700;font-size:14.5px;color:var(--navy)">${esc(n.title)}</div>
          <div style="font-size:12.5px;color:var(--muted);margin-top:4px;line-height:1.45">${esc(n.body)}</div>
        </div>
      `).join('')}
    </div>
  `, false, true);
  render();
}

async function dismissNotif(id) {
  try {
    await api('/api/notifications/' + id, { method: 'DELETE' });
    state.notifications = state.notifications.filter(n => n.id !== id);
    openNotificationsModal();
  } catch (e) { showToast(e.message, true); }
}

function openInfoModal(title, lines) {
  openModal(`
    <h3 style="margin:0 0 12px;color:var(--navy);font-weight:600">${esc(title)}</h3>
    ${lines.map(l => `<p style="font-size:13.5px;color:var(--muted);line-height:1.55;margin:0 0 10px">${esc(l)}</p>`).join('')}
  `);
}

function logoutCustomer() {
  localStorage.removeItem('tm_cust_token');
  if (wsConn) wsConn.close();
  window.location.replace('/');
}

async function deleteAccountPrompt() {
  if (!confirm('Permanently delete your Three Monkeys account and subscription history?')) return;
  try {
    await api('/api/users/me', { method: 'DELETE' });
    logoutCustomer();
  } catch (e) { showToast(e.message, true); }
}

bootstrap();
</script>
</body>
</html>"""
    return (
        html.replace("__PAGE_MODE__", mode_safe)
        .replace("__CATEGORY__", cat_safe)
        .replace("__RZP_SCRIPT_URL__", rzp_script_url)
        .replace("__PUBLIC_ENV_CONFIG__", _json.dumps(public_env_cfg))
    )
