#!/usr/bin/env python3
"""Starter SFT/LoRA pipeline. Run on a suitable GPU host, not Android."""
import argparse
import json
from pathlib import Path

import torch
from datasets import Dataset
from peft import LoraConfig
from transformers import AutoModelForCausalLM, AutoTokenizer
from trl import SFTConfig, SFTTrainer

DEFAULT_MODEL = "Qwen/Qwen2.5-0.5B-Instruct"


def load_rows(path: Path):
    rows = []
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if not line.strip():
            continue
        row = json.loads(line)
        meta = row.get("metadata", {})
        if meta.get("review_status") != "approved" or meta.get("consent") is not True:
            raise ValueError(f"Line {number}: explicit consent and approved review required")
        if not meta.get("source") or not meta.get("language"):
            raise ValueError(f"Line {number}: source and language are required")
        messages = row.get("messages", [])
        if len(messages) < 2 or messages[-1].get("role") != "assistant":
            raise ValueError(f"Line {number}: conversation must end with assistant")
        rows.append({"messages": messages})
    if len(rows) < 10:
        raise ValueError("At least 10 approved examples required; no training started.")
    return rows


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--dataset", required=True, type=Path)
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--model", default=DEFAULT_MODEL)
    parser.add_argument("--epochs", type=float, default=2)
    parser.add_argument("--max-length", type=int, default=1024)
    args = parser.parse_args()

    tokenizer = AutoTokenizer.from_pretrained(args.model)
    model = AutoModelForCausalLM.from_pretrained(
        args.model, torch_dtype="auto", device_map="auto"
    )
    trainer = SFTTrainer(
        model=model,
        args=SFTConfig(
            output_dir=str(args.output_dir),
            num_train_epochs=args.epochs,
            per_device_train_batch_size=1,
            gradient_accumulation_steps=8,
            learning_rate=2e-4,
            logging_steps=5,
            save_strategy="epoch",
            max_length=args.max_length,
            report_to="none",
        ),
        train_dataset=Dataset.from_list(load_rows(args.dataset)),
        processing_class=tokenizer,
        peft_config=LoraConfig(
            r=8, lora_alpha=16, lora_dropout=0.05, bias="none",
            task_type="CAUSAL_LM",
            target_modules=["q_proj", "k_proj", "v_proj", "o_proj"],
        ),
    )
    trainer.train()
    trainer.save_model(str(args.output_dir))
    tokenizer.save_pretrained(str(args.output_dir))
    print("Candidate adapter saved. Run evaluation and human review before deployment.")


if __name__ == "__main__":
    main()
