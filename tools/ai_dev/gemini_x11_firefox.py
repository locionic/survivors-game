#!/usr/bin/env python3
"""Drive a completely normal Firefox window (NO --marionette / NO webdriver flag)
on X11 using xdotool + xclip.

Assumes your 4 logged-in gemini.google.com Multi-Account Container tabs are
the first 4 tabs (Alt+1 .. Alt+4) in your Firefox window.

Usage:
  1. Start Firefox normally (no automation flags):
       pkill firefox && firefox &
  2. Optional: check/test prompt-box coordinates:
       python3 tools/ai_dev/gemini_x11_firefox.py focus --tab 1
  3. Send a prompt to Tab #1 (Neon), with optional @Easy MCP handshake:
       python3 tools/ai_dev/gemini_x11_firefox.py send --tab 1 --mcp-handshake --prompt "..."
  4. Dispatch all 4 work orders from docs/SQUAD_PROMPTS.md to Tabs 1..4:
       python3 tools/ai_dev/gemini_x11_firefox.py dispatch --mcp-handshake
  5. Read visible text from Tab #1 via Ctrl+A / Ctrl+C:
       python3 tools/ai_dev/gemini_x11_firefox.py read --tab 1
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import time
from pathlib import Path
from typing import List, Tuple


DEFAULT_PROMPTS_PATH = Path("docs/SQUAD_PROMPTS.md")
CONFIG_PATH = Path(".ci_userdata/firefox_x11_config.json")


def run(cmd: List[str], input_text: str | None = None, check: bool = True) -> str:
    res = subprocess.run(
        cmd,
        input=input_text,
        text=True,
        capture_output=True,
        check=check,
    )
    return res.stdout.strip()


def set_clipboard(text: str) -> None:
    subprocess.run(
        ["xclip", "-selection", "clipboard"],
        input=text,
        text=True,
        check=True,
    )


def get_clipboard() -> str:
    return run(["xclip", "-selection", "clipboard", "-o"], check=False)


def get_firefox_window_id() -> str:
    out = run(["xdotool", "search", "--onlyvisible", "--class", "firefox"], check=False)
    ids = [line.strip() for line in out.splitlines() if line.strip()]
    if not ids:
        raise RuntimeError("No visible Firefox window found on X11.")
    return ids[0]


def get_window_geometry(win_id: str) -> Tuple[int, int, int, int]:
    out = run(["xdotool", "getwindowgeometry", "--shell", win_id])
    vals = {}
    for line in out.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            vals[k.strip()] = int(v.strip())
    return vals["X"], vals["Y"], vals["WIDTH"], vals["HEIGHT"]


def get_prompt_xy(win_id: str, active: bool = False) -> Tuple[int, int]:
    wx, wy, ww, wh = get_window_geometry(win_id)
    px = wx + ww // 2
    py = wy + wh - 105
    if CONFIG_PATH.exists():
        try:
            data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
            if "prompt_x" in data:
                px = int(data["prompt_x"])
            if active and "active_y" in data:
                return px, int(data["active_y"])
            if not active and "prompt_y" in data:
                return px, int(data["prompt_y"])
        except Exception:
            pass
    return px, py


def activate_tab(win_id: str, tab_num: int) -> None:
    if tab_num < 1 or tab_num > 8:
        raise ValueError("tab_num must be 1..8 for Alt+1..Alt+8")
    run(["xdotool", "windowactivate", "--sync", win_id])
    time.sleep(0.15)
    run(["xdotool", "key", "--clearmodifiers", f"Alt+{tab_num}"])
    time.sleep(0.25)


def click_prompt_box(win_id: str, active: bool = False) -> None:
    px, py = get_prompt_xy(win_id, active=active)
    run(["xdotool", "mousemove", "--sync", str(px), str(py), "click", "1"])
    time.sleep(0.15)


def paste_and_send(text: str) -> None:
    set_clipboard(text)
    time.sleep(0.08)
    run(["xdotool", "key", "--clearmodifiers", "ctrl+v"])
    time.sleep(0.20)
    run(["xdotool", "key", "--clearmodifiers", "Return"])


TAB_URLS = {
    1: "https://gemini.google.com/u/1/app",
    2: "https://gemini.google.com/u/2/app",
    3: "https://gemini.google.com/u/4/app",
    4: "https://gemini.google.com/u/6/app",
}


def open_fresh_chat(win_id: str, tab_num: int) -> None:
    activate_tab(win_id, tab_num)
    base_url = TAB_URLS.get(tab_num)
    if not base_url:
        raise ValueError(f"No configured URL for tab #{tab_num}; refusing to fall back to /app")
    run(["xdotool", "key", "--clearmodifiers", "ctrl+l"])
    time.sleep(0.15)
    set_clipboard(base_url)
    time.sleep(0.08)
    run(["xdotool", "key", "--clearmodifiers", "ctrl+v", "Return"])
    time.sleep(5.5)


def attach_mcp_handshake(win_id: str, wait_s: float = 25.0, mcp_downs: int = 0) -> None:
    click_prompt_box(win_id, active=False)
    run(["xdotool", "key", "--clearmodifiers", "ctrl+a", "BackSpace"])
    time.sleep(0.1)
    run(["xdotool", "type", "--delay", "140", "@Easy"])
    time.sleep(1.8)
    keys = ["Down"] * mcp_downs + ["Return"]
    run(["xdotool", "key", "--clearmodifiers", *keys])
    time.sleep(0.35)
    run(["xdotool", "key", "--clearmodifiers", "Return"])
    if wait_s > 0:
        time.sleep(wait_s)


def parse_squad_prompts(path: Path) -> List[Tuple[int, str, str]]:
    text = path.read_text(encoding="utf-8")
    pattern = re.compile(
        r"^###\s+Gemini\s+#(\d+)\b([^\n]*)\n+```(?:text)?\n(.*?)\n```",
        re.MULTILINE | re.DOTALL,
    )
    results: List[Tuple[int, str, str]] = []
    for m in pattern.finditer(text):
        results.append((int(m.group(1)), m.group(2).strip(), m.group(3).strip()))
    results.sort(key=lambda item: item[0])
    return results


def main() -> int:
    parser = argparse.ArgumentParser(description="Control normal Firefox Gemini tabs via X11 xdotool + xclip.")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_cal = sub.add_parser("calibrate", help="Save prompt-box X,Y from current mouse cursor (after 3s delay)")
    p_cal.add_argument("--delay", type=float, default=3.0)

    p_focus = sub.add_parser("focus", help="Activate Firefox, switch to --tab, and click prompt box")
    p_focus.add_argument("--tab", type=int, default=1)
    p_focus.add_argument("--active", action="store_true", help="Click bottom prompt box (for non-empty chats)")

    p_send = sub.add_parser("send", help="Send a prompt to --tab (Alt+1..8)")
    p_send.add_argument("--tab", type=int, default=1)
    p_send.add_argument("--prompt", type=str, default=None)
    p_send.add_argument("--prompt-file", type=Path, default=None)
    p_send.add_argument("--active", action="store_true", help="Click bottom prompt box (for non-empty chats)")
    p_send.add_argument("--new-chat", action="store_true", help="Navigate tab to fresh /app chat first")
    p_send.add_argument("--mcp-handshake", action="store_true", help="Send @Easy MCP alone first, wait, then send prompt")
    p_send.add_argument("--mcp-downs", type=int, default=0)
    p_send.add_argument("--handshake-wait", type=float, default=55.0)

    p_disp = sub.add_parser("dispatch", help="Dispatch Gemini #1..#4 from docs/SQUAD_PROMPTS.md to Tabs 1..4")
    p_disp.add_argument("--prompts-file", type=Path, default=DEFAULT_PROMPTS_PATH)
    p_disp.add_argument("--tabs", type=str, default="1,2,3,4")
    p_disp.add_argument("--active", action="store_true", help="Click bottom prompt box (when not using --mcp-handshake)")
    p_disp.add_argument("--new-chat", action="store_true", help="Navigate tabs to fresh /app chats first")
    p_disp.add_argument("--mcp-handshake", action="store_true")
    p_disp.add_argument("--mcp-downs", type=int, default=0)
    p_disp.add_argument("--handshake-wait", type=float, default=55.0)
    p_disp.add_argument("--prefix", type=str, default="Target project: /home/hongloc/Desktop/hobbies/survivors-game. ")

    p_read = sub.add_parser("read", help="Select-all & copy visible page text from --tab")
    p_read.add_argument("--tab", type=int, default=1)
    p_read.add_argument("--tail", type=int, default=60)

    p_snap = sub.add_parser("snap", help="Capture bottom-half screenshot of --tab without Ctrl+A")
    p_snap.add_argument("--tab", type=int, default=1)
    p_snap.add_argument("--out", type=Path, default=None)

    p_copy = sub.add_parser("copy-last", help="Scroll to bottom and click Gemini's Copy button (no Ctrl+A)")
    p_copy.add_argument("--tab", type=int, default=1)
    p_copy.add_argument("--x", type=int, default=861)
    p_copy.add_argument("--y", type=int, default=930)

    args = parser.parse_args()

    if args.cmd == "calibrate":
        print(f"Move mouse over the Gemini prompt box within {args.delay:.1f}s...")
        time.sleep(args.delay)
        out = run(["xdotool", "getmouselocation", "--shell"])
        vals = dict(line.split("=", 1) for line in out.splitlines() if "=" in line)
        CONFIG_PATH.parent.mkdir(parents=True, exist_ok=True)
        CONFIG_PATH.write_text(
            json.dumps({"prompt_x": int(vals["X"]), "prompt_y": int(vals["Y"])}, indent=2) + "\n",
            encoding="utf-8",
        )
        print(f"Saved prompt position: X={vals['X']} Y={vals['Y']} -> {CONFIG_PATH}")
        return 0

    win_id = get_firefox_window_id()

    if args.cmd == "focus":
        activate_tab(win_id, args.tab)
        click_prompt_box(win_id, active=args.active)
        print(f"Focused Firefox window {win_id}, Tab #{args.tab}, prompt box {get_prompt_xy(win_id, active=args.active)}")
        return 0

    if args.cmd == "send":
        text = args.prompt_file.read_text(encoding="utf-8") if args.prompt_file else args.prompt
        if not text:
            print("ERROR: Provide --prompt or --prompt-file", file=sys.stderr)
            return 2
        if args.new_chat:
            open_fresh_chat(win_id, args.tab)
        else:
            activate_tab(win_id, args.tab)
        use_active = args.active
        if args.mcp_handshake:
            attach_mcp_handshake(win_id, args.handshake_wait, mcp_downs=args.mcp_downs)
            use_active = True
        click_prompt_box(win_id, active=use_active)
        paste_and_send(text)
        print(f"[SENT] Tab #{args.tab} ({len(text)} chars)")
        return 0

    if args.cmd == "dispatch":
        orders = parse_squad_prompts(args.prompts_file)
        if len(orders) < 4:
            print(f"ERROR: Expected 4 orders in {args.prompts_file}, got {len(orders)}", file=sys.stderr)
            return 2
        tab_nums = [int(t.strip()) for t in args.tabs.split(",") if t.strip()]
        if args.new_chat:
            for t in tab_nums:
                open_fresh_chat(win_id, t)
        use_active = args.active
        if args.mcp_handshake:
            for t in tab_nums:
                activate_tab(win_id, t)
                attach_mcp_handshake(win_id, wait_s=0.0, mcp_downs=args.mcp_downs)
            time.sleep(args.handshake_wait)
            use_active = True
        for (worker_num, _, prompt_text), t in zip(orders[:4], tab_nums):
            activate_tab(win_id, t)
            click_prompt_box(win_id, active=use_active)
            full_text = f"{args.prefix}{prompt_text}" if args.prefix else prompt_text
            paste_and_send(full_text)
            print(f"[SENT] Worker #{worker_num} -> Tab #{t} ({len(full_text)} chars)")
        return 0

    if args.cmd == "read":
        activate_tab(win_id, args.tab)
        wx, wy, ww, wh = get_window_geometry(win_id)
        # Click neutral upper-middle area of page before Ctrl+A / Ctrl+C
        run(["xdotool", "mousemove", "--sync", str(wx + ww // 2), str(wy + 180), "click", "1"])
        time.sleep(0.1)
        run(["xdotool", "key", "--clearmodifiers", "ctrl+a", "ctrl+c"])
        time.sleep(0.2)
        lines = get_clipboard().splitlines()
        print("\n".join(lines[-args.tail:]))
        return 0

    if args.cmd == "snap":
        from PIL import ImageGrab

        activate_tab(win_id, args.tab)
        wx, wy, ww, wh = get_window_geometry(win_id)
        out_path = args.out or Path(f".ci_userdata/tab_{args.tab}_crop.png")
        out_path.parent.mkdir(parents=True, exist_ok=True)
        img = ImageGrab.grab(bbox=(wx, wy + wh // 2, wx + ww, wy + wh))
        img.save(out_path)
        print(f"Saved {out_path} ({img.size[0]}x{img.size[1]})")
        return 0

    if args.cmd == "copy-last":
        from PIL import ImageGrab

        activate_tab(win_id, args.tab)
        wx, wy, ww, wh = get_window_geometry(win_id)
        run(["xdotool", "mousemove", str(wx + ww // 2), str(wy + 300), "click", "1"])
        time.sleep(0.1)
        run(["xdotool", "key", "--clearmodifiers", "End"])
        time.sleep(0.25)

        cx, cy = args.x, args.y
        # Auto-locate the lowest 5-icon feedback bar (Up, Down, Redo, Copy, More) in memory (0 tokens)
        img = ImageGrab.grab(bbox=(wx + 700, wy + 200, wx + 960, wy + wh - 120)).convert("L")
        iw, ih = img.size
        for y in range(ih - 15, 10, -4):
            cols = [x for x in range(iw) if any(img.getpixel((x, yy)) > 120 for yy in range(max(0, y - 6), min(ih, y + 6)))]
            groups = []
            for x in cols:
                if not groups or x > groups[-1][1] + 5:
                    groups.append([x, x])
                else:
                    groups[-1][1] = x
            icon_groups = [(a, b) for a, b in groups if 4 <= (b - a) <= 22]
            if len(icon_groups) >= 4:
                a, b = icon_groups[3]
                cx = wx + 700 + (a + b) // 2
                cy = wy + 200 + y
                break

        set_clipboard("")
        run(["xdotool", "mousemove", str(cx), str(cy), "click", "1"])
        time.sleep(0.3)
        print(get_clipboard())
        return 0

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
