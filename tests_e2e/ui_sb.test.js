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
  const B = await mk(), Cl = await mk();
  try {
    console.log('Barber phone: sign up');
    await login(B, '70000002', '+96170000002', true);
    ok(await sees(B, 'Welcome to Halla2'), 'Barber signed in with phone + PIN');
    await type(B, 'Your name', 'Hadi Khoury');
    await tap(B, 'I accept the Terms', { role: 'checkbox' });
    await shot(B, 'barber_role');
    await tap(B, 'Continue', { wait: 3000 });
    ok(await sees(B, 'Set up your barber profile'), 'Barber profile setup opened');
    await tap(B, 'Jal el Dib', { role: 'checkbox' });
    await tap(B, 'Antelias', { role: 'checkbox' });
    await tap(B, 'Taper fade', { role: 'checkbox' });
    await shot(B, 'barber_setup');
    await tap(B, 'Submit my profile', { wait: 4000 });
    ok(await sees(B, 'being reviewed'), 'Barber sees "profile under review"');
    await shot(B, 'barber_pending');

    // Halla2 team approves (same as tapping "Approve & verify" in Admin)
    const bUid = (await docs('barbers'))[0].id;
    await rpc('adminSetBarberStatus', { barberId: bUid, status: 'live' });
    ok((await doc('barbers/' + bUid)).listed === true, 'Admin approved the barber (listed)');

    console.log('Client phone: sign up and book');
    await login(Cl, '71234567', '+96171234567', false, '482915');
    ok(await sees(Cl, 'Your name'), 'New client created an account with a PIN (no SMS)');
    await type(Cl, 'Your name', 'Karim Haddad');
    await tap(Cl, 'I accept the Terms', { role: 'checkbox' });
    await tap(Cl, 'Continue', { wait: 3000 });
    ok(await sees(Cl, 'What cut do you want?'), 'Client reached the Match screen');
    await shot(Cl, 'client_match');
    await tap(Cl, 'Find my barbers', { wait: 3000 });
    ok(await sees(Cl, 'Hadi Khoury'), 'Client sees Hadi in matches');
    await shot(Cl, 'client_results');
    await tap(Cl, 'Barber Hadi Khoury', { wait: 3000 });
    await shot(Cl, 'client_profile');
    await tap(Cl, 'Book · from', { wait: 3000 });
    let tm = new Date(Date.now() + 864e5); if (tm.getDay() === 0) tm = new Date(Date.now() + 2 * 864e5);
    await tap(Cl, `${['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][tm.getDay()]} ${tm.getDate()}`, { wait: 2000 });
    await tap(Cl, '4:00 PM', { exact: true });
    await type(Cl, 'Street, building, floor', 'Main road, Bldg 12, 3rd floor');
    await shot(Cl, 'client_book');
    await tap(Cl, 'Continue', { wait: 2000 });
    ok(await sees(Cl, 'Confirm booking'), 'Confirm screen');
    await shot(Cl, 'client_confirm');
    await tap(Cl, 'Send booking request', { wait: 4000 });
    ok(await sees(Cl, 'Waiting for barber'), 'Client booking sent – waiting for barber');
    await shot(Cl, 'client_waiting');

    console.log('Barber phone receives it');
    ok(await sees(B, 'New booking request'), 'Barber got the in-app notification banner');
    await shot(B, 'barber_banner');
    ok(await sees(B, 'New requests (1)'), 'Request appears on barber Today screen instantly');
    await tap(B, 'Booking with Karim Haddad', { wait: 2500 });
    await shot(B, 'barber_request');
    await tap(B, 'Accept', { exact: true, wait: 2500 });
    ok(await sees(Cl, 'Confirmed'), 'Client screen updates to Confirmed live');
    ok(await sees(Cl, 'Booking confirmed'), 'Client got the "Booking confirmed" notification');
    await shot(Cl, 'client_confirmed');

    console.log('Chat both ways');
    await tap(Cl, 'Chat with Hadi', { wait: 3000 });
    await type(Cl, 'Message Hadi', 'Can you do a low taper? Keep the top long 🙏');
    await tap(Cl, 'Send', { exact: true, wait: 2500 });
    ok(await sees(B, 'Karim Haddad'), 'Barber notified of the message');
    await B.goBack(); await sleep(1500);
    await tap(B, 'Chats', { role: 'tab', wait: 2000 }).catch(async () => { await tap(B, 'Chats'); });
    await tap(B, 'Chat with Karim Haddad', { wait: 3000 });
    ok(await sees(B, 'low taper'), 'Barber reads the client message');
    await type(B, 'Message Karim', 'Ahla Karim! Yes 100%, see you tomorrow');
    await tap(B, 'Send', { exact: true, wait: 2500 });
    ok(await sees(Cl, 'Ahla Karim'), 'Client sees the barber reply live');
    await shot(Cl, 'client_chat');
    await shot(B, 'barber_chat');

    console.log('Barber completes the cut → 15% of the service deducted');
    const bk = { data: () => null }; const bkd = (await docs('bookings'))[0].data;
    await B.goBack(); await sleep(1000);
    await tap(B, 'Today', { role: 'tab', wait: 1500 }).catch(async () => { await tap(B, 'Today'); });
    await tap(B, 'Booking with Karim Haddad', { wait: 2500 });
    await tap(B, 'On my way', { wait: 2500 });
    ok(await sees(Cl, 'on the way'), 'Client told the barber is on the way');
    await tap(B, 'Mark as done', { wait: 1500 });
    await shot(B, 'barber_done_confirm');
    await tap(B, 'Mark as done', { wait: 3500 });
    let w = null;
    for (let i = 0; i < 30 && !(w && w.balance); i++) { w = await doc(`wallets/${bUid}`); await sleep(500); }
    const svc = bkd.subtotal;
    ok(w && Math.abs(w.balance + Math.round(svc * 15) / 100) < 0.001, `Wallet charged 15% of the $${svc} service (travel fee excluded) = $${(svc * 0.15).toFixed(2)} (balance ${w && w.balance})`);
    await B.goBack(); await sleep(1000);
    await tap(B, 'Wallet', { role: 'tab', wait: 2500 }).catch(async () => { await tap(B, 'Wallet'); });
    await shot(B, 'barber_wallet_top');
    for (let i = 0; i < 6; i++) { await B.mouse.move(195, 420); await B.mouse.wheel(0, 600); await sleep(400); }
    ok(await sees(B, 'Commission'), 'Commission shows in barber wallet history');
    await shot(B, 'barber_wallet');

    console.log('Client rates');
    await Cl.goBack(); await sleep(2000);
    ok(await sees(Cl, 'Rate Hadi'), 'Client can rate after the cut');
    await tap(Cl, 'Rate Hadi', { wait: 2000 });
    await tap(Cl, 'Send review', { wait: 3000 });
    let rc = 0;
    for (let i = 0; i < 20 && !rc; i++) { rc = (await doc(`barbers/${bUid}`)).ratingCount; await sleep(500); }
    ok(rc === 1, 'Review saved and barber rating updated');
    await shot(Cl, 'client_after_review');
  } catch (e) {
    console.log('STEP FAILED:', e.message.split('\n')[0]);
    fail++;
    await shot(B, 'fail_barber'); await shot(Cl, 'fail_client');
    await dump(B, 'barber'); await dump(Cl, 'client');
  }
  console.log(`\nUI RESULT: ${pass} passed, ${fail} failed`);
  await browser.close();
  process.exit(fail ? 1 : 0);
})();
