"""Buat metadata integritas PCK yang ikut dilindungi tanda tangan APK."""
import hashlib
import json
from pathlib import Path
import sys


def write_metadata(pack: Path, version: int, output: Path) -> None:
    if not 1 <= version <= 2147483647:
        raise ValueError("Versi PCK harus berupa integer positif 32-bit")
    digest = hashlib.sha256()
    size = 0
    with pack.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            size += len(chunk)
            if size > 2147483647:
                raise ValueError("PCK melebihi batas launcher")
            digest.update(chunk)
    if not size:
        raise ValueError("PCK kosong")
    output.write_text(json.dumps({"version": version, "size": size, "sha256": digest.hexdigest()}) + "\n", encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) != 4:
        sys.exit("Penggunaan: bundled_metadata.py game.pck VERSION game.json")
    write_metadata(Path(sys.argv[1]), int(sys.argv[2]), Path(sys.argv[3]))
