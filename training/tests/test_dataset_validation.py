import json

import pytest

from dataset_validation import load_approved_rows


def row(index):
    return {
        "messages": [
            {"role": "user", "content": f"Pergunta {index}"},
            {"role": "assistant", "content": f"Resposta {index}"},
        ],
        "metadata": {
            "language": "pt",
            "source": "user-reviewed-example",
            "license": "original-authored-test-content",
            "license_verified": True,
            "review_status": "approved",
            "consent": True,
        },
    }


def write_rows(path, rows):
    path.write_text("\n".join(json.dumps(item, ensure_ascii=False) for item in rows), encoding="utf-8")


def test_accepts_minimum_approved_consented_dataset(tmp_path):
    dataset = tmp_path / "approved.jsonl"
    write_rows(dataset, [row(i) for i in range(10)])
    assert len(load_approved_rows(dataset)) == 10


def test_rejects_fewer_than_minimum_examples(tmp_path):
    dataset = tmp_path / "small.jsonl"
    write_rows(dataset, [row(i) for i in range(9)])
    with pytest.raises(ValueError, match="At least 10"):
        load_approved_rows(dataset)


@pytest.mark.parametrize(
    ("field", "value", "message"),
    [
        ("review_status", "pending", "approved review required"),
        ("consent", False, "explicit consent"),
        ("source", "", "source is required"),
        ("language", "", "language is required"),
        ("license", "", "license declaration is required"),
        ("license_verified", False, "verified right-to-train declaration is required"),
    ],
)
def test_rejects_unapproved_or_incomplete_metadata(tmp_path, field, value, message):
    item = row(1)
    item["metadata"][field] = value
    dataset = tmp_path / "bad.jsonl"
    write_rows(dataset, [item] * 10)
    with pytest.raises(ValueError, match=message):
        load_approved_rows(dataset)


def test_rejects_conversation_not_ending_with_assistant(tmp_path):
    item = row(1)
    item["messages"][-1]["role"] = "user"
    dataset = tmp_path / "bad.jsonl"
    write_rows(dataset, [item] * 10)
    with pytest.raises(ValueError, match="must end with assistant"):
        load_approved_rows(dataset)


def test_rejects_empty_message_content(tmp_path):
    item = row(1)
    item["messages"][0]["content"] = "  "
    dataset = tmp_path / "bad.jsonl"
    write_rows(dataset, [item] * 10)
    with pytest.raises(ValueError, match="cannot be empty"):
        load_approved_rows(dataset)


def test_rejects_malformed_jsonl(tmp_path):
    dataset = tmp_path / "bad.jsonl"
    dataset.write_text('{"messages":\n', encoding="utf-8")
    with pytest.raises(ValueError, match="invalid JSON"):
        load_approved_rows(dataset)
