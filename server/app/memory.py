"""Opt-in memory data contract only; no database or writes are enabled."""
from datetime import datetime
from pydantic import BaseModel, Field, model_validator


class MemoryCandidate(BaseModel):
    user_id: str = Field(min_length=1, max_length=128)
    content: str = Field(min_length=1, max_length=2000)
    source: str = Field(min_length=1, max_length=200)
    consent: bool
    created_at: datetime
    expires_at: datetime

    @model_validator(mode="after")
    def validate_consent_and_expiry(self):
        if self.consent is not True:
            raise ValueError("Explicit user consent is required for memory.")
        if self.expires_at <= self.created_at:
            raise ValueError("Memory expiry must be later than creation.")
        return self
