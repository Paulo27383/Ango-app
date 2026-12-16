#!/usr/bin/env python3
"""Train the first PODOLSKY byte-level decoder from random initialization.

Input JSONL uses the project's supervised-example schema. Only explicitly approved,
consented examples are accepted. This is a research bootstrap, not production training.
"""

import argparse
import hashlib
import json
import random
import sys
from pathlib import Path

import torch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "server"))
from app.brain import BrainConfig, ByteTokenizer, PodolskyDecoder  # noqa: E402


def load_corpus(path: Path) -> tuple[str, int, str]:
    accepted: list[str] = []
    digest = hashlib.sha256()
    for line_number, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not raw_line.strip():
            continue
        digest.update(raw_line.encode("utf-8"))
        try:
            row = json.loads(raw_line)
        except json.JSONDecodeError as error:
            raise ValueError(f"Invalid JSON on line {line_number}: {error}") from error
        metadata = row.get("metadata", {})
        messages = row.get("messages", [])
        if metadata.get("review_status") != "approved" or metadata.get("consent") is not True:
            raise ValueError(f"Line {line_number} is not approved with explicit consent.")
        if not metadata.get("source") or not metadata.get("language"):
            raise ValueError(f"Line {line_number} is missing source or language metadata.")
        if len(messages) < 2 or messages[-1].get("role") != "assistant":
            raise ValueError(f"Line {line_number} must end with an assistant message.")
        parts = []
        for message in messages:
            role, content = message.get("role"), message.get("content")
            if role not in {"system", "user", "assistant"} or not isinstance(content, str) or not content.strip():
                raise ValueError(f"Line {line_number} contains an invalid message.")
            parts.append(f"{role.upper()}: {content.strip()}\n")
        accepted.append("".join(parts))
    if len(accepted) < 10:
        raise ValueError(f"At least 10 approved examples are required; found {len(accepted)}.")
    return "\n".join(accepted), len(accepted), digest.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dataset", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=ROOT / "artifacts" / "podolsky-scratch.pt")
    parser.add_argument("--steps", type=int, default=1000)
    parser.add_argument("--batch-size", type=int, default=16)
    parser.add_argument("--learning-rate", type=float, default=3e-4)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    args = parser.parse_args()
    if args.steps < 1 or args.batch_size < 1 or args.learning_rate <= 0:
        parser.error("steps, batch-size and learning-rate must be positive.")

    random.seed(args.seed)
    torch.manual_seed(args.seed)
    device = "cuda" if args.device == "auto" and torch.cuda.is_available() else args.device
    if device == "auto":
        device = "cpu"
    if device == "cuda" and not torch.cuda.is_available():
        raise RuntimeError("CUDA was requested but is unavailable.")

    corpus, example_count, dataset_sha256 = load_corpus(args.dataset)
    tokenizer = ByteTokenizer()
    config = BrainConfig()
    tokens = torch.tensor(tokenizer.encode(corpus, add_bos=True, add_eos=True), dtype=torch.long)
    if len(tokens) <= config.max_seq_len + 1:
        raise ValueError("Dataset is too short for one training window; add more approved text.")
    model = PodolskyDecoder(config).to(device)
    optimizer = torch.optim.AdamW(model.parameters(), lr=args.learning_rate, weight_decay=0.1)
    max_start = len(tokens) - config.max_seq_len - 1

    model.train()
    for step in range(1, args.steps + 1):
        starts = torch.randint(0, max_start + 1, (args.batch_size,))
        batch_x = torch.stack([tokens[int(i):int(i) + config.max_seq_len] for i in starts]).to(device)
        batch_y = torch.stack([tokens[int(i) + 1:int(i) + config.max_seq_len + 1] for i in starts]).to(device)
        optimizer.zero_grad(set_to_none=True)
        _, loss = model(batch_x, batch_y)
        assert loss is not None
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        if step == 1 or step % 50 == 0 or step == args.steps:
            print(f"step={step}/{args.steps} loss={loss.item():.4f}")

    args.output.parent.mkdir(parents=True, exist_ok=True)
    torch.save(
        {
            "format": "podolsky-scratch-v1",
            "config": config.to_dict(),
            "state_dict": model.cpu().state_dict(),
            "metadata": {
                "initialization": "random",
                "pretrained_weights": False,
                "training_examples": example_count,
                "dataset_sha256": dataset_sha256,
                "seed": args.seed,
                "steps": args.steps,
            },
        },
        args.output,
    )
    print(f"checkpoint={args.output}")
    print("Nota: checkpoint experimental; exige benchmark e revisão antes de qualquer utilização real.")


if __name__ == "__main__":
    main()
