(function () {
  "use strict";
  const $ = (s) => document.querySelector(s),
    app = $("#app"),
    C = H2Core;
  const esc = (s) =>
    String(s ?? "").replace(
      /[&<>"']/g,
      (c) =>
        ({
          "&": "&amp;",
          "<": "&lt;",
          ">": "&gt;",
          '"': "&quot;",
          "'": "&#39;",
        })[c],
    );
  const paths = {
    brand:
      '<circle cx="6" cy="6" r="3"/><circle cx="6" cy="18" r="3"/><path d="m8 8 13 13M8 16 21 3M14 9l-1 1"/>',
    discover: '<circle cx="10" cy="10" r="6"/><path d="m15 15 5 5"/>',
    bookings:
      '<rect x="3" y="5" width="18" height="16" rx="3"/><path d="M7 3v5m10-5v5M3 11h18"/>',
    inbox: '<path d="M4 5h16v12H9l-5 4z"/>',
    account: '<circle cx="12" cy="7" r="4"/><path d="M4 21c0-8 16-8 16 0"/>',
    team: '<circle cx="9" cy="8" r="3"/><path d="M3 20c0-7 12-7 12 0m1-15a3 3 0 0 1 0 6m1 3c3 0 4 2 4 5"/>',
    schedule: '<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/>',
  };
  const icon = (k, w = 21) =>
    `<svg aria-hidden="true" width="${w}" height="${w}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${paths[k] || ""}</svg>`;
  const btn = (a, label, cl = "secondary", v = "") =>
    `<button type="button" class="${cl}" data-do="${a}" data-v="${esc(v)}">${label}</button>`;
  const field = (label, el) => `<label class="field">${label}${el}</label>`;
  const empty = (t, p) =>
    `<div class="empty"><strong>${esc(t)}</strong><p>${esc(p)}</p></div>`;
  const section = (t, sub = "") =>
    `<div class="sectionhead"><h2>${esc(t)}</h2><span class="rule">${esc(sub)}</span></div>`;
  const top = (t, p = "", back = "") =>
    `<div class="top">${back ? btn("back", "‹ Back", "back", back) : ""}<h1>${esc(t)}</h1>${p ? `<p>${esc(p)}</p>` : ""}</div>`;
  const fmt = (d, opts) =>
    new Intl.DateTimeFormat("en-GB", { timeZone: C.zone, ...opts }).format(
      new Date(d),
    );
  const day = (d) =>
      fmt(d, { weekday: "short", day: "numeric", month: "short" }),
    clock = (d) => fmt(d, { hour: "2-digit", minute: "2-digit", hour12: true }),
    money = (n) => "$" + Number(n);
  const db = () => Data.db,
    actor = () => Data.actor,
    role = () => actor()?.role || "client",
    barber = (id) => db().barbers.find((b) => b.id === id);
  const roleNames = { client: "Client", barber: "Barber", owner: "Shop owner" };
  const escPhoto = (p) =>
    typeof p === "string" &&
    p.length <= 180000 &&
    /^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/.test(p)
      ? p
      : "";
  let page = "discover",
    search = "",
    homeOnly = false,
    areaFilter = "",
    plan = null,
    choice = {},
    thread = null,
    draftPhoto = "",
    busy = false,
    toastTimer,
    fromProfile = false,
    pendingPhone = "",
    inviteCode = "",
    memberKind = "independent";
  function navKeys() {
    return role() === "client"
      ? [
          ["discover", "Find a barber"],
          ["bookings", "Bookings"],
          ["inbox", "Messages"],
          ["account", "Account"],
        ]
      : role() === "owner"
        ? [
            ["bookings", "Bookings"],
            ["team", "Team"],
            ["account", "Account"],
          ]
        : [
            ["bookings", "Bookings"],
            ["schedule", "Hours"],
            ["inbox", "Messages"],
            ["account", "Account"],
          ];
  }
  function defaultPage() {
    return role() === "client" ? "discover" : "bookings";
  }
  function go(s) {
    page = s;
    render();
    window.scrollTo(0, 0);
    const h = $("h1");
    if (h) {
      h.tabIndex = -1;
      h.focus({ preventScroll: true });
    }
  }
  function notify(msg) {
    const el = $("#toast");
    el.textContent = msg;
    el.hidden = false;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => (el.hidden = true), 4800);
  }
  function confirmAction(title, detail, yes) {
    const d = $("#confirm");
    $("#confirmTitle").textContent = title;
    $("#confirmBody").textContent = detail;
    $("#yes").textContent = yes;
    d.showModal();
    return new Promise((res) => {
      d.addEventListener("close", () => res(d.returnValue === "yes"), {
        once: true,
      });
    });
  }
  function portrait(b) {
    return `<span class="portrait ${["teal", "clay", "olive"].includes(b.color) ? b.color : "teal"}" aria-hidden="true">${esc(b.initials)}</span>`;
  }
  function card(b) {
    return `<button class="card" data-do="profile" data-v="${esc(b.id)}">${portrait(b)}<span class="meta"><strong>${esc(b.name)}</strong><span class="sub">${esc(b.specialty)}</span><span class="tag">${esc(b.area)}</span></span><span class="arrow" aria-hidden="true">›</span></button>`;
  }
  function matches() {
    const q = search.trim().toLowerCase();
    return db().barbers.filter(
      (b) =>
        b.active !== false &&
        (!homeOnly || b.home) &&
        (!areaFilter || b.area === areaFilter) &&
        [b.name, b.area, b.specialty].join(" ").toLowerCase().includes(q),
    );
  }
  function gallery() {
    const m = matches();
    return (
      m.map(card).join("") ||
      empty(
        "No barbers found",
        db().barbers.length
          ? "Try another area or style."
          : "Barbers will appear as they join.",
      )
    );
  }
  function areaOptions(selected, blank) {
    return (
      (blank ? `<option value="">${esc(blank)}</option>` : "") +
      C.areas
        .map(
          ([region, names]) =>
            `<optgroup label="${esc(region)}">${names.map((n) => `<option ${n === selected ? "selected" : ""}>${esc(n)}</option>`).join("")}</optgroup>`,
        )
        .join("")
    );
  }
  function discover() {
    return `<div class="hero"><i class="pole"></i><span class="eyebrow">Barbers in Lebanon</span><h1>Meet your barber<br>before you book.</h1><p>Find your cut, talk it through, and pick a time.</p></div><main>${section("Find a barber")}<label class="search"><span class="hidden">Search by barber, area or style</span><input type="search" id="search" aria-label="Search by barber, area or style" placeholder="Search by barber, area or style" value="${esc(search)}"></label><div class="filters">${[
      ["All barbers", false],
      ["Home visits", true],
    ]
      .map(
        ([n, v]) =>
          `<button class="chip" data-do="filter" data-v="${v}" aria-pressed="${v === homeOnly}">${n}</button>`,
      )
      .join(
        "",
      )}</div><label class="field"><span class="hidden">Area</span><select id="areaFilter" aria-label="Filter by area">${areaOptions(areaFilter, "All areas")}</select></label><div class="sectionhead"><span class="eyebrow">Barber directory</span><span id="count" class="rule">${matches().length} results</span></div><div id="gallery">${gallery()}</div>${Data.mode === "demo" ? '<p class="demofoot">Demo profiles and appointments stay on this device.</p>' : !actor() ? btn("login", "Sign in with +961 mobile", "primary wide") + btn("demo", "Try the demo", "secondary wide") : ""}</main>`;
  }
  function available() {
    return db()
      .slots.filter(
        (s) =>
          s.barber_id === choice.barber &&
          !s.taken &&
          Date.parse(s.starts_at) > Date.now(),
      )
      .sort((a, b) => a.starts_at.localeCompare(b.starts_at));
  }
  function profile() {
    const b = barber(choice.barber);
    if (!b) return empty("Barber unavailable", "Return to the directory.");
    const low = Math.min(...db().services.map((s) => s.price));
    return `<main><div class="top">${btn("back", "‹ Directory", "back", "discover")}<div class="row">${portrait(b)}<div><span class="eyebrow">${esc(b.area)}</span><h1>${esc(b.name)}</h1></div></div><p>${esc(b.bio)}</p></div><div class="box"><div class="spread"><strong>${esc(b.specialty)}</strong>${Number.isFinite(low) ? `<span class="price">From ${money(low)}</span>` : ""}</div><p class="sub">${b.home ? "At the shop or at your home" : "Appointments at the shop"}</p></div>${section("Services")}<div class="box">${db()
      .services.map(
        (s) =>
          `<div class="item spread"><div><strong>${esc(s.name)}</strong><div class="sub">${s.minutes} minutes</div></div><span class="price">${money(s.price)}</span></div>`,
      )
      .join(
        "",
      )}</div>${btn("bookStart", "Choose an appointment", "primary wide")}${btn("chatStart", "Message barber", "secondary wide")}</main>`;
  }
  function booking() {
    const b = barber(choice.barber);
    const svc = db().services.find((s) => s.id === choice.service);
    const slots = available(),
      days = [...new Set(slots.map((s) => C.key(new Date(s.starts_at))))];
    if (!days.includes(choice.day)) choice.day = days[0];
    const times = slots.filter(
      (s) => C.key(new Date(s.starts_at)) === choice.day,
    );
    return `<main>${top("Choose an appointment", b.name + " · Times in Beirut", "profile")}<form id="reserve">${field(
      "Service",
      `<select id="service">${db()
        .services.map(
          (s) =>
            `<option value="${esc(s.id)}" ${s.id === choice.service ? "selected" : ""}>${esc(s.name)} · ${s.minutes} min · ${money(s.price)}</option>`,
        )
        .join("")}</select>`,
    )}${section("Available times")}<div class="dategrid">${days.map((d) => `<button type="button" class="chip" data-do="day" data-v="${d}" aria-pressed="${d === choice.day}">${day(C.beirutTime(d, 12))}</button>`).join("")}</div><div class="filters">${times.map((s) => `<button type="button" class="chip" data-do="time" data-v="${s.id}" aria-pressed="${s.id === choice.slot}">${clock(s.starts_at)}</button>`).join("")}</div>${slots.length ? "" : empty("No open times", "Message the barber or check another day.")}${field("Visit", `<select id="visit"><option value="shop">At the shop</option>${b.home ? `<option value="home" ${choice.visit === "home" ? "selected" : ""}>At my home</option>` : ""}</select>`)}${field("Your name", `<input name="client_name" autocomplete="given-name" maxlength="80" required value="${esc(choice.name)}">`)}${choice.visit === "home" ? field("Home visit address", `<input name="address" autocomplete="street-address" maxlength="240" required value="${esc(choice.address)}">`) : ""}<button class="primary wide" ${!choice.slot || !svc ? "disabled" : ""}>Request appointment${svc ? " · " + money(svc.price) : ""}</button></form></main>`;
  }
  function bookingList() {
    const r = role(),
      rows = [...db().bookings].sort(
        (a, b) =>
          Number(C.active(b)) - Number(C.active(a)) ||
          Date.parse(a.starts_at) - Date.parse(b.starts_at),
      );
    return `<main>${top(r === "client" ? "Your bookings" : r === "owner" ? "Shop appointments" : "Your appointments", r === "client" ? "Track your requests and confirmed appointments." : "Review requests and upcoming visits.")}${
      rows.length
        ? rows
            .map((b) => {
              const bar = barber(b.barber_id),
                staff = r !== "client";
              return `<article class="box"><div class="spread"><span class="eyebrow">${esc(day(b.starts_at))} · ${esc(clock(b.starts_at))}</span><span class="status ${esc(b.status)}">${esc(b.status)}</span></div><h2 style="margin:10px 0">${esc(b.service_name)}</h2><div class="sub">${esc(bar?.name)} · ${b.minutes} min · ${money(b.price)} · ${b.visit === "home" ? "Home visit" : "At the shop"}</div>${staff ? `<p><strong>${esc(b.client_name)}</strong></p>` : ""}${b.visit === "home" ? `<p class="sub">${esc(b.address)}</p>` : ""}<div class="actions">${staff && b.status === "requested" ? btn("status", "Confirm", "primary", b.id + "|confirmed") : ""}${staff && b.status === "confirmed" && Date.parse(b.starts_at) <= Date.now() ? btn("status", "Complete", "primary", b.id + "|completed") : ""}${b.status === "confirmed" && Data.native() ? btn("calendar", "Add to Calendar", "secondary", b.id) : ""}${C.active(b) ? btn("status", "Cancel", "quiet", b.id + "|cancelled") : ""}</div></article>`;
            })
            .join("")
        : empty(
            "No appointments yet",
            r === "client"
              ? "Choose a barber and request your first appointment."
              : "New client requests will appear here.",
          )
    }${!rows.length && r === "client" ? btn("back", "Find a barber", "primary wide", "discover") : ""}</main>`;
  }
  function permittedTeam() {
    return db().barbers.filter(
      (b) =>
        b.active !== false &&
        (role() === "owner"
          ? b.shop_id === actor().shop_id
          : b.id === actor()?.barber_id),
    );
  }
  function hours() {
    const staff = permittedTeam();
    const items = staff
      .map(
        (b) =>
          `<div class="box"><div class="row">${portrait(b)}<div><strong>${esc(b.name)}</strong><div class="sub">${esc(b.area)}</div></div></div><p class="sub">${db().slots.filter((s) => s.barber_id === b.id && !s.taken && Date.parse(s.starts_at) > Date.now()).length} open times in the schedule</p></div>`,
      )
      .join("");
    return `<main>${top(role() === "owner" ? "Your team" : "Your hours", "Open appointment times for clients. All times are in Beirut.")}${items}${role() === "owner" && Data.mode === "live" ? btn("invite", "Create a barber invite", "primary wide") + (inviteCode ? field("Single-use team code · expires in 48 hours", `<input readonly value="${esc(inviteCode)}">`) : "") : ""}${staff.length ? `<form id="slotform" class="box"><h2>Open a time</h2>${field("Barber", `<select name="barber_id">${staff.map((b) => `<option value="${esc(b.id)}">${esc(b.name)}</option>`).join("")}</select>`)}${field("Date", `<input type="date" name="date" required min="${C.key(new Date())}">`)}${field("Start time", `<select name="hour">${Array.from({ length: 24 }, (_, i) => `<option value="${i}" ${i === 10 ? "selected" : ""}>${String(i).padStart(2, "0")}:00</option>`).join("")}</select>`)}<button class="primary">Open time</button></form>` : empty("No barbers assigned", "The shop operator can assign your team.")}</main>`;
  }
  function threads() {
    const map = new Map();
    db().messages.forEach((m) => map.set(m.client_id + "|" + m.barber_id, m));
    const rows = [...map.values()].reverse();
    return `<main>${top("Messages", "Talk through the cut before your visit.")}${rows.map((m) => `<button class="card" data-do="openThread" data-v="${m.client_id}|${m.barber_id}"><span class="meta"><strong>${esc(role() === "client" ? barber(m.barber_id)?.name : "Client · " + m.client_id.slice(-5))}</strong><span class="sub">${esc(m.body.slice(0, 75) || "Photo")}</span></span><span class="arrow">›</span></button>`).join("") || empty("No conversations yet", role() === "client" ? "Open a barber profile and tap Message barber." : "When a client writes, their conversation will appear here.")}</main>`;
  }
  function chat() {
    const { client_id, barber_id } = thread,
      pair = (m) => m.client_id === client_id && m.barber_id === barber_id;
    const blocked = db().blocks.some(pair),
      rows = db().messages.filter(pair);
    return `<main>${top(role() === "client" ? barber(barber_id)?.name || "Barber" : "Client · " + client_id.slice(-5), "Private conversation", fromProfile ? "profile" : "inbox")}<div id="messages">${rows.map((m) => `<article class="msg ${m.sender_id === actor().id ? "mine" : ""}">${escPhoto(m.photo) ? `<img src="${escPhoto(m.photo)}" alt="Shared hairstyle reference">` : ""}<p>${esc(m.body)}</p><time>${day(m.created_at)} · ${clock(m.created_at)}</time>${m.sender_id !== actor().id ? btn("report", "Report", "quiet small", m.id) : ""}</article>`).join("") || empty("Start the conversation", "Describe the cut you want or add a reference photo.")}</div>${blocked ? empty("Conversation blocked", "Messages are closed for this conversation.") : `<form id="chatForm" class="box">${field("Your message", '<textarea name="body" rows="2" maxlength="1000" placeholder="Write a message"></textarea>')}<div id="attachment"></div><div class="actions"><label class="secondary attach">Add photo<input id="photo" type="file" accept="image/*" aria-label="Add reference photo"></label><button class="primary">Send</button></div></form>${rows.length ? btn("block", "Block conversation", "quiet") : ""}`}</main>`;
  }
  function account() {
    return `<main>${top("Account")}<div class="box"><span class="eyebrow">${Data.mode === "demo" ? "On-device demo" : "Live account"}</span><h2 style="margin-top:8px">${esc(actor() ? roleNames[role()] : "Guest")}</h2><p class="sub">${Data.mode === "demo" ? "Try the same appointment from each role. All demo data stays on this device." : actor() ? "Your access is linked to your verified mobile number." : "Browse barbers or sign in to request an appointment."}</p></div>${Data.mode === "demo" ? section("Switch demo role") + ["client", "barber", "owner"].map((r) => btn("role", roleNames[r] + (r === role() ? " · selected" : ""), "secondary wide", r)).join("") + (Data.configured ? btn("live", "Return to live app", "primary wide") : "") + btn("reset", "Reset demo data", "quiet wide") : (!actor() ? btn("login", "Sign in with mobile", "primary wide") : btn("logout", "Sign out", "secondary wide")) + (actor() && role() === "client" ? btn("back", "Join as barber or shop owner", "secondary wide", "join") : "") + btn("demo", "Open on-device demo", "secondary wide") + (actor() ? btn("delete", "Delete account", "danger wide") : "")}${btn("back", "Privacy", "quiet wide", "privacy")}</main>`;
  }
  const needsPlan = () => Data.native() && memberKind !== "join";
  function planBox() {
    if (!needsPlan()) return "";
    if (plan === null) {
      plan = { loading: true };
      Data.plan()
        .then((p) => (plan = p || {}))
        .catch(() => (plan = {}))
        .finally(() => page === "join" && render());
    }
    if (plan.loading)
      return `<div class="box"><p class="sub">Loading the barber plan…</p></div>`;
    if (plan.active)
      return `<div class="box"><span class="eyebrow">Barber plan</span><h2 style="margin:8px 0">Active</h2><p class="sub">Manage or cancel it anytime in iPhone Settings → Apple ID → Subscriptions.</p></div>`;
    if (!plan.price)
      return `<div class="box"><span class="eyebrow">Barber plan</span><p class="sub">The barber plan is not available right now. Check your connection and try again.</p>${btn("planReload", "Try again", "secondary wide")}</div>`;
    const first = plan.eligible && plan.intro;
    return `<div class="box"><span class="eyebrow">Barber plan</span><h2 style="margin:8px 0">${first ? esc(plan.intro) + " for your first month" : esc(plan.price) + " per month"}</h2><p class="sub">${first ? "Then " + esc(plan.price) + " per month. " : ""}Get booked by clients across Lebanon, manage your schedule and chat with clients. Renews monthly until you cancel in iPhone Settings → Apple ID → Subscriptions.</p>${btn("planBuy", first ? "Start for " + esc(plan.intro) : "Subscribe for " + esc(plan.price) + " a month", "primary wide")}${btn("planRestore", "Restore purchase", "quiet wide")}</div>`;
  }
  function join() {
    return `<main>${top("Join Halla2", "Create your own shop or join a team using its invitation code.", "account")}${planBox()}<form id="onboarding" class="box">${field("I am", `<select id="memberKind"><option value="independent">An independent barber</option><option value="join" ${memberKind === "join" ? "selected" : ""}>A barber joining a shop</option><option value="owner" ${memberKind === "owner" ? "selected" : ""}>A shop owner</option></select>`)}${field(memberKind === "owner" ? "Shop name" : "Public barber name", '<input name="name" required maxlength="80">')}${field("Area", `<select name="area" required>${areaOptions("", "Choose your area")}</select>`)}${memberKind === "join" ? field("Team invite code", '<input name="code" required>') : ""}${memberKind !== "owner" ? field("Specialty", '<input name="specialty" required maxlength="120">') + field("About your work", '<textarea name="bio" maxlength="500"></textarea>') + '<label><input type="checkbox" name="home"> Offer home visits</label>' : ""}<p class="sub">Your account will use the selected professional role.</p><button class="primary">Set up workspace</button></form></main>`;
  }
  function privacy() {
    return `<main>${top("Privacy", "", "account")}<div class="box"><h2>Demo mode</h2><p>Demo appointments, photos and messages are stored on this device. Reset demo data in Account to erase them.</p><h2>Live accounts</h2><p>The booking service uses your mobile number for sign-in. Your barber and their shop owner can see the name, service, appointment time and any home-visit address you provide. Chat and photo messages are visible to participants. The service operator can review reported content.</p><p>Use Block in a conversation to stop further messages. You can request account deletion directly in Account.</p></div></main>`;
  }
  function login() {
    return `<main>${top("Mobile sign-in", pendingPhone ? "Enter the code from your text message." : "We’ll text a verification code to your Lebanese mobile number.", "account")}<form class="box" id="${pendingPhone ? "verify" : "otp"}">${pendingPhone ? field("Verification code", '<input name="code" inputmode="numeric" autocomplete="one-time-code" pattern="[0-9]{6}" maxlength="6" required>') : field("Mobile number (+961)", '<input name="phone" type="tel" dir="ltr" autocomplete="tel" placeholder="03 123 456 or 71 234 567" required>')}<button class="primary wide">${pendingPhone ? "Verify and sign in" : "Send code"}</button>${pendingPhone ? btn("newPhone", "Use another number", "quiet") : ""}</form></main>`;
  }
  function render() {
    if (!db()) return;
    const views = {
      join,
      discover,
      profile,
      book: booking,
      bookings: bookingList,
      schedule: hours,
      team: hours,
      inbox: threads,
      chat,
      account,
      privacy,
      login,
    };
    const nav = navKeys();
    const active =
      page === "profile" || page === "book"
        ? "discover"
        : page === "chat"
          ? "inbox"
          : page === "privacy" || page === "login"
            ? "account"
            : page;
    app.innerHTML = `<header><span class="brand">${icon("brand", 25)}Halla2</span>${btn("back", `<span class="live-dot"></span>${Data.mode === "demo" ? "Demo · " : ""}${esc(actor() ? roleNames[role()] : "Guest")}`, "workspace", "account")}</header>${(views[page] || discover)()}<nav class="bottom" aria-label="Main navigation"><div class="navinner">${nav.map(([k, n]) => `<button class="navbtn ${k === active ? "active" : ""}" ${k === active ? 'aria-current="page"' : ""} data-do="back" data-v="${k}">${icon(k)}${esc(n)}</button>`).join("")}</div></nav>`;
  }
  async function photoData(file) {
    if (!file || !file.type.startsWith("image/"))
      throw Error("Choose an image file.");
    if (file.size > 20e6) throw Error("Choose a photo under 20 MB.");
    const img = new Image(),
      url = URL.createObjectURL(file);
    try {
      img.src = url;
      await img.decode();
      let scale = Math.min(1, 700 / Math.max(img.width, img.height));
      for (let i = 0; i < 4; i++) {
        const cvs = document.createElement("canvas");
        cvs.width = Math.max(1, Math.round(img.width * scale));
        cvs.height = Math.max(1, Math.round(img.height * scale));
        const ctx = cvs.getContext("2d");
        ctx.fillStyle = "#fff";
        ctx.fillRect(0, 0, cvs.width, cvs.height);
        ctx.drawImage(img, 0, 0, cvs.width, cvs.height);
        const data = cvs.toDataURL("image/jpeg", 0.68);
        if (data.length <= 180000) return data;
        scale *= 0.72;
      }
      throw Error("Choose a smaller image.");
    } finally {
      URL.revokeObjectURL(url);
    }
  }
  async function run(fn) {
    if (busy) return;
    busy = true;
    app.setAttribute("aria-busy", "true");
    try {
      await fn();
    } catch (e) {
      notify(e.message || "Please try again.");
    } finally {
      busy = false;
      app.removeAttribute("aria-busy");
    }
  }
  function remember() {
    const f = $("#reserve");
    if (f) {
      choice.name = f.elements.client_name.value;
      choice.address = f.elements.address?.value || "";
    }
  }
  app.addEventListener("input", (e) => {
    if (e.target.id === "search") {
      search = e.target.value;
      $("#gallery").innerHTML = gallery();
      $("#count").textContent = matches().length + " results";
    }
  });
  app.addEventListener("change", (e) => {
    const el = e.target;
    if (el.id === "areaFilter") {
      areaFilter = el.value;
      $("#gallery").innerHTML = gallery();
      $("#count").textContent = matches().length + " results";
    }
    if (el.id === "memberKind") {
      memberKind = el.value;
      render();
    }
    if (el.id === "service" || el.id === "visit") {
      remember();
      choice[el.id] = el.value;
      render();
    }
    if (el.id === "photo" && el.files.length)
      run(async () => {
        draftPhoto = await photoData(el.files[0]);
        $("#attachment").innerHTML =
          '<p class="sub">Photo attached</p><img class="thumb" alt="Attached photo preview" src="' +
          draftPhoto +
          '">';
      });
  });
  app.addEventListener("click", (e) => {
    const b = e.target.closest("[data-do]");
    if (!b) return;
    run(async () => {
      const v = b.dataset.v,
        a = b.dataset.do;
      switch (a) {
        case "back":
          go(v);
          break;
        case "planReload":
          plan = null;
          render();
          break;
        case "planBuy":
        case "planRestore":
          plan = (await (a === "planBuy" ? Data.planBuy() : Data.planRestore())) || plan;
          render();
          if (plan?.active) notify("Barber plan active.");
          else if (a === "planRestore") notify("No active barber plan was found.");
          break;
        case "filter":
          homeOnly = v === "true";
          render();
          break;
        case "profile":
          choice = { barber: v };
          go("profile");
          break;
        case "bookStart":
          if (!actor()) {
            pendingPhone = "";
            go("login");
            break;
          }
          choice = {
            barber: choice.barber,
            service: db().services[0]?.id,
            visit: "shop",
            id: C.uuid(),
          };
          go("book");
          break;
        case "day":
          remember();
          choice.day = v;
          choice.slot = null;
          render();
          break;
        case "time":
          remember();
          choice.slot = v;
          render();
          break;
        case "status": {
          const [id, status] = v.split("|");
          if (
            status === "cancelled" &&
            !(await confirmAction(
              "Cancel this appointment?",
              "The time will become available to other clients.",
              "Cancel appointment",
            ))
          )
            return;
          await Data.act("status", { id, status });
          render();
          notify("Appointment " + status + ".");
          break;
        }
        case "role":
        case "demo":
          await Data.demo(a === "role" ? v : "client");
          go(defaultPage());
          break;
        case "live":
          await Data.live();
          go(defaultPage());
          break;
        case "logout":
          await Data.out();
          go("discover");
          break;
        case "login":
        case "newPhone":
          pendingPhone = "";
          go("login");
          break;
        case "chatStart":
          if (!actor()) {
            pendingPhone = "";
            go("login");
            break;
          }
          thread = { client_id: actor().id, barber_id: choice.barber };
          fromProfile = true;
          draftPhoto = "";
          go("chat");
          break;
        case "openThread": {
          const [client_id, barber_id] = v.split("|");
          thread = { client_id, barber_id };
          fromProfile = false;
          draftPhoto = "";
          go("chat");
          break;
        }
        case "report":
          if (
            await confirmAction(
              "Report this message?",
              "A report will be recorded for moderation.",
              "Report",
            )
          ) {
            await Data.act("report", { ...thread, message_id: v });
            notify(
              Data.mode === "demo"
                ? "Demo report recorded on this device."
                : "Report sent.",
            );
          }
          break;
        case "block":
          if (
            await confirmAction(
              "Block this conversation?",
              "Neither participant will be able to send further messages.",
              "Block",
            )
          ) {
            await Data.act("block", thread);
            render();
          }
          break;
        case "reset":
          if (
            await confirmAction(
              "Erase demo data?",
              "This removes demo appointments, messages and photos on this device.",
              "Erase demo",
            )
          ) {
            await Data.clearDemo();
            go("discover");
          }
          break;
        case "delete":
          if (
            await confirmAction(
              "Delete your account?",
              "Your sign-in, bookings and conversations will be permanently deleted. Future appointments will be released.",
              "Delete account",
            )
          ) {
            await Data.act("delete_account", { confirm: "DELETE" });
            go("discover");
            notify("Account deleted.");
          }
          break;
        case "calendar": {
          const x = db().bookings.find((vv) => vv.id === v);
          await Data.native().postMessage({
            op: "calendar",
            title: x.service_name + " · " + barber(x.barber_id).name,
            start: x.starts_at,
            minutes: x.minutes,
            location: x.visit === "home" ? x.address : barber(x.barber_id).area,
          });
          break;
        }
        case "invite":
          inviteCode = await Data.onboard("invite", {});
          render();
          break;
        case "refresh":
          await Data.sync();
          render();
          notify("Updated.");
          break;
      }
    });
  });
  app.addEventListener("submit", (e) => {
    e.preventDefault();
    const f = e.target,
      form = new FormData(f);
    run(async () => {
      switch (f.id) {
        case "reserve":
          remember();
          await Data.act("reserve", {
            id: choice.id,
            slot_id: choice.slot,
            service_id: choice.service,
            client_name: choice.name,
            visit: choice.visit,
            address: choice.address,
          });
          go("bookings");
          notify("Appointment requested.");
          break;
        case "onboarding":
          if (needsPlan() && !plan?.active)
            throw Error("Start the barber plan above to set up your workspace.");
          await Data.onboard(memberKind, {
            name: form.get("name"),
            area: form.get("area"),
            code: form.get("code"),
            bio: form.get("bio"),
            specialty: form.get("specialty"),
            home: form.get("home") === "on",
          });
          go(defaultPage());
          break;
        case "slotform":
          await Data.act("slot", {
            barber_id: form.get("barber_id"),
            starts_at: C.beirutTime(form.get("date"), Number(form.get("hour"))),
          });
          render();
          notify("Time available to book.");
          break;
        case "chatForm": {
          if (!f.dataset.messageId) f.dataset.messageId = C.uuid();
          await Data.act("send", {
            ...thread,
            id: f.dataset.messageId,
            body: form.get("body"),
            photo: draftPhoto,
          });
          draftPhoto = "";
          render();
          notify("Message sent.");
          break;
        }
        case "otp": {
          const phone = C.lebaneseMobile(form.get("phone"));
          await Data.otp(phone);
          pendingPhone = phone;
          render();
          break;
        }
        case "verify":
          await Data.verify(pendingPhone, String(form.get("code")));
          pendingPhone = "";
          go(defaultPage());
          break;
      }
    });
  });
  async function init() {
    try {
      await Data.start();
      go(defaultPage());
    } catch (e) {
      app.innerHTML = `<main>${top("Can't reach Halla2", e.message)}<button id="retry" class="primary">Retry</button> <button id="offline" class="secondary">Open demo</button></main>`;
      $("#retry").onclick = init;
      $("#offline").onclick = async () => {
        await Data.demo();
        go("discover");
      };
    }
  }
  async function update() {
    if (
      busy ||
      Data.mode !== "live" ||
      !db() ||
      !["bookings", "inbox", "discover", "schedule", "team", "chat"].includes(
        page,
      ) ||
      document.hidden ||
      document.activeElement?.matches("input,textarea,select") ||
      $("dialog[open]") ||
      draftPhoto ||
      $("#chatForm textarea")?.value
    )
      return;
    await run(async () => {
      await Data.sync();
      render();
    });
  }
  window.addEventListener("focus", update);
  setInterval(update, 45000);
  init();
})();
