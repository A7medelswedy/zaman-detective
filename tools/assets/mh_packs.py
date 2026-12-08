"""List / fetch MakeHuman community asset packs (static.makehumancommunity.org).

  python tools/assets/mh_packs.py list [filter...]     -> pack name, licence line, zip url
  python tools/assets/mh_packs.py get <pack> <outdir>  -> download + unzip one pack (CC0 only)

Only packs whose page says CC0 are downloaded. Output dir is meant to be .dl_v125/community/<pack>.
"""
import io
import re
import sys
import urllib.request
import zipfile

BASE = "http://static.makehumancommunity.org"
UA = {"User-Agent": "Mozilla/5.0 (asset-fetch)"}


def fetch(url, timeout=60):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def packs():
    html = fetch(BASE + "/assets/assetpacks.html").decode("utf-8", "ignore")
    return sorted(set(re.findall(r"/assets/assetpacks/([a-z0-9_]+)\.html", html)))


def page(name):
    html = fetch("%s/assets/assetpacks/%s.html" % (BASE, name)).decode("utf-8", "ignore")
    body = re.sub(r"(?is)<(script|style|nav|head)[^>]*>.*?</\1>", " ", html)
    m = re.search(r"(?is)<main.*?</main>", body)
    body = m.group(0) if m else body
    text = re.sub(r"<[^>]+>", " ", body)
    text = re.sub(r"\s+", " ", text)
    zips = sorted(set(re.findall(r'href="([^"]+\.zip)"', html)))
    lic = re.findall(r"(?i)licen[cs]e[^.]{0,120}", text)
    items = re.findall(r"(?i)(?:contains|assets?)[: ]+([^.]{0,300})", text)
    return text, zips, lic, items


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        flt = sys.argv[2:]
        for n in packs():
            if flt and not any(f in n for f in flt):
                continue
            text, zips, lic, _ = page(n)
            body = text.split("License", 1)[-1]
            rows = re.findall(r"\b(clothes|hair|eyebrows|eyelashes|proxy|skins?|material|eyes|target|pose|teeth)\s+(\S+)\s+(\S+)\s+asset repo\s+(\S+)", body)
            print("%-14s %s" % (n, " ".join("%s[%s]" % (r[1], r[3]) for r in rows)))
    elif cmd == "page":
        text, zips, lic, _ = page(sys.argv[2])
        print(text[:4000])
        print(zips)
    elif cmd == "get":
        name, out = sys.argv[2], sys.argv[3]
        text, zips, _, _ = page(name)
        if "CC0" not in text:
            sys.exit("pack %s page does not say CC0: skipped" % name)
        for z in zips:
            url = z if z.startswith("http") else BASE + z
            data = fetch(url, timeout=300)
            zipfile.ZipFile(io.BytesIO(data)).extractall(out)
            print("got", url, len(data) // 1024, "KB ->", out)


if __name__ == "__main__":
    main()
