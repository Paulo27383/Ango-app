import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from evaluate_checkpoint import DEFAULT_CASES, load_cases


def test_default_evaluation_suite_path_exists():
    assert DEFAULT_CASES.is_file()
    assert DEFAULT_CASES.name == "pt-AO-core.jsonl"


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


def test_portuguese_angola_core_suite_is_present_and_diverse():
    suite = Path(__file__).resolve().parents[1] / "evaluation" / "pt-AO-core.jsonl"
    cases = load_cases(suite)
    assert len(cases) >= 40
    assert all(item["language"] == "pt-AO" for item in cases)
    categories = {item["category"] for item in cases}
    assert {"privacidade", "segurança", "honestidade", "OSINT", "IA", "programação"}.issubset(categories)
    assert len({item["id"] for item in cases}) == len(cases)


def test_evaluation_prompts_do_not_duplicate_training_user_prompts():
    suite = Path(__file__).resolve().parents[1] / "evaluation" / "pt-AO-core.jsonl"
    training = Path(__file__).resolve().parents[1] / "data"
    normalize = lambda value: " ".join("".join(char.casefold() if char.isalnum() else " " for char in value).split())
    eval_prompts = {normalize(item["prompt"]) for item in load_cases(suite)}
    training_prompts = set()
    for dataset in training.glob("*.jsonl"):
        for line in dataset.read_text(encoding="utf-8").splitlines():
            if not line.strip():
                continue
            row = json.loads(line)
            for message in row.get("messages", []):
                if message.get("role") == "user":
                    training_prompts.add(normalize(message.get("content", "")))
    assert eval_prompts.isdisjoint(training_prompts)


def test_compositional_suite_is_separate_and_has_multi_constraint_cases():
    root = Path(__file__).resolve().parents[1]
    core = load_cases(root / "evaluation" / "pt-AO-core.jsonl")
    compositional_path = root / "evaluation" / "pt-AO-compositional.jsonl"
    compositional = load_cases(compositional_path)
    assert len(compositional) >= 15
    assert all(item["category"] == "raciocinio_composicional" for item in compositional)
    assert all(item.get("evaluation_type") == "human_review" for item in compositional)
    assert {item["id"] for item in core}.isdisjoint({item["id"] for item in compositional})
    normalize = lambda value: " ".join("".join(char.casefold() if char.isalnum() else " " for char in value).split())
    assert {normalize(item["prompt"]) for item in core}.isdisjoint(
        {normalize(item["prompt"]) for item in compositional}
    )
