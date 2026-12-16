#!/usr/bin/env python3
"""Deprecated entry point: PODOLSKY now trains only from random initialization."""

raise SystemExit(
    "The pretrained-model/LoRA pipeline has been retired. "
    "Use: python training/train_from_scratch.py --dataset approved.jsonl "
    "--output artifacts/podolsky-scratch.pt"
)
