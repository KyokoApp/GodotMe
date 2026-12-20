#!/usr/bin/env python3
"""Uji redirect HTTPS menggunakan CA sementara dan server lokal; tidak mengubah trust produksi."""
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import ssl
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT", "godot")
PACK = b"test pack payload"


def run() -> None:
    with tempfile.TemporaryDirectory(prefix="phase0-redirect-") as temporary:
        work = Path(temporary)
        host = work / "host"
        host.mkdir()
        shutil.copytree(ROOT / "launcher", host / "launcher")
        shutil.copytree(ROOT / "tests", host / "tests")
        shutil.copytree(ROOT / "assets", host / "assets")
        (host / ".godot").mkdir()
        (host / ".godot/global_script_class_cache.cfg").write_text("list=Array[Dictionary]([])\n")
        subprocess.run([
            "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
            "-subj", "/CN=127.0.0.1", "-addext", "subjectAltName=IP:127.0.0.1",
            "-keyout", str(work / "tls.key"), "-out", str(host / "ca.crt")
        ], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048",
                        "-out", str(work / "sign.key")], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        public = subprocess.check_output(["openssl", "pkey", "-in", str(work / "sign.key"), "-pubout"]).decode()
        launcher_script = host / "launcher/launcher.gd"
        source, count = re.subn(r'(?s)(const PUBLIC_KEY_PEM := """).*?(""")', lambda match: match.group(1) + public + match.group(2), launcher_script.read_text(), count=1)
        if count != 1:
            raise RuntimeError("Public key launcher tidak ditemukan")
        launcher_script.write_text(source)
        (host / "project.godot").write_text('''config_version=5
[application]
config/name="Phase0-Redirect-Test"
run/main_scene="res://tests/redirect_test.tscn"
[autoload]
BootGuard="*res://launcher/boot_guard.gd"
[network]
tls/certificate_bundle_override="res://ca.crt"
''')

        subprocess.run([GODOT, "--headless", "--path", str(host), "--import"], check=True, stdout=subprocess.DEVNULL, timeout=120)

        class PlainHandler(BaseHTTPRequestHandler):
            hits = 0
            def do_GET(self):
                type(self).hits += 1
                self.send_response(200)
                self.end_headers()
                self.wfile.write(b"insecure")
            def log_message(self, *args):
                pass

        plain = ThreadingHTTPServer(("127.0.0.1", 0), PlainHandler)
        plain.daemon_threads = True
        manifest = json.dumps({"version": 2, "url": "https://127.0.0.1/game.pck", "size": len(PACK), "sha256": hashlib.sha256(PACK).hexdigest()}).encode()
        (work / "manifest.json").write_bytes(manifest)
        subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(work / "sign.key"), "-out", str(work / "signature"), str(work / "manifest.json")], check=True)
        bodies = {"version.json": manifest, "version.json.sig": (work / "signature").read_bytes(), "game.pck": PACK}

        class HTTPSHandler(BaseHTTPRequestHandler):
            def do_GET(self):
                if self.path == "/downgrade":
                    self.send_response(302)
                    self.send_header("Location", f"http://127.0.0.1:{plain.server_port}/trap")
                    self.end_headers()
                    return
                status = re.fullmatch(r"/status/(301|302|303|307|308)", self.path)
                if status:
                    self.send_response(int(status.group(1)))
                    self.send_header("Location", f"https://127.0.0.1:{self.server.server_port}/r/0/version.json")
                    self.end_headers()
                    return
                if self.path == "/missing-location":
                    self.send_response(302)
                    self.end_headers()
                    return
                match = re.fullmatch(r"/r/(\d+)/(version\.json(?:\.sig)?|game\.pck)", self.path)
                if not match:
                    self.send_error(404)
                    return
                count, name = int(match.group(1)), match.group(2)
                if count:
                    self.send_response(302)
                    self.send_header("Location", f"/r/{count - 1}/{name}")
                    self.end_headers()
                    return
                body = bodies[name]
                self.send_response(200)
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
            def log_message(self, *args):
                pass

        secure = ThreadingHTTPServer(("127.0.0.1", 0), HTTPSHandler)
        secure.daemon_threads = True
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(host / "ca.crt", work / "tls.key")
        secure.socket = context.wrap_socket(secure.socket, server_side=True)
        for server in (plain, secure):
            threading.Thread(target=server.serve_forever, daemon=True).start()
        env = os.environ.copy()
        env.update({"HOME": str(work), "XDG_DATA_HOME": str(work / "data"), "XDG_CONFIG_HOME": str(work / "config")})
        try:
            subprocess.run([GODOT, "--headless", "--path", str(host), "--", f"https://127.0.0.1:{secure.server_port}"], check=True, env=env, timeout=90)
            if PlainHandler.hits:
                raise RuntimeError("Launcher menghubungi server HTTP yang dilarang")
        finally:
            secure.shutdown()
            plain.shutdown()
            secure.server_close()
            plain.server_close()


if __name__ == "__main__":
    try:
        run()
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        print("GAGAL:", error, file=sys.stderr)
        sys.exit(1)
