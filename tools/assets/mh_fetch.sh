#!/bin/sh
# Download + unzip CC0 MakeHuman community packs used by the cast (V15.2).
# usage: sh tools/assets/mh_fetch.sh   (from repo root; ~350 MB, a few minutes)
set -u
mkdir -p .dl_v125/zips .dl_v125/community
for p in suits02 hair01 bodyparts05 dress01 skirts01 pants01 masks01; do
  z=".dl_v125/zips/$p""_cc0.zip"
  if [ ! -s "$z" ]; then
    curl -s -m 1200 -o "$z" "https://files.makehumancommunity.org/asset_packs/$p/$p""_cc0.zip" || echo "FAIL $p"
  fi
  unzip -q -o "$z" -d ".dl_v125/community/$p" && echo "ok $p"
done
