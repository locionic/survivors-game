#!/usr/bin/env python3
"""Pull and summarize live Z-Survivor: Outbreak telemetry & daily leaderboard stats.

Reads LEADERBOARD_URL (and optional TELEMETRY_ADMIN_TOKEN / ADMIN_TOKEN) from CLI
flags, environment variables, or the repo's `.env` file.

Usage:
  python3 tools/ai_dev/telemetry_report.py                 # Last 7 UTC days
  python3 tools/ai_dev/telemetry_report.py --days 14       # Last 14 UTC days
  python3 tools/ai_dev/telemetry_report.py --date 2026-12-15
  python3 tools/ai_dev/telemetry_report.py --json
  python3 tools/ai_dev/telemetry_report.py --markdown tools/ai_dev/out/telemetry_report.md
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_ENV_PATH = REPO_ROOT / ".env"

CORE_OPERATORS = ("swat", "scout", "pyro", "medic")
CORE_DISTRICTS = ("sector_7", "industrial_yard", "quarantine_lab")
DISTRICT_LABELS = {
    "sector_7": "Sector 7 (Suburbs)",
    "industrial_yard": "Sector 9 (Yard)",
    "quarantine_lab": "Sector 12 (Cryo)",
}
WAVE_BUCKETS = ("1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11+")


def load_dotenv(path: Path) -> Dict[str, str]:
    values: Dict[str, str] = {}
    if not path.is_file():
        return values
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        if line.startswith("export "):
            line = line[len("export "):].strip()
        key, val = line.split("=", 1)
        key = key.strip()
        val = val.strip()
        if len(val) >= 2 and val[0] == val[-1] and val[0] in ("'", '"'):
            val = val[1:-1]
        if key:
            values[key] = val
    return values


def resolve_config(
    url_arg: Optional[str],
    token_arg: Optional[str],
    env_path: Path = DEFAULT_ENV_PATH,
) -> Tuple[str, Optional[str]]:
    dotenv = load_dotenv(env_path)
    base_url = (
        url_arg
        or os.environ.get("LEADERBOARD_URL")
        or dotenv.get("LEADERBOARD_URL")
        or ""
    ).strip().rstrip("/")
    admin_token = (
        token_arg
        or os.environ.get("TELEMETRY_ADMIN_TOKEN")
        or os.environ.get("ADMIN_TOKEN")
        or dotenv.get("TELEMETRY_ADMIN_TOKEN")
        or dotenv.get("ADMIN_TOKEN")
        or None
    )
    if admin_token is not None:
        admin_token = admin_token.strip() or None
    return base_url, admin_token


def _http_get_json(
    url: str,
    timeout: float = 8.0,
    headers: Optional[Dict[str, str]] = None,
) -> Dict[str, Any]:
    req_headers = {"User-Agent": "z-survivor-telemetry-cli/1.0"}
    if headers:
        req_headers.update(headers)
    req = urllib.request.Request(url, headers=req_headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8")
            return json.loads(raw)
    except urllib.error.HTTPError as exc:
        body = ""
        try:
            body = exc.read().decode("utf-8", errors="replace").strip()
        except Exception:
            pass
        raise RuntimeError(f"HTTP {exc.code} for {url}: {body or exc.reason}") from exc
    except urllib.error.URLError as exc:
        raise RuntimeError(f"Network error for {url}: {exc.reason}") from exc


def build_date_window(end_date_str: str, days: int) -> List[str]:
    end_date = dt.date.fromisoformat(end_date_str)
    clamped_days = max(1, min(30, days))
    return [
        (end_date - dt.timedelta(days=offset)).isoformat()
        for offset in range(clamped_days - 1, -1, -1)
    ]


def fetch_window(
    base_url: str,
    days: int = 7,
    target_date: Optional[str] = None,
    admin_token: Optional[str] = None,
    include_daily: bool = True,
    timeout: float = 8.0,
) -> Dict[str, Any]:
    health = _http_get_json(f"{base_url}/api/health", timeout=timeout)
    if not health.get("ok"):
        raise RuntimeError(f"Worker health check failed: {health}")

    server_utc_date = str(health.get("utc_date") or dt.datetime.now(dt.timezone.utc).date().isoformat())
    if target_date:
        dates = [target_date]
    else:
        dates = build_date_window(server_utc_date, days)

    auth_headers = {"X-Admin-Token": admin_token} if admin_token else None
    daily_summaries: List[Dict[str, Any]] = []
    daily_boards: Dict[str, List[Dict[str, Any]]] = {}

    for d_str in dates:
        qs = urllib.parse.urlencode({"date": d_str})
        res = _http_get_json(f"{base_url}/api/telemetry/summary?{qs}", timeout=timeout, headers=auth_headers)
        if not res.get("ok"):
            raise RuntimeError(f"Telemetry fetch failed for {d_str}: {res}")
        summary = res.get("summary") or {}
        summary.setdefault("date", d_str)
        daily_summaries.append(summary)

        if include_daily:
            lb_res = _http_get_json(f"{base_url}/api/daily?{qs}", timeout=timeout)
            entries = lb_res.get("entries") if isinstance(lb_res, dict) else []
            daily_boards[d_str] = entries if isinstance(entries, list) else []

    return aggregate_report(
        service=str(health.get("service", "z-survivor-leaderboard")),
        server_utc_date=server_utc_date,
        dates=dates,
        daily_summaries=daily_summaries,
        daily_boards=daily_boards,
    )


def _merge_counts(target: Dict[str, int], source: Optional[Dict[str, Any]]) -> None:
    if not isinstance(source, dict):
        return
    for k, v in source.items():
        try:
            n = int(v)
        except (TypeError, ValueError):
            continue
        if n > 0:
            target[str(k)] = target.get(str(k), 0) + n


def aggregate_report(
    service: str,
    server_utc_date: str,
    dates: List[str],
    daily_summaries: List[Dict[str, Any]],
    daily_boards: Optional[Dict[str, List[Dict[str, Any]]]] = None,
) -> Dict[str, Any]:
    daily_boards = daily_boards or {}

    total_runs = 0
    total_victories = 0
    total_daily_runs = 0
    total_duration_sec = 0
    total_kills = 0
    active_days = 0

    by_operator: Dict[str, int] = {op: 0 for op in CORE_OPERATORS}
    by_district: Dict[str, int] = {dist: 0 for dist in CORE_DISTRICTS}
    by_wave: Dict[str, int] = {w: 0 for w in WAVE_BUCKETS}
    by_version: Dict[str, int] = {}

    per_day_rows: List[Dict[str, Any]] = []
    for s in daily_summaries:
        d_str = str(s.get("date", ""))
        runs = int(s.get("runs") or 0)
        victories = int(s.get("victories") or 0)
        daily_runs = int(s.get("daily_runs") or 0)
        dur_sec = int(s.get("total_duration_sec") or 0)
        kills = int(s.get("total_kills") or 0)
        lb_entries = daily_boards.get(d_str, [])

        total_runs += runs
        total_victories += victories
        total_daily_runs += daily_runs
        total_duration_sec += dur_sec
        total_kills += kills
        if runs > 0:
            active_days += 1

        _merge_counts(by_operator, s.get("by_operator"))
        _merge_counts(by_district, s.get("by_district"))
        _merge_counts(by_wave, s.get("by_wave"))
        _merge_counts(by_version, s.get("by_version"))

        per_day_rows.append(
            {
                "date": d_str,
                "runs": runs,
                "victories": victories,
                "win_rate_pct": round((victories / runs) * 100.0, 1) if runs else 0.0,
                "daily_runs": daily_runs,
                "avg_duration_sec": round(dur_sec / runs, 1) if runs else 0.0,
                "avg_kills": round(kills / runs, 1) if runs else 0.0,
                "leaderboard_players": len(lb_entries),
            }
        )

    # Wave funnel: survival reach % = runs that ended on wave >= N
    wave_total = sum(by_wave.values())
    wave_funnel: List[Dict[str, Any]] = []
    remaining = wave_total
    peak_churn_bucket: Optional[str] = None
    peak_churn_count = 0
    for bucket in WAVE_BUCKETS:
        ended = by_wave.get(bucket, 0)
        reach_pct = round((remaining / wave_total) * 100.0, 1) if wave_total else 0.0
        end_pct = round((ended / wave_total) * 100.0, 1) if wave_total else 0.0
        wave_funnel.append(
            {
                "wave": bucket,
                "ended": ended,
                "end_pct": end_pct,
                "reached": remaining,
                "reach_pct": reach_pct,
            }
        )
        if bucket != "11+" and ended > peak_churn_count:
            peak_churn_count = ended
            peak_churn_bucket = bucket
        remaining -= ended

    # Pick most recent date with daily leaderboard entries (or last date in window)
    latest_lb_date = dates[-1] if dates else server_utc_date
    latest_lb_entries: List[Dict[str, Any]] = daily_boards.get(latest_lb_date, [])
    if not latest_lb_entries:
        for d_str in reversed(dates):
            if daily_boards.get(d_str):
                latest_lb_date = d_str
                latest_lb_entries = daily_boards[d_str]
                break

    win_rate_pct = round((total_victories / total_runs) * 100.0, 1) if total_runs else 0.0
    daily_share_pct = round((total_daily_runs / total_runs) * 100.0, 1) if total_runs else 0.0
    avg_duration_sec = round(total_duration_sec / total_runs, 1) if total_runs else 0.0
    avg_kills = round(total_kills / total_runs, 1) if total_runs else 0.0
    kills_per_min = round((total_kills / (total_duration_sec / 60.0)), 1) if total_duration_sec > 0 else 0.0

    signals = compute_balance_signals(
        total_runs=total_runs,
        win_rate_pct=win_rate_pct,
        by_wave=by_wave,
        by_operator=by_operator,
        by_district=by_district,
        by_version=by_version,
    )

    return {
        "service": service,
        "server_utc_date": server_utc_date,
        "window_start": dates[0] if dates else server_utc_date,
        "window_end": dates[-1] if dates else server_utc_date,
        "days_queried": len(dates),
        "active_days": active_days,
        "totals": {
            "runs": total_runs,
            "victories": total_victories,
            "win_rate_pct": win_rate_pct,
            "daily_runs": total_daily_runs,
            "daily_share_pct": daily_share_pct,
            "total_duration_sec": total_duration_sec,
            "avg_duration_sec": avg_duration_sec,
            "total_kills": total_kills,
            "avg_kills": avg_kills,
            "kills_per_min": kills_per_min,
            "peak_churn_wave": peak_churn_bucket,
        },
        "per_day": per_day_rows,
        "wave_funnel": wave_funnel,
        "by_operator": by_operator,
        "by_district": by_district,
        "by_version": dict(sorted(by_version.items(), key=lambda kv: (-kv[1], kv[0]))),
        "latest_daily_leaderboard": {
            "date": latest_lb_date,
            "total_players": len(latest_lb_entries),
            "top_entries": latest_lb_entries[:10],
        },
        "signals": signals,
    }


def _version_sort_key(ver: str) -> Tuple[Tuple[int, ...], str]:
    parts: List[int] = []
    for token in ver.lstrip("vV").split("."):
        digits = ""
        for ch in token:
            if ch.isdigit():
                digits += ch
            else:
                break
        if digits:
            parts.append(int(digits))
        else:
            break
    return (tuple(parts), ver)


def compute_balance_signals(
    total_runs: int,
    win_rate_pct: float,
    by_wave: Dict[str, int],
    by_operator: Dict[str, int],
    by_district: Dict[str, int],
    by_version: Dict[str, int],
) -> List[str]:
    if total_runs == 0:
        return ["No telemetry runs recorded in this window yet — seed traffic via itch.io / portals / Reddit first."]
    if total_runs < 10:
        return [f"Low sample size ({total_runs} runs; need >= 10 runs before acting on balance signals)."]

    signals: List[str] = []
    early_deaths = by_wave.get("1", 0) + by_wave.get("2", 0)
    early_pct = (early_deaths / total_runs) * 100.0
    if early_pct >= 35.0:
        signals.append(
            f"EARLY CHURN: {early_pct:.1f}% of runs end on Wave 1-2 ({early_deaths}/{total_runs}) — audit Day 1 onboarding & early zombie pressure."
        )

    if win_rate_pct < 5.0:
        signals.append(f"LOW EXTRACTION RATE: {win_rate_pct:.1f}% wins — consider softening Waves 7-10 or boss HP scaling.")
    elif win_rate_pct > 40.0:
        signals.append(f"HIGH EXTRACTION RATE: {win_rate_pct:.1f}% wins — Night 8-10 or boss encounters may be undertuned.")

    for op in CORE_OPERATORS:
        share = (by_operator.get(op, 0) / total_runs) * 100.0
        if share < 12.0:
            signals.append(f"UNDERPICKED OPERATOR: '{op}' at {share:.1f}% pick rate.")
        elif share > 48.0:
            signals.append(f"DOMINANT OPERATOR: '{op}' at {share:.1f}% pick rate.")

    for dist in ("industrial_yard", "quarantine_lab"):
        share = (by_district.get(dist, 0) / total_runs) * 100.0
        if share < 10.0:
            signals.append(
                f"LOW DISTRICT ADOPTION: {DISTRICT_LABELS.get(dist, dist)} at {share:.1f}% — check Lobby visibility/unlock gate."
            )

    if len(by_version) > 1:
        top_ver, top_cnt = max(by_version.items(), key=lambda kv: (_version_sort_key(kv[0]), kv[1]))
        stale_runs = total_runs - top_cnt
        stale_pct = (stale_runs / total_runs) * 100.0
        if stale_pct >= 25.0:
            signals.append(f"VERSION FRAGMENTATION: {stale_pct:.1f}% of runs are not on '{top_ver}'.")

    if not signals:
        signals.append("All core retention, win-rate, operator, and district ratios are inside healthy bounds.")
    return signals


def _fmt_duration(seconds: float) -> str:
    sec = int(round(seconds))
    mins, rem = divmod(max(0, sec), 60)
    return f"{mins}m {rem:02d}s"


def _bar(count: int, total: int, width: int = 20) -> str:
    if total <= 0 or count <= 0:
        return "." * width
    filled = max(1, int(round((count / total) * width)))
    filled = min(width, filled)
    return "#" * filled + "." * (width - filled)


def render_text(report: Dict[str, Any]) -> str:
    t = report["totals"]
    runs = t["runs"]
    lines: List[str] = []
    lines.append(
        f"=== Z-SURVIVOR TELEMETRY ({report['window_start']} .. {report['window_end']} UTC | {report['days_queried']}d) ==="
    )
    lines.append(
        f"Service: {report['service']} | Server UTC: {report['server_utc_date']} | Active days: {report['active_days']}/{report['days_queried']}"
    )
    lines.append("")
    lines.append(
        f"Runs: {runs}  |  Wins: {t['victories']} ({t['win_rate_pct']:.1f}%)  |  "
        f"Daily: {t['daily_runs']} ({t['daily_share_pct']:.1f}%)"
    )
    lines.append(
        f"Avg Duration: {_fmt_duration(t['avg_duration_sec'])}  |  "
        f"Avg Kills: {t['avg_kills']:.1f}  |  Kills/Min: {t['kills_per_min']:.1f}"
    )

    # Daily trend
    lines.append("")
    lines.append("-- Daily Trend (UTC) --")
    lines.append(f"{'Date':<12} {'Runs':>5} {'Wins':>5} {'Win%':>6} {'AvgDur':>8} {'AvgKill':>8} {'DailyLB':>8}")
    for row in report["per_day"]:
        lines.append(
            f"{row['date']:<12} {row['runs']:>5} {row['victories']:>5} "
            f"{row['win_rate_pct']:>5.1f}% {_fmt_duration(row['avg_duration_sec']):>8} "
            f"{row['avg_kills']:>8.1f} {row['leaderboard_players']:>8}"
        )

    # Wave funnel
    lines.append("")
    peak = t.get("peak_churn_wave")
    peak_note = f" (peak churn: Wave {peak})" if peak else ""
    lines.append(f"-- Wave Drop-Off Funnel{peak_note} --")
    lines.append(f"{'Wave':<6} {'Ended':>6} {'Share':>7} {'Reach%':>7}  Distribution")
    for wf in report["wave_funnel"]:
        lines.append(
            f"{wf['wave']:<6} {wf['ended']:>6} {wf['end_pct']:>6.1f}% {wf['reach_pct']:>6.1f}%  "
            f"[{_bar(wf['ended'], runs, 22)}]"
        )

    # Operators & Districts
    lines.append("")
    lines.append("-- Operators --")
    for op, cnt in sorted(report["by_operator"].items(), key=lambda kv: (-kv[1], kv[0])):
        pct = (cnt / runs) * 100.0 if runs else 0.0
        lines.append(f"{op:<12} {cnt:>5} ({pct:>5.1f}%)  [{_bar(cnt, runs, 20)}]")

    lines.append("")
    lines.append("-- Districts --")
    for dist, cnt in sorted(report["by_district"].items(), key=lambda kv: (-kv[1], kv[0])):
        pct = (cnt / runs) * 100.0 if runs else 0.0
        label = DISTRICT_LABELS.get(dist, dist)
        lines.append(f"{label:<20} {cnt:>5} ({pct:>5.1f}%)  [{_bar(cnt, runs, 20)}]")

    if report["by_version"]:
        lines.append("")
        lines.append("-- Versions --")
        for ver, cnt in report["by_version"].items():
            pct = (cnt / runs) * 100.0 if runs else 0.0
            lines.append(f"{ver:<16} {cnt:>5} ({pct:>5.1f}%)")

    # Daily Leaderboard snapshot
    lb = report["latest_daily_leaderboard"]
    lines.append("")
    lines.append(f"-- Daily Leaderboard ({lb['date']} | {lb['total_players']} players) --")
    if lb["top_entries"]:
        lines.append(f"{'#':<3} {'Callsign':<16} {'Op':<6} {'District':<16} {'Wave':>4} {'Kills':>6} {'Score':>7} {'Win':>4}")
        for idx, entry in enumerate(lb["top_entries"], start=1):
            win_str = "YES" if entry.get("victory") else "-"
            lines.append(
                f"{idx:<3} {str(entry.get('callsign', '')):<16} {str(entry.get('operator', '')):<6} "
                f"{str(entry.get('district', '')):<16} {int(entry.get('wave') or 0):>4} "
                f"{int(entry.get('kills') or 0):>6} {int(entry.get('score') or 0):>7} {win_str:>4}"
            )
    else:
        lines.append("(no entries recorded in window)")

    # Signals
    lines.append("")
    lines.append("-- Balance & Retention Signals --")
    for sig in report["signals"]:
        lines.append(f"* {sig}")

    return "\n".join(lines)


def render_markdown(report: Dict[str, Any]) -> str:
    t = report["totals"]
    runs = t["runs"]
    out: List[str] = [
        f"# Z-Survivor Telemetry Report ({report['window_start']} .. {report['window_end']} UTC)",
        "",
        f"- **Service:** `{report['service']}` (Server UTC: `{report['server_utc_date']}`)",
        f"- **Runs:** `{runs}` across `{report['active_days']}/{report['days_queried']}` active days",
        f"- **Wins:** `{t['victories']}` (`{t['win_rate_pct']:.1f}%`) | **Daily Runs:** `{t['daily_runs']}` (`{t['daily_share_pct']:.1f}%`)",
        f"- **Avg Duration:** `{_fmt_duration(t['avg_duration_sec'])}` | **Avg Kills:** `{t['avg_kills']:.1f}` (`{t['kills_per_min']:.1f}` kills/min)",
        "",
        "## Balance & Retention Signals",
    ]
    for sig in report["signals"]:
        out.append(f"- {sig}")

    out.extend([
        "",
        "## Daily Trend",
        "| UTC Date | Runs | Wins | Win % | Avg Duration | Avg Kills | Daily LB |",
        "|---|---:|---:|---:|---:|---:|---:|",
    ])
    for row in report["per_day"]:
        out.append(
            f"| {row['date']} | {row['runs']} | {row['victories']} | {row['win_rate_pct']:.1f}% | "
            f"{_fmt_duration(row['avg_duration_sec'])} | {row['avg_kills']:.1f} | {row['leaderboard_players']} |"
        )

    out.extend([
        "",
        "## Wave Drop-Off Funnel",
        "| Wave | Ended | Share % | Reach % |",
        "|---|---:|---:|---:|",
    ])
    for wf in report["wave_funnel"]:
        out.append(f"| {wf['wave']} | {wf['ended']} | {wf['end_pct']:.1f}% | {wf['reach_pct']:.1f}% |")

    out.extend([
        "",
        "## Operator & District Split",
        "| Category | Key | Runs | Share % |",
        "|---|---|---:|---:|",
    ])
    for op, cnt in sorted(report["by_operator"].items(), key=lambda kv: (-kv[1], kv[0])):
        pct = (cnt / runs) * 100.0 if runs else 0.0
        out.append(f"| Operator | `{op}` | {cnt} | {pct:.1f}% |")
    for dist, cnt in sorted(report["by_district"].items(), key=lambda kv: (-kv[1], kv[0])):
        pct = (cnt / runs) * 100.0 if runs else 0.0
        out.append(f"| District | {DISTRICT_LABELS.get(dist, dist)} | {cnt} | {pct:.1f}% |")
    for ver, cnt in report["by_version"].items():
        pct = (cnt / runs) * 100.0 if runs else 0.0
        out.append(f"| Version | `{ver}` | {cnt} | {pct:.1f}% |")

    lb = report["latest_daily_leaderboard"]
    out.extend([
        "",
        f"## Daily Leaderboard ({lb['date']} — {lb['total_players']} players)",
    ])
    if lb["top_entries"]:
        out.extend([
            "| # | Callsign | Op | District | Wave | Kills | Score | Win |",
            "|---:|---|---|---|---:|---:|---:|:---:|",
        ])
        for idx, entry in enumerate(lb["top_entries"], start=1):
            out.append(
                f"| {idx} | `{entry.get('callsign', '')}` | `{entry.get('operator', '')}` | "
                f"`{entry.get('district', '')}` | {int(entry.get('wave') or 0)} | "
                f"{int(entry.get('kills') or 0)} | {int(entry.get('score') or 0)} | "
                f"{'YES' if entry.get('victory') else '-'} |"
            )
    else:
        out.append("_No leaderboard entries recorded in this window._")

    return "\n".join(out) + "\n"


def parse_args(argv: Optional[List[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Z-Survivor: Outbreak live telemetry & leaderboard CLI report")
    parser.add_argument("--url", help="Override LEADERBOARD_URL (default: env or .env)")
    parser.add_argument("--admin-token", help="Optional X-Admin-Token header (default: TELEMETRY_ADMIN_TOKEN / ADMIN_TOKEN)")
    parser.add_argument("--days", type=int, default=7, help="Number of trailing UTC days to aggregate (1-30, default: 7)")
    parser.add_argument("--date", help="Query a single UTC date (YYYY-MM-DD); overrides --days")
    parser.add_argument("--no-daily", action="store_true", help="Skip /api/daily leaderboard lookups")
    parser.add_argument("--json", action="store_true", dest="as_json", help="Print aggregated JSON to stdout")
    parser.add_argument("--markdown", metavar="PATH", help="Write a Markdown report to PATH (use '-' for stdout)")
    parser.add_argument("--timeout", type=float, default=8.0, help="HTTP timeout in seconds (default: 8.0)")
    return parser.parse_args(argv)


def main(argv: Optional[List[str]] = None) -> int:
    args = parse_args(argv)
    if args.date:
        try:
            dt.date.fromisoformat(args.date)
        except ValueError:
            print(f"Error: invalid --date '{args.date}' (expected YYYY-MM-DD)", file=sys.stderr)
            return 2

    base_url, admin_token = resolve_config(args.url, args.admin_token)
    if not base_url:
        print(
            "Error: LEADERBOARD_URL is not set. Pass --url or add LEADERBOARD_URL=... to .env",
            file=sys.stderr,
        )
        return 2

    try:
        report = fetch_window(
            base_url=base_url,
            days=args.days,
            target_date=args.date,
            admin_token=admin_token,
            include_daily=not args.no_daily,
            timeout=args.timeout,
        )
    except RuntimeError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    if args.markdown:
        md = render_markdown(report)
        if args.markdown == "-":
            print(md, end="")
        else:
            out_path = Path(args.markdown)
            out_path.parent.mkdir(parents=True, exist_ok=True)
            out_path.write_text(md, encoding="utf-8")
            if not args.as_json:
                print(f"[telemetry] Wrote Markdown report to {out_path}")

    if args.as_json:
        print(json.dumps(report, indent=2))
    elif args.markdown != "-":
        print(render_text(report))

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
