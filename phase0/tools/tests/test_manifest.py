#!/usr/bin/env python3
"""Offline tests for GitHub release URL construction and public verification."""
import contextlib
import hashlib
import importlib.util
import io
import json
import ssl
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock
from urllib.request import Request

SCRIPT = Path(__file__).resolve().parents[1] / "manifest.py"
spec = importlib.util.spec_from_file_location("phase0_manifest", SCRIPT)
manifest_tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(manifest_tool)


class ManifestTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory(prefix="phase0-ci-tests-")
        cls.directory = Path(cls.temp.name)
        cls.key = cls.directory / "private.pem"
        cls.public = cls.directory / "public.pem"
        subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", str(cls.key)], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run(["openssl", "pkey", "-in", str(cls.key), "-pubout", "-out", str(cls.public)], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def setUp(self):
        self.pack = self.directory / "game.pck"
        self.pack.write_bytes(b"PCK example\x00data")
        self.urls = manifest_tool.github_release_urls("KyokoApp/GodotMe", "v3")
        self.manifest = self.directory / "version.json"
        self.signature = self.directory / "version.json.sig"
        self.manifest.write_text(json.dumps(manifest_tool.make_manifest(self.pack, 3, self.urls["pack"])))
        subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(self.key), "-out", str(self.signature), str(self.manifest)], check=True)
        self.release = {"tag_name": "v3", "draft": False, "prerelease": False,
                        "assets": [{"name": name, "state": "uploaded", "browser_download_url": self.urls["tagged"] + "/" + name}
                                   for name in ("version.json", "version.json.sig", "game.pck")]}
        self.responses = {
            self.urls["api"]: json.dumps(self.release).encode(),
            self.urls["latest"] + "/version.json": self.manifest.read_bytes(),
            self.urls["tagged"] + "/version.json": self.manifest.read_bytes(),
            self.urls["latest"] + "/version.json.sig": self.signature.read_bytes(),
            self.urls["tagged"] + "/version.json.sig": self.signature.read_bytes(),
            self.urls["pack"]: self.pack.read_bytes(),
            self.urls["latest"] + "/game.pck": self.pack.read_bytes(),
        }
        self.accessed = []

    def open_fake(self, url):
        self.accessed.append(url)
        return io.BytesIO(self.responses[url])

    def verify(self):
        with mock.patch.object(manifest_tool, "open_public", self.open_fake), contextlib.redirect_stdout(io.StringIO()):
            manifest_tool.verify_github("KyokoApp/GodotMe", "v3", self.manifest, self.signature, self.public)

    def test_create_cli_uses_tagged_url(self):
        output = subprocess.check_output(["python3", str(SCRIPT), "create-github", str(self.pack), "KyokoApp/GodotMe", "v3"])
        data = json.loads(output)
        self.assertEqual(data["version"], 3)
        self.assertEqual(data["url"], "https://github.com/KyokoApp/GodotMe/releases/download/v3/game.pck")
        self.assertEqual(data["size"], self.pack.stat().st_size)
        self.assertEqual(data["sha256"], hashlib.sha256(self.pack.read_bytes()).hexdigest())

    def test_rejects_invalid_repository_or_tag(self):
        for repository, tag in (("bad/repo/../oops", "v3"), ("owner/..", "v3"), ("owner/repo", "v1.2.3"), ("owner/repo", "v0"), ("owner/repo", "v2147483648")):
            with self.subTest(repository=repository, tag=tag), self.assertRaises(ValueError):
                manifest_tool.github_release_urls(repository, tag)

    def test_public_release_and_both_pack_urls(self):
        self.verify()
        self.assertIn(self.urls["pack"], self.accessed)
        self.assertIn(self.urls["latest"] + "/game.pck", self.accessed)

    def test_mismatch_in_either_download_fails(self):
        for url in (self.urls["pack"], self.urls["latest"] + "/game.pck"):
            with self.subTest(url=url):
                original = self.responses[url]
                for bad in (b"short", bytes([original[0] ^ 1]) + original[1:]):
                    self.responses[url] = bad
                    with self.assertRaises(ValueError):
                        self.verify()
                self.responses[url] = original

    def test_latest_must_be_same_final_release(self):
        for changed in ({"tag_name": "v2"}, {"draft": True}, {"prerelease": True}, {"assets": []}):
            with self.subTest(changed=changed):
                self.responses[self.urls["api"]] = json.dumps(self.release | changed).encode()
                with self.assertRaises(ValueError):
                    self.verify()

    def test_manifest_and_signature_must_match(self):
        for suffix in ("/version.json", "/version.json.sig"):
            url = self.urls["latest"] + suffix
            original = self.responses[url]
            self.responses[url] += b"tampered"
            with self.assertRaises(ValueError):
                self.verify()
            self.responses[url] = original

    def test_invalid_signature_fails(self):
        original = self.signature.read_bytes()
        bad_signature = original[:-1] + bytes([original[-1] ^ 1])
        self.signature.write_bytes(bad_signature)
        self.responses[self.urls["latest"] + "/version.json.sig"] = bad_signature
        self.responses[self.urls["tagged"] + "/version.json.sig"] = bad_signature
        with self.assertRaises(subprocess.CalledProcessError):
            self.verify()

    def test_real_https_redirects_and_streaming(self):
        cert = self.directory / "localhost.crt"
        cert_key = self.directory / "localhost.key"
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
                        "-subj", "/CN=127.0.0.1", "-addext", "subjectAltName=IP:127.0.0.1",
                        "-keyout", str(cert_key), "-out", str(cert)], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        responses = {}
        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                if self.path.startswith("/latest/"):
                    self.send_response(302)
                    self.send_header("Location", self.path.replace("/latest/", "/tag/", 1))
                    self.end_headers()
                    return
                data = responses.get(self.path)
                if data is None:
                    self.send_error(404)
                    return
                self.send_response(200)
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)
            def log_message(self, *args):
                pass
        server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(cert, cert_key)
        server.socket = context.wrap_socket(server.socket, server_side=True)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            base = f"https://127.0.0.1:{server.server_port}"
            urls = {"version": 3, "pack": base + "/tag/game.pck", "tagged": base + "/tag",
                    "latest": base + "/latest", "api": base + "/api"}
            payload = manifest_tool.make_manifest(self.pack, 3, urls["pack"])
            self.manifest.write_text(json.dumps(payload))
            subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(self.key), "-out", str(self.signature), str(self.manifest)], check=True)
            release = {"tag_name": "v3", "draft": False, "prerelease": False,
                       "assets": [{"name": name, "state": "uploaded", "browser_download_url": urls["tagged"] + "/" + name}
                                  for name in ("version.json", "version.json.sig", "game.pck")]}
            responses.update({"/api": json.dumps(release).encode(), "/tag/version.json": self.manifest.read_bytes(),
                              "/tag/version.json.sig": self.signature.read_bytes(), "/tag/game.pck": self.pack.read_bytes()})
            client_context = ssl.create_default_context(cafile=str(cert))
            opener = manifest_tool.urllib.request.build_opener(manifest_tool.HTTPSOnlyRedirects(),
                                                              manifest_tool.urllib.request.HTTPSHandler(context=client_context))
            with mock.patch.object(manifest_tool, "github_release_urls", return_value=urls), \
                    mock.patch.object(manifest_tool, "PUBLIC_OPENER", opener), contextlib.redirect_stdout(io.StringIO()):
                manifest_tool.verify_github("KyokoApp/GodotMe", "v3", self.manifest, self.signature, self.public)
        finally:
            server.shutdown()
            server.server_close()

    def test_redirects_only_https_and_max_five(self):
        handler = manifest_tool.HTTPSOnlyRedirects()
        req = Request("https://example.org/path")
        with self.assertRaises(ValueError):
            handler.redirect_request(req, None, 302, "Found", {}, "http://example.org/downgrade")
        for index in range(5):
            req = handler.redirect_request(req, None, 302, "Found", {}, f"https://example.org/{index}")
        with self.assertRaises(ValueError):
            handler.redirect_request(req, None, 302, "Found", {}, "https://example.org/sixth")


if __name__ == "__main__":
    unittest.main()
