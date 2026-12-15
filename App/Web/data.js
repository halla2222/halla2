const Data = (() => {
  const core = H2Core,
    cfg = window.H2_CONFIG,
    storeKey = "halla2.demo.v1",
    roleKey = "halla2.role.v1";
  let session = null,
    actor = null,
    mode = "demo",
    snapshot = null,
    refreshing = null;
  const configured = Boolean(cfg.url && cfg.publishableKey);
  const native = () => window.webkit?.messageHandlers?.halla;
  async function keychain(op, value = "") {
    if (native()) return native().postMessage({ op, value });
  }
  const base = () => cfg.url.replace(/\/$/, "");
  async function request(
    path,
    { method = "GET", body, token, headers = {} } = {},
  ) {
    const res = await fetch(base() + path, {
      method,
      headers: {
        apikey: cfg.publishableKey,
        "Content-Type": "application/json",
        ...(token ? { Authorization: "Bearer " + token } : {}),
        ...headers,
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const txt = await res.text();
    let value = null;
    try {
      value = txt ? JSON.parse(txt) : null;
    } catch {}
    if (!res.ok)
      throw Error(
        value?.message ||
          value?.msg ||
          value?.error_description ||
          "The server could not complete this request.",
      );
    return value;
  }
  async function saveSession(s) {
    session = s;
    await keychain("sessionSet", s ? JSON.stringify(s) : "");
  }
  async function getToken() {
    if (!session) throw Error("Sign in to continue.");
    if (Date.now() / 1000 < session.expires_at - 60)
      return session.access_token;
    if (!refreshing)
      refreshing = request("/auth/v1/token?grant_type=refresh_token", {
        method: "POST",
        body: { refresh_token: session.refresh_token },
      })
        .then(async (s) => {
          await saveSession(s);
          return s.access_token;
        })
        .finally(() => {
          refreshing = null;
        });
    return refreshing;
  }
  function localDB() {
    const raw = localStorage.getItem(storeKey);
    if (raw) return JSON.parse(raw);
    const db = core.seed();
    localStorage.setItem(storeKey, JSON.stringify(db));
    return db;
  }
  async function list(name, query = "", token = null) {
    const all = [];
    for (let offset = 0; ; offset += 100) {
      const batch = await request(
        "/rest/v1/h2_" +
          name +
          "?select=*" +
          query +
          "&limit=100&offset=" +
          offset,
        { token },
      );
      all.push(...batch);
      if (batch.length < 100) return all;
    }
  }
  async function sync() {
    if (mode === "demo") {
      snapshot = core.visible(localDB(), actor || core.actorFor("client"));
      return;
    }
    const token = session ? await getToken() : null;
    const now = new Date().toISOString();
    const [barbers, services, slots, team, bookings, messages, blocks] =
      await Promise.all([
        list("barbers", "&order=name,id", token),
        list("services", "&order=price,id", token),
        list(
          "slots",
          "&starts_at=gt." +
            now +
            "&starts_at=lt." +
            new Date(Date.now() + 60 * 86400000).toISOString() +
            "&order=starts_at,id",
          token,
        ),
        token ? list("team", "&order=user_id", token) : [],
        token ? list("bookings", "&order=starts_at.desc,id", token) : [],
        token ? list("messages", "&order=created_at,id", token) : [],
        token ? list("blocks", "&order=client_id,barber_id,by", token) : [],
      ]);
    actor = token
      ? {
          id: session.user.id,
          role: team[0]?.role || "client",
          barber_id: team[0]?.barber_id,
          shop_id: team[0]?.shop_id,
        }
      : null;
    snapshot = { barbers, services, slots, bookings, messages, blocks };
  }
  async function demo(role = "client") {
    mode = "demo";
    actor = core.actorFor(role);
    localStorage.setItem(roleKey, role);
    await sync();
  }
  async function start() {
    if (configured) {
      mode = "live";
      const saved = await keychain("sessionGet");
      if (saved) {
        try {
          session = JSON.parse(saved);
        } catch {}
      }
      await sync();
    } else await demo(localStorage.getItem(roleKey) || "client");
  }
  async function live() {
    mode = "live";
    actor = null;
    await sync();
  }
  async function otp(phone) {
    await request("/auth/v1/otp", {
      method: "POST",
      body: { phone, create_user: true },
    });
  }
  async function verify(phone, code) {
    const s = await request("/auth/v1/verify", {
      method: "POST",
      body: { phone, token: code, type: "sms" },
    });
    await saveSession(s);
    await live();
  }
  async function out() {
    if (mode === "live" && session) {
      try {
        await request("/auth/v1/logout", {
          method: "POST",
          token: await getToken(),
        });
      } finally {
        await saveSession(null);
        actor = null;
      }
    }
    if (mode === "demo") await demo("client");
    else await sync();
  }
  async function act(op, p) {
    if (!actor) throw Error("Sign in to continue.");
    if (mode === "demo") {
      const db = localDB();
      core.mutate(db, actor, op, p);
      localStorage.setItem(storeKey, JSON.stringify(db));
      await sync();
      return;
    }
    await request("/rest/v1/rpc/h2_action", {
      method: "POST",
      body: { op, p },
      token: await getToken(),
    });
    if (op === "delete_account") {
      await saveSession(null);
      actor = null;
    }
    await sync();
  }
  async function onboard(kind, p) {
    const result = await request("/rest/v1/rpc/h2_onboard", {
      method: "POST",
      body: { kind, p },
      token: await getToken(),
    });
    await sync();
    return result;
  }
  // Barber plan: an App Store auto-renewing subscription handled by StoreKit in the iPhone app.
  const plan = () => (native() ? keychain("planStatus") : Promise.resolve(null));
  const planBuy = () => keychain("planBuy");
  const planRestore = () => keychain("planRestore");
  function clearDemo() {
    localStorage.removeItem(storeKey);
    return demo("client");
  }
  return {
    start,
    demo,
    live,
    onboard,
    otp,
    verify,
    plan,
    planBuy,
    planRestore,
    out,
    act,
    sync,
    clearDemo,
    native,
    configured,
    get mode() {
      return mode;
    },
    get actor() {
      return actor;
    },
    get db() {
      return snapshot;
    },
  };
})();
