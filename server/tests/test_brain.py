import torch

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
