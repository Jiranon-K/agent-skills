import base64
import io
import json
import pathlib
import re
import subprocess
import sys
import urllib.parse
import zipfile

ZIP_MAGIC = b"PK\x03\x04"
MARK = b"REDACTED"
MIN_LENGTH = 6
PATTERNS = [
    re.compile(rb"eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]+"),
    re.compile(rb'(?i)(?<="name":"authorization","value":")(?:[^"\\]|\\.)+'),
    re.compile(rb'(?i)(?<="name":"cookie","value":")(?:[^"\\]|\\.)+'),
    re.compile(rb'(?i)(?<="name":"set-cookie","value":")(?:[^"\\]|\\.)+'),
    re.compile(rb'(?i)(?<=\bbearer )[A-Za-z0-9._~+/=-]{12,}'),
    re.compile(rb'(?i)(?:access_?token|refresh_?token|id_?token|password)\\*"\s*:\s*\\*"(?!REDACTED)[^"\\]{4,}'),
]


def saved_values(auth_dir):
    for path in pathlib.Path(auth_dir).glob("*.json"):
        if path.name.endswith(".cli.json"):
            continue
        state = json.loads(path.read_text())
        for cookie in state.get("cookies", []):
            yield cookie["value"]
        for origin in state.get("origins", []):
            for entry in origin.get("localStorage", []):
                yield entry["value"]
    for path in pathlib.Path(auth_dir).glob("*.init.js"):
        match = re.search(r"Object\.entries\((\{.*\})\)\) \{", path.read_text())
        for value in json.loads(match.group(1)).values() if match else []:
            yield value
            yield from nested_strings(value)


def nested_strings(value):
    try:
        data = json.loads(value)
    except ValueError:
        return
    if isinstance(data, dict):
        yield from (item for key, item in data.items() if isinstance(item, str) and re.search(r"(?i)token|secret", key))


def keychain_passwords(sites_file):
    sites = pathlib.Path(sites_file)
    lines = sites.read_text().splitlines() if sites.exists() else []
    hosts = [line.split()[1] for line in lines if line.strip() and not line.startswith("#")]
    for host in hosts:
        try:
            found = subprocess.run(["security", "find-generic-password", "-s", f"loop-login:{host}", "-a", "password", "-w"], capture_output=True, text=True)
        except FileNotFoundError:
            return
        if found.returncode == 0:
            yield found.stdout.rstrip("\n")


def variants(secret):
    raw = secret.encode()
    escaped = json.dumps(secret)[1:-1]
    found = {
        raw,
        escaped.encode(),
        json.dumps(escaped)[1:-1].encode(),
        urllib.parse.quote(secret, safe="").encode(),
        urllib.parse.quote_plus(secret).encode(),
        secret.replace("&", "&amp;").replace('"', "&quot;").encode(),
        secret.encode("utf-16-le"),
        raw.hex().encode(),
    }
    for pad in range(3):
        found.add(base64.b64encode(b"\0" * pad + raw)[4 if pad else 0 : -4])
    return {variant for variant in found if len(variant) >= MIN_LENGTH}


def scrub_bytes(data, known):
    for value in known:
        data = data.replace(value, MARK)
    for pattern in PATTERNS:
        data = pattern.sub(lambda match: keep_key(match.group(0)), data)
    return data


def keep_key(text):
    key = re.match(rb'((?:access_?token|refresh_?token|id_?token|password)\\*"\s*:\s*\\*")', text, re.I)
    return (key.group(1) if key else b"") + MARK


def is_text(data):
    return b"\0" not in data[:4096]


def clean(data, known):
    if data.startswith(ZIP_MAGIC):
        return clean_zip(data, known)
    if not is_text(data):
        return data
    return scrub_bytes(data, known)


def clean_zip(data, known):
    out = io.BytesIO()
    changed = False
    with zipfile.ZipFile(io.BytesIO(data)) as source, zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as target:
        for entry in source.infolist():
            before = source.read(entry.filename)
            after = clean(before, known)
            changed = changed or before != after
            target.writestr(entry.filename, after)
    return out.getvalue() if changed else data


def hits(data, known):
    if data.startswith(ZIP_MAGIC):
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            return sum(hits(archive.read(name), known) for name in archive.namelist())
    embedded = re.findall(rb"data:application/zip;base64,([A-Za-z0-9+/=]+)", data)
    inside = sum(hits(base64.b64decode(blob), known) for blob in embedded)
    return inside + sum(data.count(value) for value in known)


def main(auth_dir, sites_file, targets):
    secrets = {value for value in saved_values(auth_dir) if len(value) >= MIN_LENGTH}
    secrets |= {value for value in keychain_passwords(sites_file) if value}
    known = sorted({variant for secret in secrets for variant in variants(secret)}, key=len, reverse=True)
    files = [path for target in targets for path in ([target] if target.is_file() else sorted(p for p in target.rglob("*") if p.is_file()))]
    left = 0
    for path in files:
        before = path.read_bytes()
        after = clean(before, known)
        if before != after:
            path.write_bytes(after)
            print(f"loop-scrub: cleaned {path}")
        remaining = hits(after, known)
        left += remaining
        if remaining:
            print(f"loop-scrub: {path} still holds a secret", file=sys.stderr)
    print(f"loop-scrub: {len(files)} files checked against {len(secrets)} secrets, {left} left")
    return 1 if left else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2], [pathlib.Path(arg) for arg in sys.argv[3:]]))
