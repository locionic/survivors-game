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

console.log("All Cloudflare Worker leaderboard tests passed.");
