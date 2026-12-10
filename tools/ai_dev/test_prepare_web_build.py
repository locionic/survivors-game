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

    print("Portal packaging checks passed for itch, crazygames, and poki.")


if __name__ == "__main__":
    main()
