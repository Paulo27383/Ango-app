#!/usr/bin/env python3
"""Train PODOLSKY's byte-level decoder from random initialization with a held-out split."""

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
        if not isinstance(row, dict):
            raise ValueError(f"Line {line_number} must be a JSON object.")
        metadata = row.get("metadata")
        messages = row.get("messages")
        if not isinstance(metadata, dict) or not isinstance(messages, list):
            raise ValueError(f"Line {line_number} has invalid metadata or messages.")
        if metadata.get("review_status") != "approved" or metadata.get("consent") is not True:
            raise ValueError(f"Line {line_number} is not approved with explicit consent.")
        if not isinstance(metadata.get("source"), str) or not metadata["source"].strip():
            raise ValueError(f"Line {line_number} is missing source.")
        if not isinstance(metadata.get("language"), str) or not metadata["language"].strip():
            raise ValueError(f"Line {line_number} is missing language.")
        if len(messages) < 2 or not isinstance(messages[-1], dict) or messages[-1].get("role") != "assistant":
            raise ValueError(f"Line {line_number} must end with an assistant message.")
        parts = []
        for message in messages:
            if not isinstance(message, dict):
                raise ValueError(f"Line {line_number} contains an invalid message.")
            role, content = message.get("role"), message.get("content")
            if role not in {"system", "user", "assistant"} or not isinstance(content, str) or not content.strip():
                raise ValueError(f"Line {line_number} contains an invalid message.")
            parts.append(f"{role.upper()}: {content.strip()}\n")
        accepted.append("".join(parts))
    if len(accepted) < 10:
        raise ValueError(f"At least 10 approved examples are required; found {len(accepted)}.")
    return "\n".join(accepted), len(accepted), digest.hexdigest()


def sample_batch(tokens: torch.Tensor, max_start: int, batch_size: int, context: int, device: str):
    starts = torch.randint(0, max_start + 1, (batch_size,))
    x = torch.stack([tokens[int(i):int(i) + context] for i in starts]).to(device)
    y = torch.stack([tokens[int(i) + 1:int(i) + context + 1] for i in starts]).to(device)
    return x, y


@torch.inference_mode()
def estimate_loss(model, train_tokens, validation_tokens, config, batch_size, batches, device):
    model.eval()
    results = {}
    for name, tokens in (("train", train_tokens), ("validation", validation_tokens)):
        max_start = len(tokens) - config.max_seq_len - 1
        losses = []
        for _ in range(batches):
            x, y = sample_batch(tokens, max_start, batch_size, config.max_seq_len, device)
            _, loss = model(x, y)
            losses.append(float(loss.item()))
        results[name] = sum(losses) / len(losses)
    model.train()
    return results


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dataset", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=ROOT / "artifacts" / "podolsky-scratch.pt")
    parser.add_argument("--steps", type=int, default=1000)
    parser.add_argument("--batch-size", type=int, default=16)
    parser.add_argument("--learning-rate", type=float, default=3e-4)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--device", choices=["auto", "cpu", "cuda"], default="auto")
    parser.add_argument("--validation-fraction", type=float, default=0.1)
    parser.add_argument("--eval-interval", type=int, default=100)
    parser.add_argument("--eval-batches", type=int, default=10)
    args = parser.parse_args()
    if args.steps < 1 or args.batch_size < 1 or args.learning_rate <= 0:
        parser.error("steps, batch-size and learning-rate must be positive.")
    if not 0.05 <= args.validation_fraction <= 0.4:
        parser.error("validation-fraction must be between 0.05 and 0.4.")
    if args.eval_interval < 1 or args.eval_batches < 1:
        parser.error("eval-interval and eval-batches must be positive.")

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
    split = int(len(tokens) * (1.0 - args.validation_fraction))
    train_tokens, validation_tokens = tokens[:split], tokens[split:]
    minimum_window = config.max_seq_len + 2
    if len(train_tokens) < minimum_window or len(validation_tokens) < minimum_window:
        raise ValueError("Dataset is too short for independent training and validation windows.")

    model = PodolskyDecoder(config).to(device)
    optimizer = torch.optim.AdamW(model.parameters(), lr=args.learning_rate, weight_decay=0.1)
    train_max_start = len(train_tokens) - config.max_seq_len - 1
    history = []

    model.train()
    for step in range(1, args.steps + 1):
        batch_x, batch_y = sample_batch(
            train_tokens, train_max_start, args.batch_size, config.max_seq_len, device
        )
        optimizer.zero_grad(set_to_none=True)
        _, loss = model(batch_x, batch_y)
        assert loss is not None
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        if step == 1 or step % args.eval_interval == 0 or step == args.steps:
            metrics = estimate_loss(
                model, train_tokens, validation_tokens, config,
                args.batch_size, args.eval_batches, device
            )
            metrics["step"] = step
            history.append(metrics)
            print(
                f"step={step}/{args.steps} "
                f"train_loss={metrics['train']:.4f} "
                f"validation_loss={metrics['validation']:.4f}"
            )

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
                "validation_fraction": args.validation_fraction,
                "metrics": history,
            },
        },
        args.output,
    )
    print(f"checkpoint={args.output}")
    print("Nota: métricas de perda não provam capacidade de conversa; é necessária avaliação independente.")


if __name__ == "__main__":
    main()
