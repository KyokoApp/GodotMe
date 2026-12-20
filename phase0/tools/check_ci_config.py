#!/usr/bin/env python3
"""Fail closed if the built APK cannot consume the published manifest URL."""
import os
import re
import sys
from pathlib import Path
from urllib.parse import urlsplit

base = os.environ.get("PUBLIC_BASE_URL", "")
parts = urlsplit(base)
if (parts.scheme != "https" or not parts.hostname or parts.username or parts.password
        or parts.query or parts.fragment or base.endswith("/") or parts.port is not None
        or parts.hostname in {"example.com", "example.org", "example.net"}):
    sys.exit("PHASE0_PUBLIC_BASE_URL harus HTTPS tanpa port, kredensial, query, fragment, atau slash akhir")
text = Path("phase0/launcher/launcher/launcher.gd").read_text(encoding="utf-8")
match = re.search(r'^const VERSION_URL := "([^"\n]+)"', text, re.MULTILINE)
if not match or match.group(1) != base + "/version.json":
    sys.exit("VERSION_URL launcher harus sama dengan PHASE0_PUBLIC_BASE_URL + /version.json")
key = re.search(r'^const PUBLIC_KEY_PEM := """(-----BEGIN PUBLIC KEY-----\n.*?-----END PUBLIC KEY-----\n)"""', text, re.MULTILINE | re.DOTALL)
if not key:
    sys.exit("PUBLIC_KEY_PEM launcher tidak ditemukan")
if len(sys.argv) == 2:
    Path(sys.argv[1]).write_text(key.group(1), encoding="ascii")
