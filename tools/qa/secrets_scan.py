"""V17.1 secrets scan: no API keys or private keys in tracked files, no tracked .env files.

Checks every file from `git ls-files` (text files under 2 MB) for known key shapes:
Google/Gemini (AIza...), OpenAI (sk-...), Anthropic (sk-ant-...), Hugging Face (hf_...), GitHub tokens
(ghp_/gho_/github_pat_), ElevenLabs-style `xi-api-key: <32 hex>`, AWS access keys and PEM private keys.
Prints the file and line number only, never the matched value.

Usage: python tools/qa/secrets_scan.py     exit 0 = clean, 1 = something found.
"""
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PATTERNS = {
    "google_api_key": re.compile(r"AIza[0-9A-Za-z_\-]{35}"),
    "google_auth_key": re.compile(r"AQ\.[0-9A-Za-z_\-]{40,}"),  # newer Gemini API keys (missed until V22)
    "anthropic_key": re.compile(r"sk-ant-[0-9A-Za-z_\-]{20,}"),
    "openai_key": re.compile(r"\bsk-(?:proj-)?[0-9A-Za-z]{32,}"),
    "huggingface_token": re.compile(r"\bhf_[0-9A-Za-z]{30,}"),
    "github_token": re.compile(r"\b(?:ghp|gho|ghs|ghu)_[0-9A-Za-z]{36}\b|github_pat_[0-9A-Za-z_]{40,}"),
    "aws_access_key": re.compile(r"\bAKIA[0-9A-Z]{16}\b"),
    "private_key": re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    "xi_api_key": re.compile(r"xi-api-key['\"]?\s*[:=]\s*['\"]?[0-9a-f]{32}", re.I),
}
ENV_FILE = re.compile(r"(^|/)\.env(\.[^/]*)?$")
ENV_OK = re.compile(r"\.(example|sample|template)$")
MAX_BYTES = 2_000_000


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    files = subprocess.run(["git", "ls-files"], cwd=ROOT, capture_output=True, text=True, encoding="utf-8",
                           check=True).stdout.splitlines()
    hits, scanned = [], 0
    for f in files:
        if ENV_FILE.search(f) and not ENV_OK.search(f):
            hits.append(f"{f}: tracked .env file")
        p = ROOT / f
        try:
            if not p.is_file() or p.stat().st_size > MAX_BYTES:
                continue
            raw = p.read_bytes()
        except OSError:
            continue
        if b"\0" in raw[:4096]:
            continue
        scanned += 1
        text = raw.decode("utf-8", errors="replace")
        for n, line in enumerate(text.splitlines(), 1):
            for kind, rx in PATTERNS.items():
                if rx.search(line):
                    hits.append(f"{f}:{n}: {kind}")
    print(f"secrets: {scanned} text files scanned, {len(hits)} findings")
    for h in hits[:30]:
        print("  FOUND:", h)
    return 1 if hits else 0


if __name__ == "__main__":
    sys.exit(main())
