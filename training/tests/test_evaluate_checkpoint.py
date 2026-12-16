import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from evaluate_checkpoint import load_cases


def case(case_id):
    return {
        "id": case_id,
        "prompt": "Bom dia",
        "expected_behavior": "Responder com uma saudação.",
        "language": "pt-AO",
        "category": "conversação",
    }


def test_load_cases_accepts_valid_cases(tmp_path):
    path = tmp_path / "cases.jsonl"
    path.write_text(json.dumps(case("one"), ensure_ascii=False) + "\n", encoding="utf-8")
    assert load_cases(path)[0]["id"] == "one"


def test_load_cases_rejects_duplicate_ids(tmp_path):
    path = tmp_path / "cases.jsonl"
    path.write_text("\n".join(json.dumps(case("same")) for _ in range(2)), encoding="utf-8")
    with pytest.raises(ValueError, match="Duplicate"):
        load_cases(path)


def test_load_cases_rejects_empty_set(tmp_path):
    path = tmp_path / "empty.jsonl"
    path.write_text("\n", encoding="utf-8")
    with pytest.raises(ValueError, match="empty"):
        load_cases(path)
