def render_admin_page(active_nav: str) -> str:
    if active_nav == "login":
        return """<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Three Monkeys Admin • Login</title>
  <link rel="icon" href="/admin/logo.png" />
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
  <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" />
  <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
  <style>
    :root {
      --bg:#0f1216; --card:#1b2028; --border:#2b323d; --text:#f8fafc; --muted:#94a3b8;
      --ember:#ff6b2c; --amber:#f59e0b; --red:#ef4444;
    }
    * { box-sizing:border-box; font-family:'Plus Jakarta Sans',system-ui,-apple-system,sans-serif; }
    body {
      margin:0; min-height:100vh; background:radial-gradient(circle at top,#1c212b 0%,#0f1216 70%);
      color:var(--text); display:flex; align-items:center; justify-content:center; padding:20px;
    }
    .login-card {
      width:100%; max-width:410px; background:var(--card); border:1px solid var(--border);
      border-radius:22px; padding:30px 26px; box-shadow:0 24px 60px rgba(0,0,0,.45);
    }
    .brand { display:flex; align-items:center; gap:14px; margin-bottom:22px; }
    .brand-logo {
      width:52px; height:52px; border-radius:14px; object-fit:cover;
      background:#f7f2e7; border:1px solid var(--border); flex-shrink:0;
    }
    h1 { margin:0; font-size:20px; font-weight:800; }
    .sub { margin:3px 0 0; font-size:12.5px; color:var(--muted); }
    label { font-size:12px; color:var(--muted); font-weight:600; display:block; margin-bottom:6px; }
    input {
      width:100%; background:#101318; border:1px solid var(--border); color:var(--text);
      padding:12px 13px; border-radius:11px; margin-bottom:14px; font-size:14px;
    }
    button {
      width:100%; background:linear-gradient(135deg,#e85d04,#ff6b2c); color:#fff; border:none; padding:12px 16px;
      border-radius:11px; font-weight:700; font-size:14px; cursor:pointer; margin-top:4px;
    }
    button:disabled { opacity:.6; cursor:not-allowed; }
    .err {
      display:none; background:rgba(239,68,68,.14); border:1px solid rgba(239,68,68,.35);
      color:#fca5a5; padding:10px 12px; border-radius:10px; font-size:12.5px; margin-bottom:14px;
    }
    .hint { margin-top:16px; font-size:12px; color:var(--muted); text-align:center; }
  </style>
</head>
<body>
  <div class="login-card">
    <div class="brand">
      <img src="/admin/logo.png" alt="Three Monkeys Logo" class="brand-logo" />
      <div>
        <h1>Three Monkeys Admin</h1>
        <p class="sub">Ancient recipes in modern hands • Kitchen Portal</p>
      </div>
    </div>
    <div id="err_box" class="err"></div>
    <form onsubmit="handleAdminLogin(event)">
      <label for="a_user">Username</label>
      <input id="a_user" type="text" placeholder="admin" autocomplete="username" required />
      <label for="a_pass">Password</label>
      <input id="a_pass" type="password" placeholder="••••••••" autocomplete="current-password" required />
      <button id="login_btn" type="submit">Sign In to Admin</button>
    </form>
    <div class="hint">Authorized kitchen managers only</div>
  </div>
<script>
if (localStorage.getItem('tm_admin_token')) {
  window.location.replace('/admin');
}
async function handleAdminLogin(e) {
  e.preventDefault();
  const btn = document.getElementById('login_btn');
  const errBox = document.getElementById('err_box');
  errBox.style.display = 'none';
  btn.disabled = true;
  btn.textContent = 'Signing in...';
  try {
    const res = await fetch('/api/admin/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        username: document.getElementById('a_user').value.trim(),
        password: document.getElementById('a_pass').value
      })
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) {
      throw new Error(data.detail || 'Invalid username or password');
    }
    localStorage.setItem('tm_admin_token', data.token);
    localStorage.setItem('tm_admin_user', data.username || 'admin');
    window.location.replace('/admin');
  } catch (err) {
    errBox.textContent = err.message || 'Login failed';
    errBox.style.display = 'block';
    btn.disabled = false;
    btn.textContent = 'Sign In to Admin';
  }
}
</script>
</body>
</html>"""

    nav_items = [
        ("overview", "/admin", "📊", "Overview"),
        ("users", "/admin/users", "👥", "Register Users"),
        ("subscriptions", "/admin/subscriptions", "📦", "Subscription Taken"),
        ("pricing", "/admin/pricing", "💳", "Subscription Prices"),
        ("menu", "/admin/menu", "🍽️", "Subscription Menu"),
        ("addons", "/admin/addons", "🥗", "Add On Menu"),
        ("banners", "/admin/banners", "🖼️", "Banners"),
        ("notifications", "/admin/notifications", "🔔", "Push Notifications"),
        ("delivery_zone", "/admin/delivery-zone", "📍", "Address Restriction"),
    ]
    nav_html = "\n".join(
        f'<a href="{href}" class="nav-item {"active" if key == active_nav else ""}">'
        f'<span class="nav-ico">{ico}</span><span>{label}</span></a>'
        for key, href, ico, label in nav_items
    )

    page_titles = {
        "overview": ("Overview", "Live meal prep counts, active subscribers, add-ons & kitchen KPIs"),
        "users": ("Register Users", "All registered customers with phone, delivery address & meal preferences"),
        "subscriptions": ("Subscription Taken", "Hold/Remaining/Taken counts & held meals kitchen preparation schedule"),
        "pricing": ("Subscription Prices", "Update Daily, Weekly & Monthly plan rates across all food categories"),
        "menu": ("Subscription Menu", "Publish immediately or schedule daily subscription menus for 8:00 AM"),
        "addons": ("Add On Menu", "Manage daily 8:00 AM – 11:00 AM add-on dishes & track customer add-on orders"),
        "banners": ("App Banners", "Create & manage Top Hero and Bottom Promo banners shown inside the mobile app"),
        "notifications": ("Push Notifications", "Send Out for Delivery alerts to all users & broadcast custom kitchen updates"),
        "delivery_zone": ("Address Restriction & 6 km Zone", "Configure kitchen coordinates, OpenStreetMap radius limit & reset back to Madhapur"),
    }
    title, subtitle = page_titles.get(active_nav, page_titles["overview"])

    return f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Three Monkeys Admin • {title}</title>
  <link rel="icon" href="/admin/logo.png" />
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
  <link rel="stylesheet" href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css" />
  <script src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"></script>
  <style>
    :root {{
      --bg:#0f1216; --sidebar:#151920; --card:#1b2028; --card-alt:#212731;
      --border:#2b323d; --text:#f8fafc; --muted:#94a3b8;
      --ember:#ff6b2c; --ember-soft:rgba(255,107,44,.14);
      --green:#10b981; --green-soft:rgba(16,185,129,.14);
      --red:#ef4444; --red-soft:rgba(239,68,68,.14);
      --amber:#f59e0b;
    }}
    * {{ box-sizing:border-box; font-family:'Plus Jakarta Sans',system-ui,-apple-system,sans-serif; }}
    body {{ margin:0; background:var(--bg); color:var(--text); display:flex; min-height:100vh; }}
    .sidebar {{
      width:268px; background:var(--sidebar); border-right:1px solid var(--border);
      padding:22px 16px; display:flex; flex-direction:column; position:sticky; top:0; height:100vh;
    }}
    .brand {{ display:flex; align-items:center; gap:12px; padding:4px 8px 22px; border-bottom:1px solid var(--border); margin-bottom:18px; }}
    .brand-logo {{
      width:44px; height:44px; border-radius:12px; object-fit:cover;
      background:#f7f2e7; border:1px solid var(--border); flex-shrink:0;
    }}
    .brand-name {{ font-weight:800; font-size:15px; letter-spacing:.04em; }}
    .brand-sub {{ font-size:11px; color:var(--muted); }}
    .nav {{ display:flex; flex-direction:column; gap:6px; flex:1; overflow-y:auto; }}
    .nav-item {{
      display:flex; align-items:center; gap:12px; padding:11px 13px; border-radius:12px;
      color:var(--muted); text-decoration:none; font-weight:600; font-size:13.5px; transition:.15s;
    }}
    .nav-item:hover {{ background:var(--card); color:var(--text); }}
    .nav-item.active {{ background:var(--ember-soft); color:var(--ember); font-weight:700; }}
    .nav-ico {{ font-size:16px; width:20px; text-align:center; }}
    .logout-wrap {{
      margin-top:auto; padding-top:14px; border-top:1px solid var(--border);
    }}
    .logout-btn {{
      width:100%; background:var(--red-soft); color:#fca5a5; border:1px solid rgba(239,68,68,.35);
      padding:11px 14px; border-radius:12px; font-weight:700; font-size:13.5px; cursor:pointer;
      display:flex; align-items:center; justify-content:center; gap:8px;
    }}
    .logout-btn:hover {{ background:var(--red); color:#fff; }}
    .main {{ flex:1; padding:26px 30px; max-width:1280px; overflow-x:hidden; }}
    .topbar {{ display:flex; justify-content:space-between; align-items:flex-start; gap:16px; margin-bottom:24px; flex-wrap:wrap; }}
    .topbar h1 {{ margin:0; font-size:22px; font-weight:800; }}
    .topbar p {{ margin:4px 0 0; color:var(--muted); font-size:13px; }}
    .actions {{ display:flex; gap:10px; align-items:center; flex-wrap:wrap; }}
    .grid-kpi {{ display:grid; grid-template-columns:repeat(auto-fit,minmax(175px,1fr)); gap:14px; margin-bottom:22px; }}
    .card {{ background:var(--card); border:1px solid var(--border); border-radius:16px; padding:18px; margin-bottom:18px; }}
    .kpi-lbl {{ font-size:11px; text-transform:uppercase; letter-spacing:.06em; color:var(--muted); font-weight:700; }}
    .kpi-val {{ font-size:27px; font-weight:800; margin-top:6px; }}
    .cols-2 {{ display:grid; grid-template-columns:1fr 1fr; gap:18px; }}
    @media(max-width:960px) {{
      body {{ flex-direction:column; }}
      .sidebar {{ width:100%; height:auto; position:relative; }}
      .cols-2 {{ grid-template-columns:1fr; }}
    }}
    label {{ font-size:12px; color:var(--muted); font-weight:600; display:block; margin-bottom:5px; }}
    input,select,textarea {{
      width:100%; background:#101318; border:1px solid var(--border); color:var(--text);
      padding:10px 12px; border-radius:10px; margin-bottom:12px; font-size:13.5px;
    }}
    button {{
      background:var(--ember); color:#fff; border:none; padding:10px 16px; border-radius:10px;
      font-weight:700; font-size:13px; cursor:pointer;
    }}
    button.sec {{ background:var(--card-alt); border:1px solid var(--border); }}
    button.green {{ background:var(--green); }}
    button.red {{ background:var(--red); }}
    .pill {{ display:inline-block; padding:4px 10px; border-radius:999px; font-size:11.5px; font-weight:700; background:var(--ember-soft); color:var(--ember); }}
    .pill.green {{ background:var(--green-soft); color:var(--green); }}
    .pill.red {{ background:var(--red-soft); color:#fca5a5; }}
    .pill.amber {{ background:rgba(245,158,11,.18); color:#fbbf24; }}
    table {{ width:100%; border-collapse:collapse; font-size:13px; }}
    th,td {{ padding:11px 10px; border-bottom:1px solid var(--border); text-align:left; vertical-align:top; }}
    th {{ color:var(--muted); font-size:11.5px; text-transform:uppercase; letter-spacing:.05em; }}
    .toast {{
      position:fixed; bottom:22px; right:22px; background:var(--green); color:#fff;
      padding:12px 18px; border-radius:12px; font-weight:700; display:none; z-index:99;
      box-shadow:0 12px 32px rgba(0,0,0,.45);
    }}
  </style>
</head>
<body>
  <aside class="sidebar">
    <div class="brand">
      <img src="/admin/logo.png" alt="Three Monkeys Logo" class="brand-logo" />
      <div>
        <div class="brand-name">THREE MONKEYS</div>
        <div class="brand-sub">Cloud Kitchen Admin</div>
      </div>
    </div>
    <nav class="nav">
      {nav_html}
    </nav>
    <div class="logout-wrap">
      <button class="logout-btn" onclick="logoutAdmin()">🚪 Logout</button>
    </div>
  </aside>

  <main class="main">
    <div class="topbar">
      <div>
        <h1>{title}</h1>
        <p>{subtitle}</p>
      </div>
      <div class="actions">
        <span id="clock_pill" class="pill">Kitchen Clock: --:--</span>
        <button class="sec" onclick="toggleDemoClock()">Toggle 09:30 AM Test Clock</button>
      </div>
    </div>
    <div id="content"></div>
  </main>
  <div id="toast" class="toast"></div>

<script>
const PAGE = "{active_nav}";
let DEMO_CLOCK = false;

if (!localStorage.getItem('tm_admin_token')) {{
  window.location.replace('/admin/login');
}}

function hdr() {{
  return {{
    'Content-Type': 'application/json',
    'X-Admin-Token': localStorage.getItem('tm_admin_token') || ''
  }};
}}

function toast(msg, ok=true) {{
  const el = document.getElementById('toast');
  el.textContent = msg;
  el.style.background = ok ? '#10b981' : '#ef4444';
  el.style.display = 'block';
  setTimeout(()=> el.style.display='none', 3200);
}}

async function api(url, opts={{}}) {{
  const res = await fetch(url, {{ ...opts, headers: {{ ...hdr(), ...(opts.headers||{{}}) }} }});
  if (res.status === 401) {{
    localStorage.removeItem('tm_admin_token');
    localStorage.removeItem('tm_admin_user');
    window.location.replace('/admin/login');
    throw new Error('Session expired');
  }}
  if (!res.ok) {{
    const err = await res.json().catch(()=>({{detail:'Request failed'}}));
    toast(err.detail || 'Error', false);
    throw new Error(err.detail || 'Error');
  }}
  return res.json();
}}

async function logoutAdmin() {{
  try {{
    await fetch('/api/admin/auth/logout', {{ method:'POST', headers: hdr() }});
  }} catch (_) {{}}
  localStorage.removeItem('tm_admin_token');
  localStorage.removeItem('tm_admin_user');
  window.location.replace('/admin/login');
}}

async function toggleDemoClock() {{
  DEMO_CLOCK = !DEMO_CLOCK;
  const r = await api('/api/admin/settings/clock', {{
    method:'POST', body:JSON.stringify({{ demo_clock_enabled: DEMO_CLOCK, demo_clock_time: '09:30' }})
  }});
  toast('Clock updated: ' + r.window.kitchen_time);
  initPage();
}}

function updateClockPill(w) {{
  if (!w) return;
  DEMO_CLOCK = !!w.is_demo_clock;
  document.getElementById('clock_pill').textContent =
    'Kitchen Clock: ' + w.kitchen_time + (w.is_demo_clock ? ' (DEMO)' : ' (LIVE)');
}}

function esc(v) {{
  return String(v ?? '').replace(/[&<>"']/g, c => ({{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}}[c]));
}}

async function renderOverview() {{
  const d = await api('/api/admin/dashboard');
  updateClockPill(d.window);
  const k = d.kpis;
  const prepBadges = Object.entries(d.prep_breakdown || {{}})
    .map(([key,v]) => `<span class="pill" style="margin:4px">${{esc(key)}}: <b>${{v}}</b></span>`).join('') || '<span style="color:var(--muted)">No meals scheduled today.</span>';
  const addonRows = Object.entries(d.addon_prep_summary || {{}})
    .map(([name,q]) => `<span class="pill green" style="margin:4px">${{esc(name)}}: <b>${{q}}</b></span>`).join('') || '<span style="color:var(--muted)">No add-on orders yet today.</span>';

  document.getElementById('content').innerHTML = `
    <div class="grid-kpi">
      <div class="card"><div class="kpi-lbl">Meals To Cook Today</div><div class="kpi-val" style="color:var(--amber)">${{k.meals_to_cook_today}}</div></div>
      <div class="card"><div class="kpi-lbl">Held / Paused Today</div><div class="kpi-val" style="color:var(--red)">${{k.held_meals_today}}</div></div>
      <div class="card"><div class="kpi-lbl">Active Subscribers</div><div class="kpi-val" style="color:var(--green)">${{k.active_subscribers}}</div></div>
      <div class="card"><div class="kpi-lbl">Registered Users</div><div class="kpi-val">${{k.total_users}}</div></div>
      <div class="card"><div class="kpi-lbl">Add-On Orders Today</div><div class="kpi-val">${{k.today_addon_orders}}</div></div>
      <div class="card"><div class="kpi-lbl">Total Revenue</div><div class="kpi-val">₹${{Math.round(k.total_revenue)}}</div></div>
    </div>
    <div class="cols-2">
      <div class="card">
        <h3 style="margin-top:0">Today's Meal Prep Breakdown</h3>
        <p style="color:var(--muted);font-size:12.5px">Automatically excludes days put on Hold by subscribers.</p>
        ${{prepBadges}}
      </div>
      <div class="card">
        <h3 style="margin-top:0">8:00 AM – 11:00 AM Add-On Prep Queue</h3>
        <p style="color:var(--muted);font-size:12.5px">Window status: <b>${{d.window.is_before_cutoff ? 'OPEN (8:00 AM - 11:00 AM)' : 'CLOSED'}}</b></p>
        ${{addonRows}}
      </div>
    </div>`;
}}

async function renderUsers() {{
  const d = await api('/api/admin/users');
  const users = d.users || [];
  document.getElementById('content').innerHTML = `
    <div class="card">
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:14px">
        <h3 style="margin:0">Registered Users (${{users.length}})</h3>
        <button class="sec" onclick="renderUsers()">Refresh</button>
      </div>
      ${{users.length === 0 ? '<p style="color:var(--muted)">No registered customers found yet.</p>' : `
      <table>
        <thead><tr><th>Name & Phone</th><th>Delivery Address</th><th>Preference</th><th>Subscriptions</th><th>Joined</th></tr></thead>
        <tbody>
          ${{users.map(u => `
            <tr>
              <td><b>${{esc(u.name || 'Customer')}}</b><br/><span style="color:var(--muted)">${{esc(u.phone)}}</span></td>
              <td>${{esc(u.address || '-')}}<br/><span style="color:var(--muted);font-size:11.5px">${{esc(u.landmark || '')}} ${{esc(u.pincode || '')}}</span>${{u.distance_km != null ? `<br/><span class="pill ${{u.distance_km <= 6 ? 'green' : 'red'}}" style="margin-top:4px">${{Number(u.distance_km).toFixed(2)}} km</span>` : ''}}</td>
              <td><span class="pill">${{esc(u.preferred_category)}}${{u.preferred_non_veg && u.preferred_non_veg!=='none' ? ' • ' + esc(u.preferred_non_veg) : ''}}</span></td>
              <td>${{u.subscription_count || 0}} plan(s)</td>
              <td style="color:var(--muted)">${{esc(u.created_at)}}</td>
            </tr>`).join('')}}
        </tbody>
      </table>`}}
    </div>`;
}}

async function renderSubscriptions() {{
  const d = await api('/api/admin/subscriptions');
  const subs = d.subscriptions || [];
  const holds = d.holds || [];
  const hs = d.hold_summary || {{ today_holds: 0, upcoming_holds: 0, total_holds: 0 }};

  document.getElementById('content').innerHTML = `
    <div class="card">
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:14px">
        <h3 style="margin:0">Subscriptions Taken (${{subs.length}})</h3>
        <button class="sec" onclick="renderSubscriptions()">Refresh</button>
      </div>
      ${{subs.length === 0 ? '<p style="color:var(--muted)">No subscriptions purchased yet.</p>' : `
      <table>
        <thead>
          <tr>
            <th>Subscriber</th>
            <th>Plan &amp; Meal Type</th>
            <th>Dates &amp; Status</th>
            <th>Hold Meals Count</th>
            <th>Remaining Meals Count</th>
            <th>Taken Meals Count</th>
            <th>Paid</th>
          </tr>
        </thead>
        <tbody>
          ${{subs.map(s => {{
            const active = s.status === 'active';
            return `
            <tr>
              <td><b>${{esc(s.user_name || 'Customer')}}</b><br/><span style="color:var(--muted)">${{esc(s.user_phone)}}</span></td>
              <td>
                <b>${{esc((s.plan_type || '').toUpperCase())}}</b><br/>
                <span class="pill" style="margin-top:4px">${{esc(s.category)}}${{s.non_veg_type && s.non_veg_type!=='none' ? ' • ' + esc(s.non_veg_type) : ''}}</span>
              </td>
              <td>${{esc(s.start_date)}} → <b>${{esc(s.effective_end_date)}}</b><br/><span class="pill ${{active ? 'green' : ''}}">${{active ? 'ACTIVE' : 'COMPLETED'}}</span></td>
              <td><span class="pill ${{(s.held_count || 0) > 0 ? 'red' : ''}}">${{s.held_count ?? 0}} held</span></td>
              <td><b style="color:var(--amber);font-size:15px">${{s.remaining_meals ?? 0}}</b></td>
              <td><b style="color:var(--green);font-size:15px">${{s.delivered_count ?? 0}}</b></td>
              <td><b>₹${{Math.round(s.amount_paid || 0)}}</b><br/><span style="color:var(--muted);font-size:11px">${{esc(s.payment_ref)}}</span></td>
            </tr>`;
          }}).join('')}}
        </tbody>
      </table>`}}
    </div>

    <div class="card">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:12px;flex-wrap:wrap;margin-bottom:14px">
        <div>
          <h3 style="margin:0 0 6px">Hold Meals &amp; Kitchen Meal Preparation Guide (${{holds.length}})</h3>
          <p style="margin:0;color:var(--muted);font-size:13px">
            Based on these held meals, the kitchen will skip preparation on the hold date and prepare meals accordingly (held days are carried forward).
          </p>
        </div>
        <div style="display:flex;gap:8px;flex-wrap:wrap">
          <span class="pill red">Skipped Today: <b>${{hs.today_holds}}</b></span>
          <span class="pill">Upcoming Holds: <b>${{hs.upcoming_holds}}</b></span>
        </div>
      </div>
      ${{holds.length === 0 ? '<p style="color:var(--muted)">No meals currently put on hold. All active subscribers are scheduled for preparation.</p>' : `
      <table>
        <thead>
          <tr>
            <th>User</th>
            <th>Hold Meal Type</th>
            <th>Date of Hold</th>
            <th>Kitchen Prep Action</th>
          </tr>
        </thead>
        <tbody>
          ${{holds.map(h => `
            <tr>
              <td><b>${{esc(h.user_name || 'Customer')}}</b><br/><span style="color:var(--muted)">${{esc(h.user_phone)}}</span></td>
              <td>
                <span class="pill">${{esc(h.category)}}${{h.non_veg_type && h.non_veg_type!=='none' ? ' • ' + esc(h.non_veg_type) : ''}}</span>
                <div style="color:var(--muted);font-size:11.5px;margin-top:4px">${{esc((h.plan_type || '').toUpperCase())}} • ${{esc(h.meal_slot || 'lunch')}}</div>
              </td>
              <td><b>${{esc(h.hold_date)}}</b></td>
              <td>
                <span class="pill ${{String(h.prep_note || '').includes('Today') ? 'red' : ''}}">${{esc(h.prep_note || 'Skip preparation on hold date')}}</span>
                ${{h.reason ? `<div style="color:var(--muted);font-size:11.5px;margin-top:4px">${{esc(h.reason)}}</div>` : ''}}
              </td>
            </tr>`).join('')}}
        </tbody>
      </table>`}}
    </div>`;
}}

async function renderPricing() {{
  const d = await api('/api/admin/pricing');
  const cats = [
    ['veg','Pure Vegetarian'],
    ['non_veg','Non-Veg (Chicken / Fish / Eggs)'],
    ['gym_veg','Gym Veg (High Protein)'],
    ['gym_non_veg','Gym Non-Veg (Macro Pro)']
  ];
  document.getElementById('content').innerHTML = `
    <div class="card">
      <h3 style="margin-top:0">Subscription Prices (INR ₹)</h3>
      <p style="color:var(--muted);font-size:13px">Changes apply immediately across the mobile app plans screen.</p>
      <table>
        <thead><tr><th>Food Category</th><th>Daily (1 Day)</th><th>Weekly (7 Days)</th><th>Monthly (30 Days)</th><th>Action</th></tr></thead>
        <tbody>
          ${{cats.map(([c,lbl]) => `
            <tr>
              <td><b>${{lbl}}</b></td>
              <td><input id="p_${{c}}_daily" type="number" value="${{d.pricing[c].daily}}" style="margin:0;width:110px" /></td>
              <td><input id="p_${{c}}_weekly" type="number" value="${{d.pricing[c].weekly}}" style="margin:0;width:110px" /></td>
              <td><input id="p_${{c}}_monthly" type="number" value="${{d.pricing[c].monthly}}" style="margin:0;width:110px" /></td>
              <td><button onclick="saveCategoryPrices('${{c}}')">Save Prices</button></td>
            </tr>`).join('')}}
        </tbody>
      </table>
    </div>`;
}}

async function saveCategoryPrices(cat) {{
  await api('/api/admin/pricing', {{
    method:'PUT',
    body:JSON.stringify({{
      category: cat,
      daily: Number(document.getElementById(`p_${{cat}}_daily`).value),
      weekly: Number(document.getElementById(`p_${{cat}}_weekly`).value),
      monthly: Number(document.getElementById(`p_${{cat}}_monthly`).value),
    }})
  }});
  toast('Updated subscription prices for ' + cat);
}}

async function renderMenu() {{
  const data = await api('/api/admin/menus/scheduled');
  updateClockPill(data.window);
  const tomorrowStr = new Date(Date.now()+86400000).toISOString().slice(0,10);

  document.getElementById('content').innerHTML = `
    <div class="cols-2">
      <div class="card">
        <h3 style="margin-top:0">Add or Schedule Subscription Menu</h3>
        <label>Target Date (Today or Future Date)</label>
        <input id="m_date" type="date" value="${{tomorrowStr}}" />
        <label>Release Mode (Morning 8:00 AM Schedule)</label>
        <select id="m_sched" onchange="document.getElementById('m_time_wrap').style.display=this.value==='1'?'block':'none'">
          <option value="0">Publish Immediately</option>
          <option value="1" selected>Schedule for Morning 8:00 AM</option>
        </select>
        <div id="m_time_wrap">
          <label>Scheduled Visible Time (Default 08:00 AM)</label>
          <input id="m_ptime" type="time" value="08:00" />
        </div>
        <div class="cols-2" style="gap:10px">
          <div>
            <label>Category</label>
            <select id="m_cat">
              <option value="veg">Pure Veg</option>
              <option value="non_veg">Non-Veg</option>
              <option value="gym_veg">Gym Veg</option>
              <option value="gym_non_veg">Gym Non-Veg</option>
            </select>
          </div>
          <div>
            <label>Non-Veg Protein</label>
            <select id="m_nv">
              <option value="none">None (Veg)</option>
              <option value="chicken">Chicken</option>
              <option value="fish">Fresh Fish</option>
              <option value="eggs">Eggs</option>
            </select>
          </div>
        </div>
        <label>Meal Slot</label>
        <select id="m_slot"><option value="lunch" selected>Lunch (1:00 PM)</option></select>
        <label>Dish Title</label>
        <input id="m_title" placeholder="e.g., South Indian Heritage Thali" />
        <label>Subtitle</label>
        <input id="m_sub" placeholder="Fresh morning prep • Arrives by 1:00 PM" />
        <label>Items (comma separated)</label>
        <input id="m_items" placeholder="Steamed Rice, Sambar, Poriyal, Curd, Papad, Pickle" />
        <div class="cols-2" style="gap:10px">
          <div><label>Calories</label><input id="m_cal" type="number" value="560" /></div>
          <div><label>Protein (g)</label><input id="m_pro" type="number" value="32" /></div>
        </div>
        <button onclick="saveMenu()">Save / Schedule Menu</button>
      </div>

      <div class="card">
        <h3 style="margin-top:0">Scheduled & Active Menus</h3>
        <p style="color:var(--muted);font-size:12px">Menus scheduled for 08:00 AM stay queued until morning release.</p>
        <div style="max-height:540px;overflow:auto">
          <table>
            <thead><tr><th>Date & Time</th><th>Category</th><th>Dish</th><th>Status</th></tr></thead>
            <tbody>
              ${{(data.menus || []).map(m => `
                <tr>
                  <td><b>${{esc(m.menu_date)}}</b><br/><span style="color:var(--muted);font-size:11px">${{esc(m.publish_time)}} AM (${{esc(m.meal_slot)}})</span></td>
                  <td>${{esc(m.category)}}${{m.non_veg_type!=='none'?' • '+esc(m.non_veg_type):''}}</td>
                  <td><b>${{esc(m.title)}}</b><br/><span style="color:var(--muted);font-size:11px">${{m.protein_g}}g protein • ${{m.calories}} kcal</span></td>
                  <td><span class="pill ${{m.is_visible_now?'green':''}}">${{m.is_visible_now?'LIVE TO USERS':'QUEUED FOR '+esc(m.publish_time)}}</span></td>
                </tr>`).join('')}}
            </tbody>
          </table>
        </div>
      </div>
    </div>`;
}}

async function saveMenu() {{
  const isSched = document.getElementById('m_sched').value === '1';
  await api('/api/admin/menu', {{
    method:'POST',
    body:JSON.stringify({{
      menu_date: document.getElementById('m_date').value,
      category: document.getElementById('m_cat').value,
      non_veg_type: document.getElementById('m_nv').value,
      meal_slot: document.getElementById('m_slot').value,
      title: document.getElementById('m_title').value,
      subtitle: document.getElementById('m_sub').value || 'Freshly crafted by Three Monkeys Chef',
      items: document.getElementById('m_items').value.split(',').map(s=>s.trim()).filter(Boolean),
      calories: Number(document.getElementById('m_cal').value||550),
      protein_g: Number(document.getElementById('m_pro').value||30),
      publish_time: document.getElementById('m_ptime').value || '08:00',
      is_scheduled: isSched,
      send_push: !isSched
    }})
  }});
  toast(isSched ? 'Menu scheduled for 8:00 AM!' : 'Menu published & push sent!');
  renderMenu();
}}

let _pendingAddonDataUrl = '';
let _editingAddonId = null;
let _addonsCache = [];

function handleAddonFileChange(input) {{
  const file = input.files && input.files[0];
  if (!file) {{ _pendingAddonDataUrl = ''; return; }}
  const reader = new FileReader();
  reader.onload = () => {{
    _pendingAddonDataUrl = String(reader.result || '');
    const prev = document.getElementById('ao_preview_img');
    if (prev) {{
      prev.src = _pendingAddonDataUrl;
      prev.style.display = 'block';
    }}
  }};
  reader.readAsDataURL(file);
}}

function startEditAddon(id) {{
  const item = (_addonsCache || []).find(a => a.id === id);
  if (!item) return;
  _editingAddonId = id;
  _pendingAddonDataUrl = '';
  document.getElementById('ao_form_title').textContent = 'Edit Add-On Item #' + id;
  document.getElementById('ao_submit_btn').textContent = 'Update Add-On & Save Image';
  document.getElementById('ao_cancel_btn').style.display = 'inline-block';
  document.getElementById('ao_name').value = item.name || '';
  document.getElementById('ao_desc').value = item.description || '';
  document.getElementById('ao_price').value = item.price || 49;
  document.getElementById('ao_img_url').value = item.image_url || '';
  const prev = document.getElementById('ao_preview_img');
  if (prev) {{
    if (item.image_url) {{
      prev.src = item.image_url;
      prev.style.display = 'block';
    }} else {{
      prev.style.display = 'none';
    }}
  }}
  const catTag = String(item.category_tag || '').toLowerCase();
  const sel = document.getElementById('ao_cat');
  if (catTag.includes('protein')) sel.value = 'protein';
  else if (catTag.includes('sweet')) sel.value = 'sweet';
  else if (catTag.includes('bev')) sel.value = 'beverage';
  else sel.value = 'side';
  window.scrollTo({{ top: 0, behavior: 'smooth' }});
}}

function cancelEditAddon() {{
  _editingAddonId = null;
  _pendingAddonDataUrl = '';
  renderAddons();
}}

async function renderAddons() {{
  const d = await api('/api/admin/addons');
  updateClockPill(d.window);
  const addons = d.addons || [];
  _addonsCache = addons;
  _editingAddonId = null;
  _pendingAddonDataUrl = '';
  const orders = d.today_orders || [];

  document.getElementById('content').innerHTML = `
    <div class="cols-2">
      <div class="card">
        <h3 id="ao_form_title" style="margin-top:0">Add New Add-On Item</h3>
        <label>Add-On Name</label>
        <input id="ao_name" placeholder="e.g., Ghee Mysore Pak (2 pcs)" />
        <label>Description</label>
        <input id="ao_desc" placeholder="Short description of the add-on" />
        <div class="cols-2" style="gap:10px">
          <div>
            <label>Price (₹)</label>
            <input id="ao_price" type="number" value="49" />
          </div>
          <div>
            <label>Category</label>
            <select id="ao_cat">
              <option value="protein">Protein</option>
              <option value="side">Side Dish</option>
              <option value="sweet">Traditional Sweet</option>
              <option value="beverage">Beverage</option>
            </select>
          </div>
        </div>
        <label>Upload Add-On Image</label>
        <input id="ao_file" type="file" accept="image/*" onchange="handleAddonFileChange(this)" />
        <label>Or Paste Image URL (Optional)</label>
        <input id="ao_img_url" placeholder="/uploads/addons/... or https://..." />
        <img id="ao_preview_img" style="display:none;width:88px;height:88px;object-fit:cover;border-radius:12px;border:1px solid var(--border);margin-bottom:12px" />
        <div style="display:flex;gap:10px;flex-wrap:wrap">
          <button id="ao_submit_btn" onclick="saveAddon()">Add Item to Add-On Menu</button>
          <button id="ao_cancel_btn" class="sec" style="display:none" onclick="cancelEditAddon()">Cancel Edit</button>
        </div>
      </div>

      <div class="card">
        <h3 style="margin-top:0">Add-On Window & Today's Orders (${{orders.length}})</h3>
        <p style="color:var(--muted);font-size:12.5px">Customer booking window: <b>8:00 AM to 11:00 AM</b> • Status: <b>${{d.window && d.window.is_before_cutoff ? 'OPEN' : 'CLOSED'}}</b></p>
        <div style="max-height:240px;overflow:auto">
          ${{orders.length === 0 ? '<p style="color:var(--muted)">No add-on orders placed today.</p>' : `
          <table>
            <thead><tr><th>Customer</th><th>Items</th><th>Paid</th></tr></thead>
            <tbody>
              ${{orders.map(o => `
                <tr>
                  <td><b>${{esc(o.user_name)}}</b><br/><span style="color:var(--muted);font-size:11px">${{esc(o.user_phone)}}</span></td>
                  <td>${{(o.items || []).map(it => `${{esc(it.name)}} ×${{it.quantity}}`).join(', ')}}</td>
                  <td><b>₹${{Math.round(o.total_amount || 0)}}</b></td>
                </tr>`).join('')}}
            </tbody>
          </table>`}}
        </div>
      </div>
    </div>

    <div class="card">
      <h3 style="margin-top:0">Active Add-On Menu Items (${{addons.length}})</h3>
      <table>
        <thead><tr><th>Image</th><th>Item</th><th>Category</th><th>Price</th><th>Availability</th><th>Actions</th></tr></thead>
        <tbody>
          ${{addons.map(a => `
            <tr>
              <td>
                ${{a.image_url ? `<img src="${{esc(a.image_url)}}" style="width:48px;height:48px;object-fit:cover;border-radius:10px;border:1px solid var(--border)" />` : `<div style="width:48px;height:48px;border-radius:10px;background:var(--card-alt);display:flex;align-items:center;justify-content:center;font-size:20px">🥗</div>`}}
              </td>
              <td><b>${{esc(a.name)}}</b><br/><span style="color:var(--muted);font-size:12px">${{esc(a.description)}}</span></td>
              <td><span class="pill">${{esc(a.category_tag || 'Add-On')}}</span></td>
              <td><b>₹${{Math.round(a.price)}}</b></td>
              <td><span class="pill ${{a.is_available ? 'green' : 'red'}}">${{a.is_available ? 'AVAILABLE' : 'HIDDEN'}}</span></td>
              <td style="display:flex;gap:8px;flex-wrap:wrap">
                <button onclick="startEditAddon(${{a.id}})">Edit</button>
                <button class="sec" onclick="toggleAddon(${{a.id}}, ${{a.is_available ? 'false' : 'true'}})">${{a.is_available ? 'Disable' : 'Enable'}}</button>
                <button class="red" onclick="deleteAddon(${{a.id}})">Delete</button>
              </td>
            </tr>`).join('')}}
        </tbody>
      </table>
    </div>`;
}}

async function saveAddon() {{
  const payload = {{
    name: document.getElementById('ao_name').value,
    description: document.getElementById('ao_desc').value,
    price: Number(document.getElementById('ao_price').value || 49),
    category: document.getElementById('ao_cat').value,
    image_url: document.getElementById('ao_img_url').value.trim(),
    image_data_url: _pendingAddonDataUrl || null,
    is_available: true
  }};
  if (_editingAddonId !== null) {{
    await api('/api/admin/addons/' + _editingAddonId, {{
      method:'PUT',
      body:JSON.stringify(payload)
    }});
    toast('Add-on item updated!');
  }} else {{
    await api('/api/admin/addons', {{
      method:'POST',
      body:JSON.stringify(payload)
    }});
    toast('Add-on item created!');
  }}
  renderAddons();
}}

async function toggleAddon(id, avail) {{
  await api('/api/admin/addons/toggle', {{
    method:'POST',
    body:JSON.stringify({{ addon_id: id, is_available: avail }})
  }});
  toast('Add-on availability updated!');
  renderAddons();
}}

async function deleteAddon(id) {{
  await api('/api/admin/addons/' + id, {{ method:'DELETE' }});
  toast('Add-on removed!');
  renderAddons();
}}

let _pendingBannerDataUrl = '';
function handleBannerFileChange(input) {{
  const file = input.files && input.files[0];
  if (!file) {{ _pendingBannerDataUrl = ''; return; }}
  const reader = new FileReader();
  reader.onload = () => {{
    _pendingBannerDataUrl = String(reader.result || '');
    const prev = document.getElementById('b_preview_img');
    if (prev) {{
      prev.src = _pendingBannerDataUrl;
      prev.style.display = 'block';
    }}
  }};
  reader.readAsDataURL(file);
}}

async function renderBanners() {{
  const d = await api('/api/admin/banners');
  const banners = d.banners || [];
  _pendingBannerDataUrl = '';

  document.getElementById('content').innerHTML = `
    <div class="cols-2">
      <div class="card">
        <h3 style="margin-top:0">Create Mobile App Banner</h3>
        <p style="color:var(--muted);font-size:12.5px">Banners created here appear live on the app Home screen (Top Carousel or Bottom Promo Card).</p>
        <div class="cols-2" style="gap:10px">
          <div>
            <label>Banner Placement</label>
            <select id="b_place">
              <option value="top">Top Hero Carousel</option>
              <option value="bottom">Bottom Promo Strip</option>
            </select>
          </div>
          <div>
            <label>On Tap Navigate To</label>
            <select id="b_action">
              <option value="plans">Plans Screen</option>
              <option value="addons">Add-Ons Screen</option>
              <option value="veg">Veg Meal Detail</option>
              <option value="non_veg">Non-Veg Meal Detail</option>
              <option value="gym_veg">Gym Veg Meal Detail</option>
              <option value="gym_non_veg">Gym Non-Veg Meal Detail</option>
            </select>
          </div>
        </div>
        <label>Banner Title</label>
        <input id="b_title" placeholder="e.g., Eat Healthy, Live Happy" />
        <label>Banner Subtitle</label>
        <input id="b_sub" placeholder="e.g., Fresh royal thalis delivered hot by 1:00 PM" />
        <div class="cols-2" style="gap:10px">
          <div>
            <label>Button Text (CTA)</label>
            <input id="b_cta" value="Explore Menu" />
          </div>
          <div>
            <label>Sort Order</label>
            <input id="b_order" type="number" value="1" />
          </div>
        </div>
        <label>Dish Image Preset (or upload custom below)</label>
        <select id="b_preset">
          <option value="asset:veg_thali">South Indian Veg Thali</option>
          <option value="asset:non_veg_thali">South Indian Non-Veg Thali</option>
          <option value="asset:gym_veg">High-Protein Gym Veg Bowl</option>
          <option value="asset:gym_non_veg">High-Protein Gym Non-Veg Bowl</option>
        </select>
        <label>Upload Custom Banner Image (Optional PNG/JPG)</label>
        <input id="b_file" type="file" accept="image/*" onchange="handleBannerFileChange(this)" />
        <img id="b_preview_img" style="display:none;max-height:110px;border-radius:10px;margin-bottom:12px" />
        <button onclick="saveBanner()">Publish Banner to App</button>
      </div>

      <div class="card">
        <h3 style="margin-top:0">Live Banners (${{banners.length}})</h3>
        <div style="max-height:560px;overflow:auto">
          ${{banners.length === 0 ? '<p style="color:var(--muted)">No banners created yet.</p>' : banners.map(b => `
            <div style="padding:14px;border:1px solid var(--border);border-radius:14px;margin-bottom:12px;background:#101318">
              <div style="display:flex;justify-content:space-between;align-items:center;gap:8px;margin-bottom:6px">
                <div>
                  <span class="pill ${{b.placement==='top'?'amber':''}}">${{esc((b.placement||'top').toUpperCase())}} BANNER</span>
                  <span class="pill ${{b.is_active ? 'green' : 'red'}}">${{b.is_active ? 'ACTIVE' : 'HIDDEN'}}</span>
                </div>
                <span style="color:var(--muted);font-size:11.5px">Action: ${{esc(b.target_action)}}</span>
              </div>
              <div style="display:flex;gap:12px;align-items:center;margin:8px 0">
                ${{b.image_url && b.image_url.startsWith('/') ? `<img src="${{esc(b.image_url)}}" style="width:68px;height:68px;object-fit:cover;border-radius:12px;border:1px solid var(--border)" />` : `<div style="width:68px;height:68px;border-radius:12px;background:var(--card-alt);display:flex;align-items:center;justify-content:center;font-size:24px">🍽️</div>`}}
                <div style="flex:1">
                  <div style="font-weight:800;font-size:15px">${{esc(b.title)}}</div>
                  <div style="color:var(--muted);font-size:12.5px;margin-top:2px">${{esc(b.subtitle)}}</div>
                  <div style="margin-top:6px"><span class="pill">${{esc(b.cta_text)}} →</span></div>
                </div>
              </div>
              <div style="display:flex;gap:8px;margin-top:8px">
                <button class="sec" onclick="toggleBanner(${{b.id}}, ${{b.is_active ? 'false' : 'true'}})">${{b.is_active ? 'Hide Banner' : 'Enable Banner'}}</button>
                <button class="red" onclick="deleteBanner(${{b.id}})">Delete</button>
              </div>
            </div>
          `).join('')}}
        </div>
      </div>
    </div>`;
}}

async function saveBanner() {{
  const title = document.getElementById('b_title').value.trim();
  if (!title) {{ toast('Please enter a banner title', false); return; }}
  await api('/api/admin/banners', {{
    method:'POST',
    body:JSON.stringify({{
      title,
      subtitle: document.getElementById('b_sub').value.trim(),
      cta_text: document.getElementById('b_cta').value.trim() || 'Explore Menu',
      placement: document.getElementById('b_place').value,
      target_action: document.getElementById('b_action').value,
      sort_order: Number(document.getElementById('b_order').value || 1),
      image_url: document.getElementById('b_preset').value,
      image_data_url: _pendingBannerDataUrl || null,
      is_active: true
    }})
  }});
  toast('Banner published to mobile app!');
  renderBanners();
}}

async function toggleBanner(id, active) {{
  await api('/api/admin/banners/toggle', {{
    method:'POST',
    body:JSON.stringify({{ banner_id: id, is_active: active }})
  }});
  toast('Banner visibility updated!');
  renderBanners();
}}

async function deleteBanner(id) {{
  await api('/api/admin/banners/' + id, {{ method:'DELETE' }});
  toast('Banner deleted!');
  renderBanners();
}}

async function renderNotifications() {{
  const d = await api('/api/admin/notifications');
  document.getElementById('content').innerHTML = `
    <div class="card" style="border-color:rgba(16,185,129,.4);background:linear-gradient(135deg,#1b2028,#142823)">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:16px;flex-wrap:wrap">
        <div>
          <h3 style="margin:0 0 6px">🛵 Quick Dispatch: Out for Delivery (All Users)</h3>
          <p style="margin:0;color:var(--muted);font-size:13px">Immediately send an "Out for Delivery" push alert to every registered user's phone.</p>
        </div>
        <button class="green" onclick="sendOutForDeliveryAll()">Send "Out for Delivery" to All Users</button>
      </div>
      <div class="cols-2" style="margin-top:14px;gap:12px">
        <div>
          <label>Out for Delivery Title</label>
          <input id="ofd_title" value="Out for Delivery" style="margin-bottom:0" />
        </div>
        <div>
          <label>Out for Delivery Message</label>
          <input id="ofd_body" value="Your Three Monkeys meal is out for delivery and will arrive on your plate by 1:00 PM!" style="margin-bottom:0" />
        </div>
      </div>
    </div>

    <div class="cols-2">
      <div class="card">
        <h3 style="margin-top:0">Custom Push Notification</h3>
        <label>Target Audience</label>
        <select id="p_cat">
          <option value="all">All Users</option>
          <option value="veg">Veg Subscribers</option>
          <option value="non_veg">Non-Veg Subscribers</option>
          <option value="gym_veg">Gym Veg Subscribers</option>
          <option value="gym_non_veg">Gym Non-Veg Subscribers</option>
        </select>
        <label>Notification Title</label>
        <input id="p_title" placeholder="e.g., Today's Lunch Menu is Ready!" />
        <label>Message Body</label>
        <textarea id="p_body" rows="4" placeholder="Write push alert for connected mobile devices..."></textarea>
        <button onclick="sendPushNow()">Dispatch Push Notification</button>
      </div>
      <div class="card">
        <h3 style="margin-top:0">Notification Dispatch History</h3>
        <div style="max-height:460px;overflow:auto">
          ${{(d.notifications || []).map(n => `
            <div style="padding:12px;border-bottom:1px solid var(--border)">
              <div style="display:flex;justify-content:space-between">
                <b>${{esc(n.title)}}</b>
                <span class="pill">${{esc(n.notif_type)}}</span>
              </div>
              <div style="color:var(--muted);font-size:12.5px;margin-top:4px">${{esc(n.body)}}</div>
              <div style="color:var(--muted);font-size:11px;margin-top:4px">${{esc(n.created_at)}}</div>
            </div>`).join('')}}
        </div>
      </div>
    </div>`;
}}

async function sendOutForDeliveryAll() {{
  await api('/api/admin/notify-out-for-delivery', {{
    method:'POST',
    body:JSON.stringify({{
      title: document.getElementById('ofd_title').value || 'Out for Delivery',
      body: document.getElementById('ofd_body').value || 'Your Three Monkeys meal is out for delivery and will reach you by 1:00 PM!',
      category: 'all'
    }})
  }});
  toast('Out for Delivery notification sent to all users!');
  renderNotifications();
}}

async function sendPushNow() {{
  await api('/api/admin/push', {{
    method:'POST',
    body:JSON.stringify({{
      title: document.getElementById('p_title').value,
      body: document.getElementById('p_body').value,
      category: document.getElementById('p_cat').value
    }})
  }});
  toast('Push notification sent to all connected devices!');
  renderNotifications();
}}

let _adminMap = null;
let _adminMarker = null;
let _adminCircle = null;

async function renderDeliveryZone() {{
  const d = await api('/api/admin/settings/delivery-zone');
  const st = d.stats || {{ pinned_users: 0, within_zone_users: 0, outside_zone_users: 0 }};

  document.getElementById('content').innerHTML = `
    <div class="grid-kpi">
      <div class="card"><div class="kpi-lbl">Delivery Radius Limit</div><div class="kpi-val" style="color:var(--ember)">${{d.max_radius_km}} km</div></div>
      <div class="card"><div class="kpi-lbl">Restriction Mode</div><div class="kpi-val" style="color:${{d.restriction_enabled ? 'var(--green)' : 'var(--amber)'}}">${{d.restriction_enabled ? 'ENFORCED' : 'PAUSED'}}</div></div>
      <div class="card"><div class="kpi-lbl">Within Zone Users</div><div class="kpi-val" style="color:var(--green)">${{st.within_zone_users}}</div></div>
      <div class="card"><div class="kpi-lbl">Outside Zone Users</div><div class="kpi-val" style="color:var(--red)">${{st.outside_zone_users}}</div></div>
    </div>

    <div class="cols-2">
      <div class="card">
        <h3 style="margin-top:0">Kitchen Hub &amp; Radius Settings</h3>
        <p style="color:var(--muted);font-size:12.5px">Customers selecting an address beyond the radius receive: <i>"We're coming soon to your place!"</i> on both Web and Mobile.</p>
        <label>Kitchen Address</label>
        <textarea id="dz_addr" rows="3">${{esc(d.kitchen_address || '')}}</textarea>
        <div class="cols-2" style="gap:10px">
          <div>
            <label>Kitchen Latitude</label>
            <input id="dz_lat" type="number" step="0.000001" value="${{d.kitchen_lat}}" oninput="syncAdminMapCircle()" />
          </div>
          <div>
            <label>Kitchen Longitude</label>
            <input id="dz_lng" type="number" step="0.000001" value="${{d.kitchen_lng}}" oninput="syncAdminMapCircle()" />
          </div>
        </div>
        <div class="cols-2" style="gap:10px">
          <div>
            <label>Delivery Radius (km)</label>
            <input id="dz_radius" type="number" step="0.5" min="0.5" max="100" value="${{d.max_radius_km}}" oninput="syncAdminMapCircle()" />
          </div>
          <div>
            <label>Distance Restriction</label>
            <select id="dz_enabled">
              <option value="true" ${{d.restriction_enabled ? 'selected' : ''}}>Enabled (Block &gt; Radius)</option>
              <option value="false" ${{!d.restriction_enabled ? 'selected' : ''}}>Disabled (Allow All)</option>
            </select>
          </div>
        </div>
        <div style="display:flex;gap:10px;flex-wrap:wrap;margin-top:6px">
          <button onclick="saveDeliveryZone()">Save Address Restriction</button>
          <button class="sec" onclick="resetDeliveryZone()">Reset to Madhapur (C9XQ+M89, 6 km)</button>
        </div>
      </div>

      <div class="card">
        <h3 style="margin-top:0">Live OpenStreetMap Delivery Radius Preview</h3>
        <p style="color:var(--muted);font-size:12.5px">Click on the map or drag the pin to reposition the kitchen hub, then click <b>Save Address Restriction</b>.</p>
        <div id="admin_osm_map" style="height:360px;border-radius:14px;border:1px solid var(--border);overflow:hidden;background:#101318"></div>
      </div>
    </div>`;

  setTimeout(() => {{
    const el = document.getElementById('admin_osm_map');
    if (!el || typeof window.L === 'undefined') return;
    _adminMap = L.map('admin_osm_map').setView([d.kitchen_lat, d.kitchen_lng], 12);
    L.tileLayer('https://{{s}}.tile.openstreetmap.org/{{z}}/{{x}}/{{y}}.png', {{
      maxZoom: 19,
      attribution: '&copy; OpenStreetMap contributors'
    }}).addTo(_adminMap);
    _adminCircle = L.circle([d.kitchen_lat, d.kitchen_lng], {{
      radius: Number(d.max_radius_km) * 1000,
      color: '#ff6b2c',
      fillColor: '#ff6b2c',
      fillOpacity: 0.14,
      weight: 2
    }}).addTo(_adminMap);
    _adminMarker = L.marker([d.kitchen_lat, d.kitchen_lng], {{ draggable: true }}).addTo(_adminMap);
    _adminMarker.on('dragend', () => {{
      const p = _adminMarker.getLatLng();
      document.getElementById('dz_lat').value = p.lat.toFixed(6);
      document.getElementById('dz_lng').value = p.lng.toFixed(6);
      syncAdminMapCircle();
    }});
    _adminMap.on('click', (ev) => {{
      document.getElementById('dz_lat').value = ev.latlng.lat.toFixed(6);
      document.getElementById('dz_lng').value = ev.latlng.lng.toFixed(6);
      syncAdminMapCircle();
    }});
  }}, 40);
}}

function syncAdminMapCircle() {{
  const lat = Number(document.getElementById('dz_lat')?.value || 17.454162);
  const lng = Number(document.getElementById('dz_lng')?.value || 78.388359);
  const rad = Math.max(0.5, Number(document.getElementById('dz_radius')?.value || 6));
  if (_adminMarker) _adminMarker.setLatLng([lat, lng]);
  if (_adminCircle) _adminCircle.setLatLng([lat, lng]).setRadius(rad * 1000);
}}

async function saveDeliveryZone() {{
  await api('/api/admin/settings/delivery-zone', {{
    method: 'PUT',
    body: JSON.stringify({{
      kitchen_address: document.getElementById('dz_addr').value.trim(),
      kitchen_lat: Number(document.getElementById('dz_lat').value),
      kitchen_lng: Number(document.getElementById('dz_lng').value),
      delivery_radius_km: Number(document.getElementById('dz_radius').value || 6),
      restriction_enabled: document.getElementById('dz_enabled').value === 'true'
    }})
  }});
  toast('Delivery zone & address restriction updated!');
  renderDeliveryZone();
}}

async function resetDeliveryZone() {{
  await api('/api/admin/settings/delivery-zone/reset', {{ method: 'POST' }});
  toast('Reset to Madhapur Kitchen (C9XQ+M89, 6 km)!');
  renderDeliveryZone();
}}

function initPage() {{
  if (PAGE === 'overview') renderOverview();
  else if (PAGE === 'users') renderUsers();
  else if (PAGE === 'subscriptions') renderSubscriptions();
  else if (PAGE === 'pricing') renderPricing();
  else if (PAGE === 'menu') renderMenu();
  else if (PAGE === 'addons') renderAddons();
  else if (PAGE === 'banners') renderBanners();
  else if (PAGE === 'notifications') renderNotifications();
  else if (PAGE === 'delivery_zone') renderDeliveryZone();
}}
initPage();
</script>
</body>
</html>"""
