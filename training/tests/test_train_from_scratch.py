import json
import sys
from pathlib import Path

import pytest
import torch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from train_from_scratch import encode_examples, eligible_window_starts, load_corpus, split_examples_by_topic, validation_improved
from app.brain import ByteTokenizer


def make_row(index, *, consent=True, status="approved"):
    return {
        "messages": [
            {"role": "user", "content": f"Pergunta {index}"},
            {"role": "assistant", "content": f"Resposta {index}"},
        ],
        "metadata": {
            "language": "pt-AO",
            "source": "conteúdo próprio de teste",
            "license": "original-authored-test-content",
            "license_verified": True,
            "review_status": status,
            "consent": consent,
        },
    }


def test_load_corpus_accepts_ten_approved_consented_examples(tmp_path):
    path = tmp_path / "approved.jsonl"
    path.write_text("\n".join(json.dumps(make_row(i)) for i in range(10)), encoding="utf-8")
    examples, count, fingerprint, topics = load_corpus(path)
    assert count == 10
    assert examples[9][-1]["content"] == "Resposta 9"
    assert len(fingerprint) == 64
    assert len(topics) == 10


def test_load_corpus_rejects_unapproved_or_nonconsented_data(tmp_path):
    path = tmp_path / "not-approved.jsonl"
    rows = [make_row(i) for i in range(9)] + [make_row(9, consent=False)]
    path.write_text("\n".join(json.dumps(row) for row in rows), encoding="utf-8")
    with pytest.raises(ValueError, match="consent"):
        load_corpus(path)


def test_load_corpus_requires_minimum_examples(tmp_path):
    path = tmp_path / "small.jsonl"
    path.write_text("\n".join(json.dumps(make_row(i)) for i in range(9)), encoding="utf-8")
    with pytest.raises(ValueError, match="At least 10"):
        load_corpus(path)


def test_supervised_loss_masks_user_text_and_keeps_assistant_text():
    examples = [[
        {"role": "user", "content": "Não aprender esta pergunta"},
        {"role": "assistant", "content": "Aprender esta resposta"},
    ]]
    ids, labels = encode_examples(examples, ByteTokenizer())
    assert ids.shape == labels.shape
    decoded = ByteTokenizer().decode(labels[labels != -100].tolist())
    assert "Aprender esta resposta" in decoded
    assert "Não aprender esta pergunta" not in decoded


def test_window_sampler_only_returns_windows_with_assistant_targets():
    labels = torch.tensor([-100, -100, -100, 65, 66, -100, -100, 67, -100])
    starts = eligible_window_starts(labels, context=3)
    assert len(starts) > 0
    for start in starts.tolist():
        assert bool((labels[start + 1:start + 4] != -100).any())



def test_topic_split_keeps_related_examples_in_one_partition():
    examples = [[{"role": "assistant", "content": f"Resposta {i}"}] for i in range(12)]
    topics = ["redes"] * 3 + ["android"] * 3 + ["osint"] * 3 + ["python"] * 3
    train, validation, train_topics, validation_topics = split_examples_by_topic(
        examples, topics, validation_fraction=0.25, seed=7
    )
    assert set(train).isdisjoint(validation)
    assert set(train_topics).isdisjoint(validation_topics)
    assert len(train) + len(validation) == len(examples)
    assert train_topics and validation_topics


def test_topic_split_rejects_single_topic():
    examples = [[{"role": "assistant", "content": "Resposta"}] for _ in range(10)]
    with pytest.raises(ValueError, match="two distinct topics"):
        split_examples_by_topic(examples, ["mesmo"] * 10, 0.2, 42)

def test_validation_improvement_requires_minimum_delta():
    assert validation_improved(0.90, 1.0, 0.05)
    assert not validation_improved(0.96, 1.0, 0.05)
    assert not validation_improved(1.01, 1.0, 0.0)
