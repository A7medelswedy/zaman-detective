"""Regenerates training/finetune_colab.ipynb (kept as code so it stays diff-friendly)."""
import json
from pathlib import Path


def md(s):
    return dict(cell_type="markdown", metadata={}, source=s.splitlines(True))


def code(s):
    return dict(cell_type="code", metadata={}, execution_count=None, outputs=[],
                source=s.splitlines(True))


CELLS = [
    md("# Zaman Detective: NPC LoRA fine-tune (V5.2)\n"
       "Runtime: **GPU -> T4**. The dataset is git-ignored: run `python tools/gen_dataset.py` "
       "locally (template or `--mode gemini`) and upload `data/dialogues/dataset/*.jsonl`, "
       "or regenerate it here.\nBase: Qwen2.5-1.5B-Instruct (Apache-2.0)."),
    code("!pip install -q unsloth trl datasets\n"),
    code("# git clone <REPO_URL> zaman && cd zaman   (or upload the zip)\n"
         "!ls data/dialogues/dataset\n"),
    code("!python training/train_lora.py --dry-run\n"),
    code("!python training/train_lora.py --out outputs/zaman-lora --epochs 2 --rank 16 --gguf q4_k_m\n"),
    code("!ls -lh outputs/zaman-lora/gguf\n"),
    code("from google.colab import files\nimport glob\n"
         "for f in glob.glob('outputs/zaman-lora/gguf/*.gguf') + ['outputs/zaman-lora/train_metrics.json']:\n"
         "    files.download(f)\n"),
    md("Put the `.gguf` into `models/` (git-ignored, never commit) and `train_metrics.json` "
       "into `docs/`. Next: V5.3 (local provider + eval)."),
]

if __name__ == "__main__":
    nb = dict(cells=CELLS, nbformat=4, nbformat_minor=5,
              metadata=dict(accelerator="GPU", colab=dict(gpuType="T4"),
                            kernelspec=dict(name="python3", display_name="Python 3")))
    out = Path(__file__).parent / "finetune_colab.ipynb"
    out.write_text(json.dumps(nb, indent=1), encoding="utf-8")
