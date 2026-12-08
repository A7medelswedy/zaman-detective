"""Per-item icons for the V8.8 vector kit. Imported (executed) by svg_kit.py before main()."""
# Names below (icon, W, INK, ...) come from svg_kit's namespace.

_G = {
    "page": f'<path d="M20 14H38L46 22V50H20Z" fill="{W}"/><path d="M25 30h16M25 36h16M25 42h10" stroke="{INK}" stroke-width="2"/>',
    "page2": f'<path d="M18 16H44V50H18Z" fill="{W}"/><path d="M18 33L31 29 44 34" stroke="{RUST_D}" stroke-width="2.5" fill="none"/><path d="M23 22h14M23 42h14" stroke="{INK}" stroke-width="2"/>',
    "scroll": f'<rect x="16" y="20" width="32" height="24" fill="{W}"/><ellipse cx="16" cy="32" rx="4" ry="12" fill="{SAND}" stroke="{INK}" stroke-width="2"/><ellipse cx="48" cy="32" rx="4" ry="12" fill="{SAND}" stroke="{INK}" stroke-width="2"/><path d="M22 28h20M22 34h20" stroke="{INK}" stroke-width="2"/>',
    "jar": f'<path d="M25 14h14v6Q48 26 46 38Q44 50 32 50Q20 50 18 38Q16 26 25 20Z" fill="{W}"/><path d="M22 32h20" stroke="{RUST_D}" stroke-width="3"/>',
    "dice": f'<rect x="17" y="17" width="30" height="30" rx="5" fill="{W}"/>'
    + "".join(f'<circle cx="{x}" cy="{y}" r="2.6" fill="{INK}"/>' for x, y in [(25, 25), (39, 25), (32, 32), (25, 39), (39, 39)]),
    "cast": f'<path d="M14 40Q14 24 32 22Q50 24 50 40Z" fill="{W}"/><ellipse cx="30" cy="34" rx="5" ry="8" fill="{SAND_D}"/><circle cx="40" cy="30" r="3" fill="{SAND_D}"/>',
    "ring": f'<circle cx="32" cy="36" r="13" fill="none" stroke="{W}" stroke-width="6"/><path d="M26 18L32 12 38 18 32 24Z" fill="{W}"/>',
    "ostracon": f'<path d="M16 28Q18 14 34 16Q50 18 48 34Q46 50 28 48Q14 44 16 28Z" fill="{W}"/><path d="M24 26l8 4 6-6M24 36h14" stroke="{INK}" stroke-width="2.5" fill="none"/>',
    "seal": f'<rect x="26" y="14" width="12" height="16" rx="2" fill="{W}"/><ellipse cx="32" cy="42" rx="16" ry="8" fill="{W}"/><path d="M26 42h12" stroke="{RUST_D}" stroke-width="2.5"/>',
    "shard": f'<path d="M18 22L34 14 48 26 42 48 24 44Z" fill="{W}"/><path d="M26 28l10 2-2 10" stroke="{RUST_D}" stroke-width="2.5" fill="none"/>',
    "wedjat": f'<path d="M12 32Q32 14 52 32Q32 50 12 32Z" fill="{W}"/><circle cx="32" cy="32" r="7" fill="{INK}"/><path d="M32 39Q28 50 20 50" stroke="{W}" stroke-width="3" fill="none"/>',
    "feather": f'<path d="M44 12Q20 18 18 42L24 48Q46 40 44 12Z" fill="{W}"/><path d="M42 16L22 46" stroke="{INK}" stroke-width="2.5"/>',
    "weight": f'<path d="M24 22H40L48 46H16Z" fill="{W}"/><circle cx="32" cy="18" r="5" fill="none" stroke="{W}" stroke-width="3"/><path d="M26 36h12" stroke="{INK}" stroke-width="3"/>',
    "bone": f'<path d="M18 46L44 20" stroke="{W}" stroke-width="7" stroke-linecap="round"/><circle cx="18" cy="42" r="4.5" fill="{W}"/><circle cx="22" cy="48" r="4.5" fill="{W}"/><circle cx="42" cy="16" r="4.5" fill="{W}"/><circle cx="48" cy="22" r="4.5" fill="{W}"/>',
    "flake": f'<path d="M32 12L48 30 36 50 20 40 18 24Z" fill="{W}"/><path d="M32 12L30 34 20 40M30 34L36 50" stroke="{INK}" stroke-width="2" fill="none" opacity=".6"/>',
    "stick": f'<path d="M18 50L44 14" stroke="{W}" stroke-width="6" stroke-linecap="round"/><path d="M28 36l6 4M32 30l6 4M36 24l6 4" stroke="{INK}" stroke-width="2.5"/>',
    "pot": f'<path d="M20 22H44L46 30Q46 48 32 50Q18 48 18 30Z" fill="{W}"/><ellipse cx="32" cy="22" rx="12" ry="4" fill="{RUST}"/>',
    "lantern": f'<path d="M32 10v6" stroke="{W}" stroke-width="3"/><path d="M24 20H40L44 28V42L40 50H24L20 42V28Z" fill="{W}"/><path d="M32 24Q38 32 32 44Q26 32 32 24Z" fill="#ff9a2e"/>',
    "necklace": f'<path d="M14 18Q32 54 50 18" stroke="{W}" stroke-width="3" fill="none"/>'
    + "".join(f'<circle cx="{x}" cy="{y}" r="4" fill="{W}"/>' for x, y in [(18, 26), (24, 36), (32, 41), (40, 36), (46, 26)]),
    "herb": f'<path d="M32 50V24" stroke="{W}" stroke-width="3"/>'
    + "".join(f'<path d="M32 {y}Q{32 + d} {y - 8} {32 + d * 2} {y - 3}Q{32 + d} {y + 4} 32 {y}Z" fill="{W}"/>' for y, d in [(28, 8), (36, -8), (44, 8), (22, -8)]),
    "totem": f'<rect x="24" y="12" width="16" height="38" rx="3" fill="{W}"/><circle cx="29" cy="22" r="2.5" fill="{INK}"/><circle cx="35" cy="22" r="2.5" fill="{INK}"/><path d="M28 30h8M28 38h8" stroke="{INK}" stroke-width="3"/>',
    "pouch": f'<path d="M24 20H40L46 34Q48 50 32 50Q16 50 18 34Z" fill="{W}"/><path d="M24 20Q32 26 40 20" stroke="{INK}" stroke-width="3" fill="none"/><circle cx="32" cy="38" r="5" fill="{GOLD}"/>',
    "ink": f'<path d="M24 24H40V46H24Z" fill="{W}"/><path d="M28 24V18H36V24" fill="none" stroke="{W}" stroke-width="3"/><path d="M26 34H38" stroke="{INK}" stroke-width="5"/>',
    "sheet": f'<rect x="18" y="14" width="28" height="36" fill="{W}"/><circle cx="32" cy="32" r="8" fill="none" stroke="{NILE}" stroke-width="2.5"/><path d="M28 32h8M32 28v8" stroke="{NILE}" stroke-width="2"/>',
    "stampbag": f'<path d="M24 22H40L46 36Q48 50 32 50Q16 50 18 36Z" fill="{W}"/><circle cx="32" cy="38" r="6" fill="none" stroke="{RUST_D}" stroke-width="3"/>',
    "roll": f'<rect x="18" y="14" width="28" height="36" rx="2" fill="{W}"/>'
    + "".join(f'<path d="M23 {y}h18" stroke="{INK}" stroke-width="2"/><circle cx="43" cy="{y}" r="1.6" fill="{INK}"/>' for y in (22, 30, 38, 46)),
    "calli": f'<path d="M16 22H44L48 38 20 46Z" fill="{W}"/><path d="M22 34Q28 24 34 34T46 32" stroke="{INK}" stroke-width="2.5" fill="none"/>',
    "spice": f'<path d="M18 40Q32 22 46 40Z" fill="{W}"/><path d="M20 44H44" stroke="{W}" stroke-width="3"/><circle cx="32" cy="32" r="3" fill="{RUST}"/>',
    "astro": f'<circle cx="32" cy="32" r="17" fill="none" stroke="{W}" stroke-width="4"/><circle cx="32" cy="32" r="3" fill="{W}"/><path d="M32 15V49M15 32H49M20 20L44 44" stroke="{W}" stroke-width="2"/>',
    "collar": f'<ellipse cx="32" cy="34" rx="16" ry="10" fill="none" stroke="{W}" stroke-width="5"/><circle cx="32" cy="46" r="4.5" fill="{GOLD}"/>',
}
_P = {
    "prehistoric": ("#8a4b2e", "#3a2d3d"),
    "pharaonic": (GOLD_D, "#4b2e2a"),
    "fatimid": (TURQ, TURQ_D),
    "common": ("#7a74b8", "#2c3560"),
}
_ITEMS = {
    "common": {"tool_ring_truth": "ring", "it_cat_collar": "collar"},
    "fatimid": {
        "it_deed_original": "scroll", "it_ink_sample": "ink", "it_manifest_page": "page", "it_deed_copy": "scroll",
        "tool_astrolabe": "astro", "tool_fanous": "lantern", "it_spice_sample": "spice", "it_coin_clip_pouch": "pouch",
        "it_deed_copy_note": "page2", "it_ledger_gap_page": "page2", "it_calligraphy_scrap": "calli",
        "it_spice_stamp_bag": "stampbag", "it_watermark_sheet": "sheet", "it_witness_roll": "roll",
    },
    "pharaonic": {
        "it_ink_dice": "dice", "it_lamp_oil_jar": "jar", "it_ledger_page": "page", "it_ledger_page_b": "page2",
        "it_ledger_whole": "scroll", "it_sand_cast": "cast", "it_gold_ring_bit": "ring", "it_quarry_ostracon": "ostracon",
        "it_sealed_jar": "jar", "it_clay_seal": "seal", "it_manifest_copy": "roll", "it_debt_shard": "shard",
        "tool_wedjat": "wedjat", "tool_feather_maat": "feather", "it_deben_weight": "weight",
    },
    "prehistoric": {
        "it_fish_bone_tally": "bone", "it_soot_flake": "flake", "it_guard_stick_notch": "stick", "it_flint_chip": "flake",
        "it_footprint_cast": "cast", "it_ochre_pot": "pot", "tool_lantern": "lantern", "it_marked_cast": "cast",
        "it_shell_necklace": "necklace", "it_herb_bundle": "herb", "it_totem_charm": "totem",
    },
}
for _era, _m in _ITEMS.items():
    for _id, _g in _m.items():
        icon(f"icon_{_id}", _G[_g], *_P[_era])
