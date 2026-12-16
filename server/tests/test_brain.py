import torch
import pytest

from app.brain import BrainConfig, ByteTokenizer, PodolskyDecoder


def test_byte_tokenizer_round_trips_portuguese_text():
    tokenizer = ByteTokenizer()
    text = "Olá, PODOLSKY! Angola 🇦🇴"
    ids = tokenizer.encode(text, add_bos=True, add_eos=True)
    assert ids[0] == tokenizer.BOS_ID
    assert ids[-1] == tokenizer.EOS_ID
    assert tokenizer.decode(ids) == text


def test_decoder_returns_logits_and_finite_training_loss():
    config = BrainConfig(max_seq_len=32, d_model=32, n_heads=4, n_layers=2, dropout=0.0)
    model = PodolskyDecoder(config)
    tokens = torch.tensor([[1, 10, 11, 12]])
    logits, loss = model(tokens, tokens)
    assert logits.shape == (1, 4, ByteTokenizer.VOCAB_SIZE)
    assert loss is not None and torch.isfinite(loss)


def test_decoder_attention_is_causal():
    config = BrainConfig(max_seq_len=16, d_model=32, n_heads=4, n_layers=2, dropout=0.0)
    model = PodolskyDecoder(config).eval()
    first, _ = model(torch.tensor([[1, 10, 11]]))
    second, _ = model(torch.tensor([[1, 20, 21]]))
    assert torch.allclose(first[:, 0, :], second[:, 0, :], atol=1e-6)


def test_decoder_rejects_context_longer_than_configured_limit():
    config = BrainConfig(max_seq_len=8, d_model=32, n_heads=4, n_layers=1)
    model = PodolskyDecoder(config)
    try:
        model(torch.ones((1, 9), dtype=torch.long))
    except ValueError as error:
        assert "context length" in str(error)
    else:
        raise AssertionError("Expected context length validation.")

def test_generation_supports_top_k_and_repetition_penalty():
    config = BrainConfig(max_seq_len=16, d_model=32, n_heads=4, n_layers=1, dropout=0.0)
    model = PodolskyDecoder(config)
    prompt = torch.tensor([[ByteTokenizer.BOS_ID, 20, 21]])
    output = model.generate(
        prompt, max_new_tokens=3, temperature=0.7, top_k=8, repetition_penalty=1.2
    )
    assert output.shape[1] >= prompt.shape[1]
    assert output.shape[1] <= prompt.shape[1] + 3


@pytest.mark.parametrize(
    "settings",
    [
        {"max_new_tokens": -1},
        {"max_new_tokens": 513},
        {"temperature": float("nan")},
        {"top_k": -1},
        {"top_k": ByteTokenizer.VOCAB_SIZE + 1},
        {"repetition_penalty": 0.0},
        {"repetition_penalty": float("inf")},
    ],
)
def test_generation_rejects_invalid_controls(settings):
    config = BrainConfig(max_seq_len=16, d_model=32, n_heads=4, n_layers=1)
    model = PodolskyDecoder(config)
    with pytest.raises(ValueError):
        model.generate(torch.tensor([[ByteTokenizer.BOS_ID]]), **settings)


def test_zero_temperature_generation_is_deterministic():
    config = BrainConfig(max_seq_len=16, d_model=32, n_heads=4, n_layers=1, dropout=0.0)
    model = PodolskyDecoder(config)
    prompt = torch.tensor([[ByteTokenizer.BOS_ID, 15]])
    first = model.generate(prompt, max_new_tokens=4, temperature=0)
    second = model.generate(prompt, max_new_tokens=4, temperature=0)
    assert torch.equal(first, second)
