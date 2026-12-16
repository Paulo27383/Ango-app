import torch

from app.brain import BrainConfig, ByteTokenizer, PodolskyDecoder


def test_byte_tokenizer_round_trips_portuguese_text():
    tokenizer = ByteTokenizer()
    text = "Olá, PODOLSKY! Angola 🇦🇴"
    ids = tokenizer.encode(text, add_bos=True, add_eos=True)
    assert ids[0] == tokenizer.BOS_ID
    assert ids[-1] == tokenizer.EOS_ID
    assert tokenizer.decode(ids) == text


def test_decoder_is_initialized_without_external_weights_and_returns_logits():
    config = BrainConfig(max_seq_len=32, d_model=32, n_heads=4, n_layers=2, dropout=0.0)
    model = PodolskyDecoder(config)
    tokens = torch.tensor([[1, 10, 11, 12]])
    logits, loss = model(tokens, tokens)
    assert logits.shape == (1, 4, tokenizer_vocab_size())
    assert loss is not None and torch.isfinite(loss)


def tokenizer_vocab_size():
    return ByteTokenizer.VOCAB_SIZE


def test_decoder_rejects_context_longer_than_configured_limit():
    config = BrainConfig(max_seq_len=8, d_model=32, n_heads=4, n_layers=1)
    model = PodolskyDecoder(config)
    try:
        model(torch.ones((1, 9), dtype=torch.long))
    except ValueError as error:
        assert "context length" in str(error)
    else:
        raise AssertionError("Expected context length validation.")
