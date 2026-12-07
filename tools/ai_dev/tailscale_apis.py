#!/usr/bin/env python3
"""Shared offline-dev client for private Tailscale AI services.

Never import or call this from exported builds. Reads TAILSCALE_AI_HOST and
FLOW_MUSIC_TOKEN from environment variables (or untracked .env.local).
"""

from __future__ import annotations

import base64
import http.client
import json
import mimetypes
import os
import socket
import struct
import threading
import time
import uuid
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple
from urllib.parse import urlparse

REPO_ROOT = Path(__file__).resolve().parents[2]
_LAST_IMAGE_CALL_TS: float = 0.0
_IMAGE_COOLDOWN_SEC: float = 15.0
_NEON_LOCK = threading.Lock()
_SOFT_REFUSAL_PHRASES = (
    "having a hard time fulfilling",
    "can i try something else",
    "can i help you with something else",
    "encountering an error",
    "encountered an error",
    "sorry, something went wrong",
)


def load_env_local() -> None:
    """Load untracked .env.local from repo root into os.environ if present."""
    env_path = REPO_ROOT / ".env.local"
    if not env_path.is_file():
        return
    for raw_line in env_path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        key = key.strip()
        if key.startswith("export "):
            key = key[7:].strip()
        val = val.strip().strip('"').strip("'")
        if key and key not in os.environ:
            os.environ[key] = val


load_env_local()


def get_ai_host() -> str:
    load_env_local()
    host = os.environ.get("TAILSCALE_AI_HOST", "").strip()
    if not host:
        raise RuntimeError(
            "TAILSCALE_AI_HOST is not set. Set it in your environment or untracked .env.local."
        )
    return host


def get_music_token() -> str:
    load_env_local()
    return os.environ.get("FLOW_MUSIC_TOKEN", "").strip()


def has_socks5_proxy(proxy_host: str = "127.0.0.1", proxy_port: int = 1055) -> bool:
    try:
        with socket.create_connection((proxy_host, proxy_port), timeout=0.35):
            return True
    except OSError:
        return False


def _open_socks5_socket(
    target_host: str,
    target_port: int,
    proxy_host: str = "127.0.0.1",
    proxy_port: int = 1055,
    timeout: float = 120.0,
) -> socket.socket:
    sock = socket.create_connection((proxy_host, proxy_port), timeout=timeout)
    sock.settimeout(timeout)
    # Greeting: version 5, 1 auth method (0x00 no auth)
    sock.sendall(b"\x05\x01\x00")
    resp = sock.recv(2)
    if len(resp) != 2 or resp[0] != 0x05 or resp[1] != 0x00:
        sock.close()
        raise ConnectionError(f"SOCKS5 handshake failed: {resp!r}")

    host_bytes = target_host.encode("utf-8")
    req = (
        b"\x05\x01\x00\x03"
        + bytes([len(host_bytes)])
        + host_bytes
        + struct.pack("!H", target_port)
    )
    sock.sendall(req)
    reply = sock.recv(4)
    if len(reply) < 4 or reply[1] != 0x00:
        sock.close()
        raise ConnectionError(f"SOCKS5 connect to {target_host}:{target_port} failed: {reply!r}")
    atyp = reply[3]
    if atyp == 1:
        sock.recv(4)
    elif atyp == 3:
        ln = sock.recv(1)[0]
        sock.recv(ln)
    elif atyp == 4:
        sock.recv(16)
    sock.recv(2)
    return sock


class _SocksHTTPConnection(http.client.HTTPConnection):
    def __init__(self, host: str, port: int, timeout: float = 120.0) -> None:
        super().__init__(host, port=port, timeout=timeout)

    def connect(self) -> None:
        if has_socks5_proxy():
            self.sock = _open_socks5_socket(self.host, self.port, timeout=self.timeout or 120.0)
        else:
            super().connect()


class _SocksHTTPSConnection(http.client.HTTPSConnection):
    def __init__(self, host: str, port: int, timeout: float = 120.0) -> None:
        super().__init__(host, port=port, timeout=timeout)

    def connect(self) -> None:
        if has_socks5_proxy():
            raw_sock = _open_socks5_socket(self.host, self.port, timeout=self.timeout or 120.0)
            self.sock = self._context.wrap_socket(raw_sock, server_hostname=self.host)
        else:
            super().connect()


def _http_request(
    port: int,
    path: str,
    method: str = "GET",
    payload: Optional[Dict[str, Any]] = None,
    headers: Optional[Dict[str, str]] = None,
    timeout: float = 120.0,
    host: Optional[str] = None,
    use_https: bool = False,
    raw_body: Optional[bytes] = None,
) -> tuple[int, bytes, Dict[str, str]]:
    target_host = host or get_ai_host()
    req_headers = dict(headers or {})
    body: Optional[bytes] = raw_body
    if body is None and payload is not None:
        body = json.dumps(payload).encode("utf-8")
        req_headers.setdefault("Content-Type", "application/json")
    conn = (
        _SocksHTTPSConnection(target_host, port, timeout=timeout)
        if use_https
        else _SocksHTTPConnection(target_host, port, timeout=timeout)
    )
    try:
        conn.request(method, path, body=body, headers=req_headers)
        resp = conn.getresponse()
        data = resp.read()
        resp_headers = {k.lower(): v for k, v in resp.getheaders()}
        return resp.status, data, resp_headers
    finally:
        conn.close()


def _download_url(url: str, timeout: float = 120.0) -> bytes:
    parsed = urlparse(url)
    host = parsed.hostname or get_ai_host()
    use_https = parsed.scheme == "https"
    port = parsed.port or (443 if use_https else 80)
    path = parsed.path or "/"
    if parsed.query:
        path = f"{path}?{parsed.query}"
    status, data, _ = _http_request(
        port, path, method="GET", timeout=timeout, host=host, use_https=use_https
    )
    if status >= 400:
        raise RuntimeError(f"Download failed ({status}) for {url}")
    return data


def check_health(timeout: float = 6.0) -> Dict[str, Any]:
    """Check :8080/health, :8000/v1/models, and :8001/v1/models."""
    host = get_ai_host()
    music_tok = get_music_token()
    results: Dict[str, Any] = {
        "host": host,
        "socks5_proxy": has_socks5_proxy(),
        "services": {},
    }
    checks = [
        ("flow_agent", 8080, "/health", {}),
        (
            "flow_music",
            8000,
            "/v1/models",
            {"Authorization": f"Bearer {music_tok}"} if music_tok else {},
        ),
        ("free_gemini", 8001, "/v1/models", {"X-Stateless": "true"}),
    ]
    for name, port, path, hdrs in checks:
        try:
            status, data, _ = _http_request(port, path, headers=hdrs, timeout=timeout, host=host)
            results["services"][name] = {
                "ok": 200 <= status < 300,
                "status": status,
                "preview": data[:180].decode("utf-8", errors="replace"),
            }
        except Exception as exc:
            results["services"][name] = {"ok": False, "error": str(exc)}
    return results


def generate_image(
    prompt: str,
    out_path: str | Path,
    aspect: str = "landscape",
    model: str = "NARWHAL",
    ref_path: Optional[str | Path] = None,
    timeout: float = 180.0,
) -> Path:
    """Generate an image via Flow-Agent (:8080) with 12s rate-limit cooldown."""
    global _LAST_IMAGE_CALL_TS
    now = time.monotonic()
    wait = _IMAGE_COOLDOWN_SEC - (now - _LAST_IMAGE_CALL_TS)
    if wait > 0:
        time.sleep(wait)

    out_file = Path(out_path)
    out_file.parent.mkdir(parents=True, exist_ok=True)
    payload: Dict[str, Any] = {"prompt": prompt, "aspect": aspect, "count": 1, "model": model}
    if ref_path is not None and Path(ref_path).is_file():
        b64_ref = base64.b64encode(Path(ref_path).read_bytes()).decode("ascii")
        payload["ref"] = [f"data:image/png;base64,{b64_ref}"]
    status, data, resp_headers = _http_request(
        8080, "/generate/image?download=true", method="POST", payload=payload, timeout=timeout
    )
    _LAST_IMAGE_CALL_TS = time.monotonic()
    if status >= 400:
        raise RuntimeError(f"Flow-Agent image generation failed ({status}): {data.decode('utf-8', errors='replace')}")

    ctype = resp_headers.get("content-type", "")
    if ctype.startswith("image/") or data[:4] in (b"\x89PNG", b"\xff\xd8\xff\xe0", b"\xff\xd8\xff\xe1", b"RIFF"):
        out_file.write_bytes(data)
        return out_file

    obj = json.loads(data.decode("utf-8"))
    item = (obj.get("data") or obj.get("images") or [obj])[0] if isinstance(obj, dict) else {}
    img_bytes: Optional[bytes] = None
    if isinstance(item, dict) and item.get("b64_json"):
        img_bytes = base64.b64decode(item["b64_json"])
    elif isinstance(item, dict) and (item.get("url") or item.get("download_url")):
        dl = str(item.get("url") or item.get("download_url"))
        if dl.startswith("/"):
            st2, img_bytes, _ = _http_request(8080, dl, method="GET", timeout=timeout)
            if st2 >= 400:
                raise RuntimeError(f"Image download failed ({st2}): {dl}")
        else:
            img_bytes = _download_url(dl, timeout=timeout)
    elif isinstance(item, dict) and item.get("filename"):
        st2, img_bytes, _ = _http_request(8080, f"/download/{item['filename']}", method="GET", timeout=timeout)
        if st2 >= 400:
            raise RuntimeError(f"Image download failed ({st2}): {item['filename']}")
    elif isinstance(obj, dict) and obj.get("image_base64"):
        img_bytes = base64.b64decode(obj["image_base64"])
    if not img_bytes:
        raise RuntimeError(f"Unexpected image response schema: {obj}")
    out_file.write_bytes(img_bytes)
    return out_file


def upload_image(path: str | Path, timeout: float = 60.0) -> str:
    """Upload a local image file to Flow-Agent (/upload/image) and return its media_id."""
    import http.client
    import uuid

    p = Path(path)
    img_bytes = p.read_bytes()
    boundary = "----Boundary" + uuid.uuid4().hex
    mime = mimetypes.guess_type(str(p))[0] or "image/png"
    body = (
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="file"; filename="{p.name}"\r\n'
        f"Content-Type: {mime}\r\n\r\n"
    ).encode() + img_bytes + f"\r\n--{boundary}--\r\n".encode()

    host = get_ai_host()
    conn = (
        _SocksHTTPConnection(host, 8080, timeout=timeout)
        if has_socks5_proxy()
        else http.client.HTTPConnection(host, 8080, timeout=timeout)
    )
    conn.request("POST", "/upload/image", body=body, headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
    resp = conn.getresponse()
    raw = resp.read()
    conn.close()
    if resp.status >= 400:
        raise RuntimeError(f"Flow-Agent upload_image failed ({resp.status}): {raw.decode('utf-8', errors='replace')}")
    obj = json.loads(raw.decode("utf-8"))
    media_id = obj.get("media_id")
    if not media_id:
        raise RuntimeError(f"Unexpected upload_image response: {obj}")
    return str(media_id)


def generate_video(
    prompt: str,
    out_path: str | Path,
    aspect: str = "landscape",
    duration: int = 8,
    start_path: Optional[str | Path] = None,
    end_path: Optional[str | Path] = None,
    ref_path: Optional[str | Path] = None,
    timeout: float = 360.0,
) -> Path:
    """Generate a short video clip via Flow-Agent (:8080/generate/video)."""
    out_file = Path(out_path)
    out_file.parent.mkdir(parents=True, exist_ok=True)
    payload: Dict[str, Any] = {
        "prompt": prompt,
        "aspect": aspect,
        "duration": duration,
        "count": 1,
    }

    def _media_id(p: Optional[str | Path]) -> Optional[str]:
        if p is None:
            return None
        ps = str(p)
        if Path(ps).is_file():
            raw = Path(ps).read_bytes()
            mime = mimetypes.guess_type(ps)[0] or "image/png"
            b64 = base64.b64encode(raw).decode("ascii")
            return f"data:{mime};base64,{b64}"
        return ps

    if s := _media_id(start_path):
        payload["start"] = s
    if e := _media_id(end_path):
        payload["end"] = e
    if r := _media_id(ref_path):
        payload["ref"] = [r]

    status, data, resp_headers = _http_request(
        8080, "/generate/video?download=true", method="POST", payload=payload, timeout=timeout
    )
    if status >= 400:
        raise RuntimeError(f"Flow-Agent video generation failed ({status}): {data.decode('utf-8', errors='replace')}")

    ctype = resp_headers.get("content-type", "")
    if ctype.startswith("video/") or data[4:8] == b"ftyp":
        out_file.write_bytes(data)
        return out_file

    obj = json.loads(data.decode("utf-8"))
    item = (obj.get("data") or obj.get("videos") or [obj])[0] if isinstance(obj, dict) else {}
    vid_bytes: Optional[bytes] = None
    if isinstance(item, dict) and (item.get("url") or item.get("download_url")):
        dl = str(item.get("url") or item.get("download_url"))
        if dl.startswith("/"):
            st2, vid_bytes, _ = _http_request(8080, dl, method="GET", timeout=timeout)
            if st2 >= 400:
                raise RuntimeError(f"Video download failed ({st2}): {dl}")
        else:
            vid_bytes = _download_url(dl, timeout=timeout)
    elif isinstance(item, dict) and item.get("filename"):
        st2, vid_bytes, _ = _http_request(8080, f"/download/{item['filename']}", method="GET", timeout=timeout)
        if st2 >= 400:
            raise RuntimeError(f"Video download failed ({st2}): {item['filename']}")
    if not vid_bytes:
        raise RuntimeError(f"Unexpected video response schema: {obj}")
    out_file.write_bytes(vid_bytes)
    return out_file


def generate_music(
    mood_prompt: str,
    out_path_stem: str | Path,
    model: str = "lyria",
    timeout: float = 240.0,
) -> Path:
    """Generate music via FlowMusic2API (:8000), preferring .wav download."""
    stem = Path(out_path_stem)
    stem.parent.mkdir(parents=True, exist_ok=True)
    token = get_music_token()
    headers = {"Authorization": f"Bearer {token}"} if token else {}
    payload = {"model": model, "prompt": mood_prompt, "format": "wav"}
    status, data, resp_headers = _http_request(
        8000, "/v1/audio/generations", method="POST", payload=payload, headers=headers, timeout=timeout
    )
    if status >= 400:
        raise RuntimeError(f"FlowMusic2API failed ({status}): {data.decode('utf-8', errors='replace')}")

    ctype = resp_headers.get("content-type", "")
    if ctype.startswith("audio/") or data[:4] == b"RIFF":
        ext = ".wav" if (data[:4] == b"RIFF" or "wav" in ctype) else ".mp3"
        out = stem.with_suffix(ext)
        out.write_bytes(data)
        return out

    obj = json.loads(data.decode("utf-8"))
    item = (obj.get("data") or [obj])[0] if isinstance(obj, dict) else {}
    dl_url = item.get("wav_url") or item.get("url") or obj.get("wav_url") or obj.get("url")
    if item.get("b64_json"):
        out = stem.with_suffix(".wav")
        out.write_bytes(base64.b64decode(item["b64_json"]))
        return out
    if dl_url:
        audio_bytes = _download_url(str(dl_url), timeout=timeout)
        ext = ".wav" if (".wav" in str(dl_url).lower() or audio_bytes[:4] == b"RIFF") else ".mp3"
        out = stem.with_suffix(ext)
        out.write_bytes(audio_bytes)
        return out
    raise RuntimeError(f"Unexpected music response: {obj}")


def _encode_media_part(media_path: str | Path) -> Dict[str, Any]:
    path = Path(media_path)
    raw = path.read_bytes()
    b64 = base64.b64encode(raw).decode("ascii")
    mime, _ = mimetypes.guess_type(str(path))
    if not mime:
        mime = "video/mp4" if path.suffix.lower() == ".mp4" else "image/png"
    data_uri = f"data:{mime};base64,{b64}"
    if mime.startswith("video/"):
        return {"type": "video_url", "video_url": {"url": data_uri}}
    return {"type": "image_url", "image_url": {"url": data_uri}}


def gemini_chat(
    prompt: str,
    media_path: Optional[str | Path | List[str | Path]] = None,
    system: str = "",
    model: str = "gemini-4-neon-low",
    reasoning_effort: Optional[str] = None,
    timeout: float = 45.0,
) -> str:
    """Call Free-Gemini-API (:8001) statelessly with automatic fallback models."""
    content: List[Dict[str, Any]] = [{"type": "text", "text": prompt}]
    if media_path is not None:
        paths = media_path if isinstance(media_path, list) else [media_path]
        for mp in paths:
            if mp is not None and Path(mp).is_file():
                content.append(_encode_media_part(mp))

    messages: List[Dict[str, Any]] = []
    if system:
        messages.append({"role": "system", "content": system})
    messages.append({"role": "user", "content": content})

    candidates: List[str] = []
    for m in (model, "gemini-4-neon-low", "gemini-4-hydrogen", "gemini-2.5-flash", "gemini-3.5-flash-lite"):
        if m and m not in candidates:
            candidates.append(m)

    last_err: Optional[Exception] = None
    for idx, candidate_model in enumerate(candidates):
        payload: Dict[str, Any] = {
            "model": candidate_model,
            "messages": messages,
            "temperature": 0.2,
        }
        if reasoning_effort:
            payload["reasoning_effort"] = reasoning_effort
        try:
            if "neon" in candidate_model.lower():
                with _NEON_LOCK:
                    status, data, _ = _http_request(
                        8001,
                        "/v1/chat/completions",
                        method="POST",
                        payload=payload,
                        headers={"X-Stateless": "true"},
                        timeout=timeout,
                    )
            else:
                status, data, _ = _http_request(
                    8001,
                    "/v1/chat/completions",
                    method="POST",
                    payload=payload,
                    headers={"X-Stateless": "true"},
                    timeout=timeout,
                )
            if status >= 400:
                last_err = RuntimeError(
                    f"{candidate_model} returned {status}: {data.decode('utf-8', errors='replace')}"
                )
                continue
            obj = json.loads(data.decode("utf-8"))
            choices = obj.get("choices") or []
            if choices:
                txt = str(choices[0].get("message", {}).get("content", "")).strip()
                low = txt.lower()
                if any(phrase in low for phrase in _SOFT_REFUSAL_PHRASES):
                    last_err = RuntimeError(f"{candidate_model} soft refusal/error: {txt[:120]}")
                    if idx + 1 < len(candidates):
                        time.sleep(1.5)
                    continue
                return txt
            last_err = RuntimeError(f"Empty choices from {candidate_model}: {obj}")
        except Exception as exc:
            last_err = exc
    raise RuntimeError(f"All Gemini models failed ({candidates}): {last_err}")


def _encode_multipart_form(
    fields: Dict[str, str],
    file_field: Optional[Tuple[str, Path]] = None,
) -> Tuple[bytes, str]:
    boundary = f"----AntigravityBoundary{uuid.uuid4().hex}"
    chunks: List[bytes] = []
    for key, val in fields.items():
        chunks.append(f"--{boundary}\r\n".encode("utf-8"))
        chunks.append(f'Content-Disposition: form-data; name="{key}"\r\n\r\n'.encode("utf-8"))
        chunks.append(f"{val}\r\n".encode("utf-8"))
    if file_field is not None:
        field_name, file_path = file_field
        mime = mimetypes.guess_type(str(file_path))[0] or "application/octet-stream"
        chunks.append(f"--{boundary}\r\n".encode("utf-8"))
        chunks.append(
            f'Content-Disposition: form-data; name="{field_name}"; filename="{file_path.name}"\r\n'.encode("utf-8")
        )
        chunks.append(f"Content-Type: {mime}\r\n\r\n".encode("utf-8"))
        chunks.append(file_path.read_bytes())
        chunks.append(b"\r\n")
    chunks.append(f"--{boundary}--\r\n".encode("utf-8"))
    return b"".join(chunks), f"multipart/form-data; boundary={boundary}"


def gemini_generate_image(
    prompt: str,
    out_path: str | Path,
    ref_path: Optional[str | Path] = None,
    model: str = "gemini-4-neon-low",
    timeout: float = 150.0,
) -> Path:
    """Generate an image via Free-Gemini-API (:8001) multipart POST /chat."""
    fields = {
        "prompt": prompt,
        "model": model,
        "new_chat": "true",
        "stateless": "true",
    }
    file_arg: Optional[Tuple[str, Path]] = None
    if ref_path is not None and Path(ref_path).is_file():
        file_arg = ("image", Path(ref_path))

    body, content_type = _encode_multipart_form(fields, file_field=file_arg)
    headers = {"Content-Type": content_type, "X-Stateless": "true"}

    if "neon" in model.lower():
        with _NEON_LOCK:
            status, data, _ = _http_request(
                8001, "/chat", method="POST", headers=headers, timeout=timeout, raw_body=body
            )
    else:
        status, data, _ = _http_request(
            8001, "/chat", method="POST", headers=headers, timeout=timeout, raw_body=body
        )

    if status >= 400:
        raise RuntimeError(f"Gemini /chat image failed ({status}): {data.decode('utf-8', errors='replace')}")

    obj = json.loads(data.decode("utf-8"))
    resp_text = str(obj.get("response") or obj.get("text") or obj.get("content") or "").strip()
    if resp_text and any(phrase in resp_text.lower() for phrase in _SOFT_REFUSAL_PHRASES):
        raise RuntimeError(f"Gemini /chat soft refusal: {resp_text[:160]}")

    images = obj.get("images") or []
    if not images:
        raise RuntimeError(f"Gemini /chat returned no images: {obj}")

    first = images[0]
    img_url = str(first.get("url") or first.get("path") or "") if isinstance(first, dict) else str(first)
    if not img_url:
        raise RuntimeError(f"Gemini /chat returned empty image entry: {first}")

    if img_url.startswith("http://") or img_url.startswith("https://"):
        img_bytes = _download_url(img_url, timeout=timeout)
    else:
        rel_path = img_url if img_url.startswith("/") else (f"/{img_url}" if "/" in img_url else f"/output/{img_url}")
        st2, img_bytes, _ = _http_request(8001, rel_path, method="GET", timeout=timeout)
        if st2 >= 400:
            raise RuntimeError(f"Gemini image download failed ({st2}): {rel_path}")

    out_file = Path(out_path)
    out_file.parent.mkdir(parents=True, exist_ok=True)
    out_file.write_bytes(img_bytes)
    return out_file


if __name__ == "__main__":
    print(json.dumps(check_health(), indent=2))
