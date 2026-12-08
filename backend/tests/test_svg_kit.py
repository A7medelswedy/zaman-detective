import importlib.util
import pathlib
import xml.dom.minidom as md

ROOT = pathlib.Path(__file__).resolve().parents[2]


def test_svg_kit_assets_valid():
    spec = importlib.util.spec_from_file_location("svg_kit", ROOT / "tools/assets/svg_kit.py")
    kit = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(kit)
    assert len(kit.ART) >= 50
    for name, text in kit.ART.items():
        md.parseString(text)  # well-formed XML
        assert (kit.SVG_DIR / f"{name}.svg").exists(), name
