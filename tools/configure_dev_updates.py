"""Atur URL feed dev dan public key hanya pada salinan launcher di runner."""
import argparse
import re
from pathlib import Path


def configure(launcher: Path, public_key: Path, repository: str) -> None:
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository):
        raise ValueError("Nama repository tidak valid")
    if any(part in {".", ".."} for part in repository.split("/")):
        raise ValueError("Nama repository tidak valid")
    key = public_key.read_text(encoding="ascii")
    if not re.fullmatch(r"-----BEGIN PUBLIC KEY-----\n[A-Za-z0-9+/=\n]+-----END PUBLIC KEY-----\n", key):
        raise ValueError("Public key PEM tidak valid")
    source = launcher.read_text(encoding="utf-8")
    url = f"https://github.com/{repository}/releases/download/yuka-stage-feed/version.json"
    source, urls = re.subn(r'^const VERSION_URL := "[^"\n]*"$',
                           lambda _: f'const VERSION_URL := "{url}"', source, count=1, flags=re.MULTILINE)
    source, keys = re.subn(r'(?s)(^const PUBLIC_KEY_PEM := """).*?(""")',
                           lambda m: m.group(1) + key + m.group(2), source, count=1, flags=re.MULTILINE)
    if urls != 1 or keys != 1:
        raise ValueError("Konfigurasi launcher tidak ditemukan")
    launcher.write_text(source, encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("launcher", type=Path)
    parser.add_argument("public_key", type=Path)
    parser.add_argument("repository")
    args = parser.parse_args()
    configure(args.launcher, args.public_key, args.repository)
