"""Experimental decoder-only Transformer authored for PODOLSKY.

Weights are always initialized from scratch. This module never downloads checkpoints.
"""

from dataclasses import asdict, dataclass
import math

import torch
from torch import nn
import torch.nn.functional as F

from .tokenizer import ByteTokenizer


@dataclass
class BrainConfig:
    vocab_size: int = ByteTokenizer.VOCAB_SIZE
    max_seq_len: int = 256
    d_model: int = 128
    n_heads: int = 4
    n_layers: int = 4
    dropout: float = 0.1

    def validate(self) -> None:
        if self.vocab_size != ByteTokenizer.VOCAB_SIZE:
            raise ValueError("Unexpected tokenizer vocabulary size.")
        if self.max_seq_len < 8 or self.d_model < 16:
            raise ValueError("Model dimensions are too small.")
        if self.n_heads < 1 or self.d_model % self.n_heads:
            raise ValueError("d_model must be divisible by n_heads.")
        if self.n_layers < 1 or not 0.0 <= self.dropout < 1.0:
            raise ValueError("Invalid layer count or dropout.")

    def to_dict(self) -> dict:
        return asdict(self)


class DecoderBlock(nn.Module):
    def __init__(self, config: BrainConfig) -> None:
        super().__init__()
        self.norm1 = nn.LayerNorm(config.d_model)
        self.attention = nn.MultiheadAttention(
            config.d_model, config.n_heads, dropout=config.dropout, batch_first=True
        )
        self.norm2 = nn.LayerNorm(config.d_model)
        self.feed_forward = nn.Sequential(
            nn.Linear(config.d_model, config.d_model * 4),
            nn.GELU(),
            nn.Linear(config.d_model * 4, config.d_model),
            nn.Dropout(config.dropout),
        )

    def forward(self, hidden: torch.Tensor) -> torch.Tensor:
        length = hidden.shape[1]
        causal_mask = torch.triu(
            torch.ones(length, length, dtype=torch.bool, device=hidden.device), diagonal=1
        )
        normalized = self.norm1(hidden)
        attended, _ = self.attention(
            normalized, normalized, normalized, attn_mask=causal_mask, need_weights=False
        )
        hidden = hidden + attended
        return hidden + self.feed_forward(self.norm2(hidden))


class PodolskyDecoder(nn.Module):
    """A compact byte-level causal language model with randomly initialized weights."""

    def __init__(self, config: BrainConfig | None = None) -> None:
        super().__init__()
        self.config = config or BrainConfig()
        self.config.validate()
        self.token_embedding = nn.Embedding(self.config.vocab_size, self.config.d_model)
        self.position_embedding = nn.Embedding(self.config.max_seq_len, self.config.d_model)
        self.blocks = nn.ModuleList(
            DecoderBlock(self.config) for _ in range(self.config.n_layers)
        )
        self.final_norm = nn.LayerNorm(self.config.d_model)
        self.output = nn.Linear(self.config.d_model, self.config.vocab_size, bias=False)
        self.output.weight = self.token_embedding.weight
        self.apply(self._initialize)

    @staticmethod
    def _initialize(module: nn.Module) -> None:
        if isinstance(module, (nn.Linear, nn.Embedding)):
            nn.init.normal_(module.weight, mean=0.0, std=0.02)
            if isinstance(module, nn.Linear) and module.bias is not None:
                nn.init.zeros_(module.bias)

    def forward(
        self, input_ids: torch.Tensor, targets: torch.Tensor | None = None
    ) -> tuple[torch.Tensor, torch.Tensor | None]:
        if input_ids.ndim != 2:
            raise ValueError("input_ids must have shape [batch, sequence].")
        batch, length = input_ids.shape
        if length > self.config.max_seq_len:
            raise ValueError("Input exceeds configured context length.")
        positions = torch.arange(length, device=input_ids.device).unsqueeze(0)
        hidden = self.token_embedding(input_ids) + self.position_embedding(positions)
        for block in self.blocks:
            hidden = block(hidden)
        logits = self.output(self.final_norm(hidden))
        loss = None
        if targets is not None:
            loss = F.cross_entropy(
                logits.reshape(batch * length, self.config.vocab_size), targets.reshape(batch * length)
            )
        return logits, loss

    @torch.inference_mode()
    def generate(
        self,
        input_ids: torch.Tensor,
        *,
        max_new_tokens: int = 128,
        temperature: float = 0.8,
        top_k: int = 0,
        repetition_penalty: float = 1.0,
    ) -> torch.Tensor:
        if input_ids.ndim != 2 or input_ids.shape[0] != 1:
            raise ValueError("Generation currently accepts one conversation at a time.")
        if not 0 <= max_new_tokens <= 512:
            raise ValueError("max_new_tokens must be between 0 and 512.")
        if not math.isfinite(temperature) or not 0.0 <= temperature <= 2.0:
            raise ValueError("temperature must be finite and between 0 and 2.")
        if not isinstance(top_k, int) or not 0 <= top_k <= self.config.vocab_size:
            raise ValueError("top_k must be zero (disabled) or a valid vocabulary size.")
        if not math.isfinite(repetition_penalty) or not 0.5 <= repetition_penalty <= 4.0:
            raise ValueError("repetition_penalty must be finite and between 0.5 and 4.")
        self.eval()
        generated = input_ids
        for _ in range(max_new_tokens):
            context = generated[:, -self.config.max_seq_len :]
            logits, _ = self(context)
            next_logits = logits[:, -1, :].clone()

            if repetition_penalty != 1.0:
                for token_id in set(context[0].tolist()):
                    value = next_logits[0, token_id]
                    next_logits[0, token_id] = (
                        value * repetition_penalty if value < 0 else value / repetition_penalty
                    )

            if top_k:
                threshold = torch.topk(next_logits, top_k, dim=-1).values[:, -1, None]
                next_logits = next_logits.masked_fill(next_logits < threshold, float("-inf"))

            if temperature == 0:
                next_token = torch.argmax(next_logits, dim=-1, keepdim=True)
            else:
                probabilities = torch.softmax(next_logits / max(temperature, 1e-5), dim=-1)
                next_token = torch.multinomial(probabilities, num_samples=1)
            generated = torch.cat((generated, next_token), dim=1)
            if int(next_token.item()) == ByteTokenizer.EOS_ID:
                break
        return generated
