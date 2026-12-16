"""Provider-neutral contract for the PODOLSKY cloud brain.

No inference provider is configured in this phase. This module deliberately fails
closed instead of returning generated text from an untrained random model.
"""
from dataclasses import dataclass
from typing import Protocol, Sequence


@dataclass(frozen=True)
class ChatMessage:
    role: str
    content: str


@dataclass(frozen=True)
class GenerationOptions:
    temperature: float = 0.5
    max_tokens: int = 128


@dataclass(frozen=True)
class ProviderStatus:
    configured: bool
    ready: bool
    provider: str


class BrainProvider(Protocol):
    def status(self) -> ProviderStatus: ...
    def generate(
        self, messages: Sequence[ChatMessage], options: GenerationOptions
    ) -> str: ...


class ProviderUnavailable(RuntimeError):
    """Raised when no approved inference provider is configured."""


class DisabledBrainProvider:
    """Safe default until a provider is selected and explicitly configured."""

    def status(self) -> ProviderStatus:
        return ProviderStatus(configured=False, ready=False, provider="none")

    def generate(
        self, messages: Sequence[ChatMessage], options: GenerationOptions
    ) -> str:
        raise ProviderUnavailable(
            "No PODOLSKY inference provider is configured. No response was generated."
        )


def build_provider() -> BrainProvider:
    """Return the safe default. Provider activation requires a separate implementation."""
    return DisabledBrainProvider()
