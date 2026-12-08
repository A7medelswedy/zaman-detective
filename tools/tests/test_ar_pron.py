"""V22 pronunciation pass (tools/voice_local/ar_pron.py): the slips the owner heard in the v21 tashkeel takes."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "voice_local"))
from ar_pron import SHADDA, SUKUN, bare, prepare  # noqa: E402


def test_sun_and_moon_letters():
    out = prepare("الليل والخيل والنيل")
    assert "اللَّيْل" in out and "الْخَيْل" in out and "النِّيل" in out
    assert "الشّ" in prepare("الشمس") and "الْق" in prepare("القمر")


def test_no_mark_on_final_h_and_taa_marbuta():
    out = prepare("الْبِضَاعَةُ عِنْدَهُ بَيِّنَةٌ")
    for w in out.split():
        assert w[-1] in "هة", w  # nothing after the final ه / ة
    assert "بِضَاعَة" in out  # fatha before ة, read "-a"


def test_pause_form_only_at_phrase_end():
    out = prepare("كنت في المعبدِ وقتَ الغروبِ. ارجع.")
    assert "الْغروبْ." in out and "وقتَ" in out
    assert prepare("أنا أوبا.").endswith("أُوبَا.")  # long vowel: no sukun


def test_words_are_kept():
    src = "أهلاً يا ضنايا. أنا أم حمدان، وده بيت جدّي، وقف أصيل من أيام الخليفة."
    assert bare(prepare(src)).split() == bare(src).split()
    assert SHADDA + SUKUN not in prepare(src)
