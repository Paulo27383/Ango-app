from datetime import datetime, timedelta, timezone

import pytest

from app.brain_provider import (
    DisabledBrainProvider,
    GenerationOptions,
    ProviderUnavailable,
)
from app.memory import MemoryCandidate
from app.sessions import new_session_receipt


def test_provider_is_disabled_and_never_fabricates_a_reply():
    provider = DisabledBrainProvider()
    status = provider.status()
    assert status.configured is False
    assert status.ready is False
    assert status.provider == "none"
    with pytest.raises(ProviderUnavailable):
        provider.generate([], GenerationOptions())


def test_session_receipt_is_unique_and_not_persisted():
    first = new_session_receipt()
    second = new_session_receipt()
    assert first.session_id != second.session_id
    assert first.persistence == "none"
    assert second.persistence == "none"


def test_memory_requires_explicit_consent_and_expiry():
    now = datetime.now(timezone.utc)
    data = {
        "user_id": "user-1",
        "content": "Guardar preferência de idioma: português.",
        "source": "user-explicit-request",
        "consent": True,
        "created_at": now,
        "expires_at": now + timedelta(days=30),
    }
    assert MemoryCandidate(**data).consent is True
    with pytest.raises(ValueError):
        MemoryCandidate(**{**data, "consent": False})
    with pytest.raises(ValueError):
        MemoryCandidate(**{**data, "expires_at": now})
