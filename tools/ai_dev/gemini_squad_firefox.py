#!/usr/bin/env python3
"""Attach to an existing Firefox (--marionette) session via geckodriver and
dispatch Sprint work orders from docs/SQUAD_PROMPTS.md to 4 gemini.google.com tabs.

Usage:
  1. Start Firefox with Marionette enabled (once per browser session):
       firefox --marionette &
     Open your 4 logged-in gemini.google.com Multi-Account Container tabs.
  2. Inspect detected Gemini tabs:
       python3 tools/ai_dev/gemini_squad_firefox.py list
  3. Dispatch all 4 work orders from docs/SQUAD_PROMPTS.md:
       python3 tools/ai_dev/gemini_squad_firefox.py dispatch --wait
  4. Send a review/sync prompt to Tab #1 (Neon):
       python3 tools/ai_dev/gemini_squad_firefox.py send --tab 1 --wait \
         --prompt "Read docs/NEON_HANDOFF.md and tools/ai_dev/out/qa_screens/qa_report.md, then review and update docs/NEON_HANDOFF.md."
"""

from __future__ import annotations

import argparse
import json
import os
import re
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple


DEFAULT_MARIONETTE_PORT = 2828
DEFAULT_WEBDRIVER_PORT = 4444
DEFAULT_PROMPTS_PATH = Path("docs/SQUAD_PROMPTS.md")

JS_CHECK_TAB = r"""
const url = window.location.href;
const title = document.title;
const editor = document.querySelector(
  'div.ql-editor[contenteditable="true"], rich-textarea [contenteditable="true"], [role="textbox"][contenteditable="true"]'
);
const stopBtn = document.querySelector(
  'button[aria-label*="Stop" i], button[mattooltip*="Stop" i], button.stop-button'
);
const captcha = Boolean(
  document.querySelector('iframe[src*="recaptcha"], iframe[src*="turnstile"], #captcha-form')
);
return {
  url: url,
  title: title,
  hasEditor: Boolean(editor),
  isGenerating: Boolean(stopBtn && stopBtn.offsetParent !== null),
  hasCaptcha: captcha
};
"""

JS_APPEND_AND_SEND = r"""
const promptText = arguments[0];
const done = arguments[arguments.length - 1];
const editor = document.querySelector(
  'div.ql-editor[contenteditable="true"], rich-textarea [contenteditable="true"], [role="textbox"][contenteditable="true"]'
);
if (!editor) {
  done({ ok: false, error: "Prompt editor not found on page" });
  return;
}
editor.focus();
try {
  const sel = window.getSelection();
  const range = document.createRange();
  range.selectNodeContents(editor);
  range.collapse(false);
  sel.removeAllRanges();
  sel.addRange(range);
  const inserted = document.execCommand("insertText", false, promptText);
  if (!inserted) {
    editor.appendChild(document.createTextNode(promptText));
    editor.dispatchEvent(new InputEvent("input", { bubbles: true, data: promptText, inputType: "insertText" }));
  }
} catch (e) {
  editor.appendChild(document.createTextNode(promptText));
  editor.dispatchEvent(new InputEvent("input", { bubbles: true, data: promptText, inputType: "insertText" }));
}

setTimeout(() => {
  const sendBtn = document.querySelector(
    'button[aria-label*="Send" i]:not([disabled]), button.send-button:not([disabled]), button[mattooltip*="Send" i]:not([disabled])'
  );
  if (sendBtn) {
    sendBtn.click();
    done({ ok: true, method: "button" });
    return;
  }
  const enterEv = new KeyboardEvent("keydown", {
    key: "Enter",
    code: "Enter",
    keyCode: 13,
    which: 13,
    bubbles: true,
    cancelable: true
  });
  editor.dispatchEvent(enterEv);
  done({ ok: true, method: "enter_fallback" });
}, 350);
"""

JS_CLICK_EASY_MCP_OPTION = r"""
const ov = document.querySelector('.cdk-overlay-container');
if (!ov) return { ok: false, error: "No overlay container" };
const candidates = [...ov.querySelectorAll('button, [role="option"], [role="menuitem"], mat-option')];
for (const el of candidates) {
  const txt = (el.innerText || "").trim();
  if (txt === "Easy MCP" || txt.startsWith("Easy MCP\n")) {
    el.click();
    return { ok: true, tag: el.tagName, text: txt };
  }
}
return { ok: false, error: "Easy MCP button not found in overlay", preview: ov.innerText.slice(0, 200) };
"""

JS_READ_LAST_RESPONSE = r"""
const msgs = document.querySelectorAll("model-response, message-content");
return msgs.length ? msgs[msgs.length - 1].innerText : "";
"""


def is_port_open(host: str, port: int, timeout: float = 0.5) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(timeout)
        return sock.connect_ex((host, port)) == 0


class WebDriverClient:
    """Minimal W3C WebDriver HTTP client over urllib.request."""

    def __init__(self, base_url: str) -> None:
        self.base_url = base_url.rstrip("/")
        self.session_id: Optional[str] = None

    def _req(self, method: str, path: str, payload: Optional[Dict[str, Any]] = None) -> Any:
        url = f"{self.base_url}{path}"
        data = None if payload is None else json.dumps(payload).encode("utf-8")
        headers = {"Content-Type": "application/json"} if data is not None else {}
        req = urllib.request.Request(url, data=data, headers=headers, method=method)
        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                raw = resp.read().decode("utf-8")
                return json.loads(raw).get("value") if raw else None
        except urllib.error.HTTPError as exc:
            body = exc.read().decode("utf-8", errors="replace")
            raise RuntimeError(f"WebDriver {method} {path} failed ({exc.code}): {body}") from exc

    def start_session(self) -> str:
        val = self._req(
            "POST",
            "/session",
            {
                "capabilities": {
                    "alwaysMatch": {
                        "browserName": "firefox",
                        "acceptInsecureCerts": True,
                    }
                }
            },
        )
        self.session_id = val["sessionId"]
        return self.session_id

    def end_session(self) -> None:
        if self.session_id:
            try:
                self._req("DELETE", f"/session/{self.session_id}")
            except Exception:
                pass
            self.session_id = None

    def get_window_handles(self) -> List[str]:
        return list(self._req("GET", f"/session/{self.session_id}/window/handles"))

    def switch_to_window(self, handle: str) -> None:
        self._req("POST", f"/session/{self.session_id}/window", {"handle": handle})

    def find_element(self, css_selector: str) -> str:
        res = self._req(
            "POST",
            f"/session/{self.session_id}/element",
            {"using": "css selector", "value": css_selector},
        )
        return str(list(res.values())[0])

    def click_element(self, elem_id: str) -> None:
        self._req("POST", f"/session/{self.session_id}/element/{elem_id}/click", {})

    def send_keys(self, elem_id: str, text: str) -> None:
        self._req("POST", f"/session/{self.session_id}/element/{elem_id}/value", {"text": text})

    def execute_script(self, script: str, args: Optional[List[Any]] = None) -> Any:
        return self._req(
            "POST",
            f"/session/{self.session_id}/execute/sync",
            {"script": script, "args": args or []},
        )

    def execute_async_script(self, script: str, args: Optional[List[Any]] = None) -> Any:
        return self._req(
            "POST",
            f"/session/{self.session_id}/execute/async",
            {"script": script, "args": args or []},
        )


def start_geckodriver(marionette_port: int, webdriver_port: int) -> Optional[subprocess.Popen]:
    if is_port_open("127.0.0.1", webdriver_port):
        return None
    proc = subprocess.Popen(
        [
            "geckodriver",
            "--connect-existing",
            "--marionette-port",
            str(marionette_port),
            "--port",
            str(webdriver_port),
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    deadline = time.time() + 8.0
    while time.time() < deadline:
        if is_port_open("127.0.0.1", webdriver_port):
            return proc
        time.sleep(0.15)
    proc.terminate()
    raise RuntimeError(f"geckodriver did not open port {webdriver_port} in time")


def parse_squad_prompts(path: Path) -> List[Tuple[int, str, str]]:
    """Extract (worker_num, header, prompt_text) for Gemini #1..#4 from SQUAD_PROMPTS.md."""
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


def discover_gemini_tabs(client: WebDriverClient) -> List[Dict[str, Any]]:
    tabs: List[Dict[str, Any]] = []
    for handle in client.get_window_handles():
        client.switch_to_window(handle)
        info = client.execute_script(JS_CHECK_TAB)
        if not isinstance(info, dict):
            continue
        url = str(info.get("url", ""))
        if url.startswith("https://gemini.google.com"):
            info["handle"] = handle
            tabs.append(info)
    return tabs


def submit_prompt(client: WebDriverClient, prompt_text: str, attach_mcp: bool) -> Any:
    editor_sel = 'div.ql-editor[contenteditable="true"], rich-textarea [contenteditable="true"], [role="textbox"][contenteditable="true"]'
    client.execute_script(
        "const ed = document.querySelector(arguments[0]); if (ed) { ed.focus(); document.execCommand('selectAll', false, null); document.execCommand('delete', false, null); }",
        [editor_sel],
    )
    if attach_mcp:
        elem_id = client.find_element(editor_sel)
        client.click_element(elem_id)
        client.send_keys(elem_id, "@")
        time.sleep(0.25)
        client.send_keys(elem_id, "E")
        time.sleep(0.75)
        mcp_res = client.execute_script(JS_CLICK_EASY_MCP_OPTION)
        if not isinstance(mcp_res, dict) or not mcp_res.get("ok"):
            raise RuntimeError(f"Failed to attach @Easy MCP: {mcp_res}")
        time.sleep(0.25)
        if prompt_text:
            prompt_text = " " + prompt_text
    return client.execute_async_script(JS_APPEND_AND_SEND, [prompt_text])


def open_fresh_chats(client: WebDriverClient, handles: List[str]) -> None:
    for handle in handles:
        client.switch_to_window(handle)
        cur_url = str(client.execute_script("return window.location.href;") or "")
        m = re.match(r"^(https://gemini\.google\.com/u/\d+/app)", cur_url)
        base_url = m.group(1) if m else "https://gemini.google.com/app"
        client._req("POST", f"/session/{client.session_id}/url", {"url": base_url})
    time.sleep(2.5)


def handshake_easy_mcp(client: WebDriverClient, handles: List[str], timeout_s: float = 90.0) -> None:
    for idx, handle in enumerate(handles, start=1):
        client.switch_to_window(handle)
        res = submit_prompt(client, "", attach_mcp=True)
        print(f"[HANDSHAKE] -> Tab #{idx} ({res})")
    ok = wait_for_tabs(client, handles, timeout_s)
    if not ok:
        raise RuntimeError("Timed out waiting for @Easy MCP handshake")


def wait_for_tabs(client: WebDriverClient, handles: List[str], timeout_s: float) -> bool:
    time.sleep(2.0)  # Let Gemini transition into generating state
    deadline = time.time() + timeout_s
    while time.time() < deadline:
        pending = []
        for idx, handle in enumerate(handles, start=1):
            client.switch_to_window(handle)
            info = client.execute_script(JS_CHECK_TAB)
            if info.get("hasCaptcha"):
                raise RuntimeError(f"CAPTCHA detected on Tab #{idx} ({info.get('url')}); solve it in Firefox.")
            if info.get("isGenerating"):
                pending.append(idx)
        if not pending:
            return True
        time.sleep(2.5)
    return False


def main() -> int:
    parser = argparse.ArgumentParser(description="Control 4 gemini.google.com tabs in Firefox via Marionette.")
    parser.add_argument("--marionette-port", type=int, default=DEFAULT_MARIONETTE_PORT)
    parser.add_argument("--webdriver-port", type=int, default=DEFAULT_WEBDRIVER_PORT)
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("list", help="List detected gemini.google.com tabs")

    p_disp = sub.add_parser("dispatch", help="Send Gemini #1..#4 work orders from docs/SQUAD_PROMPTS.md")
    p_disp.add_argument("--prompts-file", type=Path, default=DEFAULT_PROMPTS_PATH)
    p_disp.add_argument("--tabs", type=str, default="1,2,3,4", help="Comma-separated 1-based Gemini tab indices")
    p_disp.add_argument("--new-chat", action="store_true", help="Open fresh chats before sending")
    p_disp.add_argument("--mcp", action="store_true", help="Attach @Easy MCP connector chip before each prompt")
    p_disp.add_argument("--mcp-handshake", action="store_true", help="Send @Easy MCP alone first and wait before sending prompts")
    p_disp.add_argument("--wait", action="store_true", help="Wait for all 4 tabs to finish generating")
    p_disp.add_argument("--timeout", type=float, default=300.0, help="Wait timeout in seconds")
    p_disp.add_argument("--dry-run", action="store_true", help="Parse prompts and match tabs without sending")

    p_send = sub.add_parser("send", help="Send one prompt to a specific Gemini tab (default: Tab #1)")
    p_send.add_argument("--tab", type=int, default=1, help="1-based Gemini tab index")
    p_send.add_argument("--prompt", type=str, default=None)
    p_send.add_argument("--prompt-file", type=Path, default=None)
    p_send.add_argument("--new-chat", action="store_true", help="Open a fresh chat before sending")
    p_send.add_argument("--mcp", action="store_true", help="Attach @Easy MCP connector chip before the prompt")
    p_send.add_argument("--mcp-handshake", action="store_true", help="Send @Easy MCP alone first and wait before sending prompt")
    p_send.add_argument("--wait", action="store_true", help="Wait for generation to finish")
    p_send.add_argument("--timeout", type=float, default=300.0, help="Wait timeout in seconds")

    p_read = sub.add_parser("read", help="Read the latest response text from a Gemini tab")
    p_read.add_argument("--tab", type=int, default=1, help="1-based Gemini tab index")

    args = parser.parse_args()

    if not is_port_open("127.0.0.1", args.marionette_port):
        print(
            f"ERROR: Firefox Marionette is not listening on 127.0.0.1:{args.marionette_port}.\n"
            "Restart Firefox once with Marionette enabled:\n"
            "  pkill firefox && firefox --marionette &",
            file=sys.stderr,
        )
        return 2

    gecko_proc = start_geckodriver(args.marionette_port, args.webdriver_port)
    client = WebDriverClient(f"http://127.0.0.1:{args.webdriver_port}")
    try:
        client.start_session()
        tabs = discover_gemini_tabs(client)
        if not tabs:
            print("ERROR: No https://gemini.google.com tabs found in Firefox.", file=sys.stderr)
            return 3

        if args.cmd == "list":
            for idx, tab in enumerate(tabs, start=1):
                print(
                    f"[{idx}] handle={tab['handle']} | editor={tab['hasEditor']} | "
                    f"generating={tab['isGenerating']} | captcha={tab['hasCaptcha']} | "
                    f"title={tab['title']!r} | url={tab['url']}"
                )
            return 0

        if args.cmd == "dispatch":
            orders = parse_squad_prompts(args.prompts_file)
            if len(orders) < 4:
                print(f"ERROR: Expected 4 Gemini work orders in {args.prompts_file}, found {len(orders)}", file=sys.stderr)
                return 4
            tab_indices = [int(x.strip()) for x in args.tabs.split(",") if x.strip()]
            if len(tab_indices) != 4:
                print("ERROR: --tabs must list 4 comma-separated tab indices (e.g. 1,2,3,4)", file=sys.stderr)
                return 4

            selected_handles = [tabs[i - 1]["handle"] for i in tab_indices if 1 <= i <= len(tabs)]
            if len(selected_handles) != 4:
                print(f"ERROR: Tab index out of range (found {len(tabs)} Gemini tabs)", file=sys.stderr)
                return 4
            if not args.dry_run and args.new_chat:
                open_fresh_chats(client, selected_handles)
            if not args.dry_run and args.mcp_handshake:
                handshake_easy_mcp(client, selected_handles)

            target_handles: List[str] = []
            for (worker_num, header, prompt_text), tab_idx in zip(orders[:4], tab_indices):
                if tab_idx < 1 or tab_idx > len(tabs):
                    print(f"ERROR: Tab index {tab_idx} out of range (found {len(tabs)} Gemini tabs)", file=sys.stderr)
                    return 4
                tab = tabs[tab_idx - 1]
                if tab.get("hasCaptcha"):
                    print(f"ERROR: CAPTCHA detected on Tab #{tab_idx}; solve it in Firefox first.", file=sys.stderr)
                    return 5
                if not tab.get("hasEditor"):
                    print(f"ERROR: Tab #{tab_idx} ({tab['url']}) has no prompt editor (logged out?).", file=sys.stderr)
                    return 5
                if args.dry_run:
                    print(f"[DRY-RUN] Worker #{worker_num} {header} -> Tab #{tab_idx} ({len(prompt_text)} chars)")
                else:
                    client.switch_to_window(tab["handle"])
                    res = submit_prompt(client, prompt_text, args.mcp)
                    print(f"[SENT] Worker #{worker_num} -> Tab #{tab_idx} ({res})")
                    target_handles.append(tab["handle"])

            if args.wait and not args.dry_run:
                print(f"Waiting up to {int(args.timeout)}s for all 4 Gemini tabs to finish...")
                ok = wait_for_tabs(client, target_handles, args.timeout)
                print("All 4 Gemini tabs finished generating." if ok else "Timed out waiting for Gemini tabs.")
                return 0 if ok else 6
            return 0

        if args.cmd == "send":
            prompt_text = args.prompt
            if args.prompt_file is not None:
                prompt_text = args.prompt_file.read_text(encoding="utf-8")
            if not prompt_text:
                print("ERROR: Provide --prompt or --prompt-file", file=sys.stderr)
                return 4
            if args.tab < 1 or args.tab > len(tabs):
                print(f"ERROR: Tab index {args.tab} out of range (found {len(tabs)} Gemini tabs)", file=sys.stderr)
                return 4
            tab = tabs[args.tab - 1]
            if args.new_chat:
                open_fresh_chats(client, [tab["handle"]])
            if args.mcp_handshake:
                handshake_easy_mcp(client, [tab["handle"]])
            if tab.get("hasCaptcha"):
                print(f"ERROR: CAPTCHA detected on Tab #{args.tab}; solve it in Firefox first.", file=sys.stderr)
                return 5
            client.switch_to_window(tab["handle"])
            res = submit_prompt(client, prompt_text, args.mcp)
            print(f"[SENT] -> Tab #{args.tab} ({res})")
            if args.wait:
                ok = wait_for_tabs(client, [tab["handle"]], args.timeout)
                print(f"Tab #{args.tab} finished generating." if ok else f"Timed out waiting for Tab #{args.tab}.")
                return 0 if ok else 6
            return 0

        if args.cmd == "read":
            if args.tab < 1 or args.tab > len(tabs):
                print(f"ERROR: Tab index {args.tab} out of range (found {len(tabs)} Gemini tabs)", file=sys.stderr)
                return 4
            client.switch_to_window(tabs[args.tab - 1]["handle"])
            print(client.execute_script(JS_READ_LAST_RESPONSE))
            return 0
    finally:
        client.end_session()
        if gecko_proc is not None:
            gecko_proc.terminate()
            try:
                gecko_proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                gecko_proc.kill()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
