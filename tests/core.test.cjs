const test = require("node:test");
const assert = require("node:assert/strict");
const c = require("../App/Web/core.js");
const now = Date.parse("2026-12-01T09:12:00Z");
function fresh() {
  const db = c.seed(new Date(now)),
    client = c.actorFor("client"),
    barber = c.actorFor("barber"),
    owner = c.actorFor("owner");
  const slot = db.slots.find((s) => s.barber_id === barber.barber_id);
  const payload = {
    id: c.uuid(),
    slot_id: slot.id,
    client_name: "Demo client",
    service_id: "cut",
    visit: "shop",
  };
  return { db, client, barber, owner, slot, payload };
}
test("Lebanese mobiles normalize to E.164, including Arabic digits and international prefixes", () => {
  for (const [input, expected] of [
    ["03 123 456", "+9613123456"],
    ["3 123 456", "+9613123456"],
    ["+961 (0)3 123 456", "+9613123456"],
    ["70 000 001", "+96170000001"],
    ["+961 71 234 567", "+96171234567"],
    ["00961 81 234 567", "+96181234567"],
    ["٠٣ ١٢٣ ٤٥٦", "+9613123456"],
    ["+۹۶۱ ۷۱ ۲۳۴ ۵۶۷", "+96171234567"],
    ["78 700 000", "+96178700000"],
    ["79 325 000", "+96179325000"],
  ])
    assert.equal(c.lebaneseMobile(input), expected);
});
test("rejects fixed lines, foreign country codes, bad lengths and non-digits", () => {
  for (const n of [
    "01 234 567",
    "04 123 456",
    "+33 6 12 34 56 78",
    "0012345678",
    "71 234",
    "71 234 5678",
    "+961 03ABCDEF",
    "+961 90 123 456",
    "",
  ])
    assert.throws(() => c.lebaneseMobile(n));
});
test("summer and winter appointments preserve Beirut wall-clock time", () => {
  assert.equal(c.beirutTime("2027-01-07", 10), "2027-01-07T08:00:00.000Z");
  assert.equal(c.beirutTime("2027-07-07", 10), "2027-07-07T07:00:00.000Z");
});
test("booking retry is idempotent and a held slot cannot be booked twice", () => {
  const { db, client, slot, payload } = fresh();
  c.mutate(db, client, "reserve", payload, now);
  c.mutate(db, client, "reserve", payload, now);
  assert.equal(db.bookings.length, 1);
  assert.equal(slot.taken, true);
  assert.throws(() =>
    c.mutate(db, client, "reserve", { ...payload, id: c.uuid() }, now),
  );
  assert.equal(db.bookings[0].price, 20);
});
test("barber/owner can confirm; client can cancel and time can be booked again", () => {
  const { db, client, barber, owner, slot, payload } = fresh();
  c.mutate(db, client, "reserve", payload, now);
  assert.throws(() =>
    c.mutate(
      db,
      client,
      "status",
      { id: payload.id, status: "confirmed" },
      now,
    ),
  );
  c.mutate(db, barber, "status", { id: payload.id, status: "confirmed" }, now);
  assert.equal(c.visible(db, owner).bookings[0].status, "confirmed");
  assert.throws(() =>
    c.mutate(db, owner, "status", { id: payload.id, status: "completed" }, now),
  );
  c.mutate(db, client, "status", { id: payload.id, status: "cancelled" }, now);
  assert.equal(slot.taken, false);
  c.mutate(db, client, "reserve", { ...payload, id: c.uuid() }, now);
});
test("unsupported and incomplete home visits are rejected", () => {
  const { db, client, payload } = fresh();
  assert.throws(() =>
    c.mutate(db, client, "reserve", { ...payload, visit: "home" }, now),
  );
  const slot = db.slots.find((s) => s.barber_id === c.barbers[1].id);
  assert.throws(() =>
    c.mutate(
      db,
      client,
      "reserve",
      { ...payload, slot_id: slot.id, visit: "home", address: "A" },
      now,
    ),
  );
});
test("chat is participant-only, reports target received messages, blocks stop new sends", () => {
  const { db, client, barber, owner } = fresh(),
    pair = { client_id: client.id, barber_id: barber.barber_id };
  const msg = { ...pair, id: c.uuid(), body: "A short fade, please." };
  c.mutate(db, client, "send", msg, now);
  assert.equal(c.visible(db, owner).messages.length, 0);
  assert.equal(c.visible(db, barber).messages.length, 1);
  assert.throws(() =>
    c.mutate(db, client, "report", { ...pair, message_id: msg.id }, now),
  );
  c.mutate(db, barber, "report", { ...pair, message_id: msg.id }, now);
  c.mutate(db, barber, "block", pair, now);
  assert.throws(() =>
    c.mutate(db, client, "send", { ...msg, id: c.uuid() }, now),
  );
});
test("only assigned staff can open a future time and duplicates are rejected", () => {
  const { db, client, barber } = fresh(),
    p = { barber_id: barber.barber_id, starts_at: "2027-01-09T08:00:00Z" };
  assert.throws(() => c.mutate(db, client, "slot", p, now));
  c.mutate(db, barber, "slot", p, now);
  assert.throws(() => c.mutate(db, barber, "slot", p, now));
});
