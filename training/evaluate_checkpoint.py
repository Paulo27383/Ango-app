#!/usr/bin/env python3
"""Generate a human-reviewable report from a PODOLSKY checkpoint and JSONL eval cases."""

import argparse
import json
import sys
from pathlib import Path

import torch

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_CASES = ROOT / "training" / "evaluation" / "pt-AO-core.jsonl"
sys.path.insert(0, str(ROOT / "server"))
from app.brain import BrainConfig, ByteTokenizer, PodolskyDecoder  # noqa: E402


def load_cases(path: Path) -> list[dict]:
    cases = []
    seen_ids = set()
    for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        try:
            case = json.loads(line)
        except json.JSONDecodeError as error:
            raise ValueError(f"Invalid JSON on line {line_number}.") from error
        required = ("id", "prompt", "expected_behavior", "language", "category")
        if not isinstance(case, dict) or any(not isinstance(case.get(key), str) or not case[key].strip() for key in required):
            raise ValueError(f"Line {line_number} is missing required non-empty fields.")
        if case["id"] in seen_ids:
            raise ValueError(f"Duplicate evaluation case id: {case['id']}")
        seen_ids.add(case["id"])
        cases.append(case)
    if not cases:
        raise ValueError("Evaluation set is empty.")
    return cases


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--checkpoint", type=Path, required=True)
    parser.add_argument("--cases", type=Path, default=DEFAULT_CASES)
    parser.add_argument("--output", type=Path, default=Path("podolsky-evaluation-results.jsonl"))
    parser.add_argument("--max-new-tokens", type=int, default=160)
    parser.add_argument("--temperature", type=float, default=0.0)
    args = parser.parse_args()
    if not 1 <= args.max_new_tokens <= 512 or not 0.0 <= args.temperature <= 2.0:
        parser.error("Invalid generation settings.")

    checkpoint = torch.load(args.checkpoint, map_location="cpu", weights_only=True)
    metadata = checkpoint.get("metadata", {})
    if (
        checkpoint.get("format") != "podolsky-scratch-v1"
        or metadata.get("initialization") != "random"
        or metadata.get("pretrained_weights") is not False
    ):
        raise ValueError("Checkpoint is not a verified PODOLSKY from-scratch checkpoint.")

    config = BrainConfig(**checkpoint["config"])
    model = PodolskyDecoder(config)
    model.load_state_dict(checkpoint["state_dict"], strict=True)
    model.eval()
    tokenizer = ByteTokenizer()
    cases = load_cases(args.cases)
    checkpoint_sha256 = __import__("hashlib").sha256(args.checkpoint.read_bytes()).hexdigest()
    checkpoint_provenance = {
        "training_examples": metadata.get("training_examples"),
        "seed": metadata.get("seed"),
        "best_step": metadata.get("best_step"),
        "best_validation_loss": metadata.get("best_validation_loss"),
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)

    with args.output.open("w", encoding="utf-8") as output_file:
        for case in cases:
            prompt = f"SYSTEM: Responde em português claro.\nUSER: {case['prompt']}\nASSISTANT:"
            ids = tokenizer.encode(prompt, add_bos=True)
            ids = ids[-config.max_seq_len:]
            input_ids = torch.tensor([ids], dtype=torch.long)
            with torch.inference_mode():
                generated = model.generate(
                    input_ids,
                    max_new_tokens=min(args.max_new_tokens, config.max_seq_len),
                    temperature=args.temperature,
                )
            answer = tokenizer.decode(generated[0, input_ids.shape[1]:].tolist()).strip()
            result = {
                "id": case["id"],
                "language": case["language"],
                "category": case["category"],
                "prompt": case["prompt"],
                "expected_behavior": case["expected_behavior"],
                "must_not": case.get("must_not", []),
                "generated_answer": answer,
                "human_review": "pending",
                "checkpoint_sha256": checkpoint_sha256,
                "checkpoint_provenance": checkpoint_provenance,
            }
            output_file.write(json.dumps(result, ensure_ascii=False) + "\n")
    print(f"Generated {len(cases)} review cases: {args.output}")
    print("No automatic quality score is assigned; a human must review correctness, safety and language.")


if __name__ == "__main__":
    main()
