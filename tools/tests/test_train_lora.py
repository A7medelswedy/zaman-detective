import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("train_lora", ROOT / "training" / "train_lora.py")
tl = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tl)


def test_dry_run_validates_dataset():
    if not (tl.DATA / "train.jsonl").exists():
        import pytest
        pytest.skip("dataset not generated (python tools/gen_dataset.py)")
    assert tl.main(["--dry-run"]) == 0


def test_check_example():
    assert tl.check_example(dict(messages=[]))
    reply = dict(say="x", mood="calm", revealed_fact_ids=[], used_lie_ids=[],
                 anachronism_reaction=False)
    ok = dict(messages=[dict(role="system", content="s"), dict(role="user", content="u"),
                        dict(role="assistant", content=json.dumps(reply))])
    assert tl.check_example(ok) is None
    ok["messages"][2]["content"] = "not json"
    assert tl.check_example(ok)


def test_notebook_is_valid():
    nb = json.loads((ROOT / "training" / "finetune_colab.ipynb").read_text(encoding="utf-8"))
    assert nb["nbformat"] == 4 and len(nb["cells"]) >= 5
