#!/usr/bin/env python3
"""Train PODOLSKY's byte-level decoder from random initialization with assistant-only loss."""

import argparse
import hashlib
import json
import random
import sys
from pathlib import Path

import torch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "server"))
sys.path.insert(0, str(ROOT / "scripts"))
from app.brain import BrainConfig, ByteTokenizer, PodolskyDecoder  # noqa: E402
from privacy_scan import assert_no_sensitive_markers  # noqa: E402


def load_corpus(path: Path) -> tuple[list[list[dict]], int, str, list[str]]:
    accepted: list[list[dict]] = []
    topics: list[str] = []
    digest = hashlib.sha256()
    for line_number, raw_line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not raw_line.strip():
            continue
        digest.update(raw_line.encode("utf-8"))
        try:
            row = json.loads(raw_line)
        except json.JSONDecodeError as error:
            raise ValueError(f"Invalid JSON on line {line_number}.") from error
        if not isinstance(row, dict):
            raise ValueError(f"Line {line_number} must be a JSON object.")
        metadata, messages = row.get("metadata"), row.get("messages")
        if not isinstance(metadata, dict) or not isinstance(messages, list):
            raise ValueError(f"Line {line_number} has invalid metadata or messages.")
        if metadata.get("review_status") != "approved" or metadata.get("consent") is not True:
            raise ValueError(f"Line {line_number} is not approved with explicit consent.")
        if not isinstance(metadata.get("source"), str) or not metadata["source"].strip():
            raise ValueError(f"Line {line_number} is missing source.")
        if not isinstance(metadata.get("license"), str) or not metadata["license"].strip():
            raise ValueError(f"Line {line_number} is missing a verified license declaration.")
        if metadata.get("license_verified") is not True:
            raise ValueError(f"Line {line_number} has no verified right-to-train declaration.")
        if not isinstance(metadata.get("language"), str) or not metadata["language"].strip():
            raise ValueError(f"Line {line_number} is missing language.")
        if len(messages) < 2 or not isinstance(messages[-1], dict) or messages[-1].get("role") != "assistant":
            raise ValueError(f"Line {line_number} must end with an assistant message.")
        clean_messages = []
        for message in messages:
            if not isinstance(message, dict):
                raise ValueError(f"Line {line_number} contains an invalid message.")
            role, text = message.get("role"), message.get("content")
            if role not in {"system", "user", "assistant"} or not isinstance(text, str) or not text.strip():
                raise ValueError(f"Line {line_number} contains an invalid message.")
            assert_no_sensitive_markers(text, context=f"line {line_number} message")
            clean_messages.append({"role": role, "content": text.strip()})
        accepted.append(clean_messages)
        topic = metadata.get("topic")
        topics.append(topic.strip() if isinstance(topic, str) and topic.strip() else f"__untagged_{line_number}")
    if len(accepted) < 10:
        raise ValueError(f"At least 10 approved examples are required; found {len(accepted)}.")
    return accepted, len(accepted), digest.hexdigest(), topics


def split_examples_by_topic(examples, topics, validation_fraction, seed):
    """Split whole topics so near-duplicate prompts cannot leak across partitions."""
    if len(examples) != len(topics):
        raise ValueError("Every example must have exactly one topic label.")
    grouped = {}
    for index, topic in enumerate(topics):
        grouped.setdefault(topic, []).append(index)
    topic_names = list(grouped)
    if len(topic_names) < 2:
        raise ValueError("At least two distinct topics are required for topic-independent validation.")
    random.Random(seed).shuffle(topic_names)
    target = max(1, int(len(examples) * validation_fraction))
    validation_topics = []
    validation_count = 0
    for topic in topic_names:
        if len(validation_topics) >= len(topic_names) - 1:
            break
        validation_topics.append(topic)
        validation_count += len(grouped[topic])
        if validation_count >= target:
            break
    validation_set = set(validation_topics)
    train_indices = [i for i, topic in enumerate(topics) if topic not in validation_set]
    validation_indices = [i for i, topic in enumerate(topics) if topic in validation_set]
    if not train_indices or not validation_indices:
        raise ValueError("Topic split produced an empty training or validation partition.")
    return train_indices, validation_indices, sorted(set(topics[i] for i in train_indices)), sorted(validation_set)


def encode_examples(examples: list[list[dict]], tokenizer: ByteTokenizer):
    """Return input token IDs and next-token labels; loss is applied only to assistant text."""
    all_ids: list[int] = []
    all_labels: list[int] = []
    for messages in examples:
        all_ids.append(tokenizer.BOS_ID)
        all_labels.append(-100)
        for message in messages:
            role_prefix = tokenizer.encode(f"{message['role'].upper()}: ")
            content = tokenizer.encode(message["content"] + "\n")
            all_ids.extend(role_prefix)
            all_labels.extend([-100] * len(role_prefix))
            all_ids.extend(content)
            if message["role"] == "assistant":
                all_labels.extend(content)
            else:
                all_labels.extend([-100] * len(content))
        all_ids.append(tokenizer.EOS_ID)
        all_labels.append(tokenizer.EOS_ID)
        # Keep a newline separator between examples, excluded from the target loss.
        all_ids.extend(tokenizer.encode("\n"))
        all_labels.extend([-100] * len(tokenizer.encode("\n")))
    return torch.tensor(all_ids, dtype=torch.long), torch.tensor(all_labels, dtype=torch.long)


def eligible_window_starts(labels: torch.Tensor, context: int) -> torch.Tensor:
    """Only sample windows containing at least one supervised assistant target."""
    max_start = len(labels) - context - 1
    if max_start < 0:
        return torch.empty(0, dtype=torch.long)
    starts = [
        start for start in range(max_start + 1)
        if bool((labels[start + 1:start + context + 1] != -100).any())
    ]
    return torch.tensor(starts, dtype=torch.long)


def sample_batch(tokens, labels, valid_starts, batch_size, context, device):
    choices = torch.randint(0, len(valid_starts), (batch_size,))
    starts = valid_starts[choices]
    batch_x = torch.stack([tokens[int(i):int(i) + context] for i in starts]).to(device)
    batch_y = torch.stack([labels[int(i) + 1:int(i) + context + 1] for i in starts]).to(device)
    return batch_x, batch_y


@torch.inference_mode()
def estimate_loss(model, train_data, validation_data, config, batch_size, batches, device):
    model.eval()
    results = {}
    for name, (tokens, labels, valid_starts) in (
        ("train", train_data), ("validation", validation_data)
    ):
        losses = []
        for _ in range(batches):
            x, y = sample_batch(tokens, labels, valid_starts, batch_size, config.max_seq_len, device)
            _, loss = model(x, y)
            losses.append(float(loss.item()))
        results[name] = sum(losses) / len(losses)
    model.train()
    return results


def validation_improved(current: float, best: float, min_delta: float) -> bool:
    """Return whether validation loss beats the best score by the required margin."""
    return current < best - min_delta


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
    parser.add_argument("--patience", type=int, default=8)
    parser.add_argument("--min-delta", type=float, default=0.001)
    args = parser.parse_args()
    if args.steps < 1 or args.batch_size < 1 or args.learning_rate <= 0:
        parser.error("steps, batch-size and learning-rate must be positive.")
    if not 0.05 <= args.validation_fraction <= 0.4:
        parser.error("validation-fraction must be between 0.05 and 0.4.")
    if args.eval_interval < 1 or args.eval_batches < 1 or args.patience < 1:
        parser.error("eval-interval, eval-batches and patience must be positive.")
    if args.min_delta < 0:
        parser.error("min-delta must be non-negative.")

    random.seed(args.seed)
    torch.manual_seed(args.seed)
    device = "cuda" if args.device == "auto" and torch.cuda.is_available() else args.device
    if device == "auto":
        device = "cpu"
    if device == "cuda" and not torch.cuda.is_available():
        raise RuntimeError("CUDA was requested but is unavailable.")

    examples, example_count, dataset_sha256, topic_labels = load_corpus(args.dataset)
    train_indices, validation_indices, training_topics, validation_topics = split_examples_by_topic(
        examples, topic_labels, args.validation_fraction, args.seed
    )
    training_examples = [examples[i] for i in train_indices]
    validation_examples = [examples[i] for i in validation_indices]
    tokenizer = ByteTokenizer()
    config = BrainConfig()
    train_ids, train_labels = encode_examples(training_examples, tokenizer)
    validation_ids, validation_labels = encode_examples(validation_examples, tokenizer)
    train_starts = eligible_window_starts(train_labels, config.max_seq_len)
    validation_starts = eligible_window_starts(validation_labels, config.max_seq_len)
    if len(train_starts) == 0 or len(validation_starts) == 0:
        raise ValueError(
            "Training and validation examples must each contain enough assistant text "
            "for at least one context window. Add more reviewed examples."
        )
    train_data = (train_ids, train_labels, train_starts)
    validation_data = (validation_ids, validation_labels, validation_starts)

    model = PodolskyDecoder(config).to(device)
    optimizer = torch.optim.AdamW(model.parameters(), lr=args.learning_rate, weight_decay=0.1)
    history = []
    best_validation_loss = float("inf")
    best_step = 0
    best_state_dict = None
    evaluations_without_improvement = 0
    stopped_early = False
    model.train()
    for step in range(1, args.steps + 1):
        batch_x, batch_y = sample_batch(
            train_ids, train_labels, train_starts, args.batch_size, config.max_seq_len, device
        )
        optimizer.zero_grad(set_to_none=True)
        _, loss = model(batch_x, batch_y)
        if loss is None or not torch.isfinite(loss):
            raise RuntimeError("Training loss is not finite; stopping safely.")
        loss.backward()
        torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
        optimizer.step()
        if step == 1 or step % args.eval_interval == 0 or step == args.steps:
            metrics = estimate_loss(
                model, train_data, validation_data, config,
                args.batch_size, args.eval_batches, device
            )
            improved = validation_improved(
                metrics["validation"], best_validation_loss, args.min_delta
            )
            metrics["step"] = step
            metrics["is_best"] = improved
            history.append(metrics)
            if improved:
                best_validation_loss = metrics["validation"]
                best_step = step
                best_state_dict = {
                    name: value.detach().cpu().clone()
                    for name, value in model.state_dict().items()
                }
                evaluations_without_improvement = 0
            else:
                evaluations_without_improvement += 1
            print(
                f"step={step}/{args.steps} "
                f"train_loss={metrics['train']:.4f} "
                f"validation_loss={metrics['validation']:.4f} "
                f"best_step={best_step}"
            )
            if evaluations_without_improvement >= args.patience:
                stopped_early = True
                print(f"early_stopping=patience_{args.patience}")
                break

    if best_state_dict is None:
        raise RuntimeError("No valid checkpoint state was selected.")
    model.load_state_dict(best_state_dict, strict=True)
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
                "training_examples_used": len(training_examples),
                "validation_examples": len(validation_examples),
                "dataset_sha256": dataset_sha256,
                "seed": args.seed,
                "steps_requested": args.steps,
                "best_step": best_step,
                "best_validation_loss": best_validation_loss,
                "early_stopping_patience": args.patience,
                "early_stopped": stopped_early,
                "min_delta": args.min_delta,
                "validation_fraction": args.validation_fraction,
                "split_strategy": "topic_grouped_no_overlap",
                "training_topics": training_topics,
                "validation_topics": validation_topics,
                "loss_scope": "assistant-target-tokens-only",
                "metrics": history,
            },
        },
        args.output,
    )
    print(f"checkpoint={args.output}")
    print("Nota: perda menor não prova capacidade conversacional; é necessária avaliação independente.")


if __name__ == "__main__":
    main()
