def render_admin_page(active_nav: str) -> str:
    nav_items = [
        ("overview", "/admin", "📊", "Overview & Prep"),
        ("menu", "/admin/menu", "🍽️", "Menu & 8AM Schedule"),
        ("pricing", "/admin/pricing", "💳", "Subscription Pricing"),
        ("notifications", "/admin/notifications", "🔔", "Push Notifications"),
        ("users", "/admin/users", "👥", "Registered Users"),
        ("subscriptions", "/admin/subscriptions", "📦", "Subscriptions Taken"),
    ]
    nav_html = "\n".join(
        f'<a href="{href}" class="nav-item {"active" if key == active_nav else ""}">'
        f'<span class="nav-ico">{ico}</span><span>{label}</span></a>'
        for key, href, ico, label in nav_items
    )

    page_titles = {
        "overview": ("Kitchen Overview & Prep Sheet", "Live box counts excluding held days, add-on cutoff window & KPIs"),
        "menu": ("Add & Schedule Daily Menu", "Publish immediately or schedule for upcoming mornings (releases to users at 8:00 AM)"),
        "pricing": ("Subscription Pricing Manager", "Update Daily, Weekly & Monthly plan rates across all food categories"),
        "notifications": ("Push Notification Studio", "Broadcast real-time menu alerts & kitchen announcements to subscribers"),
        "users": ("Registered Users Directory", "All verified customers with delivery addresses, landmarks & preferences"),
        "subscriptions": ("Subscriptions Taken", "Track active/past Daily, Weekly & Monthly plans, holds & delivery statuses"),
    }
    title, subtitle = page_titles.get(active_nav, page_titles["overview"])

    return f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Three Monkeys Admin • {title}</title>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link href="https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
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
      width:42px; height:42px; border-radius:12px;
      background:linear-gradient(135deg,#e85d04,#f48c06);
      display:flex; align-items:center; justify-content:center; font-size:22px;
    }}
    .brand-name {{ font-weight:800; font-size:15px; letter-spacing:.04em; }}
    .brand-sub {{ font-size:11px; color:var(--muted); }}
    .nav {{ display:flex; flex-direction:column; gap:6px; flex:1; }}
    .nav-item {{
      display:flex; align-items:center; gap:12px; padding:11px 13px; border-radius:12px;
      color:var(--muted); text-decoration:none; font-weight:600; font-size:13.5px; transition:.15s;
    }}
    .nav-item:hover {{ background:var(--card); color:var(--text); }}
    .nav-item.active {{ background:var(--ember-soft); color:var(--ember); font-weight:700; }}
    .nav-ico {{ font-size:16px; width:20px; text-align:center; }}
    .pin-box {{
      margin-top:auto; padding:12px; background:var(--card); border:1px solid var(--border); border-radius:12px;
    }}
    .pin-box label {{ font-size:11px; color:var(--muted); display:block; margin-bottom:6px; }}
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
    .pill {{ display:inline-block; padding:4px 10px; border-radius:999px; font-size:11.5px; font-weight:700; background:var(--ember-soft); color:var(--ember); }}
    .pill.green {{ background:var(--green-soft); color:var(--green); }}
    .pill.red {{ background:var(--red-soft); color:var(--red); }}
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
      <div class="brand-logo">🐒</div>
      <div>
        <div class="brand-name">THREE MONKEYS</div>
        <div class="brand-sub">Cloud Kitchen Admin</div>
      </div>
    </div>
    <nav class="nav">
      {nav_html}
    </nav>
    <div class="pin-box">
      <label>Admin PIN</label>
      <input id="pin" type="password" value="1234" style="margin-bottom:8px" />
      <button style="width:100%" onclick="initPage()">Sync Console</button>
    </div>
  </aside>

  <main class="main">
    <div class="topbar">
      <div>
        <h1>{title}</h1>
        <p>{subtitle}</p>
      </div>
      <div class="actions">
        <span id="clock_pill" class="pill">Clock: --:--</span>
        <button class="sec" onclick="toggleDemoClock()">Toggle 09:30 AM Test Clock</button>
      </div>
    </div>
    <div id="content"></div>
  </main>
  <div id="toast" class="toast"></div>

<script>
const PAGE = "{active_nav}";
let DEMO_CLOCK = false;

function hdr() {{
  return {{ 'Content-Type':'application/json', 'X-Admin-Pin': document.getElementById('pin').value }};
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
  if (!res.ok) {{
    const err = await res.json().catch(()=>({{detail:'Request failed'}}));
    toast(err.detail || 'Error', false);
    throw new Error(err.detail || 'Error');
  }}
  return res.json();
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

async function renderOverview() {{
  const d = await api('/api/admin/dashboard');
  updateClockPill(d.window);
  const k = d.kpis;
  const prepBadges = Object.entries(d.prep_breakdown)
    .map(([key,v]) => `<span class="pill" style="margin:4px">${{key}}: <b>${{v}}</b></span>`).join('');
  const addonRows = Object.entries(d.addon_prep_summary || {{}})
    .map(([name,q]) => `<span class="pill green" style="margin:4px">${{name}}: <b>${{q}}</b></span>`).join('') || '<span style="color:var(--muted)">No add-on orders yet today.</span>';

  document.getElementById('content').innerHTML = `
    <div class="grid-kpi">
      <div class="card"><div class="kpi-lbl">Meals To Cook Today</div><div class="kpi-val" style="color:var(--ember)">${{k.meals_to_cook_today}}</div></div>
      <div class="card"><div class="kpi-lbl">Held / Paused Today</div><div class="kpi-val" style="color:var(--red)">${{k.held_meals_today}}</div></div>
      <div class="card"><div class="kpi-lbl">Active Subscribers</div><div class="kpi-val" style="color:var(--green)">${{k.active_subscribers}}</div></div>
      <div class="card"><div class="kpi-lbl">Registered Users</div><div class="kpi-val">${{k.total_users}}</div></div>
      <div class="card"><div class="kpi-lbl">Add-On Orders Today</div><div class="kpi-val">${{k.today_addon_orders}}</div></div>
      <div class="card"><div class="kpi-lbl">Total Revenue</div><div class="kpi-val">₹${{Math.round(k.total_revenue)}}</div></div>
    </div>
    <div class="cols-2">
      <div class="card">
        <h3 style="margin-top:0">Today's Meal Prep Breakdown</h3>
        <p style="color:var(--muted);font-size:12.5px">Automatically excludes days put on Hold by Weekly/Monthly subscribers.</p>
        ${{prepBadges}}
      </div>
      <div class="card">
        <h3 style="margin-top:0">Pre-11:00 AM Add-On Prep Queue</h3>
        <p style="color:var(--muted);font-size:12.5px">Window status: <b>${{d.window.is_before_cutoff ? 'OPEN (Before 11 AM)' : 'CLOSED (Past 11 AM)'}}</b></p>
        ${{addonRows}}
      </div>
    </div>`;
}}

async function renderMenu() {{
  const data = await api('/api/admin/menus/scheduled');
  updateClockPill(data.window);
  const todayStr = new Date().toISOString().slice(0,10);
  const tomorrowStr = new Date(Date.now()+86400000).toISOString().slice(0,10);

  document.getElementById('content').innerHTML = `
    <div class="cols-2">
      <div class="card">
        <h3 style="margin-top:0">Add or Schedule Menu</h3>
        <label>Target Date (Today or Future Date)</label>
        <input id="m_date" type="date" value="${{todayStr}}" />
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
        <select id="m_slot"><option value="lunch">Lunch</option><option value="dinner">Dinner</option></select>
        <label>Dish Title</label>
        <input id="m_title" placeholder="e.g., Herb Grilled Chicken & Quinoa Power Box" />
        <label>Subtitle</label>
        <input id="m_sub" placeholder="Macro balanced • Fresh morning prep" />
        <label>Items (comma separated)</label>
        <input id="m_items" placeholder="Grilled Chicken 220g, Quinoa, Steamed Broccoli, Dip" />
        <div class="cols-2" style="gap:10px">
          <div><label>Calories</label><input id="m_cal" type="number" value="560" /></div>
          <div><label>Protein (g)</label><input id="m_pro" type="number" value="48" /></div>
        </div>
        <button onclick="saveMenu()">Save / Schedule Menu (08:00 AM)</button>
      </div>

      <div class="card">
        <h3 style="margin-top:0">Scheduled & Active Menus</h3>
        <p style="color:var(--muted);font-size:12px">Menus marked <b>Scheduled (08:00 AM)</b> remain queued until 8:00 AM on their date.</p>
        <div style="max-height:540px;overflow:auto">
          <table>
            <thead><tr><th>Date & Time</th><th>Category</th><th>Dish</th><th>Status</th></tr></thead>
            <tbody>
              ${{data.menus.map(m => `
                <tr>
                  <td><b>${{m.menu_date}}</b><br/><span style="color:var(--muted);font-size:11px">${{m.publish_time}} AM (${{m.meal_slot}})</span></td>
                  <td>${{m.category}}${{m.non_veg_type!=='none'?' • '+m.non_veg_type:''}}</td>
                  <td><b>${{m.title}}</b><br/><span style="color:var(--muted);font-size:11px">${{m.protein_g}}g protein • ${{m.calories}} kcal</span></td>
                  <td><span class="pill ${{m.is_visible_now?'green':''}}">${{m.is_visible_now?'LIVE TO USERS':'QUEUED FOR '+m.publish_time}}</span></td>
                </tr>`).join('')}}
            </tbody>
          </table>
        </div>
      </div>
    </div>`;
  document.getElementById('m_date').value = tomorrowStr;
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
      <h3 style="margin-top:0">Update Subscription Prices (INR ₹)</h3>
      <p style="color:var(--muted);font-size:13px">Changes apply immediately across the mobile app subscription checkout screen.</p>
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

async function renderNotifications() {{
  const d = await api('/api/admin/notifications');
  document.getElementById('content').innerHTML = `
    <div class="cols-2">
      <div class="card">
        <h3 style="margin-top:0">Send Push Notification</h3>
        <label>Target Audience</label>
        <select id="p_cat">
          <option value="all">All Subscribers</option>
          <option value="veg">Veg Subscribers</option>
          <option value="non_veg">Non-Veg Subscribers</option>
          <option value="gym_veg">Gym Veg Subscribers</option>
          <option value="gym_non_veg">Gym Non-Veg Subscribers</option>
        </select>
        <label>Notification Title</label>
        <input id="p_title" placeholder="e.g., Today's 8:00 AM Menu is Live!" />
        <label>Message Body</label>
        <textarea id="p_body" rows="4" placeholder="Write push alert for connected mobile devices..."></textarea>
        <button onclick="sendPushNow()">Dispatch Push Notification</button>
      </div>
      <div class="card">
        <h3 style="margin-top:0">Notification Dispatch History</h3>
        <div style="max-height:460px;overflow:auto">
          ${{d.notifications.map(n => `
            <div style="padding:12px;border-bottom:1px solid var(--border)">
              <div style="display:flex;justify-content:space-between">
                <b>${{n.title}}</b>
                <span class="pill">${{n.notif_type}}</span>
              </div>
              <div style="color:var(--muted);font-size:12.5px;margin-top:4px">${{n.body}}</div>
              <div style="color:var(--muted);font-size:11px;margin-top:4px">${{n.created_at}}</div>
            </div>`).join('')}}
        </div>
      </div>
    </div>`;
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

async function renderUsers() {{
  const d = await api('/api/admin/users');
  document.getElementById('content').innerHTML = `
    <div class="card">
      <h3 style="margin-top:0">Registered Users (${{d.users.length}})</h3>
      <table>
        <thead><tr><th>Name & Phone</th><th>Delivery Address</th><th>Preference</th><th>Subscriptions</th><th>Joined</th></tr></thead>
        <tbody>
          ${{d.users.map(u => `
            <tr>
              <td><b>${{u.name}}</b><br/><span style="color:var(--muted)">${{u.phone}}</span></td>
              <td>${{u.address}}<br/><span style="color:var(--muted);font-size:11.5px">${{u.landmark}} ${{u.pincode}}</span></td>
              <td><span class="pill">${{u.preferred_category}}${{u.preferred_non_veg!=='none'?' • '+u.preferred_non_veg:''}}</span></td>
              <td>${{u.subscription_count}} plan(s)</td>
              <td style="color:var(--muted)">${{u.created_at}}</td>
            </tr>`).join('')}}
        </tbody>
      </table>
    </div>`;
}}

async function renderSubscriptions() {{
  const d = await api('/api/admin/subscriptions');
  document.getElementById('content').innerHTML = `
    <div class="card">
      <h3 style="margin-top:0">All Subscriptions Taken (${{d.subscriptions.length}})</h3>
      <table>
        <thead><tr><th>Subscriber</th><th>Plan & Slot</th><th>Category</th><th>Window & Holds</th><th>Paid</th><th>Today Status</th></tr></thead>
        <tbody>
          ${{d.subscriptions.map(s => `
            <tr>
              <td><b>${{s.user_name}}</b><br/><span style="color:var(--muted)">${{s.user_phone}}</span></td>
              <td><b>${{s.plan_type.toUpperCase()}}</b><br/><span style="color:var(--muted)">${{s.meal_slot}}</span></td>
              <td>${{s.category}}${{s.non_veg_type!=='none'?' • '+s.non_veg_type:''}}</td>
              <td>${{s.start_date}} → <b>${{s.effective_end_date}}</b><br/><span class="pill ${{s.held_count>0?'red':'green'}}">${{s.held_count}} held • ${{s.delivered_count}} taken</span></td>
              <td><b>₹${{Math.round(s.amount_paid)}}</b><br/><span style="color:var(--muted);font-size:11px">${{s.payment_ref}}</span></td>
              <td>
                <select style="margin:0;padding:6px" onchange="setSubStatus(${{s.id}}, this.value)">
                  ${{['scheduled','preparing','packed','out_for_delivery','delivered'].map(st => `<option value="${{st}}" ${{s.today_kitchen_status===st?'selected':''}}>${{st}}</option>`).join('')}}
                </select>
              </td>
            </tr>`).join('')}}
        </tbody>
      </table>
    </div>`;
}}

async function setSubStatus(id, st) {{
  await api('/api/admin/orders/status', {{
    method:'POST',
    body:JSON.stringify({{ subscription_id:id, today_kitchen_status:st }})
  }});
  toast('Kitchen status updated & customer notified!');
}}

function initPage() {{
  if (PAGE === 'overview') renderOverview();
  else if (PAGE === 'menu') renderMenu();
  else if (PAGE === 'pricing') renderPricing();
  else if (PAGE === 'notifications') renderNotifications();
  else if (PAGE === 'users') renderUsers();
  else if (PAGE === 'subscriptions') renderSubscriptions();
}}
initPage();
</script>
</body>
</html>"""
