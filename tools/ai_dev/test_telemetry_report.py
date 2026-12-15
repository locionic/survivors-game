#!/usr/bin/env python3
"""Unit tests for tools/ai_dev/telemetry_report.py against a local mock Worker API."""
from __future__ import annotations

import http.server
import json
import tempfile
import threading
import urllib.parse
from pathlib import Path

import telemetry_report as tr


MOCK_SUMMARIES = {
    "2026-12-14": {
        "date": "2026-12-14",
        "runs": 8,
        "victories": 1,
        "daily_runs": 3,
        "total_duration_sec": 1920,
        "total_kills": 360,
        "by_operator": {"swat": 4, "scout": 2, "pyro": 1, "medic": 1},
        "by_district": {"sector_7": 6, "industrial_yard": 2, "quarantine_lab": 0},
        "by_wave": {"1": 3, "2": 2, "4": 2, "10": 1},
        "by_version": {"2.19.1": 8},
    },
    "2026-12-15": {
        "date": "2026-12-15",
        "runs": 12,
        "victories": 2,
        "daily_runs": 5,
        "total_duration_sec": 3000,
        "total_kills": 640,
        "by_operator": {"swat": 7, "scout": 2, "pyro": 2, "medic": 1},
        "by_district": {"sector_7": 8, "industrial_yard": 3, "quarantine_lab": 1},
        "by_wave": {"1": 2, "2": 3, "3": 2, "6": 2, "10": 2, "11+": 1},
        "by_version": {"2.20.0": 12},
    },
}

MOCK_DAILY = {
    "2026-12-15": [
        {
            "client_id": "p1",
            "callsign": "REYES",
            "operator": "swat",
            "district": "quarantine_lab",
            "score": 4120,
            "wave": 11,
            "kills": 148,
            "victory": True,
        }
    ]
}


class _MockWorkerHandler(http.server.BaseHTTPRequestHandler):
    expected_token = "secret-admin-token"

    def log_message(self, format: str, *args: object) -> None:
        pass

    def _send_json(self, code: int, payload: dict) -> None:
        raw = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        qs = urllib.parse.parse_qs(parsed.query)
        date_str = (qs.get("date") or ["2026-12-15"])[0]

        if parsed.path == "/api/health":
            self._send_json(200, {"ok": True, "service": "z-survivor-leaderboard", "utc_date": "2026-12-15"})
            return

        if parsed.path == "/api/telemetry/summary":
            if self.headers.get("X-Admin-Token") != self.expected_token:
                self._send_json(401, {"ok": False, "error": "Unauthorized"})
                return
            summary = MOCK_SUMMARIES.get(
                date_str,
                {
                    "date": date_str,
                    "runs": 0,
                    "victories": 0,
                    "daily_runs": 0,
                    "total_duration_sec": 0,
                    "total_kills": 0,
                    "by_operator": {},
                    "by_district": {},
                    "by_wave": {},
                    "by_version": {},
                },
            )
            self._send_json(200, {"ok": True, "date": date_str, "summary": summary})
            return

        if parsed.path == "/api/daily":
            self._send_json(200, {"ok": True, "date": date_str, "entries": MOCK_DAILY.get(date_str, [])})
            return

        self._send_json(404, {"ok": False, "error": "Not found"})


def main() -> int:
    # 1. .env resolution test
    with tempfile.TemporaryDirectory() as tmp:
        env_file = Path(tmp) / ".env"
        env_file.write_text(
            '# comment\nLEADERBOARD_URL="https://example.workers.dev/"\nADMIN_TOKEN=tok123\n',
            encoding="utf-8",
        )
        url, tok = tr.resolve_config(None, None, env_path=env_file)
        assert url == "https://example.workers.dev", f"Unexpected url: {url}"
        assert tok == "tok123", f"Unexpected token: {tok}"

    # 2. Mock server end-to-end aggregation + auth + formatting
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), _MockWorkerHandler)
    port = int(server.server_address[1])
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        base_url = f"http://127.0.0.1:{port}"

        # Unauthorized should fail cleanly
        try:
            tr.fetch_window(base_url, days=2, admin_token="wrong-token")
            raise AssertionError("Expected 401 RuntimeError for wrong token")
        except RuntimeError as exc:
            assert "HTTP 401" in str(exc), f"Unexpected error: {exc}"

        report = tr.fetch_window(base_url, days=2, admin_token=_MockWorkerHandler.expected_token)
        totals = report["totals"]
        assert totals["runs"] == 20, totals
        assert totals["victories"] == 3, totals
        assert totals["win_rate_pct"] == 15.0, totals
        assert totals["daily_runs"] == 8, totals
        assert totals["avg_kills"] == 50.0, totals
        assert totals["peak_churn_wave"] == "1", totals

        # Funnel checks: 20 started; 5 ended W1, 5 ended W2 -> 10 reached W3 (50.0%)
        by_w = {row["wave"]: row for row in report["wave_funnel"]}
        assert by_w["1"]["reach_pct"] == 100.0
        assert by_w["2"]["reach_pct"] == 75.0
        assert by_w["3"]["reach_pct"] == 50.0
        assert by_w["11+"]["ended"] == 1

        # Signals should flag early churn (50%), dominant swat (55%), underpicked medic (10%),
        # low Sector 12 adoption (5%), and version fragmentation (40% on 2.19.1)
        joined_signals = "\n".join(report["signals"])
        assert "EARLY CHURN" in joined_signals, joined_signals
        assert "DOMINANT OPERATOR: 'swat'" in joined_signals, joined_signals
        assert "UNDERPICKED OPERATOR: 'medic'" in joined_signals, joined_signals
        assert "LOW DISTRICT ADOPTION: Sector 12" in joined_signals, joined_signals
        assert "VERSION FRAGMENTATION" in joined_signals, joined_signals

        # Semver ordering check: 2.20.0 must beat 2.9.0
        sem_signals = tr.compute_balance_signals(
            total_runs=20,
            win_rate_pct=15.0,
            by_wave={"3": 20},
            by_operator={"swat": 5, "scout": 5, "pyro": 5, "medic": 5},
            by_district={"sector_7": 10, "industrial_yard": 5, "quarantine_lab": 5},
            by_version={"2.9.0": 8, "2.20.0": 12},
        )
        assert any("not on '2.20.0'" in s for s in sem_signals), sem_signals

        text_out = tr.render_text(report)
        assert "REYES" in text_out and "Wave Drop-Off Funnel" in text_out

        md_out = tr.render_markdown(report)
        assert "| Wave | Ended | Share % | Reach % |" in md_out
        assert "`REYES`" in md_out
    finally:
        server.shutdown()
        server.server_close()

    print("telemetry_report.py tests passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
