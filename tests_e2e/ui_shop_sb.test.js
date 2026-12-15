// UI end-to-end test on the real Supabase backend: two phones (client + barber) using the web build.
const { chromium } = require('/usr/local/lib/node_modules/playwright');
const SB = 'https://zqejkvwusobozotbktht.supabase.co';
const KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpxZWprdnd1c29ib3pvdGJrdGh0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzODU1MDQsImV4cCI6MjExMTk2MTUwNH0.9J5Og3q0Pp6MzqkyRsZbW_PjDgUH1MfjxJ46-Poz17g';
const URL = 'http://127.0.0.1:8090/';
const SHOTS = __dirname + '/shots/';
let pass = 0, fail = 0, n = 0;
const ok = (c, m) => { if (c) { pass++; console.log('  ✅', m); } else { fail++; console.log('  ❌', m); } };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
// the admin test login (70 000 003 is in config adminPhones while testing)
let TOKEN = null;
async function adminToken() {
  if (TOKEN) return TOKEN;
  const r = await fetch(SB + '/auth/v1/token?grant_type=password', { method: 'POST', headers: { apikey: KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: '96170000003@phone.halla2.app', password: 'h2-123456' }) }).then((r) => r.json());
  TOKEN = r.access_token; return TOKEN;
}
async function rpc(name, p) {
  const r = await fetch(SB + '/rest/v1/rpc/fn', { method: 'POST', headers: { apikey: KEY, Authorization: 'Bearer ' + await adminToken(), 'Content-Type': 'application/json' },
    body: JSON.stringify({ name, p }) });
  const j = await r.json(); if (!r.ok) throw new Error(name + ': ' + JSON.stringify(j)); return j;
}
async function docs(col) {
  return fetch(`${SB}/rest/v1/docs?select=id,data&col=eq.${encodeURIComponent(col)}`, { headers: { apikey: KEY, Authorization: 'Bearer ' + await adminToken() } }).then((r) => r.json());
}
async function doc(path) {
  const r = await fetch(`${SB}/rest/v1/docs?select=id,data&path=eq.${encodeURIComponent(path)}`, { headers: { apikey: KEY, Authorization: 'Bearer ' + await adminToken() } }).then((r) => r.json());
  return r[0] ? r[0].data : null;
}

async function shot(p, name) { await sleep(700); await p.screenshot({ path: `${SHOTS}${String(++n).padStart(2, '0')}_${name}.png` }); }
async function find(p, role, name, exact, timeout = 15000) {
  const loc = p.getByRole(role, { name, exact }).last();
  const t0 = Date.now();
  let scrolls = 0;
  while (Date.now() - t0 < timeout + 20000) {
    if (await loc.count() > 0) { try { await loc.scrollIntoViewIfNeeded({ timeout: 2000 }); } catch (e) {} return loc; }
    if (Date.now() - t0 > 3000 && scrolls < 14) { await p.mouse.move(195, 420); await p.mouse.wheel(0, 500); scrolls++; }
    await sleep(500);
  }
  throw new Error(`not found: ${role} "${name}"`);
}
async function clickBox(p, loc) {
  for (let i = 0; i < 12; i++) {
    const b = await loc.boundingBox();
    if (b && b.y + b.height / 2 > 60 && b.y + b.height / 2 < 836) { await p.mouse.click(b.x + b.width / 2, b.y + b.height / 2); return; }
    await p.mouse.move(195, 420); await p.mouse.wheel(0, b && b.y < 60 ? -300 : 300); await sleep(400);
  }
  await loc.click({ force: true });
}
async function tap(p, name, opts = {}) {
  const loc = await find(p, opts.role || 'button', name, opts.exact ?? false, opts.timeout);
  await clickBox(p, loc);
  await sleep(opts.wait ?? 600);
}
async function type(p, label, text) {
  const loc = await find(p, 'textbox', label, false);
  await clickBox(p, loc); await sleep(250);
  await loc.fill(text); await sleep(250);
}
async function sees(p, text, timeout = 15000) {
  try { await p.getByText(text, { exact: false }).first().waitFor({ timeout }); return true; } catch (e) {
    try { await p.locator('body').ariaSnapshot().then((s) => { if (!s.includes(text)) throw e; }); return true; } catch (_) { return false; }
  }
}
async function code(phone) { return '123456'; }
async function login(p, local, full, barber, newPin) {
  await p.goto(URL); await sleep(6000);
  await tap(p, barber ? 'Barber or barber shop? Join Halla2' : 'Get started');
  await type(p, 'Mobile number', local);
  await tap(p, 'Continue', { wait: 2500 });
  if (newPin) {
    await type(p, 'New 6-digit PIN', newPin);
    await type(p, 'Repeat the PIN', newPin);
    await shot(p, 'create_pin');
    await tap(p, 'Create account', { wait: 3500 });
  } else {
    await type(p, 'PIN', '123456');
    await tap(p, 'Sign in', { wait: 3500 });
  }
}
async function dump(p, label) { console.log('---- ' + label + '\n' + (await p.locator('body').ariaSnapshot()).slice(0, 2500)); }


(async () => {
  const browser = await chromium.launch();
  const mk = async () => { const c = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 }); const p = await c.newPage(); p.on('pageerror', (e) => console.log('PAGEERR', e.message.slice(0, 200))); return p; };
  const O = await mk(), Cl = await mk(), Z = await mk();
  try {
    console.log('Shop owner phone: sign up');
    await login(O, '70000004', '+96170000004', true);
    await type(O, 'Your name', 'Rami Khoury');
    await tap(O, 'I own a barber shop');
    await tap(O, 'I accept the Terms', { role: 'checkbox' });
    await tap(O, 'Continue', { wait: 3000 });
    ok(await sees(O, 'Set up your barber shop'), 'Owner picked "barber shop" → shop setup');
    await type(O, 'Shop name', 'Fade Factory');
    await type(O, 'Shop address', 'Antelias, main road');
    await shot(O, 'setup');
    for (let i = 0; i < 6; i++) { await O.mouse.move(195, 420); await O.mouse.wheel(0, 600); await sleep(300); }
    await tap(O, 'Create my shop', { wait: 4000 });
    ok(await sees(O, 'Your shop is being reviewed'), 'Shop created, waiting for review');
    await tap(O, 'Barbers', { role: 'tab', wait: 2000 });
    ok(await sees(O, 'My barbers'), 'Barbers tab');
    await tap(O, 'Add a barber', { wait: 2000 });
    ok(await sees(O, 'Cuts at Fade Factory'), 'Add-barber form knows the shop');
    await type(O, "Barber's name", 'Ziad Haddad');
    await type(O, 'His mobile number', '70 000 005');
    await tap(O, 'Skin fade', { role: 'checkbox' });
    await shot(O, 'add_barber');
    await tap(O, 'Add barber', { exact: true, wait: 3000 });
    ok(await sees(O, 'Ziad Haddad'), 'Ziad appears in the shop\'s barbers');
    await shot(O, 'barbers');

    // Halla2 admin approves the shop (same as "Approve shop" in Admin)
    const sUid = (await docs('shops'))[0].id;
    await rpc('adminSetBarberStatus', { shopId: sUid, status: 'live' });
    ok((await docs('barbers')).every((b) => b.data.listed === true), 'Admin approved the shop → its barbers are listed');

    console.log('Ziad\'s own phone: logs in with the number the shop entered');
    await login(Z, '70000005', '+96170000005', true);
    await type(Z, 'Your name', 'Ziad Haddad');
    await tap(Z, 'I accept the Terms', { role: 'checkbox' });
    await tap(Z, 'Continue', { wait: 5000 });
    ok(await sees(Z, 'Sabah el kheir, Ziad'), 'Ziad is linked straight to his shop profile (no setup needed)');
    ok(await sees(O, 'Ziad Haddad joined'), 'Owner told "Ziad Haddad joined"');
    await shot(Z, 'ziad_today');

    console.log('Client phone: finds the shop barber and books');
    await login(Cl, '70000001', '+96170000001', false);
    await type(Cl, 'Your name', 'Karim Haddad');
    await tap(Cl, 'I accept the Terms', { role: 'checkbox' });
    await tap(Cl, 'Continue', { wait: 3000 });
    await tap(Cl, 'Find my barbers', { wait: 3000 });
    ok(await sees(Cl, 'at Fade Factory'), 'Client sees "Ziad Haddad · at Fade Factory"');
    await tap(Cl, 'Barber Ziad Haddad', { wait: 3000 });
    await tap(Cl, 'See Fade Factory', { wait: 3000 });
    ok(await sees(Cl, 'Barbers (1)'), 'Shop page lists its barbers');
    await shot(Cl, 'shop_page');
    await tap(Cl, 'Barber Ziad Haddad', { wait: 3000 });
    await tap(Cl, 'Book · from', { wait: 3000 });
    let tm = new Date(Date.now() + 864e5); if (tm.getDay() === 0) tm = new Date(Date.now() + 2 * 864e5);
    await tap(Cl, `${['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][tm.getDay()]} ${tm.getDate()}`, { wait: 2000 });
    await tap(Cl, '4:00 PM', { exact: true });
    await tap(Cl, 'Continue', { wait: 2000 });
    await tap(Cl, 'Send booking request', { wait: 4000 });
    ok(await sees(Cl, 'Waiting for'), 'Client booked Ziad');

    console.log('Shop owner and Ziad both receive it');
    ok(await sees(O, 'New booking for Ziad'), 'Owner got "New booking for Ziad"');
    await tap(O, 'Today', { role: 'tab', wait: 2000 });
    ok(await sees(O, 'with Ziad'), 'Owner\'s Today screen shows which barber the booking is for');
    await shot(O, 'request');
    ok(await sees(Z, 'New booking request'), 'Ziad got the booking on his own phone');
    await tap(Z, 'Booking with Karim Haddad', { wait: 2500 });
    await shot(Z, 'ziad_request');
    await tap(Z, 'Accept', { exact: true, wait: 2500 });
    ok(await sees(Cl, 'Confirmed'), 'Ziad accepted → client sees Confirmed');
    await Z.goBack(); await sleep(1500);
    await tap(Z, 'Earnings', { role: 'tab', wait: 2500 });
    ok(await sees(Z, 'My earnings'), 'Ziad sees his own earnings (no shop wallet)');
    await shot(Z, 'ziad_earnings');
    await tap(O, 'Wallet', { role: 'tab', wait: 2500 });
    ok(await sees(O, 'Your plan'), 'Owner wallet shows the plan picker');
    ok(await sees(O, 'first month is free'), 'Owner sees his free month');
    await shot(O, 'wallet');
  } catch (e) {
    console.log('STEP FAILED:', e.message.split('\n')[0]);
    fail++;
    await shot(O, 'fail_owner'); await shot(Cl, 'fail_client'); await shot(Z, 'fail_ziad');
    await dump(O, 'owner'); await dump(Cl, 'client'); await dump(Z, 'ziad');
  }
  console.log(`\nUI RESULT: ${pass} passed, ${fail} failed`);
  await browser.close();
  process.exit(fail ? 1 : 0);
})();
