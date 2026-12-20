#!/usr/bin/env python3
"""Create, sign and verify RSA-signed game manifests using OpenSSL."""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from pathlib import Path
from urllib.parse import urljoin, urlsplit

REPO = Path(__file__).resolve().parents[1]
MAX_SIZE = 2147483647


def outside_repo(path: Path) -> Path:
    path = path.expanduser().resolve()
    if path.is_relative_to(REPO):
        raise ValueError("private key harus berada di luar repositori")
    return path


def github_release_urls(repository: str, tag: str) -> dict:
    # Data dipakai sebagai komponen URL, bukan sebagai URL atau argumen shell bebas.
    if not re.fullmatch(r"[A-Za-z0-9](?:[A-Za-z0-9-]{0,38})/[A-Za-z0-9_.-]+", repository):
        raise ValueError("repository harus berupa OWNER/REPO yang valid")
    if repository.split("/", 1)[1] in (".", ".."):
        raise ValueError("nama repository tidak valid")
    if not re.fullmatch(r"v[1-9][0-9]{0,9}", tag) or int(tag[1:]) > MAX_SIZE:
        raise ValueError("tag harus v diikuti integer positif dalam batas launcher")
    release = f"https://github.com/{repository}/releases"
    return {"version": int(tag[1:]), "pack": f"{release}/download/{tag}/game.pck",
            "tagged": f"{release}/download/{tag}", "latest": f"{release}/latest/download",
            "api": f"https://api.github.com/repos/{repository}/releases/latest"}


def make_manifest(pack: Path, version: int, url: str) -> dict:
    u = urlsplit(url)
    size = pack.stat().st_size
    if not 1 <= version <= MAX_SIZE or u.scheme != "https" or not u.hostname:
        raise ValueError("version harus dalam batas launcher dan URL harus HTTPS")
    if not 1 <= size <= MAX_SIZE:
        raise ValueError("ukuran PCK di luar batas launcher")
    digest = hashlib.sha256()
    with pack.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return {"version": version, "url": url, "size": size, "sha256": digest.hexdigest()}


class HTTPSOnlyRedirects(urllib.request.HTTPRedirectHandler):
    """Seperti launcher: maksimal lima redirect dan tidak pernah downgrade ke HTTP."""
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        destination = urljoin(req.full_url, newurl)
        parts = urlsplit(destination)
        if parts.scheme != "https" or not parts.hostname or parts.username or parts.password:
            raise ValueError("redirect ke URL non-HTTPS atau tidak aman ditolak")
        count = getattr(req, "phase0_redirect_count", 0) + 1
        if count > 5:
            raise ValueError("jumlah redirect melebihi batas launcher")
        redirected = super().redirect_request(req, fp, code, msg, headers, destination)
        if redirected is not None:
            redirected.phase0_redirect_count = count
        return redirected


PUBLIC_OPENER = urllib.request.build_opener(HTTPSOnlyRedirects())


def open_public(url: str):
    parts = urlsplit(url)
    if parts.scheme != "https" or not parts.hostname or parts.username or parts.password:
        raise ValueError("URL publik harus HTTPS tanpa kredensial")
    request = urllib.request.Request(url, headers={"User-Agent": "phase0-release-verifier",
                                                   "Accept-Encoding": "identity",
                                                   "Cache-Control": "no-cache"})
    return PUBLIC_OPENER.open(request, timeout=60)


def read_public(url: str, limit: int) -> bytes:
    with open_public(url) as response:
        content = response.read(limit + 1)
    if len(content) > limit:
        raise ValueError("ukuran respons metadata melebihi batas")
    return content


def check_public_pack(url: str, expected_size: int, expected_sha: str) -> None:
    digest = hashlib.sha256()
    size = 0
    with open_public(url) as response:
        while True:
            chunk = response.read(1024 * 1024)
            if not chunk:
                break
            size += len(chunk)
            if size > expected_size:
                raise ValueError("PCK publik lebih besar daripada manifest")
            digest.update(chunk)
    if size != expected_size or digest.hexdigest() != expected_sha:
        raise ValueError("ukuran atau SHA-256 PCK publik berbeda dari manifest")


def verify_github(repository: str, tag: str, manifest_file: Path, signature_file: Path, public_key: Path) -> None:
    urls = github_release_urls(repository, tag)
    # Akses tanpa token membuktikan release dapat diunduh publik oleh launcher.
    metadata = json.loads(read_public(urls["api"], 2 * 1024 * 1024))
    if not isinstance(metadata, dict) or metadata.get("tag_name") != tag or metadata.get("draft") is not False or metadata.get("prerelease") is not False:
        raise ValueError("release publik latest bukan release final untuk tag yang diminta")
    assets = metadata.get("assets")
    if not isinstance(assets, list):
        raise ValueError("daftar aset latest tidak valid")
    for name in ("version.json", "version.json.sig", "game.pck"):
        matching = [a for a in assets if isinstance(a, dict) and a.get("name") == name]
        if len(matching) != 1 or matching[0].get("state") != "uploaded" or matching[0].get("browser_download_url") != urls["tagged"] + "/" + name:
            raise ValueError("aset tidak lengkap atau tidak berasal dari release bertag: " + name)
    expected_manifest = manifest_file.read_bytes()
    expected_signature = signature_file.read_bytes()
    latest_manifest = read_public(urls["latest"] + "/version.json", 65536)
    tagged_manifest = read_public(urls["tagged"] + "/version.json", 65536)
    latest_signature = read_public(urls["latest"] + "/version.json.sig", 8192)
    tagged_signature = read_public(urls["tagged"] + "/version.json.sig", 8192)
    if latest_manifest != expected_manifest or tagged_manifest != expected_manifest:
        raise ValueError("manifest publik latest/tag berbeda dari manifest build")
    if latest_signature != expected_signature or tagged_signature != expected_signature:
        raise ValueError("signature publik latest/tag berbeda dari signature build")
    with tempfile.TemporaryDirectory(prefix="phase0-verify-") as temp:
        manifest_path = Path(temp) / "version.json"
        signature_path = Path(temp) / "version.json.sig"
        manifest_path.write_bytes(latest_manifest)
        signature_path.write_bytes(latest_signature)
        subprocess.run(["openssl", "dgst", "-sha256", "-verify", str(public_key),
                        "-signature", str(signature_path), str(manifest_path)], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    manifest = json.loads(latest_manifest)
    if not isinstance(manifest, dict) or manifest.get("version") != urls["version"] or manifest.get("url") != urls["pack"]:
        raise ValueError("versi atau URL PCK dalam manifest publik tidak sesuai tag")
    size, sha = manifest.get("size"), manifest.get("sha256")
    if type(size) is not int or not 1 <= size <= MAX_SIZE or not isinstance(sha, str) or not re.fullmatch(r"[0-9a-f]{64}", sha):
        raise ValueError("ukuran atau SHA-256 dalam manifest tidak valid")
    # Verifikasi kedua URL: yang ditandatangani (bertag) dan alias latest.
    check_public_pack(urls["pack"], size, sha)
    check_public_pack(urls["latest"] + "/game.pck", size, sha)
    print(f"OK: release {tag} publik, latest, signature, ukuran dan SHA-256 PCK cocok")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    create = commands.add_parser("create", help="tulis manifest untuk URL HTTPS ke stdout")
    create.add_argument("pack", type=Path)
    create.add_argument("version", type=int)
    create.add_argument("url")
    github = commands.add_parser("create-github", help="tulis manifest untuk repository dan tag GitHub")
    github.add_argument("pack", type=Path)
    github.add_argument("repository", help="OWNER/REPO")
    github.add_argument("tag", help="mis. v3")
    verify = commands.add_parser("verify-github", help="verifikasi release publik terbaru")
    verify.add_argument("repository")
    verify.add_argument("tag")
    verify.add_argument("manifest", type=Path)
    verify.add_argument("signature", type=Path)
    verify.add_argument("public_key", type=Path)
    keygen = commands.add_parser("keygen", help="buat private key terenkripsi dan public key")
    keygen.add_argument("private_key", type=Path)
    keygen.add_argument("public_key", type=Path)
    sign = commands.add_parser("sign", help="tanda tangani byte manifest secara langsung")
    sign.add_argument("private_key", type=Path)
    sign.add_argument("manifest", type=Path)
    sign.add_argument("signature", type=Path, help="mis. version.json.sig")
    args = parser.parse_args()
    if args.command == "create":
        print(json.dumps(make_manifest(args.pack, args.version, args.url), indent=2))
    elif args.command == "create-github":
        urls = github_release_urls(args.repository, args.tag)
        print(json.dumps(make_manifest(args.pack, urls["version"], urls["pack"]), indent=2))
    elif args.command == "verify-github":
        verify_github(args.repository, args.tag, args.manifest, args.signature, args.public_key)
    elif args.command == "keygen":
        private = outside_repo(args.private_key)
        public = args.public_key.expanduser().resolve()
        if private.exists() or public.exists() or private == public:
            parser.error("file kunci sudah ada atau path sama; tidak akan menimpa")
        with private.open("x"):
            pass
        private.chmod(0o600)
        try:
            subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-aes-256-cbc",
                            "-pkeyopt", "rsa_keygen_bits:3072", "-out", str(private)], check=True)
            subprocess.run(["openssl", "pkey", "-in", str(private), "-pubout", "-out", str(public)], check=True)
        except (OSError, subprocess.CalledProcessError):
            private.unlink(missing_ok=True)
            raise
    else:
        private = outside_repo(args.private_key)
        command = ["openssl", "dgst", "-sha256", "-sign", str(private)]
        if "MANIFEST_SIGNING_PASSWORD" in os.environ:
            command += ["-passin", "env:MANIFEST_SIGNING_PASSWORD"]
        command += ["-out", str(args.signature), str(args.manifest)]
        subprocess.run(command, check=True)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        print(f"Gagal: {exc}", file=sys.stderr)
        sys.exit(1)
