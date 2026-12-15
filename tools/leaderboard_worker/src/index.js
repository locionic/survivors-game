/**
 * Cloudflare Worker + KV Global Daily Outbreak Leaderboard for Z-Survivor: Outbreak.
 *
 * Endpoints:
 *   GET  /api/health
 *   GET  /api/daily?date=YYYY-MM-DD
 *   POST /api/daily/submit
 *   POST /api/telemetry
 *   GET  /api/telemetry/summary?date=YYYY-MM-DD
 */

const MAX_ENTRIES = 50;
const TTL_SECONDS = 14 * 24 * 60 * 60; // 14 days
const TELEMETRY_TTL_SECONDS = 30 * 24 * 60 * 60; // 30 days
const VALID_OPERATORS = new Set(["swat", "scout", "pyro", "medic"]);
const VALID_DISTRICTS = new Set(["sector_7", "industrial_yard", "quarantine_lab"]);

function corsHeaders(env, request) {
  const allowed = (env && env.ALLOWED_ORIGINS) || "*";
  const origin = request ? request.headers.get("Origin") || "*" : "*";
  return {
    "Access-Control-Allow-Origin": allowed === "*" ? "*" : origin,
    "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, X-Admin-Token",
    "Access-Control-Max-Age": "86400",
  };
}

function jsonResponse(data, status = 200, env = null, request = null) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
      ...corsHeaders(env, request),
    },
  });
}

function utcDateString(offsetDays = 0) {
  const d = new Date(Date.now() + offsetDays * 86400 * 1000);
  const y = d.getUTCFullYear();
  const m = String(d.getUTCMonth() + 1).padStart(2, "0");
  const day = String(d.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

function isValidDateLabel(dateStr) {
  return typeof dateStr === "string" && /^\d{4}-\d{2}-\d{2}$/.test(dateStr);
}

function isWithinAllowedDateWindow(dateStr) {
  if (!isValidDateLabel(dateStr)) return false;
  const allowed = new Set([utcDateString(-1), utcDateString(0), utcDateString(1)]);
  return allowed.has(dateStr);
}

function sanitizeCallsign(raw) {
  if (typeof raw !== "string") return "SURVIVOR";
  const cleaned = raw
    .toUpperCase()
    .replace(/[^A-Z0-9_-]/g, "")
    .slice(0, 16);
  return cleaned.length >= 2 ? cleaned : "SURVIVOR";
}

function sanitizeClientId(raw) {
  if (typeof raw !== "string") return "";
  return raw.replace(/[^a-zA-Z0-9_-]/g, "").slice(0, 32);
}

function sanitizeVersion(raw) {
  if (typeof raw !== "string") return "unknown";
  const cleaned = raw.replace(/[^a-zA-Z0-9._-]/g, "").slice(0, 24);
  return cleaned.length > 0 ? cleaned : "unknown";
}

function emptyTelemetrySummary(date) {
  return {
    date,
    runs: 0,
    victories: 0,
    daily_runs: 0,
    total_duration_sec: 0,
    total_kills: 0,
    by_operator: {},
    by_district: {},
    by_wave: {},
    by_version: {},
  };
}

function sortEntries(entries) {
  return entries.sort((a, b) => {
    if (b.score !== a.score) return b.score - a.score;
    if (b.wave !== a.wave) return b.wave - a.wave;
    if (b.kills !== a.kills) return b.kills - a.kills;
    return (a.updated_at || 0) - (b.updated_at || 0);
  });
}

async function verifySignatureIfConfigured(env, payload, sig) {
  if (!env || !env.HMAC_SECRET) return true;
  if (typeof sig !== "string" || sig.length < 16) return false;
  const msg = `${payload.date}|${payload.client_id}|${payload.score}|${payload.wave}|${payload.kills}`;
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(env.HMAC_SECRET),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const mac = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(msg));
  const expected = Array.from(new Uint8Array(mac))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
  return expected === sig.toLowerCase();
}

export async function handleRequest(request, env) {
  const url = new URL(request.url);
  const path = url.pathname.replace(/\/+$/, "") || "/";

  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders(env, request) });
  }

  if (path === "/api/health" && request.method === "GET") {
    return jsonResponse(
      { ok: true, service: "z-survivor-leaderboard", utc_date: utcDateString(0) },
      200,
      env,
      request
    );
  }

  if (path === "/api/daily" && request.method === "GET") {
    const date = url.searchParams.get("date") || utcDateString(0);
    if (!isValidDateLabel(date)) {
      return jsonResponse({ ok: false, error: "Invalid date format (expected YYYY-MM-DD)" }, 400, env, request);
    }
    const raw = env && env.LEADERBOARD_KV ? await env.LEADERBOARD_KV.get(`daily:${date}`) : null;
    const entries = raw ? JSON.parse(raw) : [];
    return jsonResponse({ ok: true, date, entries }, 200, env, request);
  }

  if (path === "/api/daily/submit" && request.method === "POST") {
    let body;
    try {
      body = await request.json();
    } catch {
      return jsonResponse({ ok: false, error: "Invalid JSON body" }, 400, env, request);
    }
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return jsonResponse({ ok: false, error: "Invalid JSON object body" }, 400, env, request);
    }

    const date = typeof body.date === "string" ? body.date : utcDateString(0);
    if (!isWithinAllowedDateWindow(date)) {
      return jsonResponse({ ok: false, error: "Date outside active UTC daily window" }, 400, env, request);
    }

    const score = Number(body.score);
    const wave = Number(body.wave);
    const kills = Number(body.kills);
    const streak = Number(body.streak || 0);
    if (
      !Number.isFinite(score) ||
      score < 0 ||
      score > 250000 ||
      !Number.isFinite(wave) ||
      wave < 1 ||
      wave > 99 ||
      !Number.isFinite(kills) ||
      kills < 0 ||
      kills > 10000
    ) {
      return jsonResponse({ ok: false, error: "Score or stats out of valid bounds" }, 400, env, request);
    }

    const clientId = sanitizeClientId(body.client_id);
    if (clientId.length < 6) {
      return jsonResponse({ ok: false, error: "Missing valid client_id" }, 400, env, request);
    }

    const sigOk = await verifySignatureIfConfigured(
      env,
      {
        date,
        client_id: clientId,
        score: Math.round(score),
        wave: Math.round(wave),
        kills: Math.round(kills),
      },
      body.sig
    );
    if (!sigOk) {
      return jsonResponse({ ok: false, error: "Invalid signature" }, 403, env, request);
    }

    const entry = {
      client_id: clientId,
      callsign: sanitizeCallsign(body.callsign),
      operator: VALID_OPERATORS.has(body.operator) ? body.operator : "swat",
      district: VALID_DISTRICTS.has(body.district) ? body.district : "sector_7",
      score: Math.round(score),
      wave: Math.round(wave),
      kills: Math.round(kills),
      streak: Math.max(0, Math.min(999, Math.round(streak))),
      victory: Boolean(body.victory),
      updated_at: Date.now(),
    };

    const kvKey = `daily:${date}`;
    const raw = env && env.LEADERBOARD_KV ? await env.LEADERBOARD_KV.get(kvKey) : null;
    let entries = raw ? JSON.parse(raw) : [];

    const existingIdx = entries.findIndex((e) => e.client_id === clientId);
    if (existingIdx >= 0) {
      const prev = entries[existingIdx];
      if (
        entry.score > prev.score ||
        (entry.score === prev.score && entry.wave > prev.wave)
      ) {
        entries[existingIdx] = entry;
      } else {
        // Still allow callsign updates on existing personal best
        entries[existingIdx] = { ...prev, callsign: entry.callsign };
      }
    } else {
      entries.push(entry);
    }

    sortEntries(entries);
    entries = entries.slice(0, MAX_ENTRIES);

    if (env && env.LEADERBOARD_KV) {
      await env.LEADERBOARD_KV.put(kvKey, JSON.stringify(entries), { expirationTtl: TTL_SECONDS });
    }

    const rankIdx = entries.findIndex((e) => e.client_id === clientId);
    return jsonResponse(
      {
        ok: true,
        date,
        rank: rankIdx >= 0 ? rankIdx + 1 : -1,
        entries,
      },
      200,
      env,
      request
    );
  }

  if (path === "/api/telemetry" && request.method === "POST") {
    let body;
    try {
      body = await request.json();
    } catch {
      return jsonResponse({ ok: false, error: "Invalid JSON body" }, 400, env, request);
    }
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return jsonResponse({ ok: false, error: "Invalid JSON object body" }, 400, env, request);
    }

    const wave = Number(body.wave);
    const kills = Number(body.kills);
    const durationSec = Number(body.duration_sec);
    if (
      !Number.isFinite(wave) ||
      wave < 1 ||
      wave > 99 ||
      !Number.isFinite(kills) ||
      kills < 0 ||
      kills > 10000 ||
      !Number.isFinite(durationSec) ||
      durationSec < 0 ||
      durationSec > 14400
    ) {
      return jsonResponse({ ok: false, error: "Telemetry stats out of valid bounds" }, 400, env, request);
    }

    const waveInt = Math.max(1, Math.min(99, Math.round(wave)));
    const killsInt = Math.max(0, Math.min(10000, Math.round(kills)));
    const durationInt = Math.max(0, Math.min(14400, Math.round(durationSec)));
    const operator = VALID_OPERATORS.has(body.operator) ? body.operator : "swat";
    const district = VALID_DISTRICTS.has(body.district) ? body.district : "sector_7";
    const victory = Boolean(body.victory);
    const isDaily = Boolean(body.is_daily);
    const version = sanitizeVersion(body.version);

    const date = utcDateString(0);
    const kvKey = `telemetry:${date}`;
    const raw = env && env.LEADERBOARD_KV ? await env.LEADERBOARD_KV.get(kvKey) : null;
    const summary = raw ? JSON.parse(raw) : emptyTelemetrySummary(date);

    summary.date = date;
    summary.runs = (summary.runs || 0) + 1;
    if (victory) summary.victories = (summary.victories || 0) + 1;
    if (isDaily) summary.daily_runs = (summary.daily_runs || 0) + 1;
    summary.total_duration_sec = (summary.total_duration_sec || 0) + durationInt;
    summary.total_kills = (summary.total_kills || 0) + killsInt;

    summary.by_operator = summary.by_operator || {};
    summary.by_operator[operator] = (summary.by_operator[operator] || 0) + 1;

    summary.by_district = summary.by_district || {};
    summary.by_district[district] = (summary.by_district[district] || 0) + 1;

    const waveBucket = waveInt >= 11 ? "11+" : String(waveInt);
    summary.by_wave = summary.by_wave || {};
    summary.by_wave[waveBucket] = (summary.by_wave[waveBucket] || 0) + 1;

    summary.by_version = summary.by_version || {};
    summary.by_version[version] = (summary.by_version[version] || 0) + 1;

    if (env && env.LEADERBOARD_KV) {
      await env.LEADERBOARD_KV.put(kvKey, JSON.stringify(summary), { expirationTtl: TELEMETRY_TTL_SECONDS });
    }

    return jsonResponse({ ok: true, date }, 200, env, request);
  }

  if (path === "/api/telemetry/summary" && request.method === "GET") {
    if (env && env.ADMIN_TOKEN) {
      const provided = request.headers.get("X-Admin-Token");
      if (provided !== env.ADMIN_TOKEN) {
        return jsonResponse({ ok: false, error: "Unauthorized" }, 401, env, request);
      }
    }

    const date = url.searchParams.get("date") || utcDateString(0);
    if (!isValidDateLabel(date)) {
      return jsonResponse({ ok: false, error: "Invalid date format (expected YYYY-MM-DD)" }, 400, env, request);
    }

    const raw = env && env.LEADERBOARD_KV ? await env.LEADERBOARD_KV.get(`telemetry:${date}`) : null;
    const summary = raw ? JSON.parse(raw) : emptyTelemetrySummary(date);
    return jsonResponse({ ok: true, date, summary }, 200, env, request);
  }

  return jsonResponse({ ok: false, error: "Not found" }, 404, env, request);
}

export default {
  fetch: handleRequest,
};
