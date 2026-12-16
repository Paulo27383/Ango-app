import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from train_from_scratch import load_corpus


def make_row(index, *, consent=True, status="approved"):
    return {
        "messages": [
            {"role": "user", "content": f"Pergunta {index}"},
            {"role": "assistant", "content": f"Resposta {index}"},
        ],
        "metadata": {
            "language": "pt-AO",
            "source": "conteúdo próprio de teste",
            "review_status": status,
            "consent": consent,
        },
    }


def test_load_corpus_accepts_ten_approved_consented_examples(tmp_path):
    path = tmp_path / "approved.jsonl"
    path.write_text("\n".join(json.dumps(make_row(i)) for i in range(10)), encoding="utf-8")
    corpus, count, fingerprint = load_corpus(path)
    assert count == 10
    assert "ASSISTANT: Resposta 9" in corpus
    assert len(fingerprint) == 64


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
