"""QLoRA fine-tuning of a small Arabic-capable chat model on the Zaman NPC dataset (V5.2).

Run on a GPU (free Colab T4):  python training/train_lora.py --out outputs/zaman-lora
CPU check of the data only:     python training/train_lora.py --dry-run
Heavy imports (unsloth/trl) happen only when training, so --dry-run and tests need no GPU.

Base model licence: Qwen2.5-1.5B-Instruct = Apache-2.0 (OK). Qwen2.5-3B uses the
Qwen *research* licence (not for our use). Qwen3-1.7B / Qwen3-4B are Apache-2.0.
Verify the exact checkpoint card before use and record it in docs/CREDITS.md.
"""
from __future__ import annotations

import argparse
import json
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "dialogues" / "dataset"
DEFAULT_BASE = "unsloth/Qwen2.5-1.5B-Instruct-bnb-4bit"  # Apache-2.0
SEED = 42
REPLY_KEYS = ("say", "mood", "revealed_fact_ids", "used_lie_ids", "anachronism_reaction")


def load_jsonl(path: Path) -> list[dict]:
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.strip():
            rows.append(json.loads(line))
    return rows


def check_example(ex: dict) -> str | None:
    """Return an error string if the example is not trainable, else None."""
    msgs = ex.get("messages")
    roles = [m.get("role") for m in msgs] if isinstance(msgs, list) else []
    # V20: follow-up rows carry earlier turns (system, user, assistant, user, assistant, ...)
    if len(roles) < 3 or len(roles) % 2 == 0 or roles[0] != "system" or any(
            r != ("user" if i % 2 else "assistant") for i, r in enumerate(roles[1:], start=1)):
        return "bad roles"
    try:
        reply = json.loads(msgs[-1]["content"])
    except (ValueError, TypeError):
        return "assistant is not JSON"
    for key in REPLY_KEYS:
        if key not in reply:
            return f"missing {key}"
    return None


def load_split(data_dir: Path, split: str) -> list[dict]:
    rows = load_jsonl(data_dir / f"{split}.jsonl")
    bad = [i for i, r in enumerate(rows) if check_example(r)]
    if bad:
        raise ValueError(f"{split}: {len(bad)} invalid examples, first index {bad[0]}")
    return rows


def check_lengths(texts: list[str], tok, max_seq: int) -> None:
    """V15.1: the trainer cuts from the right, so a too-long example loses the REPLY. Both earlier runs used
    --max-seq 512 on prompts of about 800 tokens and learned almost no replies. Refuse instead."""
    sizes = [len(tok(t, add_special_tokens=False)["input_ids"]) for t in texts]
    over = sum(n > max_seq for n in sizes)
    if over > len(sizes) * 0.001:
        raise SystemExit(f"{over}/{len(sizes)} examples are longer than --max-seq {max_seq} "
                         f"(longest {max(sizes)} tokens): their replies would be cut off. Raise --max-seq.")


def _last_ckpt(out: Path):
    """Resume after a crash or power loss: the newest checkpoint-N under --out, else None (fresh run)."""
    ck = sorted(Path(out).glob("checkpoint-*"), key=lambda p: int(p.name.split("-")[-1]))
    return str(ck[-1]) if ck else None


def parse_args(argv=None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--base", default=DEFAULT_BASE)
    p.add_argument("--data-dir", type=Path, default=DATA)
    p.add_argument("--out", type=Path, default=ROOT / "training" / "outputs" / "zaman-lora")
    p.add_argument("--epochs", type=float, default=2.0)
    p.add_argument("--lr", type=float, default=2e-4)
    p.add_argument("--rank", type=int, default=16)
    p.add_argument("--max-seq", type=int, default=1152)  # longest example is about 1060 tokens
    p.add_argument("--batch", type=int, default=4)
    p.add_argument("--grad-accum", type=int, default=4)
    p.add_argument("--seed", type=int, default=SEED)
    p.add_argument("--gguf", default="q4_k_m", help="GGUF quant to export ('' to skip)")
    p.add_argument("--backend", choices=("auto", "unsloth", "hf"), default="auto",
                   help="unsloth, or hf = transformers+peft+trl+bitsandbytes (Windows fallback)")
    p.add_argument("--dry-run", action="store_true", help="validate data and print config only")
    return p.parse_args(argv)


def train(args: argparse.Namespace) -> None:
    from unsloth import FastLanguageModel  # type: ignore
    from datasets import Dataset  # type: ignore
    from trl import SFTConfig, SFTTrainer  # type: ignore

    model, tok = FastLanguageModel.from_pretrained(
        args.base, max_seq_length=args.max_seq, load_in_4bit=True)
    model = FastLanguageModel.get_peft_model(
        model, r=args.rank, lora_alpha=args.rank * 2, lora_dropout=0.0,
        target_modules=["q_proj", "k_proj", "v_proj", "o_proj", "gate_proj", "up_proj", "down_proj"],
        use_gradient_checkpointing="unsloth", random_state=args.seed)

    def to_ds(rows):
        texts = [tok.apply_chat_template(r["messages"], tokenize=False) for r in rows]
        check_lengths(texts, tok, args.max_seq)
        return Dataset.from_list([dict(text=t) for t in texts])

    train_ds =to_ds(load_split(args.data_dir, "train"))
    val_ds = to_ds(load_split(args.data_dir, "val"))
    cfg = SFTConfig(
        output_dir=str(args.out), dataset_text_field="text", max_seq_length=args.max_seq,
        per_device_train_batch_size=args.batch, gradient_accumulation_steps=args.grad_accum,
        num_train_epochs=args.epochs, learning_rate=args.lr, lr_scheduler_type="cosine",
        warmup_ratio=0.03, logging_steps=10, eval_strategy="epoch", save_strategy="steps", save_steps=50, save_total_limit=2,
        optim="adamw_8bit", seed=args.seed, report_to="none")
    trainer = SFTTrainer(model=model, tokenizer=tok, train_dataset=train_ds,
                         eval_dataset=val_ds, args=cfg)
    trainer.train(resume_from_checkpoint=_last_ckpt(args.out))
    metrics = trainer.evaluate()
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "train_metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    model.save_pretrained(str(args.out / "lora"))
    tok.save_pretrained(str(args.out / "lora"))
    if args.gguf:
        model.save_pretrained_gguf(str(args.out / "gguf"), tok, quantization_method=args.gguf)
        print("GGUF written under", args.out / "gguf", "-> copy the .gguf to models/ (never commit)")


def train_hf(args: argparse.Namespace) -> None:
    """Fallback without unsloth: 4-bit QLoRA via transformers+peft+trl; merged fp16 saved for llama.cpp."""
    import torch  # type: ignore
    from datasets import Dataset  # type: ignore
    from peft import LoraConfig  # type: ignore
    from transformers import AutoModelForCausalLM, AutoTokenizer, BitsAndBytesConfig  # type: ignore
    from trl import SFTConfig, SFTTrainer  # type: ignore

    base = args.base.replace("unsloth/", "Qwen/").replace("-bnb-4bit", "")
    tok = AutoTokenizer.from_pretrained(base)
    bnb = BitsAndBytesConfig(load_in_4bit=True, bnb_4bit_quant_type="nf4",
                             bnb_4bit_compute_dtype=torch.float16, bnb_4bit_use_double_quant=True)
    model = AutoModelForCausalLM.from_pretrained(base, quantization_config=bnb, device_map={"": 0})

    def to_ds(rows):
        texts = [tok.apply_chat_template(r["messages"], tokenize=False) for r in rows]
        check_lengths(texts, tok, args.max_seq)
        return Dataset.from_list([dict(text=t) for t in texts])

    lora =LoraConfig(r=args.rank, lora_alpha=args.rank * 2, lora_dropout=0.0, task_type="CAUSAL_LM",
                      target_modules=["q_proj", "k_proj", "v_proj", "o_proj", "gate_proj", "up_proj", "down_proj"])
    cfg = SFTConfig(
        output_dir=str(args.out), dataset_text_field="text", max_length=args.max_seq,
        per_device_train_batch_size=args.batch, gradient_accumulation_steps=args.grad_accum,
        num_train_epochs=args.epochs, learning_rate=args.lr, lr_scheduler_type="cosine",
        warmup_ratio=0.03, logging_steps=10, eval_strategy="epoch", save_strategy="steps", save_steps=50, save_total_limit=2,
        optim="paged_adamw_8bit", fp16=True, gradient_checkpointing=True, seed=args.seed, report_to="none")
    trainer = SFTTrainer(model=model, processing_class=tok, peft_config=lora, args=cfg,
                         train_dataset=to_ds(load_split(args.data_dir, "train")),
                         eval_dataset=to_ds(load_split(args.data_dir, "val")))
    trainer.train(resume_from_checkpoint=_last_ckpt(args.out))
    metrics = trainer.evaluate()
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "train_metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    trainer.model.save_pretrained(str(args.out / "lora"))
    tok.save_pretrained(str(args.out / "lora"))
    # merge the adapter into a full-precision copy (CPU, avoids VRAM) for GGUF conversion
    from peft import PeftModel  # type: ignore
    del trainer, model
    torch.cuda.empty_cache()
    full = AutoModelForCausalLM.from_pretrained(base, torch_dtype=torch.float16, device_map={"": "cpu"})
    merged = PeftModel.from_pretrained(full, str(args.out / "lora")).merge_and_unload()
    merged.save_pretrained(str(args.out / "merged"))
    tok.save_pretrained(str(args.out / "merged"))
    print("Merged fp16 model at", args.out / "merged", "-> train_local.ps1 converts it to GGUF")


def main(argv=None) -> int:
    args = parse_args(argv)
    random.seed(args.seed)
    counts = {s: len(load_split(args.data_dir, s)) for s in ("train", "val", "test")}
    print("data ok:", counts, "| base:", args.base, "| rank:", args.rank, "| epochs:", args.epochs)
    if args.dry_run:
        return 0
    backend = args.backend
    if backend == "auto":
        try:
            import unsloth  # type: ignore  # noqa: F401
            backend = "unsloth"
        except Exception:
            backend = "hf"
    print("backend:", backend)
    (train if backend == "unsloth" else train_hf)(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
