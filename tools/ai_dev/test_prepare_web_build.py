#!/usr/bin/env python3
"""Focused tests for portal SDK injection."""

from __future__ import annotations

from html.parser import HTMLParser

from prepare_web_build import _inject_portal_sdk


class _DocumentCheck(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.head_count = 0
        self.external_scripts: list[str] = []
        self.in_head = False
        self.portal_block_in_head = False

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        if tag.lower() == "head":
            self.head_count += 1
            self.in_head = True
        if tag.lower() == "script":
            src = dict(attrs).get("src")
            if src:
                self.external_scripts.append(src)

    def handle_endtag(self, tag: str) -> None:
        if tag.lower() == "head":
            self.in_head = False

    def handle_comment(self, data: str) -> None:
        if data.strip() == "PORTAL_SDK_START" and self.in_head:
            self.portal_block_in_head = True


def main() -> None:
    source = "<!doctype html><html><head><title>Game</title></head><body></body></html>"
    expectations = {
        "itch": ([], []),
        "crazygames": (
            ["https://sdk.crazygames.com/crazygames-sdk-v3.js"],
            ["window.__cgInitPromise", "CrazyGames.SDK.init()", "CrazyGames.SDK.game.loadingStart()"],
        ),
        "poki": (
            ["https://game-cdn.poki.com/scripts/v2/poki-sdk.js"],
            ["PokiSDK.init()"],
        ),
    }

    for portal, (sdk_urls, required_text) in expectations.items():
        html = _inject_portal_sdk(source, portal)
        assert _inject_portal_sdk(html, portal) == html, f"{portal} injection is not idempotent"
        assert html.count("PORTAL_SDK_START") == html.count("PORTAL_SDK_END") == 1
        checker = _DocumentCheck()
        checker.feed(html)
        checker.close()
        assert checker.head_count == 1, f"{portal} output has invalid head structure"
        assert checker.portal_block_in_head, f"{portal} SDK block is outside <head>"
        assert checker.external_scripts == sdk_urls, f"unexpected SDK scripts for {portal}"
        for text in required_text:
            assert text in html, f"{portal} output missing {text}"

    # Verify GODOT_CONFIG.mainPack stays plain "index.pck" (no ?v= query suffix in virtual FS path)
    import json, re, tempfile
    from pathlib import Path
    import prepare_web_build

    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
        html_file = tmp_path / "index.html"
        pck_file = tmp_path / "index.pck"
        pck_file.write_bytes(b"GDPC" + b"\x00" * 64)
        html_file.write_text(
            '<!doctype html><html><head><title>G</title></head><body>'
            '<script src="index.js"></script>'
            '<script>const GODOT_CONFIG = {"executable":"index","fileSizes":{"index.pck":10},"mainPack":"index.pck"};</script>'
            '</body></html>',
            encoding="utf-8",
        )
        orig_html, orig_pck = prepare_web_build.HTML_PATH, prepare_web_build.PCK_PATH
        try:
            prepare_web_build.HTML_PATH = html_file
            prepare_web_build.PCK_PATH = pck_file
            import sys
            old_argv = sys.argv
            sys.argv = ["prepare_web_build.py", "--portal", "itch"]
            try:
                assert prepare_web_build.main() == 0
            finally:
                sys.argv = old_argv
        finally:
            prepare_web_build.HTML_PATH, prepare_web_build.PCK_PATH = orig_html, orig_pck
        out_html = html_file.read_text(encoding="utf-8")
        m = re.search(r"const GODOT_CONFIG\s*=\s*(\{.*?\});", out_html)
        assert m, "GODOT_CONFIG missing after prepare_web_build"
        cfg = json.loads(m.group(1))
        assert cfg["mainPack"] == "index.pck", f"Expected mainPack='index.pck', got {cfg['mainPack']}"
        assert cfg["fileSizes"]["index.pck"] == pck_file.stat().st_size

    print("Portal packaging checks passed for itch, crazygames, and poki.")


if __name__ == "__main__":
    main()
