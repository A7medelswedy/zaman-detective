import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import scan_arabic  # noqa: E402
import validator as v  # noqa: E402


def test_flags_foreign_script():
    assert v.check_arabic_text({"a": "مرحبا بك"}) == []
    assert v.check_arabic_text({"a": "اضغط E [b]نص[/b] %s"}) == []
    assert v.check_arabic_text({"a": "مرحبا hello"})
    assert v.check_arabic_text({"a": "שלום يا صاحبي"})
    assert v.check_arabic_text({"a": "pure english"}) == []


def test_all_content_and_ui_strings_clean():
    assert scan_arabic.scan_yaml() + scan_arabic.scan_gd() == []
