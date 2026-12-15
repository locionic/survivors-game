import assert from "node:assert/strict";
import { handleRequest } from "./src/index.js";

class MockKV {
  constructor() {
    this.store = new Map();
  }
  async get(key) {
    return this.store.has(key) ? this.store.get(key) : null;
  }
  async put(key, val) {
    this.store.set(key, val);
  }
}

const env = { LEADERBOARD_KV: new MockKV(), ALLOWED_ORIGINS: "*" };

// 1. Health check
const healthRes = await handleRequest(new Request("https://lb.example.com/api/health"), env);
assert.equal(healthRes.status, 200);
const healthJson = await healthRes.json();
assert.equal(healthJson.ok, true);
const today = healthJson.utc_date;

// 2. Submit two players + update personal best
const sub1 = await handleRequest(
  new Request("https://lb.example.com/api/daily/submit", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      date: today,
      client_id: "player_alpha_01",
      callsign: "ghost_vn!",
      operator: "scout",
      district: "sector_7",
      score: 1450,
      wave: 6,
      kills: 48,
      streak: 7,
      victory: false,
    }),
  }),
  env
);
assert.equal(sub1.status, 200);
const sub1Json = await sub1.json();
assert.equal(sub1Json.rank, 1);
assert.equal(sub1Json.entries[0].callsign, "GHOST_VN");

const sub2 = await handleRequest(
  new Request("https://lb.example.com/api/daily/submit", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      date: today,
      client_id: "player_bravo_02",
      callsign: "REYES",
      operator: "swat",
      district: "industrial_yard",
      score: 3200,
      wave: 10,
      kills: 112,
      streak: 14,
      victory: true,
    }),
  }),
  env
);
const sub2Json = await sub2.json();
assert.equal(sub2Json.rank, 1);
assert.equal(sub2Json.entries.length, 2);
assert.equal(sub2Json.entries[0].callsign, "REYES");
assert.equal(sub2Json.entries[1].callsign, "GHOST_VN");

// 3. Lower score for player_bravo_02 should not overwrite higher score
const sub2Lower = await handleRequest(
  new Request("https://lb.example.com/api/daily/submit", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      date: today,
      client_id: "player_bravo_02",
      callsign: "REYES_NEW",
      operator: "swat",
      district: "sector_7",
      score: 400,
      wave: 2,
      kills: 10,
      victory: false,
    }),
  }),
  env
);
const sub2LowerJson = await sub2Lower.json();
assert.equal(sub2LowerJson.entries[0].score, 3200);
assert.equal(sub2LowerJson.entries[0].callsign, "REYES_NEW");

// 4. GET /api/daily returns sorted entries
const listRes = await handleRequest(new Request(`https://lb.example.com/api/daily?date=${today}`), env);
const listJson = await listRes.json();
assert.equal(listJson.ok, true);
assert.equal(listJson.entries.length, 2);

// 5. Reject out-of-bounds score
const badRes = await handleRequest(
  new Request("https://lb.example.com/api/daily/submit", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      date: today,
      client_id: "cheater_9999",
      callsign: "HACKER",
      score: 9999999,
      wave: 1,
      kills: 1,
    }),
  }),
  env
);
assert.equal(badRes.status, 400);

// 6. Sector 12 ("quarantine_lab") district is preserved on daily leaderboard submit
const BASE_URL = "http://localhost";
const sub3 = await handleRequest(
  new Request(`${BASE_URL}/api/daily/submit`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      date: today,
      client_id: "player_charlie_03",
      callsign: "VANCE",
      operator: "medic",
      district: "quarantine_lab",
      score: 2100,
      wave: 8,
      kills: 75,
      streak: 10,
      victory: false,
    }),
  }),
  env
);
assert.equal(sub3.status, 200);
const sub3Json = await sub3.json();
const charlieEntry = sub3Json.entries.find((e) => e.client_id === "player_charlie_03");
assert.ok(charlieEntry, "Expected quarantine_lab submission to be recorded");
assert.equal(charlieEntry.district, "quarantine_lab");

// 7. Telemetry: record two runs (including Wave 12 -> "11+" bucket and a victory) & verify summary
const tel1 = await handleRequest(
  new Request(`${BASE_URL}/api/telemetry`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      operator: "pyro",
      district: "quarantine_lab",
      wave: 12,
      kills: 210,
      victory: true,
      is_daily: true,
      duration_sec: 540,
      version: "2.19.0",
    }),
  }),
  env
);
assert.equal(tel1.status, 200);
const tel1Json = await tel1.json();
assert.equal(tel1Json.ok, true);
assert.equal(tel1Json.date, today);

const tel2 = await handleRequest(
  new Request(`${BASE_URL}/api/telemetry`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      operator: "scout",
      district: "sector_7",
      wave: 4,
      kills: 45,
      victory: false,
      is_daily: false,
      duration_sec: 180,
      version: "2.19.0",
    }),
  }),
  env
);
assert.equal(tel2.status, 200);

const summaryRes = await handleRequest(
  new Request(`${BASE_URL}/api/telemetry/summary?date=${today}`),
  env
);
assert.equal(summaryRes.status, 200);
const summaryJson = await summaryRes.json();
assert.equal(summaryJson.ok, true);
assert.equal(summaryJson.date, today);
assert.equal(summaryJson.summary.runs, 2);
assert.equal(summaryJson.summary.victories, 1);
assert.equal(summaryJson.summary.daily_runs, 1);
assert.equal(summaryJson.summary.total_duration_sec, 720);
assert.equal(summaryJson.summary.total_kills, 255);
assert.equal(summaryJson.summary.by_operator.pyro, 1);
assert.equal(summaryJson.summary.by_operator.scout, 1);
assert.equal(summaryJson.summary.by_district.quarantine_lab, 1);
assert.equal(summaryJson.summary.by_district.sector_7, 1);
assert.equal(summaryJson.summary.by_wave["11+"], 1);
assert.equal(summaryJson.summary.by_wave["4"], 1);
assert.equal(summaryJson.summary.by_version["2.19.0"], 2);

// 8. Reject out-of-bounds telemetry payload with 400
const badTelRes = await handleRequest(
  new Request(`${BASE_URL}/api/telemetry`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      operator: "swat",
      district: "sector_7",
      wave: 150,
      kills: 999999,
      victory: false,
      is_daily: false,
      duration_sec: -10,
      version: "2.19.0",
    }),
  }),
  env
);
assert.equal(badTelRes.status, 400);

// 9. Reject null / non-object JSON bodies cleanly with 400
const nullTelRes = await handleRequest(
  new Request(`${BASE_URL}/api/telemetry`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: "null",
  }),
  env
);
assert.equal(nullTelRes.status, 400);

const nullDailyRes = await handleRequest(
  new Request(`${BASE_URL}/api/daily/submit`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: "null",
  }),
  env
);
assert.equal(nullDailyRes.status, 400);

console.log("All Cloudflare Worker leaderboard tests passed.");
