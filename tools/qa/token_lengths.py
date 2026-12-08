"""Real token length of training examples (V15.1): anything over --max-seq loses the end, i.e. the reply.

Usage: python tools/qa/token_lengths.py [--url http://127.0.0.1:8081] [--n 150]   (needs a running llama-server)
"""
import argparse
import json
import random
import urllib.request
from pathlib import Path

DATA = Path(__file__).resolve().parents[2] / "data" / "dialogues" / "dataset" / "train.jsonl"


def count(url: str, text: str) -> int:
    body = json.dumps({"content": text, "parse_special": True}).encode()
    req = urllib.request.Request(url + "/tokenize", data=body, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return len(json.load(r)["tokens"])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:8081")
    ap.add_argument("--n", type=int, default=150)
    a = ap.parse_args()
    rows = [json.loads(x) for x in DATA.read_text(encoding="utf-8").splitlines()]
    sample = random.Random(1).sample(rows, min(a.n, len(rows)))
    def chat(msgs):
        return "".join(f"<|im_start|>{m['role']}\n{m['content']}<|im_end|>\n" for m in msgs)

    lost = sum(count(a.url, chat(r["messages"][:2])) >= 512 for r in sample)
    print({"sampled": len(sample), "reply_starts_after_token_512": lost})
    ns = sorted(count(a.url, chat(r["messages"])) for r in sample)
    print({"sampled": len(ns), "min": ns[0], "median": ns[len(ns) // 2], "max": ns[-1],
           "over_1024": sum(n > 1024 for n in ns), "over_2048": sum(n > 2048 for n in ns)})


if __name__ == "__main__":
    main()
