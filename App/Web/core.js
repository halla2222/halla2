/* Shared by the iPhone app and the portable preview. */
(function (root) {
  "use strict";
  const zone = "Asia/Beirut";
  const ids = {
    shop: "10000000-0000-4000-8000-000000000001",
    client: "20000000-0000-4000-8000-000000000001",
    barber: "20000000-0000-4000-8000-000000000002",
    owner: "20000000-0000-4000-8000-000000000003",
  };
  // Areas barbers can pick from, grouped by region. Keep names short; they show on cards.
  const areas = [
    ["South · Sour", ["Sour", "Al Hosh", "Borj el Chemali", "Ain Baal", "Abbasiyeh", "Maachouk", "Bazourieh", "Rashidieh", "Qlaileh", "Burghlieh", "Jwaya", "Qana", "Deir Qanoun", "Naqoura"]],
    ["South · Saida & Nabatieh", ["Saida", "Ghazieh", "Zahrani", "Jezzine", "Nabatieh", "Kfar Remman", "Marjayoun", "Bint Jbeil", "Tebnine"]],
    ["Beirut", ["Hamra", "Achrafieh", "Mar Mikhael", "Gemmayzeh", "Verdun", "Ras Beirut", "Mazraa", "Tariq el Jdideh", "Badaro", "Downtown"]],
    ["Mount Lebanon", ["Dahieh", "Hazmieh", "Baabda", "Choueifat", "Khaldeh", "Aley", "Jdeideh", "Dekwaneh", "Sin el Fil", "Dbayeh", "Jounieh", "Kaslik", "Byblos (Jbeil)", "Chouf"]],
    ["North", ["Tripoli", "Batroun", "Zgharta", "Koura", "Akkar"]],
    ["Bekaa", ["Zahle", "Chtaura", "Baalbek", "Hermel", "West Bekaa"]],
  ];
  const barbers = [
    {
      id: "30000000-0000-4000-8000-000000000001",
      shop_id: ids.shop,
      name: "Karim N.",
      area: "Hamra",
      specialty: "Skin fades & scissor cuts",
      initials: "KN",
      color: "teal",
      home: true,
      bio: "Clean tapers, textured tops and a careful finish. Karim takes a little extra time on the consultation.",
    },
    {
      id: "30000000-0000-4000-8000-000000000002",
      shop_id: ids.shop,
      name: "Jad M.",
      area: "Mar Mikhael",
      specialty: "Classic cuts & beard shaping",
      initials: "JM",
      color: "clay",
      home: false,
      bio: "Classic cuts with soft edges, plus straight-line beard shaping. Bring a reference or ask for a suggestion.",
    },
    {
      id: "30000000-0000-4000-8000-000000000003",
      shop_id: ids.shop,
      name: "Sami A.",
      area: "Achrafieh",
      specialty: "Curls & longer styles",
      initials: "SA",
      color: "olive",
      home: true,
      bio: "Shape, movement and a cut that grows out well. Sami works with curls and longer lengths.",
    },
  ];
  const services = [
    { id: "cut", name: "Haircut", minutes: 45, price: 20 },
    { id: "beard", name: "Beard trim", minutes: 30, price: 12 },
    { id: "cut-beard", name: "Haircut & beard", minutes: 60, price: 30 },
  ];
  function parts(date) {
    return Object.fromEntries(
      new Intl.DateTimeFormat("en-CA", {
        timeZone: zone,
        year: "numeric",
        month: "2-digit",
        day: "2-digit",
        hour: "2-digit",
        minute: "2-digit",
        hourCycle: "h23",
      })
        .formatToParts(date)
        .map((p) => [p.type, p.value]),
    );
  }
  function key(date) {
    const p = parts(date);
    return p.year + "-" + p.month + "-" + p.day;
  }
  function beirutTime(dateKey, hour) {
    const wall = Date.parse(
      dateKey + "T" + String(hour).padStart(2, "0") + ":00:00Z",
    );
    let instant = wall;
    for (let i = 0; i < 3; i++) {
      const p = parts(new Date(instant));
      const seen = Date.parse(
        p.year +
          "-" +
          p.month +
          "-" +
          p.day +
          "T" +
          p.hour +
          ":" +
          p.minute +
          ":00Z",
      );
      instant += wall - seen;
    }
    const result = new Date(instant);
    if (key(result) !== dateKey || Number(parts(result).hour) !== Number(hour))
      throw Error("That local time is unavailable.");
    return result.toISOString();
  }
  // Lebanon MOBILE classification from libphonenumber-js 1.13.17 (Google numbering metadata).
  const lbMobile =
    /^(?:(?:(?:3|81)\d|7(?:[01]\d|6[013-9]|8[7-9]|9[0-4]))\d{5})$/;
  function lebaneseMobile(input) {
    const invalid = () => {
      throw Error(
        "Enter a Lebanese mobile number, such as 03 123 456 or 71 234 567.",
      );
    };
    let n = String(input ?? "")
      .trim()
      .replace(/[٠-٩]/g, (ch) => String(ch.charCodeAt(0) - 0x660))
      .replace(/[۰-۹]/g, (ch) => String(ch.charCodeAt(0) - 0x6f0))
      .replace(/[\s().\-\u200e\u200f\u061c]/g, "");
    if (n.startsWith("00961")) n = n.slice(5);
    else if (n.startsWith("+961")) n = n.slice(4);
    else if (n.startsWith("00") || n.startsWith("+")) invalid();
    if (/^0[0-9]{7}$/.test(n)) n = n.slice(1);
    if (!lbMobile.test(n)) invalid();
    return "+961" + n;
  }
  function uuid() {
    return crypto.randomUUID();
  }
  function seed(now = new Date()) {
    const slots = [];
    for (let d = 0; d < 8; d++) {
      const day = key(new Date(now.getTime() + d * 86400000));
      for (const [i, b] of barbers.entries())
        for (const hour of [10 + i, 13 + i, 16 + i]) {
          const starts_at = beirutTime(day, hour);
          if (Date.parse(starts_at) > now.getTime())
            slots.push({
              id: uuid(),
              barber_id: b.id,
              starts_at,
              taken: false,
            });
        }
    }
    return {
      barbers: structuredClone(barbers),
      services: structuredClone(services),
      slots,
      bookings: [],
      messages: [],
      blocks: [],
      reports: [],
    };
  }
  function fail(msg) {
    throw Error(msg);
  }
  function trim(s, n) {
    return String(s || "")
      .trim()
      .slice(0, n);
  }
  function active(b) {
    return ["requested", "confirmed"].includes(b.status);
  }
  function mutate(db, actor, action, p, now = Date.now()) {
    const isStaff = (barberId) =>
      actor.role === "owner" ||
      (actor.role === "barber" && actor.barber_id === barberId);
    const barber = (id) =>
      db.barbers.find((b) => b.id === id) || fail("Barber unavailable.");
    if (action === "reserve") {
      if (actor.role !== "client") fail("Open the client workspace to book.");
      const old = db.bookings.find(
        (b) => b.id === p.id && b.client_id === actor.id,
      );
      if (old) return old;
      const slot = db.slots.find((s) => s.id === p.slot_id);
      if (!slot || slot.taken || Date.parse(slot.starts_at) <= now)
        fail("This time is no longer available.");
      const b = barber(slot.barber_id),
        svc = db.services.find((s) => s.id === p.service_id);
      if (
        !svc ||
        !trim(p.client_name, 80) ||
        !["shop", "home"].includes(p.visit) ||
        (p.visit === "home" && (!b.home || !trim(p.address, 240)))
      )
        fail("Check your service, name and visit details.");
      const row = {
        id: p.id,
        client_id: actor.id,
        barber_id: b.id,
        starts_at: slot.starts_at,
        slot_id: slot.id,
        status: "requested",
        service_id: svc.id,
        service_name: svc.name,
        minutes: svc.minutes,
        price: svc.price,
        client_name: trim(p.client_name, 80),
        visit: p.visit,
        address: p.visit === "home" ? trim(p.address, 240) : "",
      };
      slot.taken = true;
      db.bookings.unshift(row);
      return row;
    }
    if (action === "status") {
      const b = db.bookings.find((v) => v.id === p.id);
      if (!b) fail("Booking unavailable.");
      const staff = isStaff(b.barber_id),
        mine = b.client_id === actor.id;
      if (b.status === p.status && (staff || mine)) return b;
      const allowed =
        (p.status === "cancelled" && active(b) && (staff || mine)) ||
        (p.status === "confirmed" && b.status === "requested" && staff) ||
        (p.status === "completed" &&
          b.status === "confirmed" &&
          staff &&
          Date.parse(b.starts_at) <= now);
      if (!allowed) fail("That appointment change is unavailable.");
      b.status = p.status;
      if (p.status === "cancelled")
        db.slots.find((s) => s.id === b.slot_id).taken = false;
      return b;
    }
    if (action === "slot") {
      barber(p.barber_id);
      if (!isStaff(p.barber_id))
        fail("Only the barber or shop owner can open a time.");
      const date = new Date(p.starts_at);
      if (
        !Number.isFinite(date.getTime()) ||
        date.getTime() <= now ||
        parts(date).minute !== "00" ||
        date.getUTCSeconds() !== 0
      )
        fail("Choose a future time on the hour.");
      if (
        db.slots.some(
          (s) =>
            s.barber_id === p.barber_id &&
            Date.parse(s.starts_at) === date.getTime(),
        )
      )
        fail("That time already exists.");
      db.slots.push({
        id: uuid(),
        barber_id: p.barber_id,
        starts_at: date.toISOString(),
        taken: false,
      });
      return;
    }
    if (["send", "block", "report"].includes(action)) {
      barber(p.barber_id);
      if (
        actor.id !== p.client_id &&
        !(actor.role === "barber" && actor.barber_id === p.barber_id)
      )
        fail("Private conversation.");
      const pair = (x) =>
        x.barber_id === p.barber_id && x.client_id === p.client_id;
      if (action === "block") {
        if (!db.blocks.some((x) => pair(x) && x.by === actor.id))
          db.blocks.push({
            barber_id: p.barber_id,
            client_id: p.client_id,
            by: actor.id,
          });
        return;
      }
      if (action === "report") {
        const m = db.messages.find(
          (m) => m.id === p.message_id && pair(m) && m.sender_id !== actor.id,
        );
        if (!m) fail("Choose a received message.");
        db.reports.push({ message_id: m.id, by: actor.id });
        return;
      }
      if (db.blocks.some(pair)) fail("This conversation is blocked.");
      if (!trim(p.body, 1000) && !p.photo)
        fail("Write a message or add a photo.");
      if (
        p.photo &&
        (!/^data:image\/jpeg;base64,[a-zA-Z0-9+/=]+$/.test(p.photo) ||
          p.photo.length > 180000)
      )
        fail("Choose a smaller photo.");
      if (db.messages.some((m) => m.id === p.id && m.sender_id === actor.id))
        return;
      db.messages.push({
        id: p.id,
        barber_id: p.barber_id,
        client_id: p.client_id,
        sender_id: actor.id,
        body: trim(p.body, 1000),
        photo: p.photo || "",
        created_at: new Date(now).toISOString(),
      });
      return;
    }
    fail("Unknown action.");
  }
  function actorFor(role) {
    return {
      id: ids[role],
      role,
      barber_id: role === "barber" ? barbers[0].id : null,
      shop_id: role === "owner" ? ids.shop : null,
    };
  }
  function visible(db, a) {
    const staff = (id) =>
      a.role === "owner" || (a.role === "barber" && a.barber_id === id);
    return {
      ...db,
      bookings: db.bookings.filter(
        (b) => b.client_id === a.id || staff(b.barber_id),
      ),
      messages: db.messages.filter(
        (m) =>
          m.client_id === a.id ||
          (a.role === "barber" && m.barber_id === a.barber_id),
      ),
      blocks: db.blocks.filter(
        (m) =>
          m.client_id === a.id ||
          (a.role === "barber" && m.barber_id === a.barber_id),
      ),
      reports: [],
    };
  }
  root.H2Core = {
    areas,
    lebaneseMobile,
    seed,
    mutate,
    visible,
    actorFor,
    barbers,
    services,
    key,
    parts,
    beirutTime,
    zone,
    uuid,
    active,
  };
  if (typeof module !== "undefined") module.exports = root.H2Core;
})(globalThis);
