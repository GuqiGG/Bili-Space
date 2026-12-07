"""Run with the compiled tests/update38-native.cpp executable as the sole argument."""

import hashlib
import json
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path


PAYLOAD = b"MZ" + bytes(range(256)) * 1536
SIZE = len(PAYLOAD)
PREFIX = 128 * 1024
VERSION = "99.1.0"
PACKAGE = f"Bili-Space-{VERSION}-Setup.exe"
URL = f"https://github.com/GuqiGG/Bili-Space/releases/download/v{VERSION}/{PACKAGE}"
DIGEST = hashlib.sha256(PAYLOAD).hexdigest()
IDENTITY = dict(version=VERSION, url=URL, sha256=DIGEST, size=SIZE)
MANIFEST = dict(
    schema=1, appId="bili-space", platform="windows-x64", version=VERSION,
    minimumSupportedVersion="0.1.0", force=False, size=100, sha256="a" * 64,
    downloadUrl=f"https://bili.gvqi.top/releases/Bili-Space-{VERSION}-win64.zip",
    setupUrl=URL, setupSha256=DIGEST, setupSize=SIZE, changelog=["fixture"],
)


class Fixture(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def respond(self, status, body=b"", headers=None, length=None):
        self.send_response(status)
        if length is not None:
            self.send_header("Content-Length", str(length))
        for key, value in (headers or {}).items():
            self.send_header(key, value)
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_GET(self):
        server = self.server
        if self.path.endswith("windows-x64.json"):
            manifest = dict(MANIFEST)
            if server.mode == "hash":
                manifest.update(force=True, setupSha256="0" * 64)
            body = json.dumps(manifest).encode()
            self.respond(200, body, length=len(body))
            return
        if self.path.startswith("/GuqiGG/") and server.mode == "redirect":
            self.respond(302, headers={"Location": "https://release-assets.githubusercontent.com/package?fixture=1"})
            return
        request_range = self.headers.get("Range")
        server.requests.append(request_range)
        if server.mode == "permanent":
            self.respond(404)
        elif server.mode == "untrusted":
            self.respond(302, headers={"Location": "https://invalid.example/package"})
        elif server.mode == "transient" and len(server.requests) <= 2:
            self.respond(503 if len(server.requests) == 1 else 429)
        elif server.mode == "offline" and len(server.requests) > 1:
            self.respond(503)
        elif server.mode in ("drop", "offline") and len(server.requests) == 1:
            self.respond(200, PAYLOAD[:PREFIX], length=SIZE)
        elif server.mode == "short" and len(server.requests) == 1:
            self.respond(200, PAYLOAD[:PREFIX])
        elif server.mode == "oversize":
            self.respond(200, PAYLOAD + b"!")
        elif request_range and server.mode == "unsatisfiable":
            self.respond(416, headers={"Content-Range": f"bytes */{SIZE}"})
        elif request_range and server.mode != "ignore":
            offset = int(request_range.removeprefix("bytes=").removesuffix("-"))
            first = offset - 1 if server.mode == "range" else offset
            total = SIZE + 1 if server.mode == "total" else SIZE
            body = PAYLOAD[offset:]
            self.respond(206, body, {"Content-Range": f"bytes {first}-{SIZE - 1}/{total}"}, len(body))
        else:
            self.respond(200, PAYLOAD, length=SIZE)


def main(executable):
    with ThreadingHTTPServer(("127.0.0.1", 0), Fixture) as server, tempfile.TemporaryDirectory() as tmp:
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        root = Path(tmp)

        def artifacts(profile):
            target = profile / "updates" / PACKAGE
            return target, Path(f"{target}.part"), Path(f"{target}.part.resume.json")

        def seed(profile, data, identity=IDENTITY):
            target, part, checkpoint = artifacts(profile)
            target.parent.mkdir(parents=True)
            part.write_bytes(data)
            if identity is not None:
                checkpoint.write_text(json.dumps(identity), encoding="utf-8")

        def run(profile, mode, requests, ready=True, retained=False):
            server.mode, server.requests = mode, []
            result = subprocess.run(
                [str(executable), str(server.server_port), str(profile), "download"],
                capture_output=True, encoding="utf-8", timeout=35, check=True,
                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            )
            state = json.loads(result.stdout)
            target, part, checkpoint = artifacts(profile)
            assert state["readyFile"] == ready and target.exists() == ready, (mode, state)
            assert state["download"].get("ready") == ready, (mode, state)
            if mode == "hash":
                assert state["download"]["required"] and state["download"]["status"] == "required", state
            assert server.requests == requests, (mode, server.requests, requests)
            assert part.exists() == retained, (mode, state)
            if ready:
                assert target.read_bytes() == PAYLOAD and not checkpoint.exists(), mode
            elif retained:
                assert part.read_bytes() == PAYLOAD[:PREFIX], (mode, part.stat().st_size)
                assert json.loads(checkpoint.read_text(encoding="utf-8")) == IDENTITY, mode
            print(f"{profile.name}/{mode} PASS", flush=True)

        ranged = f"bytes={PREFIX}-"
        try:
            run(root / "http-retry", "transient", [None, None, None])
            run(root / "connection-drop", "drop", [None, ranged])
            run(root / "short-body", "short", [None, ranged])
            profile = root / "restart"
            run(profile, "offline", [None, ranged, ranged, ranged], ready=False, retained=True)
            run(profile, "redirect", [ranged])
            for mode in ("ignore", "range", "total", "unsatisfiable"):
                profile = root / mode
                seed(profile, PAYLOAD[:PREFIX])
                run(profile, mode, [ranged] if mode == "ignore" else [ranged, None])
            profile = root / "corrupt-prefix"
            seed(profile, b"x" * PREFIX)
            run(profile, "resume", [ranged, None])
            profile = root / "manifest-changed"
            seed(profile, b"x" * PREFIX, dict(IDENTITY, sha256="0" * 64))
            run(profile, "resume", [None])
            profile = root / "legacy-partial"
            seed(profile, b"x" * PREFIX, None)
            run(profile, "resume", [None])
            profile = root / "complete-checkpoint"
            seed(profile, PAYLOAD)
            run(profile, "resume", [])
            run(root / "bad-hash", "hash", [None], ready=False)
            run(root / "oversize", "oversize", [None], ready=False)
            run(root / "http-permanent", "permanent", [None], ready=False)
            run(root / "untrusted-redirect", "untrusted", [None], ready=False)
        finally:
            server.shutdown()
            worker.join()


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve(strict=True))
